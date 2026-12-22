class_name TurbineCheck
extends Node
## --turbine test: spielt die ganze Arbeit an einer Gasturbine ohne Eingaben durch und endet mit Exit-Code 0
## oder 1. Allein (Host/offline) macht es der eigene Blob; mit einem Gast (beide mit --turbine test) macht es
## der Gast und beide prüfen, ob sie dasselbe sehen.

## save = eine Turbine am Haken, eine angeschlossen, speichern (mit --save <name>); load = nach --load <name>
## prüfen, dass beides wieder genau so dasteht; late = dieselbe Lage beim Host, der Gast kommt später dazu
const MODES: Array[String] = ["test", "save", "load", "late"]
const PATIENCE := 14.0

var world: Node
var _fails: Array[String] = []
var _t := 0.0


func _init(w: Node) -> void:
	world = w
	name = "TurbineCheck"


func _ready() -> void:
	# Auf einem ausgelasteten Rechner lädt der Gast länger, als ENet auf ein Lebenszeichen wartet
	var enet := multiplayer.multiplayer_peer as ENetMultiplayerPeer
	if enet and Net.is_host():
		multiplayer.peer_connected.connect(func(id: int) -> void: enet.get_peer(id).set_timeout(0, 240000, 240000))
	match Args.turbine if Net.is_host() else "":
		"save", "late":
			TurbineDemo.set_up(world, "towed")
			var t := TurbineFleet.add(Game.sim, 2)
			t.at = TurbineSource.pack_pose(TurbinePlan.pad(2))
			TurbineFleet.plug(Game.sim, t.id, 3)
		"test":
			TurbineDemo.set_up(world, "yard")
	_run()


func _process(delta: float) -> void:
	_t += delta


func _run() -> void:
	var works: bool = not Net.is_online() or not Net.is_host() or "--alone" in OS.get_cmdline_user_args()
	if Args.turbine == "late" and Net.is_host():
		await _until("Gast da", func() -> bool: return world.blobs.size() > 1, 200.0)
		await _until("Gast fertig", func() -> bool: return world.blobs.size() == 1, 60.0)
	elif Args.turbine != "test":
		await _stored(Args.turbine == "save")
	elif Net.is_host() and not works:
		await _watch()
	else:
		await _work()
	print("TURBINE %s: %s" % ["Host" if Net.is_host() else "Gast", "OK" if _fails.is_empty() else "FEHLER " + "; ".join(_fails)])
	# Geht der andere zuerst, ist diese Welt gleich weg: Das Beenden hängt deshalb am Baum, nicht an diesem Knoten
	var tree := get_tree()
	tree.create_timer(1.5).timeout.connect(tree.quit.bind(0 if _fails.is_empty() else 1))


func _until(what: String, ok: Callable, patience := PATIENCE) -> bool:
	var end := _t + patience
	while _t < end:
		if ok.call():
			print("TURBINE %.1f s: %s" % [_t, what])
			return true
		await get_tree().physics_frame
	_fails.append(what)
	print("TURBINE %.1f s: NICHT %s" % [_t, what])
	return false


func _check(what: String, ok: bool) -> void:
	print("TURBINE %.1f s: %s%s" % [_t, "" if ok else "NICHT ", what])
	if not ok:
		_fails.append(what)


func _sync() -> TurbineSync:
	return world.turbines


func _source() -> TurbineSource:
	return TurbineFleet.by_id(Game.sim.sources, &"turbine_1") if Game.sim else null


## Blob in Schritten zu einem Ort führen, damit Kabel und Netz mitkommen
func _go(to: Vector3, pace := 4.0) -> void:
	var b: Blob = world.local_blob
	while b.global_position.distance_to(to) > 0.05:
		b.global_position = b.global_position.move_toward(to, pace / Engine.physics_ticks_per_second)
		b.velocity = Vector3.ZERO
		await get_tree().physics_frame


func _put(at: Vector3) -> void:
	world.local_blob.global_position = at
	world.local_blob.velocity = Vector3.ZERO


func _on_ground(p: Vector3) -> Vector3:
	return Vector3(p.x, world.valley.height(p.x, p.z) + 0.05, p.z)


