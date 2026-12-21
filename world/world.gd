extends Node3D
## Spielwelt: Himmel, Boden, Garage mit Rack, Straße, Händler, Blobs und lose Gegenstände.

const SPAWN := Vector3(0.0, 0.1, 2.0)

var day_night: DayNight
var garage: Garage
var hall: Hall
## Alle Racks der Welt: [0] Garage, danach die Racks der Halle (Index = Netz- und Spielstand-Nummer)
var racks: Array[Rack] = []
var street: Street
var shop: Shop
var van: Van
var blobs := {}          ## peer_id → Blob
var props := {}          ## uid → Prop
var local_blob: Blob
var sync: WorldSync
var hud: Hud
var phone: PhoneOverlay
var devices: GarageDevices
var goals: GoalTracker
var saver: WorldSaver
var deliveries := Deliveries.new()
var valley := ValleyLayout.new()   ## Karte von Valley County (Höhen, Bodenarten)
var town: TownPlan                 ## Händler, Halle und Kulisse je Zone
var places: Places                 ## benannte Orte (Karte, Wegweiser)
var terrain: Terrain3D
var _clip_target := Node3D.new()   ## folgt der aktiven Kamera; Terrain3D braucht es auch ohne Kamera
var _next_uid := 1
var _pickups := 0


func _ready() -> void:
	add_to_group("world")
	# Wirtschaftssimulation für Laptop und Telefon: Der Host rechnet, Gäste spiegeln ihn
	var save := {}
	if multiplayer.is_server():
		save = Game.take_load()
		if not save.is_empty():
			Game.load_save(save)
		elif not Game.running or Game.mirror:
			Game.start()
	elif not Game.mirror:
		Game.start_mirror()
	if multiplayer.is_server() and Args.event != "" and Game.sim:
		var r := Game.sim.force_event(StringName(Args.event))
		if not bool(r.get("ok", false)):
			push_warning("--event %s: %s" % [Args.event, r.get("reason", "?")])
	if multiplayer.is_server() and Args.footprint >= 0 and Game.sim:
		Game.sim.force_footprint(Args.footprint)
	# Jetzt sind die Meilensteine bekannt: Hut des Hosts prüfen und eintragen
	if multiplayer.is_server():
		Net.request_look(Net.preferred_color, StringName(Net.preferred_hat))
	var saved_world: Dictionary = save.get("world", {})
	sync = WorldSync.new(self)
	add_child(sync)
	saver = WorldSaver.new(self)
	add_child(saver)
	day_night = DayNight.new()
	day_night.name = "DayNight"
	add_child(day_night)
	_clip_target.name = "GelaendeZiel"
	add_child(_clip_target)
	terrain = ValleyTerrain.make()
	terrain.clipmap_target = _clip_target
	add_child(terrain)
	garage = Garage.new()
	add_child(garage)
	hall = Hall.new()
	add_child(hall)
	racks.append(garage.rack)
	racks.append_array(hall.racks)
	for i in racks.size():
		racks[i].install_requested.connect(_on_install_requested.bind(i))
		racks[i].uninstall_requested.connect(_on_uninstall_requested.bind(i))
		racks[i].build_requested.connect(_on_build_requested.bind(i))
	if not saved_world.is_empty():
		saver.apply_rack(saved_world)
	for i in racks.size():
		racks[i].model.changed.connect(sync.host_rack_changed.bind(i))
		# Rack → Simulation: eingebaute Server und GPUs rechnen und ziehen Strom
		racks[i].model.changed.connect(_sync_rack_sim)
	_sync_rack_sim()
	garage.door.set_open(true, true)
	hall.door.set_open(false, true)
	devices = GarageDevices.new(self)
	add_child(devices)
	Game.sim_event.connect(_on_sim_event)
	street = Street.new()
	add_child(street)
	town = TownPlan.new(valley)
	places = Places.new(valley, town)
	add_child(RoadBuilder.new(valley, Signposts.new(valley.roads, places.signed())))
	add_child(Scenery.new(town))
	add_child(Nature.new(NaturePlan.new(valley, town)))
	add_child(Water.new(valley))
	shop = Shop.new()
	shop.position = TownPlan.SHOP
	add_child(shop)
	Van.ensure_input_actions()
	van = Van.new()
	van.name = "Van"
	van.surface_provider = surface_at
	add_child(van)
	van.global_transform = VAN_START
	van.seats.changed.connect(_on_van_seats)
	van.refresh_authority()
	Net.player_registered.connect(_on_player_registered)
	Net.players_changed.connect(_sync_remote_blobs)
	Net.player_left.connect(_on_player_left)
	if Net.is_host():
		# Nur der Host legt Gegenstände an und vergibt uids; Gäste bekommen einen Snapshot
		if saved_world.is_empty():
			if Args.starter or Args.autotest or Args.smoke or Args.minigame != &"":
				_spawn_start_props()
			else:
				_new_game()
		else:
			saver.apply_world(saved_world)
		_spawn_local_blob(spawn_transform(1))
		saver.apply_host_inventory()
		if not save.is_empty():
			print("SAVE geladen: %s, Tag %d, %.0f €, %d Gegenstände, %d Geräte im Rack, %d Server im Pool" % [
				Game.save_name, Game.sim.clock.day, Game.sim.ledger.cash, props.size(),
				rack_devices(), Game.sim.pool.servers.size()])
	_sync_remote_blobs()
	if (Args.trunk != "" or Args.open != "") and (not multiplayer.has_multiplayer_peer() or multiplayer.is_server()):
		get_tree().create_timer(0.3).timeout.connect(_open_from_args)
	if Args.explode > 0.0:
		van.model.explosion = Args.explode
	if Intro.wanted(saved_world.is_empty()):
		add_child(Intro.new(self))
	if Args.perf > 0.0:
		add_child(PerfProbe.new(self, Args.perf))
	if Args.smoke:
		add_child(SmokeCheck.new(self))
	if Args.autotest:
		add_child(AutoTest.new(self))
	if Args.laptop != "":
		get_tree().create_timer(0.6).timeout.connect(_open_laptop)
	if Args.phone != "":
		get_tree().create_timer(0.8).timeout.connect(func() -> void:
			if phone:
				phone.open(StringName(Args.phone)))
	if Args.wardrobe:
		get_tree().create_timer(0.8).timeout.connect(func() -> void:
			if garage and garage.mirror and local_blob:
				garage.mirror.open_for(local_blob))
	if Args.friends:
		get_tree().create_timer(0.8).timeout.connect(open_friends.bind(true))
	print("WORLD bereit (%s)" % ("Host" if Net.is_host() else "Gast, warte auf Snapshot"))


