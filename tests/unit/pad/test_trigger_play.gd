extends GutTest
## Adaptive Trigger im Spiel: Pedale im Van, Akkuschrauber und die Stelle, die alles an den Controller gibt.

const DT := 1.0 / 60.0

var got := []


func before_each() -> void:
	Controls.ensure()
	Van.ensure_input_actions()
	got.clear()
	TriggerFeel._wish.clear()
	TriggerFeel.forget()
	TriggerFeel._again = 0
	TriggerFeel.sink = func(right: bool, e: Dictionary) -> bool:
		got.append([right, e.kind, e.values])
		return true


func after_each() -> void:
	TriggerFeel.sink = Callable()
	TriggerFeel._wish.clear()
	TriggerFeel.forget()


func test_kante_liegt_vor_dem_kickdown() -> void:
	var p := PedalFeel.new()
	p.step(DT, 3, 0.5, false, false)
	assert_eq(p.gas.kind, TriggerModes.Kind.ZONES)
	var edge := PedalFeel.GAS.find(PedalFeel.GAS.max())
	assert_between(Gearbox.KICK_PEDAL, (edge + 1.0) / TriggerModes.COUNT - 0.02, (edge + 1.0) / TriggerModes.COUNT + 0.02, "dahinter beginnt der Kickdown")
	assert_eq(PedalFeel.GAS.size(), TriggerModes.COUNT)
	assert_eq(PedalFeel.BRAKE.size(), TriggerModes.COUNT)


func test_kickdown_schlaegt_einmal() -> void:
	var p := PedalFeel.new()
	p.step(DT, 4, 0.6, false, false)
	assert_eq(p.step(DT, 3, 0.6, false, false), [], "ohne Kickdown schaltet er still zurück")
	p.step(DT, 4, 1.0, false, false)
	var bump := p.step(DT, 2, 1.0, false, false)
	assert_gt(bump[1], 0.5, "satter Stoß")
	assert_eq(p.gas.kind, TriggerModes.Kind.VIBRATE)
	for i in 15:
		assert_eq(p.step(DT, 2, 1.0, false, false), [])
	assert_eq(p.gas.kind, TriggerModes.Kind.ZONES, "danach wieder das Pedal")


func test_begrenzer_und_abs_rattern() -> void:
	var p := PedalFeel.new()
	p.step(DT, 1, 1.0, true, false)
	assert_eq(p.gas.kind, TriggerModes.Kind.VIBRATE)
	assert_eq(p.brake.kind, TriggerModes.Kind.ZONES)
	p.step(DT, 1, 0.0, false, true)
	assert_eq(p.brake.kind, TriggerModes.Kind.VIBRATE)


func test_nur_aenderungen_gehen_an_den_controller() -> void:
	var now := Time.get_ticks_msec()
	TriggerFeel.flush(true, now)
	assert_eq(got, [], "frei ist er schon")
	Rumble.drill(0.5)
	TriggerFeel.flush(true, now)
	TriggerFeel.flush(true, now + 100)
	assert_eq(got.size(), 1)
	assert_eq(got[0].slice(0, 2), [true, TriggerModes.Kind.VIBRATE], "R2 rattert")
	TriggerFeel.flush(true, now + 2000)
	assert_eq(got[1].slice(0, 2), [true, TriggerModes.Kind.OFF], "der Wunsch verfällt")


func test_menue_und_einstellung_loesen_die_trigger() -> void:
	var now := Time.get_ticks_msec()
	TriggerFeel.want("car_brake", TriggerModes.effect(&"resist", 0.8, 0.2), 5.0)
	TriggerFeel.flush(true, now)
	assert_eq(got[0].slice(0, 2), [false, TriggerModes.Kind.RESIST], "Bremse liegt auf L2")
	TriggerFeel.flush(false, now)
	assert_eq(got[1][1], TriggerModes.Kind.OFF)
	var s := FxSettings.shared()
	var was: float = s.values[&"triggers"]
	s.put(&"triggers", 0.5)
	TriggerFeel.flush(true, now)
	assert_almost_eq(got[2][2][1], 0.4, 0.001, "halb so stark")
	s.put(&"triggers", was)


func test_ohne_controller_versucht_er_es_spaeter() -> void:
	var tries := [0]
	TriggerFeel.sink = func(_r: bool, _e: Dictionary) -> bool:
		tries[0] += 1
		return false
	var now := Time.get_ticks_msec()
	TriggerFeel.want("use", TriggerModes.effect(&"vibrate", 0.8, 0.1), 5.0)
	for i in 10:
		TriggerFeel.flush(true, now + i)
	assert_eq(tries[0], 1)
	TriggerFeel.flush(true, now + TriggerFeel.RETRY_MS + 1)
	assert_eq(tries[0], 2)
