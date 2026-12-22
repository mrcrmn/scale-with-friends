class_name SleepCheck
extends Node
## --sleeptest: Host und Gast gehen zusammen schlafen. Der Host liegt schon, wenn der Gast dazukommt; der
## bekommt das besetzte Sofa nicht, nimmt ein Feldbett, steht mitten in der Nacht wieder auf und legt sich
## noch einmal hin. In der zweiten Nacht fällt der Strom aus und alle wachen auf. Exit-Code 0/1.

const TIMEOUT := 75.0            ## ab dem Moment, in dem beide da sind
const ALONE := 150.0             ## so lange darf der Beitritt dauern (ausgelasteter Rechner)
const EVENING := 21.0

var world: Node
var sleep: SleepSync
var _t := 0.0
var _over := false
var _met := false
var _stage := 0                    ## so weit ist die Gegenseite
var _reports: Array[Dictionary] = []


func _init(w: Node) -> void:
	world = w
	name = "SleepCheck"


func _ready() -> void:
	sleep = world.sleep
	sleep.woke.connect(func(r: Dictionary) -> void: _reports.append(r))
	if Net.is_host():
		multiplayer.peer_connected.connect(_be_patient)
		_host.call_deferred()
	else:
		_be_patient(1)
		_guest.call_deferred()


## Auf einem ausgelasteten Rechner lädt der Gast seine Welt länger, als ENet auf ein Zeichen wartet. Das
## prüfen beide Seiten für sich, der Gast gleich nach dem Laden.
func _be_patient(id: int) -> void:
	var peer := multiplayer.multiplayer_peer as ENetMultiplayerPeer
	if peer and peer.get_peer(id):
		peer.get_peer(id).set_timeout(0, int(ALONE * 1000.0), int(ALONE * 1000.0))


func _process(delta: float) -> void:
	_t += delta
	if not _met and Net.players.size() > 1 and world.blobs.size() > 1:
		_met = true
		_t = 0.0
	if _t > (TIMEOUT if _met else ALONE):
		_finish(false, "Zeitüberschreitung (Gegenseite bei Stufe %d, %d im Bett, %s Uhr)" % [_stage, sleep.beds.size(), Fmt.clock(sleep.hour())])


func _host() -> void:
	var sim := Game.sim
	sleep.held = true                                       # allein begänne die Nacht sofort
	_skip_to(EVENING)
	_stand_by_the_sofa()
	sleep.request_bed(_sofa())
	if not _claim(sleep.in_bed(1), "Host liegt auf dem Sofa"):
		return
	if not await _until(func() -> bool: return _stage >= 1, "Gast ist da"):
		return
	sleep.held = false
	if not await _until(func() -> bool: return _stage >= 2, "Gast hat gewartet"):
		return
	if not _claim(sleep.lapse == null, "ohne den Gast beginnt keine Nacht"):
		return
	_tell(1)
	# Erste Nacht: Der Gast steht mittendrin auf, danach geht sie weiter
	if not await _until(func() -> bool: return sleep.lapse != null, "Nacht beginnt"):
		return
	if not _claim(not sim.orders.courier, "der Paketbote macht Pause"):
		return
	if not await _until(func() -> bool: return sleep.lapse == null, "Gast unterbricht"):
		return
	if not _claim(sleep.in_bed(1) and not sleep.beds[1][SleepSync.AWAKE] and _reports.is_empty() and sim.clock.hours != EVENING, "Host schläft weiter (%s Uhr)" % Fmt.clock(sim.clock.hours)):
		return
	if not await _until(func() -> bool: return _reports.size() == 1, "Morgen"):
		return
	if not _claim(sim.clock.day == 2 and is_equal_approx(snappedf(sim.clock.hours, 0.02), 7.0), "um 7 Uhr am nächsten Tag (%s)" % Fmt.clock(sim.clock.hours)):
		return
	_tell(2)
	if not await _until(func() -> bool: return _stage >= 3, "Gast ist aufgestanden"):
		return
	sleep.request_rise()
	await _wait(0.8)
	if not _claim(sleep.beds.is_empty() and world.local_blob.collision_layer == Blob.LAYER and world.local_blob.is_on_floor(), "Host steht wieder"):
		return
	# Zweite Nacht mit Stromausfall
	_skip_to(EVENING)
	Game.send_state()
	_stand_by_the_sofa()
	sleep.request_bed(_sofa())
	_tell(3)
	if not await _until(func() -> bool: return sleep.lapse != null and sleep.lapse.slept() > 1.0, "zweite Nacht"):
		return
	sim.force_event(&"blackout")
	if not await _until(func() -> bool: return _reports.size() == 2, "Wecker"):
		return
	if not _claim(_reports[1].reason == SleepReport.ALARM and _reports[1].alarm.blackout and sleep.is_night() and sleep.lapse == null, "der Stromausfall weckt alle um %s Uhr" % Fmt.clock(sim.clock.hours)):
		return
	if not await _until(func() -> bool: return _stage >= 4, "Gast ist wach"):
		return
	_tell(4)
	if not await _until(func() -> bool: return Net.players.size() == 1, "Gast geht"):
		return
	await _wait(0.3)
	_finish(_claim(sleep.beds.size() == 1, "das Bett des Gasts ist frei"), "Host: zwei Nächte geschlafen")