## I: Steam-Freunde einladen. Die Liste im Spiel geht auch, wenn das Steam-Overlay fehlt.
func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("invite") and not event.is_echo():
		if open_friends():
			get_viewport().set_input_as_handled()


## Freundesliste öffnen; nur in einer Steam-Lobby (preview: auch ohne, mit Beispielfreunden).
func open_friends(preview := false) -> bool:
	if local_blob == null or get_node_or_null("Friends") != null:
		return false
	var lobby := Net.steam
	if not (Net.via_steam and lobby.lobby_id != 0) and not (preview and not lobby.available):
		return false
	var o := FriendsOverlay.new(local_blob, lobby)
	add_child(o)
	o.open()
	return true


## Startladung: Serverkiste mitten im Laderaum (lokal im Van).
const CARGO_CRATE := Vector3(0.0, 0.8, 1.4)
var _setup_t := 0.0

## Van parkt rückwärts in der Einfahrt, Heckklappe offen zur Garage.
const VAN_START := Transform3D(Basis(Vector3.UP, PI), Vector3(0.0, 0.12, 10.6))


## Gelände-Detail folgt der Kamera, die gerade zeigt (Blob, Van, Laptop).
func _process(_delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam:
		_clip_target.global_position = cam.global_position
	# --drive: Autopilot folgt der nächsten Straße
	if Args.drive > 0.0 and van and not van.auto_input.is_empty():
		var fwd := -van.global_transform.basis.z
		var p := Vector2(van.global_position.x, van.global_position.z)
		van.auto_input.steer = RoadPilot.steer(valley.roads, p, Vector2(fwd.x, fwd.z).normalized())
	if Game.sim and not Game.mirror:
		_setup_t -= _delta
		if _setup_t <= 0.0:
			_setup_t = 1.0
			_report_setup()


## --trunk und --open: Klappen des Vans beim Start setzen.
func _open_from_args() -> void:
	if Args.trunk != "":
		sync.request_panel(Van.Flap.TRUNK, Args.trunk == "open")
	for what in Args.open.split(",", false):
		for p: String in Van.Flap:
			if what == "all" or what == p.to_lower():
				sync.request_panel(Van.Flap[p], true)


## Untergrund für die Reifen (Van.Surface).
func surface_at(pos: Vector3, _collider: Object) -> int:
	var asphalt := valley.roads.on_road(pos.x, pos.z, 0.3) \
		or (absf(pos.x) < 2.3 and pos.z > 3.5 and pos.z < Street.Z) \
		or (absf(pos.x) < 3.6 and absf(pos.z) < 4.2) \
		or (absf(pos.x - TownPlan.SHOP.x) < 9.5 and pos.z > Street.Z and pos.z < TownPlan.SHOP.z + 4.2) \
		or Hall.is_paved(pos)
	if asphalt:
		return Van.Surface.ASPHALT
	match valley.ground(pos.x, pos.z):
		ValleyLayout.Ground.SAND, ValleyLayout.Ground.SHORE, ValleyLayout.Ground.LAKEBED:
			return Van.Surface.SAND
	return Van.Surface.GRASS


## Sitzbelegung hat sich geändert: Blobs ein- bzw. aussteigen lassen.
func _on_van_seats() -> void:
	for id: int in blobs:
		_seat_blob(blobs[id])


func _seat_blob(b: Blob) -> void:
	var s := van.seats.seat_of(b.peer_id)
	if s >= 0:
		b.set_vehicle(van, s)
	elif b.vehicle == van:
		b.set_vehicle(null, -1)


## Startplatz je Spieler nebeneinander in der Garage.
func spawn_transform(id: int) -> Transform3D:
	var slot: int = Net.players.get(id, {}).get("color", 0)
	return Transform3D(Basis(), SPAWN + Vector3(1.3 * (slot % 3), 0.0, 0.9 * (slot / 3)))


func _spawn_local_blob(xf: Transform3D) -> void:
	if Args.spawn.x != INF:
		xf = Transform3D(Basis(Vector3.UP, deg_to_rad(Args.spawn.w)), Vector3(Args.spawn.x, Args.spawn.y, Args.spawn.z))
	local_blob = spawn_blob(Net.my_id(), true, xf)
	hud = Hud.new(local_blob, self)
	add_child(hud)
	# Solange GaragOS offen ist, stört das HUD nur
	if garage and garage.laptop:
		garage.laptop.opened.connect(func() -> void: hud.visible = false)
		garage.laptop.closed.connect(func() -> void: hud.visible = true)
	phone = PhoneOverlay.new(local_blob, self)
	add_child(phone)
	# Zielführung: nächster Schritt als Karte, Wegmarker und Meldung beim Abschließen
	goals = GoalTracker.new(self)
	add_child(goals)
	goals.step_done.connect(func(title: String) -> void:
		hud.toast(tr("Done: %s") % title, UiKit.MINT)
		Sfx.play("success", null, -8.0))
	if Args.flop:
		get_tree().create_timer(1.5).timeout.connect(func() -> void: local_blob.flop())
	if Args.seat >= 0 and van:
		get_tree().create_timer(0.5).timeout.connect(func() -> void:
			sync.request_seat(Args.seat)
			local_blob._outside_cam = Args.car_cam
			if Args.drive > 0.0:
				van.auto_input = {"throttle": Args.drive, "steer": 0.0}
			if Args.bail >= 0.0:
				get_tree().create_timer(Args.bail).timeout.connect(func() -> void: sync.request_seat(-1)))
	if Args.tools:
		get_tree().create_timer(0.5).timeout.connect(func() -> void:
			for id: StringName in [&"akkuschrauber", &"cuttermesser", &"antistatik_armband"]:
				local_blob.inventory.add(make_item(id)))
	if Args.kit and Net.is_host():
		get_tree().create_timer(1.0).timeout.connect(func() -> void:
			if not Args.tools:
				for id: StringName in [&"akkuschrauber", &"cuttermesser", &"antistatik_armband"]:
					local_blob.inventory.add(make_item(id))
			var p := spawn_prop(make_item(&"rack_kit"), Transform3D(local_blob.global_basis, local_blob.hold_point()))
			local_blob.pick_up(p)
			get_tree().create_timer(2.0).timeout.connect(local_blob.interact))
	if Args.minigame != &"":
		get_tree().create_timer(0.8).timeout.connect(_try_minigame.bind(Args.minigame))
	if Args.dummy:
		# Schaut den Spieler an, damit man Gesicht und Wackeln sieht
		var d := spawn_blob(99, false, Transform3D(Basis(Vector3.UP, PI), xf.origin + Vector3(0.6, 0, -1.7)))
		d.visual.set_name_tag("Dummy")
		d.set_meta("dummy", true)
		if Args.hat != "":
			d.set_look(Palette.blob(2), StringName(Args.hat))
		local_blob.look_pitch = -0.25
		# Nach kurzer Zeit einen Server in die Hände legen: zeigt Tragepose und Durchhängen
		if Net.is_host():
			get_tree().create_timer(1.0).timeout.connect(func() -> void:
				var p := spawn_prop(make_item(&"server_racklord_2u"), Transform3D(Basis(), local_blob.hold_point()))
				local_blob.pick_up(p))


## Gast: Weltzustand ist da, jetzt erst den eigenen Blob setzen (mit gemerktem Inventar).
func on_snapshot(spawn: Transform3D, inventory := {}) -> void:
	if local_blob == null:
		_spawn_local_blob(spawn)
		if not inventory.is_empty():
			local_blob.inventory.load_dict(inventory)
			print("SAVE Inventar zurück: %d Gegenstände" % local_blob.inventory.count())
	print("NET Snapshot: %d Gegenstände, Rack %d HE belegt" % [props.size(), garage.rack.model.used_units()])


func spawn_blob(id: int, is_local: bool, xf: Transform3D) -> Blob:
	var b := Blob.new()
	b.setup(id, is_local, Net.player_color(id), Net.player_name(id), Net.player_hat(id))
	b.transform = xf
	add_child(b)
	blobs[id] = b
	if van:
		_seat_blob(b)
	return b


## Blobs der Mitspieler anlegen oder entfernen, passend zur Spielerliste.
func _sync_remote_blobs() -> void:
	for id: int in Net.players:
		if id == Net.my_id() or blobs.has(id):
			continue
		var b := spawn_blob(id, false, spawn_transform(id))
		b.visible = false   # erst zeigen, wenn die erste Position da ist
	for id: int in blobs.keys():
		var b: Blob = blobs[id]
		if id == Net.my_id() or b.has_meta("dummy") or Net.players.has(id):
			continue
		_remove_blob(id)
	# Farbe oder Hut geändert (Kleiderschrank)
	for id: int in blobs:
		var b: Blob = blobs[id]
		if Net.players.has(id) and is_instance_valid(b) and not b.has_meta("dummy"):
			if b.color != Net.player_color(id) or b.hat != Net.player_hat(id):
				b.set_look(Net.player_color(id), Net.player_hat(id))


func _remove_blob(id: int) -> void:
	var b: Blob = blobs.get(id)
	blobs.erase(id)
	if b and is_instance_valid(b):
		b.queue_free()


func _on_player_registered(id: int) -> void:
	if id == 1 or not Net.is_host():
		return
	print("NET Spieler %d (%s) beigetreten" % [id, Net.player_name(id)])
	sync.host_send_snapshot(id, spawn_transform(id))


func _on_player_left(id: int) -> void:
	print("NET Spieler %d hat das Spiel verlassen" % id)
	if Net.is_host():
		sync.host_player_left(id)
	_remove_blob(id)


func new_uid() -> int:
	_next_uid += 1
	return _next_uid


func make_item(id: StringName) -> ItemInstance:
	var data := ItemDB.get_item(id)
	if data == null:
		push_warning("Unbekannter Gegenstand: %s" % id)
		return null
	return ItemInstance.new(data, new_uid())


# ---------------------------------------------------------------------------
# Gegenstände: Der Host entscheidet, Gäste fragen
# ---------------------------------------------------------------------------

## Nur lokal anlegen (vom Host oder aus einem Netzpaket).
func create_prop(item: ItemInstance, xf: Transform3D, vel := Vector3.ZERO) -> Prop:
	var p := Prop.create(item)
	p.transform = xf
	add_child(p)
	props[item.uid] = p
	p.linear_velocity = vel
	sync.apply_authority(p)
	return p


## Neuer Gegenstand in der Welt. Nur der Host darf das; er verteilt ihn an alle.
func spawn_prop(item: ItemInstance, xf: Transform3D, vel := Vector3.ZERO) -> Prop:
	if item == null:
		return null
	if not Net.is_host():
		push_warning("spawn_prop auf dem Gast: %s" % item.data.id)
		return null
	var p := create_prop(item, xf, vel)
	sync.host_spawned(p)
	return p


## Nur lokal entfernen.
func destroy_prop(uid: int) -> void:
	var p: Prop = props.get(uid)
	props.erase(uid)
	if p and is_instance_valid(p):
		p.queue_free()


## Gegenstand aus der Welt nehmen. Nur der Host; er sagt es allen.
func remove_prop(p: Prop) -> void:
	if not Net.is_host():
		return
	var uid := p.uid()
	destroy_prop(uid)
	sync.host_removed(uid)


## Kleiner Gegenstand wandert ins Inventar (der Blob hat ihn schon eingesteckt).
func take_prop(p: Prop) -> void:
	if Net.is_host():
		remove_prop(p)
	else:
		var uid := p.uid()
		destroy_prop(uid)
		sync.request_take(uid)


## Gegenstand aus dem Inventar fallen lassen oder werfen.
func drop_item(item: ItemInstance, xf: Transform3D, vel: Vector3) -> void:
	if Net.is_host():
		spawn_prop(item, xf, vel)
	else:
		sync.request_drop(item, xf, vel)


## Gegenstand zurückgeben; passt er nicht ins Inventar, fällt er vor die Füße.
func give_item_local(item: ItemInstance) -> void:
	if item == null or local_blob == null:
		return
	if not local_blob.inventory.add(item):
		var b := local_blob
		drop_item(item, Transform3D(Basis(), b.global_position + Vector3.UP * 0.9 - b.global_basis.z * 0.6), Vector3.ZERO)


## Kiste aufschneiden: Kiste verschwindet, Inhalt liegt an ihrer Stelle, Pappe fliegt.
func open_crate(crate: Prop) -> void:
	if not is_instance_valid(crate) or not (crate.data is CrateData):
		return
	if not Net.is_host():
		if not crate.has_meta("opening"):
			crate.set_meta("opening", true)
			sync.request_open_crate(crate.uid())
		return
	var cd := crate.data as CrateData
	var xf := crate.global_transform
	var vel := crate.linear_velocity
	var condition := crate.item.condition
	_claim_delivery(crate)
	remove_prop(crate)
	var inner := make_item(cd.contents)
	if inner:
		inner.condition = condition
		spawn_prop(inner, Transform3D(Basis(Vector3.UP, xf.basis.get_euler().y), xf.origin + Vector3.UP * 0.05), vel + Vector3.UP * 0.8)
	sync.fx_all(&"crate", xf.origin, [cd.color, cd.size])


## Effekte, die bei allen gleich ablaufen sollen.
func play_fx(kind: StringName, pos: Vector3, args: Array) -> void:
	match kind:
		&"crate":
			Sfx.play("pop", pos, -2.0, 0.8)
			_cardboard_burst(pos, args[0], args[1])
		&"sound":
			Sfx.play(args[0], pos, args[1], args[2])
		&"courier":
			Courier.walk(self, pos)


## Kleine Pappfetzen als Effekt, nach ein paar Sekunden weg. Nur Optik.
func _cardboard_burst(at: Vector3, c: Color, size: Vector3) -> void:
	for i in 6:
		var b := RigidBody3D.new()
		b.collision_layer = 0
		b.collision_mask = 1
		b.mass = 0.05
		var col := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		var piece := Vector3(randf_range(0.12, 0.3) * size.x / 0.6 + 0.05, 0.012, randf_range(0.1, 0.25))
		sh.size = piece
		col.shape = sh
		b.add_child(col)
		b.add_child(Shapes.box(piece, c, 0.004))
		b.position = at + Vector3(randf_range(-0.2, 0.2), size.y * 0.5 + 0.05, randf_range(-0.2, 0.2))
		b.rotation = Vector3(randf(), randf(), randf()) * TAU
		add_child(b)
		b.linear_velocity = Vector3(randf_range(-2.0, 2.0), randf_range(2.0, 3.5), randf_range(-2.0, 2.0))
		b.angular_velocity = Vector3(randf_range(-9, 9), randf_range(-9, 9), randf_range(-9, 9))
		get_tree().create_timer(randf_range(3.5, 5.0)).timeout.connect(b.queue_free)


## Einbauwunsch vom Rack (nur der lokale Blob): startet das passende Minigame.
## Das Ergebnis (Qualität, Schaden) geht danach an den Host, der einbaut.
func _on_install_requested(blob: Node, kind: StringName, target: int, rack_i := 0) -> void:
	if hud == null or (hud.minigame and is_instance_valid(hud.minigame)):
		return
	var rack := rack_at(rack_i)
	if rack == null or not rack.available():
		return
	var b := blob as Blob
	var game: MinigameLogic
	var title := ""
	var valid: Callable
	var item_uid := 0
	match kind:
		&"server":
			var p: Prop = b.carried
			if p == null or not (p.data is HardwareData):
				return
			item_uid = p.uid()
			game = MinigameFactory.server(p.data, p.item.condition, b.inventory, p.carrier_count() - 1, randi())
			title = tr("Install %s · U%d") % [p.data.display_name, target]
			valid = func() -> bool:
				return is_instance_valid(p) and b.carried == p and not b.is_ragdoll() \
					and rack.model.can_place(target, (p.data as HardwareData).height_units)
		&"gpu":
			var it: ItemInstance = b.inventory.selected_item()
			if it == null or not (it.data is HardwareData) or rack.model.free_gpu_slots(target) <= 0:
				return
			item_uid = it.uid
			game = MinigameFactory.gpu(it.condition, b.inventory, randi())
			title = tr("Insert %s") % it.data.display_name
			valid = func() -> bool:
				return b.inventory.find_uid(it.uid) != null and not b.is_ragdoll() \
					and rack.model.free_gpu_slots(target) > 0
		_:
			return
	var missing := MinigameFactory.missing_tools(kind, b.inventory)
	if not missing.is_empty():
		hud.toast(tr("Without %s this gets wobbly …") % ", ".join(missing), Palette.ZONE)
	var overlay := MinigameOverlay.new(game, kind, title)
	overlay.valid = valid
	if b.bot:
		overlay.bot_skill = 0.95
	b.input_enabled = false
	overlay.finished.connect(func(result: MinigameResult) -> void:
		_finish_install(b, kind, rack_i, target, item_uid, result))
	overlay.aborted.connect(func() -> void:
		hud.close_minigame()
		b.input_enabled = true
		hud.toast(tr("Install cancelled")))
	hud.open_minigame(overlay)


## Startoption --minigame: Minigame ohne Einbau öffnen, mit voller Werkzeugausstattung.
func _try_minigame(kind: StringName) -> void:
	var b := local_blob
	for id: StringName in [&"akkuschrauber", &"antistatik_armband"]:
		b.inventory.add(make_item(id))
	var hw := ItemDB.get_item(&"server_racklord_2u") as HardwareData
	var game: MinigameLogic = MinigameFactory.gpu(1.0, b.inventory, randi()) if kind == MinigameFactory.GPU \
		else MinigameFactory.server(hw, 1.0, b.inventory, 0, randi())
	var overlay := MinigameOverlay.new(game, kind, tr("Practice: %s") % (tr("Insert %s") % "GPU" if kind == MinigameFactory.GPU else tr("Install %s") % tr(hw.display_name)))
	overlay.bot_skill = Args.minigame_bot
	b.input_enabled = false
	var done := func(text: String) -> void:
		hud.close_minigame()
		b.input_enabled = true
		hud.toast(text)
	overlay.finished.connect(func(r: MinigameResult) -> void: done.call(r.describe()))
	overlay.aborted.connect(func() -> void: done.call(tr("Practice cancelled")))
	hud.open_minigame(overlay)


func _finish_install(b: Blob, kind: StringName, rack_i: int, target: int, item_uid: int, result: MinigameResult) -> void:
	hud.close_minigame()
	b.input_enabled = true
	var quality := result.score / 100.0
	var col := Palette.LED_GREEN if result.score >= 60.0 else Palette.SHOP_SIGN
	match kind:
		&"server":
			var p: Prop = b.carried
			if p == null or p.uid() != item_uid:
				return
			var item := p.item.to_dict()
			b.let_go()
			_install(kind, rack_i, target, item, quality, result.damaged)
		&"gpu":
			var it := b.inventory.find_uid(item_uid)
			if it == null:
				return
			b.inventory.remove_uid(item_uid)
			_install(kind, rack_i, target, it.to_dict(), quality, result.damaged)
	hud.toast(result.describe(), col)


func _install(kind: StringName, rack_i: int, target: int, item: Dictionary, quality: float, damaged := false) -> void:
	if Net.is_host():
		host_install(1, kind, rack_i, target, item, quality, damaged)
	else:
		sync.request_install(kind, rack_i, target, item, quality, damaged)


func rack_at(i: int) -> Rack:
	return racks[i] if i >= 0 and i < racks.size() else null


## Geräte in allen Racks (für Logs und den Smoke-Test).
func rack_devices() -> int:
	var n := 0
	for r in racks:
		n += r.model.devices.size()
	return n


## Host prüft und baut ein. Klappt es nicht, bekommt der Spieler das Teil zurück.
func host_install(peer: int, kind: StringName, rack_i: int, target: int, item: Dictionary, quality: float, damaged := false) -> void:
	var rack := rack_at(rack_i)
	if rack == null:
		return
	var model := rack.model
	var at := rack.global_position + Vector3.UP * 1.0
	quality = clampf(quality, 0.0, 1.0)
	if not rack.available():
		if kind == &"gpu":
			var back := ItemInstance.from_dict(item)
			if back:
				sync.give_item(peer, back)
		return
	match kind:
		&"server":
			var p: Prop = props.get(int(item.get("uid", 0)))
			if p == null or not is_instance_valid(p) or not (p.data is HardwareData):
				return
			var hw := p.data as HardwareData
			var gpus := p.item.gpus().duplicate(true)
			if model.place(p.uid(), hw.id, target, hw.height_units, quality, hw.gpu_slots):
				remove_prop(p)
				# Umzug: GPUs, die beim Ausbau im Server steckten, kommen gleich wieder mit
				for g: Variant in gpus:
					if g is Dictionary:
						model.install_gpu(p.uid(), int(g.get("uid", 0)), clampf(float(g.get("quality", 1.0)), 0.0, 1.0),
							bool(g.get("damaged", false)), StringName(g.get("hw", RackSimBridge.DEFAULT_GPU)))
				sync.fx_all(&"sound", at, ["clack", -2.0, 1.0])
		&"gpu":
			var it := ItemInstance.from_dict(item)
			if it == null:
				return
			if model.install_gpu(target, it.uid, quality, damaged, it.data.id):
				sync.fx_all(&"sound", at, ["click", -2.0, 1.0])
			else:
				sync.give_item(peer, it)


## Ausbauwunsch vom Rack (lokaler Blob): der Host nimmt den Server samt GPUs heraus.
func _on_uninstall_requested(_blob: Node, server_uid: int, rack_i := 0) -> void:
	if hud and hud.minigame and is_instance_valid(hud.minigame):
		return
	if Net.is_host():
		host_uninstall(rack_i, server_uid)
	else:
		sync.request_uninstall(rack_i, server_uid)


## Host: Server aus dem Rack nehmen und als Kiste davor abstellen. Die GPUs bleiben
## im Server (ItemInstance.extra.gpus) und rasten beim nächsten Einbau wieder ein.
func host_uninstall(rack_i: int, server_uid: int) -> bool:
	var rack := rack_at(rack_i)
	if rack == null or not rack.model.devices.has(server_uid) or props.has(server_uid):
		return false
	var d: Dictionary = rack.model.devices[server_uid]
	var data := ItemDB.get_item(StringName(d.hw))
	if data == null:
		return false
	var it := ItemInstance.new(data, server_uid)
	it.condition = clampf(float(d.quality), 0.3, 1.0)
	if not (d.gpus as Array).is_empty():
		it.extra = {"gpus": (d.gpus as Array).duplicate(true)}
	if not rack.model.remove(server_uid):
		return false
	var pos := rack.to_global(Vector3(0.0, 0.35, Rack.DEPTH * 0.5 + 0.7))
	spawn_prop(it, Transform3D(rack.global_basis, pos))
	sync.fx_all(&"sound", pos, ["clack", -2.0, 0.8])
	return true


## Startausstattung: Werkzeug auf der Werkbank, Lieferung in der Einfahrt
## (bis der Van sie bringt) und Ware beim Händler.
func _spawn_start_props() -> void:
	var at := func(pos: Vector3, yaw := 0.0) -> Transform3D:
		return Transform3D(Basis(Vector3.UP, yaw), pos)
	var bench := Vector3(-3.08, 1.0, -1.2)
	spawn_prop(make_item(&"akkuschrauber"), at.call(bench + Vector3(0, 0, -0.7), 0.4))
	spawn_prop(make_item(&"cuttermesser"), at.call(bench + Vector3(0, 0, 0.0), 1.2))
	spawn_prop(make_item(&"antistatik_armband"), at.call(bench + Vector3(0, 0, 0.6)))
	spawn_prop(make_item(&"kiste_server"), van.cargo_transform(CARGO_CRATE))
	spawn_prop(make_item(&"karton_gpu"), at.call(Vector3(0.6, 0.2, 6.2), -0.3))
	spawn_prop(make_item(&"kiste_server"), shop.pickup_transform(0))
	spawn_prop(make_item(&"karton_gpu"), shop.pickup_transform(1))
	spawn_prop(make_item(&"karton_gpu"), shop.pickup_transform(2))
	_pickups = 3
	# Ventilator steht schon neben dem Rack (zum Einstecken an Leiste 1)
	spawn_prop(make_item(&"fan_frostbyte"), at.call(Vector3(2.9, 0.5, -1.9), -0.4))


## Neues Spiel: leere Garage, nur der Laptop. Alles andere kauft man im Tutorial.
func _new_game() -> void:
	garage.rack.set_built(false)


## E mit dem Rack-Bausatz am leeren Platz (lokaler Blob).
func _on_build_requested(blob: Node, rack_i: int) -> void:
	var b := blob as Blob
	if b == null or not b.local or b.carried == null:
		return
	var uid := b.carried.uid()
	b.let_go()
	sync.request_build_rack(rack_i, uid)


## Host: Bausatz verschwindet, das Rack steht. Schickt es allen.
func host_build_rack(rack_i: int, kit_uid: int) -> void:
	var rack := rack_at(rack_i)
	var p: Prop = props.get(kit_uid)
	if rack == null or rack.built or p == null or not is_instance_valid(p) or not (p.data is RackKitData):
		return
	_claim_delivery(p)
	remove_prop(p)
	rack.set_built(true, true)
	sync.host_rack_built(rack_i)
	sync.fx_all(&"crate", rack.global_position + Vector3.UP * 0.4, [p.data.color, Vector3(0.7, 0.3, 1.2)])
	_report_setup()


## Host meldet der Simulation, was schon aufgebaut ist (fürs Tutorial). Werkzeug zählt,
## sobald es irgendwo ist: im Inventar eines Spielers oder als Gegenstand in der Welt.
func _report_setup() -> void:
	if Game.sim == null or Game.mirror:
		return
	var tools := {}
	for p in props.values():
		if p is Prop and is_instance_valid(p) and (p as Prop).data is ToolData:
			tools[(p as Prop).data.id] = true
	var invs: Array = saver.inventories.values()
	if local_blob:
		invs.append(local_blob.inventory.to_dict())
	for inv: Variant in invs:
		if not (inv is Dictionary):
			continue
		var all: Array = ((inv as Dictionary).get("hotbar", []) as Array) + ((inv as Dictionary).get("backpack", []) as Array)
		for e: Variant in all:
			if e is Dictionary and ItemDB.get_item(StringName((e as Dictionary).get("id", &""))) is ToolData:
				tools[StringName(e.id)] = true
	var s: Dictionary = Game.sim.setup
	s.rack = garage.rack.built
	s.tools = maxi(int(s.get("tools", 0)), tools.size())


## Startoption --laptop [app]: GaragOS sofort öffnen (zum Prüfen und für Screenshots).
func _open_laptop() -> void:
	var b := local_blob
	if b == null or garage.laptop == null:
		return
	var app := StringName(Args.laptop) if Args.laptop != "1" else &""
	garage.laptop.open(b, app)
	if Args.scroll > 0:
		get_tree().create_timer(0.8).timeout.connect(func() -> void:
			garage.laptop.os.scroll_to(Args.scroll))


func _exit_tree() -> void:
	Game.stop()


# ---------------------------------------------------------------------------
# Simulation ↔ Welt (Etappe 4): Rack, Sicherungen, Lieferungen
# ---------------------------------------------------------------------------

func _sync_rack_sim() -> void:
	if Game.sim and not Game.mirror:
		var entries := []
		for r in racks:
			entries.append({"model": r.model, "circuit": r.circuit, "site": r.site})
		RackSimBridge.sync_all(entries, Game.sim)


## Gebäude eines Standorts (Garage oder Halle) für Sicherungskasten, Tor und Licht.
func building_of(site: StringName) -> Node3D:
	return hall if site == Hall.SITE else garage


func door_of(site: StringName) -> GarageDoor:
	return hall.door if site == Hall.SITE else garage.door


## Alle geflogenen Sicherungen eines Standorts wieder einschalten (vom Host angestoßen).
func reset_breakers(site := &"garage") -> void:
	var sim: GameSim = Game.sim
	if sim == null or not sim.sites.has_site(site):
		return
	var grid := sim.sites.grid_of(site)
	var any := false
	if grid.main_tripped:
		any = sim.reset_breaker(-1, site).ok or any
	for i in grid.circuits.size():
		if grid.circuits[i].tripped:
			any = sim.reset_breaker(i, site).ok or any
	if any:
		var b := building_of(site)
		Sfx.play("clack", b.breaker.global_position, 0.0, 0.8)
		b.flicker(0.25)


func _on_sim_event(e: Dictionary) -> void:
	match e.get("type", &""):
		&"breaker_tripped":
			var b := building_of(StringName(e.get("site", &"garage")))
			Sfx.play("breaker", b.breaker.global_position, 2.0, 1.0)
			b.flicker()
			var c := int(e.circuit)
			var what := tr("Main breaker") if c < 0 else tr("Circuit %d") % (c + 1)
			if bool(e.get("blackout", false)):
				hud.toast(tr("Grid outage! The main breaker is out. Reset it at the breaker box."), Palette.LED_RED)
			elif b == hall:
				hud.toast(tr("%s tripped in the hall! Reset it at the breaker box.") % what, Palette.LED_RED)
			else:
				hud.toast(tr("%s tripped! Reset it at the breaker box.") % what, Palette.LED_RED)
		&"overheat":
			if StringName(e.get("site", &"garage")) == Hall.SITE:
				hud.toast(tr("The hall is overheating. Open the hall door or add cooling."), Palette.LED_RED)
			else:
				hud.toast(tr("The rack is overheating. Open the door or add cooling."), Palette.LED_RED)
		&"order_arrived":
			if Net.is_host():
				_deliver(e.order)


## Bestellung kommt in der Welt an: Kurier bringt Pakete an die Tür des Standorts (Garage oder
## Gewerbehalle), Abholware liegt beim Händler im Gewerbegebiet.
func _deliver(order: Dictionary) -> void:
	var parcel := Deliveries.parcel_for(order)
	var pickup: bool = order.get("kind", &"paket") == &"abholung"
	var door := garage.global_transform * Vector3(1.2, 0.35, 5.6)
	if StringName(order.get("site", &"")) == Hall.SITE:
		door = hall.global_transform * Hall.PARCEL_SPOT
	for i in clampi(int(order.get("qty", 1)), 1, 4):
		var item := make_item(parcel.id)
		if item == null:
			return
		item.condition = parcel.condition
		var xf: Transform3D
		if pickup:
			xf = shop.pickup_transform(_pickups)
			_pickups += 1
		else:
			xf = Transform3D(Basis(Vector3.UP, randf_range(-0.4, 0.4)), door + Vector3(-0.7 * i, 0.4 * i, 0))
		var p := spawn_prop(item, xf)
		if p:
			deliveries.remember(p.uid(), int(order.get("id", -1)))
			p.carriers_changed.connect(_claim_delivery.bind(p))
	if not pickup:
		sync.fx_all(&"courier", door)


## Paket angefasst oder geöffnet: Bestellung gilt als erhalten.
func _claim_delivery(p: Prop) -> void:
	if not is_instance_valid(p):
		return
	var id := deliveries.claim(p.uid())
	if id >= 0 and Game.sim:
		Game.sim.collect_order(id)
