class_name SleepSync
extends Node
## Schlafen über das Netz: Wer sich hinlegt, fragt den Host; der führt die Liste der Betten (SleepRoster),
## lässt die Nacht im Zeitraffer durchrechnen (SleepLapse, Game.skip) und weckt alle auf. Gäste bekommen
## die belegten Betten, den Beginn der Nacht und am Morgen das Ergebnis; Himmel und Uhr laufen bei ihnen
## selbst mit. Liegt als Kind „Sleep“ unter der Welt, damit der Node-Pfad auf allen Rechnern gleich ist.

## Belegtes Bett, wie es verschickt wird: [Schlüssel, Lage, Art, schon wach]
enum { KEY, PLACE, KIND, AWAKE }

const REACH := 4.5             ## m vom Bett; weiter weg legt sich niemand hin (Prüfung auf dem Host)
## Liegefläche auf dem Sofa, in dessen Koordinaten: Das Kissen liegt bei +X.
const SOFA_PLACE := Transform3D(Basis(Vector3(0, 0, 1), Vector3(0, 1, 0), Vector3(-1, 0, 0)), Vector3(0.0, 0.44, 0.22))
const SOFA_BOX := AABB(Vector3(-0.44, -0.44, -0.80), Vector3(0.70, 0.52, 1.60))
const BED_BOX := AABB(Vector3(-0.62, -0.30, -1.02), Vector3(1.24, 0.42, 2.04))
const NAP := 0.5               ## h; wer kürzer lag, bekommt keine Karte
const SOBER_PER_H := 60.0 * 20.0 / DayClock.HOURS / Tipsy.SOBER_TIME   ## Pegel, den eine Spielstunde abbaut
const EXIT_SIDE := 1.12        ## m neben der Bettmitte steht man wieder auf den Füßen

## Alle sind aufgewacht: Ergebnis der Nacht (SleepReport)
signal woke(report: Dictionary)

var world: Node
var roster := SleepRoster.new()        ## nur beim Host verbindlich
var beds := {}                         ## Spieler → Bett; auf jedem Rechner gleich
var lapse: SleepLapse                  ## läuft gerade eine Nacht im Zeitraffer?
var stand: CotStand
var view: SleepView
var overlay: SleepOverlay

var _areas := {}                       ## Schlüssel → BedArea
var _spots := -1                       ## zuletzt gebaute SleepSpots.version()
var _base := {}                        ## Stand beim Einschlafen (Host)
var _from_t := 0.0                     ## Spielstunde, in der der Zeitraffer begann (Host)
var _alarm := {}
var _courier := false
var _unsaved := false                  ## im Zeitraffer begann ein neuer Tag
var held := false                      ## Startargument: alle liegen, aber die Nacht beginnt nicht
var _hinted := false
var _known := false                     ## Bettenliste schon einmal bekommen (Gast)
var _snap := {}                         ## diese liegen ohne Hüpfer


func _init(w: Node) -> void:
	world = w
	name = "Sleep"


func _ready() -> void:
	stand = CotStand.new(world)
	world.garage.add_child(stand)
	for piece in GaragePlan.PIECES:
		if piece.model == &"sofa":
			SleepSpots.register(world.garage.global_transform * GaragePlan.pose(piece) * SOFA_PLACE, SleepSpots.SOFA)
	view = SleepView.new(world.garage)
	add_child(view)
	overlay = SleepOverlay.new(self)
	add_child(overlay)
	Game.sim_event.connect(_on_sim_event)
	Net.player_registered.connect(_on_player_registered)
	Net.player_left.connect(_on_player_left)


func _exit_tree() -> void:
	if lapse:
		FxSettings.shared().apply_volume()


func me() -> int:
	return Net.my_id()


## Entscheidet dieser Rechner (Host oder ohne Netz)?
func decides() -> bool:
	return not Net.is_online() or Net.is_host()


func hour() -> float:
	return lapse.hour() if lapse else (Game.sim.clock.hours if Game.sim else world.day_night.clock.hours)


func is_night() -> bool:
	return SleepRoster.is_bedtime(hour())


## Läuft gerade der Zeitraffer? Solange sind Meldungen am Telefon und Speichern aufgeschoben.
func dreaming() -> bool:
	return lapse != null


