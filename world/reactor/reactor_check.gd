class_name ReactorCheck
extends Node
## --reactortest: Host und Gast fahren den Reaktor gemeinsam hoch, beide als Bots, viermal so schnell.
## Der Host fängt allein an, der Gast kommt mitten im Versuch dazu, schickt auch Verbotenes und hilft an
## den Ventilen. Danach geht er im zweiten Versuch einfach weg; der Host prüft Mannschaft, Spielstand und
## Notabschaltung. Ohne Netz (--offline) läuft nur der Teil des Hosts. Exit-Code 0/1 (tools/check.sh).

const TIMEOUT := 240.0
const SPEED := 4.0
const SLOW := 0.25

var world: Node
var _over := false
var _from := 0
var _stage := 0                    ## so weit ist die Gegenseite
var _told := {}                    ## letzter Bericht des Gasts
var _seen: Array = []              ## Ereignisse des Startversuchs auf diesem Rechner


func _init(w: Node) -> void:
	world = w
	name = "ReactorCheck"


func _ready() -> void:
	world.saver.enabled = false
	Engine.time_scale = SPEED
	_from = Time.get_ticks_msec()
	if Net.is_host():
		_host.call_deferred()
	else:
		_guest.call_deferred()


func _process(_delta: float) -> void:
	if not _over and Time.get_ticks_msec() - _from > TIMEOUT * 1000.0:
		_finish(false, "Zeitüberschreitung (Gegenseite bei %d, Phase %d, Stufe %d)" % [_stage, _logic().phase, _logic().stage])


func _sync() -> ReactorSync:
	return world.reactor


func _logic() -> StartupLogic:
	return world.reactor.logic


# --- Host ----------------------------------------------------------------------------------

func _host() -> void:
	ReactorDemo.prepare("idle")
	var r := _sync()
	await _until(func() -> bool: return world.local_blob != null)
	r.ask_seat(StartupLogic.DESK)
	if _logic().is_live():
		_finish(false, "Pult aus der Ferne genommen")
		return
	r.start_bot(0.95)
	r.go_to(StartupLogic.DESK)
	await _wait(0.6)
	var alone := not Net.is_online() or Args.offline
	r.ask_seat(StartupLogic.DESK)
	if not await _until(func() -> bool: return r.my_seat == StartupLogic.DESK):
		return
	print("REACTORTEST Host fährt an, Mannschaft: %d" % _logic().crew.size())
	if not alone:
		# In der zweiten Stufe langsam weitermachen, bis der Gast da ist: Er soll mitten hinein kommen
		if not await _until(func() -> bool: return _logic().stage >= 1):
			return
		Engine.time_scale = SLOW
		if not await _until(func() -> bool: return _stage >= 1):
			return
		Engine.time_scale = SPEED
		if absf(float(_told.elapsed) - _logic().elapsed) > 6.0 or int(_told.stage) != _logic().stage or not _told.host or not _logic().is_live():
			_finish(false, "Gast sieht %s, Host ist bei %.1f s" % [_told, _logic().elapsed])
			return
		print("REACTORTEST Gast kam bei %.0f s dazu (Stufe %d) und sieht denselben Versuch" % [_told.elapsed, _told.stage + 1])
	if not await _until(func() -> bool: return not r.result.is_empty()):
		return
	if not r.result.ok or r.plant_state() != PlantSource.RUNNING:
		_finish(false, "Start misslungen: %s" % r.result)
		return
	print("REACTORTEST am Netz nach %.0f s, %d Sterne, %d verpasst" % [r.result.seconds, r.result.stars, _logic().missed])
	if r.my_seat >= 0 or not world.local_blob.input_enabled:
		await _wait(0.3)
	if r.my_seat >= 0 or not world.local_blob.input_enabled:
		_finish(false, "nach dem Start noch am Platz festgehalten")
		return
	await _wait(3.0)
	if Game.sim.sources.own_kw < 9999.0:
		_finish(false, "nur %.0f kW am Netz" % Game.sim.sources.own_kw)
		return
	if not alone:
		if not await _until(func() -> bool: return _stage >= 2):
			return
		if _told.state != PlantSource.RUNNING or int(_told.helped) < 1:
			_finish(false, "Bericht des Gasts: %s" % _told)
			return
		print("REACTORTEST Gast sieht den Reaktor laufen, hat %d Ventile gestellt" % _told.helped)
	if not await _second(alone):
		return
	_finish(true, "Host: allein gestartet, Spielstand und Notabschaltung stimmen" if alone else "Host: gemeinsam gestartet, Gast gegangen, Spielstand und Notabschaltung stimmen")


