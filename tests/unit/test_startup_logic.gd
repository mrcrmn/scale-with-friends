extends GutTest
## Reaktor hochfahren: Plätze, Pult, Ventile, Ansagen, Risiko, Synchronisieren, Stand fürs Netz.

const DT := 1.0 / 30.0
const DESK := StartupLogic.DESK


func _started(people := 1, seed := 5) -> StartupLogic:
	var l := StartupLogic.new(seed)
	for p in people:
		l.join(p + 1)
	l.start()
	l.take(1, DESK)
	return l


func _run(l: StartupLogic, seconds: float) -> Array:
	var out := []
	for i in ceili(seconds / DT):
		l.step(DT)
		out.append_array(l.take_events())
	return out


func _has(events: Array, type: StringName) -> bool:
	return events.any(func(e: Dictionary) -> bool: return e.type == type)


## Pult mit einem guten Bot führen, bis etwas passiert (Ventile bleiben, wie sie sind)
func _until(l: StartupLogic, bot: StartupBot, seconds: float, type: StringName) -> Dictionary:
	for i in ceili(seconds / DT):
		bot.think(DT, l)
		if l.seat_of(bot.peer) == DESK:
			l.steer(bot.peer, bot.axis)
		l.step(DT)
		for e in l.take_events():
			if e.type == type:
				return e
	return {}


func test_seats() -> void:
	var l := StartupLogic.new(1)
	assert_false(l.take(1, DESK), "vor dem Start gibt es keine Plätze")
	for p in 4:
		l.join(p + 1)
	l.start()
	assert_true(l.take(1, DESK))
	assert_false(l.take(2, DESK), "am Pult ist nur einer")
	assert_true(l.take(2, 3) and l.take(3, 3), "zwei ziehen zusammen")
	assert_false(l.take(4, 3))
	assert_false(l.take(4, 9))
	assert_true(l.take(2, 1), "wechseln geht direkt")
	assert_eq(l.at(3), [3] as Array[int])
	l.leave(1)
	assert_eq(l.operator(), 0)
	assert_eq(l.size(), 3)


func test_two_on_a_wheel_are_faster() -> void:
	var turned: Array[float] = []
	for people: int in [1, 2]:
		var l := _started(4)
		for p in people:
			l.take(p + 2, 2)
			l.steer(p + 2, Vector2(1, 0))
		_run(l, 1.0)
		turned.append(l.valves[1])
	assert_gt(turned[0], 0.2)
	assert_gt(turned[1], turned[0] * 1.4)


func test_desk_moves_power_and_pressure() -> void:
	var l := _started()
	l.steer(1, Vector2(0, 1))
	_run(l, 3.0)
	assert_gt(l.power, 0.25)
	var before := l.pressure
	l.steer(1, Vector2(1, 0))
	_run(l, 4.0)
	assert_lt(l.pressure, before, "Ablassventil senkt den Druck")


func test_empty_desk_freezes_the_reactor() -> void:
	var l := _started()
	l.steer(1, Vector2(0, 1))
	_run(l, 4.0)
	l.take(1, 2)
	_run(l, 4.0)
	var power := l.power
	var risk := l.risk
	_run(l, 8.0)
	assert_almost_eq(l.power, power, 0.03)
	assert_almost_eq(l.risk, risk, 0.001, "allein passiert beim Laufen nichts Schlimmes")


func test_order_is_called_and_done() -> void:
	var l := _started(3)
	var bot := StartupBot.new(1, 1.0)
	bot.skill = 0.0      # ruft nicht von selbst
	var e := {}
	for i in 200:
		l.step(DT)
		if not l.orders.is_empty():
			e = l.orders[0]
			break
	assert_false(e.is_empty())
	assert_false(e.called, "zuerst weiß es nur das Pult")
	assert_false(l.call_out(2, e.valve), "nur das Pult sagt an")
	assert_true(l.call_out(1, e.valve))
	l.take(2, int(e.valve) + 1)
	l.take_events()
	var done := false
	for i in 400:
		l.steer(2, Vector2(clampf((float(e.want) - l.valves[e.valve]) * 7.0, -1, 1), 0))
		l.step(DT)
		done = done or _has(l.take_events(), &"order_done")
	assert_true(done)
	assert_eq(l.missed, 0)


func test_loudspeaker_takes_over() -> void:
	var l := _started(3)
	var events := _run(l, 9.0)
	var calls := events.filter(func(e: Dictionary) -> bool: return e.type == &"call")
	assert_gt(calls.size(), 0)
	assert_true(calls[0].auto)


