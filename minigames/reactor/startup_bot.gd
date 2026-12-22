class_name StartupBot
extends RefCounted
## Ein Bot in der Mannschaft beim Hochfahren: hält am Pult die Anzeigen im grünen Bereich, dreht Ventile
## nach Ansage oder macht allein beides abwechselnd. think() sagt nur, was er tun möchte; act() führt es
## an einer StartupLogic aus (Tests und virtuelle Mannschaft auf dem Host), im Netz schickt der Aufrufer
## dieselben Wünsche als Eingaben.

const WALK_S := 6.0                    ## Weg zwischen zwei Plätzen

var skill := 0.8                       ## 0 = Anfänger bis 1 = Profi
var peer := 1
## Fester Platz am Pult (true), nur Ventile (false); allein macht er beides
var at_desk := true

## Wünsche: Platz (-1 = keiner), Achsen und einmalige Handgriffe [Name, Wert]
var want_seat := -1
var axis := Vector2.ZERO
var moves: Array = []

var _rng := RandomNumberGenerator.new()
var _look := 0.0
var _seen_power := 0.0
var _seen_pressure := 0.5
var _busy := 0.0
var _walk := 0.0
var _aim := 0.0
var _aimed := -1


func _init(id := 1, level := 0.8, desk := true, seed := 1) -> void:
	peer = id
	skill = clampf(level, 0.0, 1.0)
	at_desk = desk
	_rng.seed = seed * 7919 + id


func think(dt: float, logic: StartupLogic) -> void:
	moves.clear()
	axis = Vector2.ZERO
	_look -= dt
	_busy -= dt
	if not logic.is_live():
		want_seat = -1
		return
	var alone := logic.crew.size() <= 1
	var order := _my_order(logic)
	if order.is_empty() or (at_desk and not alone) or logic.phase == StartupLogic.Phase.SYNC:
		want_seat = StartupLogic.DESK if at_desk or alone else _waiting_place(logic)
	else:
		want_seat = int(order.valve) + 1
	var seat := logic.seat_of(peer)
	if seat != want_seat:
		return
	if seat == StartupLogic.DESK:
		_desk(logic)
	elif not order.is_empty():
		_valve(logic, order)


## Die Ansage, um die er sich kümmert: Jeder Ventil-Bot nimmt eine andere, die ältesten zuerst.
func _my_order(logic: StartupLogic) -> Dictionary:
	var open := logic.orders.filter(func(o: Dictionary) -> bool: return o.called)
	if open.is_empty():
		return {}
	# Dabeibleiben, wenn er schon an einem gefragten Ventil steht
	for o: Dictionary in open:
		if logic.seat_of(peer) == int(o.valve) + 1:
			return o
	var others: Array = logic.crew.keys().filter(func(p: int) -> bool: return p != logic.operator() or p == peer)
	others.sort()
	var free := open.filter(func(o: Dictionary) -> bool: return logic.at(int(o.valve) + 1).is_empty())
	if free.is_empty():
		return {}
	return free[maxi(others.find(peer), 0) % free.size()]


func _waiting_place(logic: StartupLogic) -> int:
	return maxi(logic.seat_of(peer), -1)


func _desk(logic: StartupLogic) -> void:
	if _look <= 0.0:
		_look = lerpf(0.9, 0.12, skill)
		var blur := lerpf(0.09, 0.008, skill)
		_seen_power = logic.power + _rng.randfn(0.0, blur)
		_seen_pressure = logic.pressure + _rng.randfn(0.0, blur)
	if logic.phase == StartupLogic.Phase.SYNC:
		_sync(logic)
	var goal := (logic.band().x + logic.band().y) * 0.5
	var rods := goal + (goal - _seen_power) * 0.7
	axis.y = _push(rods - logic.rods)
	var vent := logic.vent + (_seen_pressure - 0.53) * 1.2
	# Vorausschauend: Mehr Leistung braucht mehr Ablass
	vent = lerpf(vent, 0.33 + logic.rods - 0.53 / 0.85, 0.35 * skill) if skill > 0.3 else vent
	axis.x = _push(vent - logic.vent)
	if _busy <= 0.0:
		for o in logic.orders:
			if not o.called and float(o.total) - float(o.left) > lerpf(4.0, 0.8, skill):
				moves.append([&"call", o.valve])
				_busy = 0.6
				break


func _push(error: float) -> float:
	return 0.0 if absf(error) < 0.012 else clampf(error * 9.0, -1.0, 1.0)


func _sync(logic: StartupLogic) -> void:
	if _aimed != logic.hits:
		_aimed = logic.hits
		_aim = _rng.randfn(0.0, lerpf(0.09, 0.015, skill))
	var off := fposmod(logic.needle - _aim + 0.5, 1.0) - 0.5
	if _busy <= 0.0 and off >= 0.0 and off < 0.05:
		moves.append([&"switch", logic.needle])
		_busy = 0.8
		_aimed = -1


func _valve(logic: StartupLogic, order: Dictionary) -> void:
	var v := int(order.valve)
	if logic.jams[v] > 0.0:
		if _busy <= 0.0:
			moves.append([&"tug", v])
			_busy = lerpf(0.5, 0.16, skill)
		return
	var error := float(order.want) - logic.valves[v]
	if absf(error) > lerpf(0.07, 0.03, skill):
		axis.x = clampf(error * 7.0, -1.0, 1.0) * lerpf(0.6, 1.0, skill)


## Wünsche an der Logik ausführen, samt Laufweg zwischen den Plätzen.
func act(dt: float, logic: StartupLogic) -> void:
	think(dt, logic)
	if not logic.is_live():
		return
	logic.join(peer)
	var seat := logic.seat_of(peer)
	if want_seat != seat:
		if seat >= 0:
			logic.let_go(peer)
			_walk = WALK_S * lerpf(1.6, 0.9, skill)
		_walk -= dt
		if want_seat >= 0 and _walk <= 0.0:
			logic.take(peer, want_seat)
		return
	logic.steer(peer, axis)
	for m: Array in moves:
		match m[0]:
			&"call":
				logic.call_out(peer, m[1])
			&"tug":
				logic.tug(peer)
			&"switch":
				logic.throw_switch(peer, m[1])