func _work() -> void:
	if not await _until("Welt und Turbine da", func() -> bool: return world.local_blob != null and _sync().unit_of(1) != null, 200.0):
		return
	var u := _sync().unit_of(1)
	var van: Van = world.van
	var b: Blob = world.local_blob
	b.bot = true
	_check("steht beim Verleih", TurbinePlan.YARD.has_point(Vector2(u.trailer.global_position.x, u.trailer.global_position.z)))
	# Zurückstoßen, bis der Haken passt
	_put(_on_ground(van.global_position + van.global_basis * Vector3(-2.2, 0, 0)))
	await get_tree().create_timer(0.5).timeout
	world.sync.request_seat(0)
	await _until("sitzt am Steuer", func() -> bool: return van.simulating and van.seats.driver() == Net.my_id())
	van.auto_input = {"throttle": 0.0, "brake": 0.45, "steer": 0.0, "handbrake": 0.0}
	await _until("Haken nah genug", func() -> bool: return u.trailer.gap(van) < 0.9)
	van.auto_input = {"throttle": 0.0, "brake": 0.0, "steer": 0.0, "handbrake": 1.0}
	await _until("Van steht", func() -> bool: return absf(van.speed) < 0.15)
	world.sync.request_seat(-1)
	await _until("ausgestiegen", func() -> bool: return b.vehicle == null)
	_put(_on_ground(u.trailer.global_transform * Vector3(1.5, 0, -2.4)))
	await get_tree().create_timer(0.6).timeout
	_check("ankuppeln möglich: %s" % u.hitch_problem(van), u.hitch_problem(van) == "")
	_sync().request_tow(u, true)
	await _until("angekuppelt", func() -> bool: return u.trailer.is_seated())
	await _until("Quelle weiß es", func() -> bool: return _source().towed)
	# Losfahren und Tempo aufnehmen
	world.sync.request_seat(0)
	await _until("wieder am Steuer", func() -> bool: return van.simulating and van.seats.driver() == Net.my_id())
	van.auto_input = {"throttle": 0.6, "brake": 0.0, "steer": 0.0, "handbrake": 0.0}
	await _until("zieht an", func() -> bool: return van.speed > 2.5)
	_check("Haken sitzt beim Fahren (%.3f m)" % u.trailer.gap(van), u.trailer.gap(van) < 0.05)
	van.auto_input = {"throttle": 0.0, "brake": 0.0, "steer": 0.0, "handbrake": 1.0}
	await _until("hält an", func() -> bool: return absf(van.speed) < 0.1)
	# Auf den Stellplatz versetzt, wie nach der Fahrt
	var pad := TurbinePlan.pad(0)
	van.place(Transform3D(pad.basis, pad * (Trailer.HITCH - Trailer.BALL) + Vector3.UP * 0.05))
	await _until("Anhänger kommt mit", func() -> bool: return u.trailer.global_position.distance_to(pad.origin) < 0.5)
	await get_tree().create_timer(1.5).timeout
	world.sync.request_seat(-1)
	await _until("wieder ausgestiegen", func() -> bool: return b.vehicle == null)
	_put(_on_ground(u.trailer.global_transform * Vector3(1.5, 0, -2.4)))
	await get_tree().create_timer(0.8).timeout
	_sync().request_tow(u, false)
	await _until("abgekuppelt", func() -> bool: return not u.trailer.is_towed())
	_check("steht auf Platz 1", TurbinePlan.pad_at(u.trailer.global_position) == 0)
	await _until("Quelle kennt den Platz", func() -> bool: return not _source().towed and TurbinePlan.pad_at(TurbineSource.unpack_pose(_source().at).origin) == 0)
	# Kabel zum Kasten
	_put(_on_ground(u.trailer.global_transform * Vector3(-1.3, 0, -2.3)))
	await get_tree().create_timer(0.4).timeout
	_sync().request_grab(u.line)
	await _until("Stecker in der Hand", func() -> bool: return b.plug == u.line)
	await _go(_on_ground(TurbinePlan.feed() + Vector3(1.0, 0, -1.6)))
	_check("Kabel folgt (%.1f m, Zug %.0f N)" % [u.line.paid, u.line.strain], b.plug == u.line and u.line.paid > 3.0)
	_sync().request_plug(u.line, 1)
	await _until("eingesteckt", func() -> bool: return u.line.state.mode == CordState.PLUGGED and _source().socket == 1)
	await _until("Kabel liegt still", func() -> bool: return not u.line.cable.simulated and u.line.worker == 0)
	_check("Ende sitzt in der Dose (%.2f m)" % u.line.cable.rope.end().distance_to(u.line.cord_point()), u.line.cable.rope.end().distance_to(u.line.cord_point()) < 0.12)
	await _until("sie läuft", func() -> bool: return _source().is_running(), 20.0)
	# Tanken
	_put(_on_ground(_sync().station.line.plug_position() + Vector3(0.8, 0, 0)))
	await get_tree().create_timer(0.4).timeout
	_sync().request_grab(_sync().station.line)
	await _until("Zapfpistole in der Hand", func() -> bool: return b.plug == _sync().station.line)
	var filler := u.model.filler().origin
	await _go(_on_ground(filler + Vector3(-1.0, 0, 0.6)))
	var before := _source().fuel
	_sync().request_fuel(u)
	await _until("es wird getankt", func() -> bool: return _sync().fuelling() == u)
	# Von Hand abbrechen geht nur am Stutzen, dann noch einmal von vorn
	await _until("etwas ist drin", func() -> bool: return _source().fuel > before + 0.08, 20.0)
	if not _sync().decides():
		var here := b.global_position
		_put(_on_ground(here + Vector3(0, 0, 12)))
		await get_tree().create_timer(0.5).timeout
		_sync().request_stop_fuel()
		await get_tree().create_timer(0.7).timeout
		_check("aus der Ferne bricht niemand ab", _sync().fuelling() == u)
		_put(here)
		await get_tree().create_timer(0.5).timeout
	_sync().request_stop_fuel()
	await _until("von Hand abgebrochen", func() -> bool: return _sync().fuelling() == null and _source().fuel < 0.97)
	await _until("Schlauch wieder an der Säule", func() -> bool: return _sync().station.line.is_home())
	_put(_on_ground(_sync().station.line.plug_position() + Vector3(0.8, 0, 0)))
	await get_tree().create_timer(0.5).timeout
	_sync().request_grab(_sync().station.line)
	await _until("Zapfpistole wieder in der Hand", func() -> bool: return b.plug == _sync().station.line)
	await _go(_on_ground(filler + Vector3(-1.0, 0, 0.6)))
	_sync().request_fuel(u)
	await _until("es wird wieder getankt", func() -> bool: return _sync().fuelling() == u)
	await _until("voll (vorher %d %%)" % roundi(before * 100.0), func() -> bool: return _source().fuel > 0.97 and _sync().fuelling() == null, 25.0)
	await _until("Schlauch aufgerollt", func() -> bool: return _sync().station.line.is_home())
	await get_tree().create_timer(1.2).timeout
	_report()