## Zweiter Versuch: Gast verschwindet mitten drin, Spielstand, Notabschaltung, Abkühlen.
func _second(alone: bool) -> bool:
	var r := _sync()
	Game.command(AppCommands.plant(PlantDeal.STOP))
	r.result = {}
	await _wait(1.0)
	r.go_to(StartupLogic.DESK)
	r.ask_seat(StartupLogic.DESK)
	if not await _until(func() -> bool: return _logic().is_live()):
		return false
	if not alone:
		var guest: int = multiplayer.get_peers()[0]
		if not await _until(func() -> bool: return _logic().seat_of(guest) > 0):
			return false
		var seat := _logic().seat_of(guest)
		_leave_now.rpc_id(guest)
		if not await _until(func() -> bool: return Net.players.size() == 1):
			return false
		await _wait(0.5)
		if _logic().crew.has(guest) or not _logic().at(seat).is_empty() or not _logic().is_live():
			_finish(false, "Gast ist weg, belegt aber noch Ventil %d" % seat)
			return false
		print("REACTORTEST Gast ging am Ventil %d weg, der Versuch läuft mit %d weiter" % [seat, _logic().crew.size()])
	# Mitten im Versuch speichern: geladen ist der Reaktor bereit
	var d := SaveGame.decode(SaveGame.encode(world.saver.capture().merged({"version": 1})))
	var copy := GameSim.new(SimConfig.from_site(SimConfig.load_site()))
	copy.load_dict(d.sim)
	if PlantDeal.plant(copy) == null or PlantDeal.plant(copy).state != PlantSource.IDLE or PlantDeal.plant(copy).starts != 1:
		_finish(false, "Spielstand: %s" % PlantDeal.public(copy))
		return false
	# Ab hier mit echten Tasten statt Bot: Leistung hoch, dann der rote Knopf
	if not await _until(func() -> bool: return r.my_seat == StartupLogic.DESK):
		return false
	r.bot = null
	var rods := _logic().rods
	_key(&"move_forward", true)
	await _wait(0.8)
	_key(&"move_forward", false)
	if _logic().rods <= rods + 0.02:
		_finish(false, "Tasten am Pult wirken nicht (%.2f → %.2f)" % [rods, _logic().rods])
		return false
	var cash := Game.sim.ledger.cash
	_key(&"drop", true)
	if not await _until(func() -> bool: return r.plant_state() == PlantSource.FAULT):
		return false
	if world.valley_lights.blackout <= 0.0 or r.my_seat >= 0 and not await _until(func() -> bool: return r.my_seat < 0):
		_finish(false, "nach der Notabschaltung ist das Tal hell oder jemand sitzt noch")
		return false
	if absf(Game.sim.ledger.cash - cash) > 200000.0:
		_finish(false, "Notabschaltung kostet Geld: %.0f €" % (cash - Game.sim.ledger.cash))
		return false
	r.go_to(StartupLogic.DESK)
	r._asked = 0.0
	r.ask_seat(StartupLogic.DESK)
	if _logic().is_live():
		_finish(false, "Neustart trotz Abkühlen")
		return false
	Game.sim.step(PlantDeal.data().trip_pause_h + 0.1)
	if r.plant_state() != PlantSource.IDLE:
		_finish(false, "kühlt nicht ab: %s" % r.plant_state())
		return false
	print("REACTORTEST Notabschaltung: Tal dunkel, abgekühlt, wieder bereit")
	return true


# --- Gast ----------------------------------------------------------------------------------

func _guest() -> void:
	var r := _sync()
	if not await _until(func() -> bool: return world.sync.has_snapshot and world.local_blob != null and _logic().is_live()):
		return
	await _wait(0.5)
	r.view.snap(_logic())
	_report.rpc_id(1, 1, {"elapsed": _logic().elapsed, "stage": _logic().stage, "host": _logic().crew.has(1)})
	_cheat()
	await _wait(1.0)
	if r.my_seat >= 0:
		_finish(false, "unerlaubt an Platz %d gekommen" % r.my_seat)
		return
	r.start_bot(0.95)
	var helped := [0]
	world.reactor.happened.connect(func(e: Dictionary) -> void:
		if e.type == &"order_done" and (e.peers as Array).has(Net.my_id()):
			helped[0] += 1)
	if not await _until(func() -> bool: return not r.result.is_empty()):
		return
	await _wait(6.0)
	_report.rpc_id(1, 2, {"state": r.plant_state(), "helped": helped[0]})
	await _until(func() -> bool: return _stage >= 9)
	print("REACTORTEST Gast geht mitten im Versuch (Platz %d)" % r.my_seat)
	_finish(r.my_seat > 0, "Gast: dazugekommen, geholfen, gegangen")


## Was ein veränderter Client schicken könnte
func _cheat() -> void:
	var r := _sync()
	r._req_seat.rpc_id(1, StartupLogic.DESK)
	r._req_seat.rpc_id(1, 99)
	r._req_seat.rpc_id(1, 2)            # steht noch in der Garage
	r._req_act.rpc_id(1, &"red", 0.0)
	r._req_act.rpc_id(1, &"switch", NAN)
	r._req_act.rpc_id(1, &"call", INF)
	r._req_axis.rpc_id(1, Vector2(NAN, INF))


@rpc("authority", "call_remote", "reliable")
func _leave_now() -> void:
	_stage = 9


# --- Gemeinsames ---------------------------------------------------------------------------

@rpc("any_peer", "call_remote", "reliable")
func _report(stage: int, what: Dictionary) -> void:
	_told = what
	_stage = stage


func _key(action: StringName, down: bool) -> void:
	var e := InputEventAction.new()
	e.action = action
	e.pressed = down
	Input.parse_input_event(e)


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _until(ready: Callable) -> bool:
	while not ready.call():
		if _over:
			return false
		await get_tree().process_frame
	return not _over


func _finish(ok: bool, text: String) -> void:
	if _over:
		return
	_over = true
	Engine.time_scale = 1.0
	print("REACTORTEST %s: %s" % ["ok" if ok else "FEHLER", text])
	await get_tree().create_timer(0.2).timeout
	get_tree().quit(0 if ok else 1)