func roster_has(key: StringName) -> bool:
	return beds.values().any(func(b: Array) -> bool: return b[KEY] == key)


func in_bed(peer: int) -> bool:
	return beds.has(peer)


## Für die Anzeige „2 of 3 in bed“: Schläfer und alle, die mitzählen.
func count() -> Vector2i:
	var ids := players()
	return Vector2i(ids.filter(func(id: int) -> bool: return beds.has(id) and not beds[id][AWAKE]).size(), ids.size())


func players() -> Array:
	return Net.players.keys()


# --- Hinlegen und aufstehen ---------------------------------------------------------------------

func request_bed(key: StringName) -> void:
	if decides():
		_give_bed(me(), key)
	else:
		_req_bed.rpc_id(1, key)


@rpc("any_peer", "call_remote", "reliable")
func _req_bed(key: StringName) -> void:
	if Net.is_host():
		_give_bed(multiplayer.get_remote_sender_id(), key)


func _give_bed(peer: int, key: StringName) -> void:
	var blob: Blob = world.blobs.get(peer)
	if blob == null or beds.has(peer) or blob.vehicle != null or blob.is_ragdoll():
		return
	if not is_night():
		_tell(peer, "Too early. You can sleep from 20:00 on.")
		return
	var place := Transform3D()
	var kind := key
	var at := Vector3()
	if key == SleepSpots.COT:
		var free := stand.free_place(roster.beds.keys(), blob)
		if free.is_empty():
			_tell(peer, "No room for a camp bed. Clear some floor.")
			return
		place = free[0]
		at = stand.to_global(CotPlan.CORNER.get_center())
		key = SleepSpots.key_for(place, SleepSpots.COT)
	else:
		var spot := SleepSpots.find(key)
		if spot.is_empty():
			return
		place = spot.place
		kind = spot.kind
		at = place.origin
	if not blob.has_meta("dummy") and blob.global_position.distance_to(at) > REACH:
		return
	if not roster.lie(peer, key, hour()):
		_tell(peer, "Somebody is asleep here")
		return
	if _base.is_empty() and Game.sim:
		_base = SleepReport.begin(Game.sim, Game.feed)
	beds[peer] = [key, place, kind, false]
	_share_beds()


func request_rise() -> void:
	if decides():
		_free_bed(me())
	else:
		_req_rise.rpc_id(1)


@rpc("any_peer", "call_remote", "reliable")
func _req_rise() -> void:
	if Net.is_host():
		_free_bed(multiplayer.get_remote_sender_id())


func _free_bed(peer: int) -> void:
	if not beds.has(peer):
		return
	roster.rise(peer)
	beds.erase(peer)
	if beds.is_empty():
		_base = {}
	if lapse and not roster.all_in_bed(players()):
		_pause()
	_share_beds()


func _share_beds() -> void:
	if Net.is_online():
		_set_beds.rpc(beds)
	_set_beds(beds)


@rpc("authority", "call_remote", "reliable")
func _set_beds(now: Dictionary) -> void:
	if not _known and not decides():
		_snap = now.duplicate()             # Wer schon lag, als man dazukam, hüpft nicht erst hinein
	_known = true
	beds = now
	stand.show_beds(beds)


func _tell(peer: int, text: String) -> void:
	if peer == me():
		_refused(text)
	elif Net.players.has(peer):
		_refused.rpc_id(peer, text)


@rpc("authority", "call_remote", "reliable")
func _refused(text: String) -> void:
	Sfx.play("ui_deny", null, -4.0)
	if world.hud:
		world.hud.toast(tr(text), Palette.ZONE)


func _on_player_registered(peer: int) -> void:
	if peer == 1 or not Net.is_host():
		return
	if lapse:
		_pause()                       # Wer dazukommt, zählt mit: Die Nacht wartet auf ihn
	_set_beds.rpc_id(peer, beds)


func _on_player_left(peer: int) -> void:
	if decides():
		_free_bed(peer)


# --- Die Nacht ----------------------------------------------------------------------------------