## Spielstand mit angekuppeltem Anhänger: vor dem Speichern und nach dem Laden dieselben Prüfungen
func _stored(write: bool) -> void:
	if not await _until("beide Turbinen da", func() -> bool: return world.local_blob != null and _sync().unit_of(1) != null and _sync().unit_of(2) != null, 60.0):
		return
	var u := _sync().unit_of(1)
	var v := _sync().unit_of(2)
	await get_tree().create_timer(3.0).timeout
	_check("die erste hängt am Van (%.3f m)" % u.trailer.gap(world.van), u.trailer.is_towed() and u.trailer.gap(world.van) < 0.05)
	_check("und steht auf den Rädern", u.trailer.global_basis.y.y > 0.98)
	_check("Quelle sagt dasselbe", _source().towed)
	_check("die zweite steht auf Platz 3", TurbinePlan.pad_at(v.trailer.global_position) == 2 and not v.trailer.is_towed())
	_check("ihr Kabel steckt in Dose 4", v.line.state.mode == CordState.PLUGGED and v.line.state.socket == 3 and v.source().socket == 3)
	_check("und liegt bis in die Dose", v.line.cable.visible and v.line.cable.rope.end().distance_to(v.line.cord_point()) < 0.15)
	_report()
	if write:
		_check("gespeichert", world.saver.save())


## Der Host sieht dem Gast zu und prüft am Ende, dass bei ihm dasselbe steht.
func _watch() -> void:
	if not await _until("Gast da", func() -> bool: return world.blobs.size() > 1, 200.0):
		return
	var u := _sync().unit_of(1)
	await _until("Gast kuppelt an", func() -> bool: return u.trailer.is_towed(), 60.0)
	await _until("Gast kuppelt auf Platz 1 ab", func() -> bool: return not u.trailer.is_towed() and TurbinePlan.pad_at(u.trailer.global_position) == 0, 60.0)
	await _until("Gast steckt ein", func() -> bool: return _source().socket == 1, 40.0)
	await _until("Kabel liegt auch hier in der Dose", func() -> bool: return u.line.cable.rope.end().distance_to(u.line.cord_point()) < 0.15, 20.0)
	await _until("Gast tankt voll", func() -> bool: return _source().fuel > 0.97 and _sync().fuelling() == null, 90.0)
	await _until("Schlauch auch hier aufgerollt", func() -> bool: return _sync().station.line.is_home())
	_report()


func _report() -> void:
	for u: TurbineUnit in _sync().units.values():
		var p := u.trailer.global_position
		print("TURBINE Stand %s %s: Lage %.2f %.2f %.2f, am Haken %s, Dose %d, läuft %s, Tank %d %%" % ["Host" if Net.is_host() else "Gast",
			u.id, p.x, p.y, p.z, u.trailer.is_towed(), u.line.state.socket, u.source().is_running(), roundi(u.source().fuel * 100.0)])