func test_missed_order_raises_the_risk() -> void:
	var l := _started(4)
	var bot := StartupBot.new(1, 1.0)
	assert_false(_until(l, bot, 40.0, &"order_missed").is_empty())
	assert_eq(l.missed, 1)
	assert_gt(l.risk, 0.1)
	assert_lt(l.stars(), 3)


func test_jammed_wheel_needs_tugs() -> void:
	var l := _started(2)
	l.take(2, 1)
	l.jams[0] = 1.0
	l.steer(2, Vector2(1, 0))
	_run(l, 1.0)
	assert_almost_eq(l.valves[0], 0.0, 0.001)
	assert_false(l.tug(1), "am Pult gibt es kein Rad")
	var n := 0
	while l.jams[0] > 0.0 and n < 20:
		assert_true(l.tug(2))
		n += 1
	assert_between(n, 4, 8)
	_run(l, 1.0)
	assert_gt(l.valves[0], 0.2)


func test_careless_operator_trips_the_reactor() -> void:
	var l := _started()
	l.steer(1, Vector2(-1, 1))
	var events := _run(l, 60.0)
	assert_true(_has(events, &"scram"))
	assert_eq(l.phase, StartupLogic.Phase.SCRAM)
	assert_ne(l.reason, "")
	assert_true(_has(events, &"warn"), "vorher gibt es einen Alarm")
	assert_false(l.is_live())
	assert_false(l.take(1, DESK))


func test_red_button() -> void:
	var l := _started(2)
	assert_false(l.red_button(2))
	assert_true(l.red_button(1))
	assert_eq(l.phase, StartupLogic.Phase.SCRAM)


func test_sync_needs_timing() -> void:
	var l := _started(2)
	l.phase = StartupLogic.Phase.SYNC
	l.needle = 0.5
	assert_false(l.throw_switch(1, 0.5), "unten daneben")
	assert_gt(l.risk, 0.05)
	assert_false(l.throw_switch(2, 0.0), "nur am Pult")
	l.needle = 0.12
	assert_false(l.throw_switch(1, 0.5), "gemeldete Stellung ist weit weg vom Host: es zählt der Host")
	l.needle = 0.08
	assert_true(l.throw_switch(1, 0.01), "kurz vorher gedrückt, Leitung war langsam")
	assert_eq(l.hits, 1)
	for i in 2:
		l.needle = 0.0
		assert_true(l.throw_switch(1, 0.0))
	assert_eq(l.phase, StartupLogic.Phase.DONE)
	assert_almost_eq(l.progress(), 1.0, 0.001)


func test_everyone_gone_ends_quietly() -> void:
	var l := _started(2)
	l.let_go(1)
	var events := _run(l, StartupLogic.ABANDON_S + 1.0)
	assert_true(_has(events, &"abort"))
	assert_false(_has(events, &"scram"))
	l = _started(1)
	l.leave(1)
	_run(l, 0.1)
	assert_eq(l.phase, StartupLogic.Phase.ABORTED, "Verbindung weg: sofort Schluss")


func test_state_survives_the_wire() -> void:
	var l := _started(3)
	l.join(1897654321)
	l.take(1897654321, 4)
	l.join(-3)
	_run(l, 8.0)
	l.jams[2] = 0.5
	var g := StartupLogic.new(9)
	assert_true(g.apply_state(bytes_to_var(var_to_bytes(l.to_state()))))
	assert_eq(g.phase, l.phase)
	assert_almost_eq(g.power, l.power, 0.0001)
	assert_eq(g.crew, l.crew)
	assert_eq(g.orders.size(), l.orders.size())
	assert_almost_eq(g.jams[2], 0.5, 0.0001)
	assert_almost_eq(g.progress(), l.progress(), 0.0001)
	assert_false(g.apply_state(PackedFloat32Array([1, 2, 3])))
	var broken := l.to_state()
	broken[21] = 400.0
	assert_false(g.apply_state(broken))


func test_bad_input_is_harmless() -> void:
	var l := _started(2)
	l.steer(1, Vector2(NAN, INF))
	l.steer(99, Vector2.ONE)
	l.steer(1, Vector2(0, 50))
	_run(l, 1.0)
	assert_lt(l.rods, StartupLogic.ROD_SPEED * 1.1)
	assert_false(l.throw_switch(1, NAN))