func _process(delta: float) -> void:
	_build_areas()
	_place_blobs()
	if lapse:
		lapse.step(delta)
	if decides() and Game.sim:
		_run_night(delta)
	if lapse:
		var clock: DayClock = world.day_night.clock
		clock.hours = lapse.hour()
		world.day_night._push_time()
	_hint()


func _run_night(delta: float) -> void:
	if roster.dusk(hour()):
		_doze()
	if lapse:
		var tick_h: float = Game.TICK * Game.sim.clock.rate()
		Game.skip(lapse.ticks_due(Game.sim.time_h - _from_t, tick_h), func(events: Array) -> bool: return events.any(SleepRoster.wakes))
		if lapse.is_over() and SleepRoster.is_bedtime(Game.sim.clock.hours):
			Game.skip(1)               # Rundung: Um 7 Uhr ist es wirklich 7 Uhr
		if not _alarm.is_empty():
			_wake(SleepReport.ALARM)
		elif lapse.is_over():
			_wake(SleepReport.MORNING)
	elif not _alarm.is_empty():
		_wake(SleepReport.ALARM)
	elif not is_night():
		if roster.beds.values().any(roster.is_asleep):
			_wake(SleepReport.MORNING)
	elif not held and roster.ready_after(delta, players(), hour()):
		_start()


## Es ist wieder Abend: Wer noch im Bett liegt, schläft weiter, ohne erst aufzustehen.
func _doze() -> void:
	_base = SleepReport.begin(Game.sim, Game.feed)
	for b: Array in beds.values():
		b[AWAKE] = false
	_share_beds()


func _start() -> void:
	_from_t = Game.sim.time_h
	print("SLEEP Nacht beginnt um %s, %d im Bett" % [Fmt.clock(Game.sim.clock.hours), beds.size()])
	# Der Paketbote schläft auch: Was unterwegs ist, steht gleich da, alles Weitere kommt pünktlich
	_courier = Game.sim.orders.courier
	Game.sim.orders.courier = false
	world.courier.finish_all()
	if Net.is_online():
		_begin.rpc(Game.sim.clock.hours)
	_begin(Game.sim.clock.hours)


@rpc("authority", "call_remote", "reliable")
func _begin(from: float) -> void:
	lapse = SleepLapse.new(from)
	Sfx.set_volume(Sfx.BUS_WORLD, 0.0)
	if world.phone and world.phone.is_open:
		world.phone.close()
	overlay.fall_asleep()


## Jemand steht auf oder kommt dazu: Die Uhr läuft wieder normal, die anderen liegen weiter.
func _pause() -> void:
	_end_lapse()
	if Net.is_online():
		_stop.rpc()
	_stop()


## Host: Simulation wieder im normalen Takt
func _end_lapse() -> void:
	if lapse == null:
		return
	Game.sim.orders.courier = _courier
	Game.send_state()
	if _unsaved:
		_unsaved = false
		world.saver.save.call_deferred()


@rpc("authority", "call_remote", "reliable")
func _stop() -> void:
	if lapse == null:
		return
	lapse = null
	FxSettings.shared().apply_volume()
	overlay.open_eyes()


func _wake(reason: StringName) -> void:
	var report := {}
	if not _base.is_empty():
		report = SleepReport.finish(Game.sim, Game.feed, _base, reason, _alarm)
	print("SLEEP %s um %s, Tag %d, %.1f h verschlafen" % [reason, Fmt.clock(Game.sim.clock.hours), Game.sim.clock.day, float(report.get("hours", 0.0))])
	_base = {}
	_alarm = {}
	roster.wake_all()
	for b: Array in beds.values():
		b[AWAKE] = true
	_unsaved = true
	if lapse:
		_end_lapse()
	else:
		_unsaved = false
	_share_beds()
	if Net.is_online():
		_woke.rpc(report)
	_woke(report)


@rpc("authority", "call_remote", "reliable")
func _woke(report: Dictionary) -> void:
	_stop()
	if report.is_empty() or not beds.has(me()):
		return
	var blob: Blob = world.local_blob
	var slept := float(report.hours)
	if blob:
		blob.tipsy.sleep_off(slept * SOBER_PER_H)
	if report.reason == SleepReport.ALARM:
		view.ring()
	woke.emit(report)
	if slept >= NAP and blob:
		overlay.show_card(report)