func _guest() -> void:
	if not await _until(func() -> bool: return world.local_blob != null and world.blobs.has(1) and world.blobs[1].visible and sleep.in_bed(1), "Host liegt schon"):
		return
	await _wait(0.2)
	var host: Blob = world.blobs[1]
	if not _claim(host.sleep.active() and host.sleep.share >= 1.0, "wer dazukommt, sieht den Schläfer sofort liegen"):
		return
	if not _claim(sleep.count() == Vector2i(1, 2), "1 of 2 in bed"):
		return
	_tell(1)
	_stand_by_the_sofa()
	await _wait(0.6)
	sleep.request_bed(_sofa())
	await _wait(2.0)
	if not _claim(not sleep.in_bed(me()) and sleep.lapse == null, "das besetzte Sofa gibt es nicht zweimal"):
		return
	_tell(2)
	if not await _until(func() -> bool: return _stage >= 1, "Host weiter"):
		return
	sleep.request_bed(SleepSpots.COT)
	if not await _until(func() -> bool: return sleep.in_bed(me()), "Gast liegt auf dem Feldbett"):
		return
	world.local_blob.tipsy.set_stage(Tipsy.Stage.WASTED)
	if not _claim(sleep.stand._open.size() == 1 and sleep.beds[me()][SleepSync.KIND] == SleepSpots.COT, "ein Feldbett ist aufgeklappt"):
		return
	if not await _until(func() -> bool: return sleep.lapse != null and sleep.lapse.slept() > 2.0, "Nacht läuft beim Gast"):
		return
	sleep.request_rise()
	if not await _until(func() -> bool: return sleep.lapse == null and not sleep.in_bed(me()), "Gast steht nachts auf"):
		return
	await _wait(1.0)
	if not _claim(sleep.stand._open.is_empty() and sleep.in_bed(1) and _reports.is_empty(), "Feldbett weggeräumt, Host liegt noch"):
		return
	sleep.request_bed(SleepSpots.COT)
	if not await _until(func() -> bool: return _reports.size() == 1, "Karte am Morgen"):
		return
	await _wait(1.2)
	if not _claim(_reports[0].reason == SleepReport.MORNING and absf(Game.sim.clock.hours - 7.0) < 0.2 and world.local_blob.tipsy.stage == Tipsy.Stage.SOBER,
			"Gast wacht um %s Uhr nüchtern auf, Einnahmen %.0f" % [Fmt.clock(Game.sim.clock.hours), _reports[0].income]):
		return
	if not await _until(func() -> bool: return _stage >= 2, "Host weiter"):
		return
	sleep.request_rise()
	await _wait(0.8)
	if not _claim(not sleep.in_bed(me()) and not world.local_blob.sleep.active(), "Gast steht"):
		return
	_tell(3)
	if not await _until(func() -> bool: return _stage >= 3 and sleep.is_night(), "zweiter Abend"):
		return
	sleep.request_bed(SleepSpots.COT)
	if not await _until(func() -> bool: return _reports.size() == 2, "Wecker beim Gast"):
		return
	if not _claim(_reports[1].reason == SleepReport.ALARM and sleep.lapse == null and sleep.beds[me()][SleepSync.AWAKE], "Gast hört den Wecker"):
		return
	_tell(4)
	if not await _until(func() -> bool: return _stage >= 4, "Host fertig"):
		return
	_finish(true, "Gast: zwei Nächte geschlafen")


# --- Hilfen -------------------------------------------------------------------------------------

func me() -> int:
	return Net.my_id()


func _sofa() -> StringName:
	for spot: Dictionary in SleepSpots.all():
		if spot.kind == SleepSpots.SOFA:
			return spot.key
	return &""


func _stand_by_the_sofa() -> void:
	world.local_blob.global_position = Vector3(-1.3 if Net.is_host() else 0.0, 0.05, 1.6)
	world.local_blob.reset_physics_interpolation()


## Uhr der Simulation bis zu dieser Stunde vorstellen (rechnet die Zeit wirklich durch).
func _skip_to(hour: float) -> void:
	Game.skip(ceili(fposmod(hour - Game.sim.clock.hours, 24.0) / (Game.TICK * Game.sim.clock.rate())))


func _tell(stage: int) -> void:
	_other_at.rpc(stage)


@rpc("any_peer", "call_remote", "reliable")
func _other_at(stage: int) -> void:
	_stage = stage


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _until(done: Callable, what: String) -> bool:
	while not done.call():
		if _over:
			return false
		await get_tree().process_frame
	print("SLEEPTEST %s: %s" % ["Host" if Net.is_host() else "Gast", what])
	return not _over


func _claim(ok: bool, what: String) -> bool:
	if ok:
		print("SLEEPTEST %s: %s" % ["Host" if Net.is_host() else "Gast", what])
	else:
		_finish(false, "stimmt nicht: " + what)
	return ok


func _finish(ok: bool, text: String) -> void:
	if _over:
		return
	_over = true
	print("SLEEPTEST %s %s" % ["ok" if ok else "FEHLGESCHLAGEN", text])
	get_tree().quit(0 if ok else 1)