func _on_sim_event(e: Dictionary) -> void:
	if not decides():
		return
	if e.get("type", &"") == &"new_day" and lapse:
		_unsaved = true
	if _alarm.is_empty() and SleepRoster.wakes(e) and roster.beds.values().any(roster.is_asleep):
		_alarm = e


# --- Betten und Schläfer in der Welt ------------------------------------------------------------

## Zu jedem angemeldeten Schlafplatz eine Fläche, auf der man E drücken kann.
func _build_areas() -> void:
	if _spots == SleepSpots.version():
		return
	_spots = SleepSpots.version()
	for key: StringName in _areas.keys():
		if SleepSpots.find(key).is_empty():
			(_areas[key] as Node).queue_free()
			_areas.erase(key)
	for spot: Dictionary in SleepSpots.all():
		if not _areas.has(spot.key):
			var area := BedArea.new(world, spot.key, SOFA_BOX if spot.kind == SleepSpots.SOFA else BED_BOX, spot.place)
			add_child(area)
			_areas[spot.key] = area


## Jeder Blob liegt oder steht, wie es in der Liste steht.
func _place_blobs() -> void:
	for id: int in world.blobs:
		var blob: Blob = world.blobs[id]
		if not is_instance_valid(blob):
			continue
		var b: Array = beds.get(id, [])
		if b.is_empty():
			if blob.sleep.active():
				blob.sleep.rise(exit_point(blob.sleep.bed, blob))
		else:
			if not blob.sleep.active():
				blob.sleep.lie(b[PLACE], b[KIND], _snap.erase(id) or not blob.visible)
			blob.sleep.awake = b[AWAKE]


## Freie Stelle neben dem Bett, auf der man aufrecht stehen kann.
func exit_point(bed: Transform3D, blob: Blob) -> Vector3:
	var space: PhysicsDirectSpaceState3D = world.get_world_3d().direct_space_state
	var shape := CapsuleShape3D.new()
	shape.radius = Blob.RADIUS - 0.03
	shape.height = Blob.HEIGHT
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape
	q.collision_mask = Blob.MASK
	q.exclude = [blob.get_rid()]
	var over := bed.origin + Vector3.UP * 0.55
	for at: Vector3 in [Vector3(EXIT_SIDE, 0, 0), Vector3(-EXIT_SIDE, 0, 0), Vector3(EXIT_SIDE, 0, 0.7), Vector3(-EXIT_SIDE, 0, 0.7),
			Vector3(EXIT_SIDE, 0, -0.7), Vector3(-EXIT_SIDE, 0, -0.7), Vector3(0, 0, 1.6), Vector3(0.8, 0, 1.6), Vector3(-0.8, 0, 1.6), Vector3(0, 0, -1.7)]:
		var to := bed * at
		var wall := PhysicsRayQueryParameters3D.create(over, to + Vector3.UP * 0.55, 1)
		if not space.intersect_ray(wall).is_empty():
			continue
		var down := PhysicsRayQueryParameters3D.create(to + Vector3.UP * 0.5, to + Vector3.DOWN * 1.4, 1)
		var hit := space.intersect_ray(down)
		if hit.is_empty() or hit.position.y > bed.origin.y - 0.12:
			continue
		q.transform = Transform3D(Basis(), hit.position + Vector3.UP * (Blob.HEIGHT * 0.5 + 0.05))
		if space.intersect_shape(q, 1).is_empty():
			return hit.position + Vector3.UP * 0.02
	return bed.origin + Vector3.UP * 0.08      # rundum zugestellt: auf dem Bett stehen


## Einmal je Sitzung: abends in der Garage sagen, dass man schlafen kann.
func _hint() -> void:
	var blob: Blob = world.local_blob
	if _hinted or blob == null or world.hud == null or not world.hud.visible or not is_night() or blob.vehicle != null:
		return
	if blob.global_position.distance_to(world.garage.global_position) > 7.0 or Args.screenshot_path != "":
		return
	_hinted = true
	if not beds.has(me()):
		world.hud.toast(tr("It's late. Sleep here on the sofa, on a camp bed or in a bed at No. 42 until %s.") % Fmt.clock(SleepRoster.UNTIL), UiKit.LILAC)
