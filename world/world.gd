extends Node3D
## Spielwelt: Himmel, Boden, Garage mit Rack, Straße, Händler, Blobs und lose Gegenstände.

const SPAWN := Vector3(0.0, 0.1, 2.0)
## Startladung: Serverkiste mitten im Laderaum (lokal im Van).
const CARGO_CRATE := Vector3(0.0, 0.8, 1.4)
## Van parkt rückwärts in der Einfahrt, Heckklappe offen zur Garage.
const VAN_START := Transform3D(Basis(Vector3.UP, PI), Vector3(0.0, 0.12, 10.6))

var day_night: DayNight
var garage: Garage
var hall: Hall
var house: House42                 ## WG im Erdgeschoss von Nr. 42 (Betten: house.beds())
var house_sync: HouseSync          ## Türen und Licht der WG
var datacenter: Datacenter           ## erst Bauplatz, dann Baustelle, dann Gebäude neben dem Umspannwerk
## Alle Racks der Welt: [0] Garage, danach die Racks der Halle (Index = Netz- und Spielstand-Nummer)
var racks: Array[Rack] = []
var street: Street
var shop: Shop
var stores: StoreSync              ## begehbare Läden: Regale, Kassen, Warensicherung
var gigs: GigSync                  ## Minijobs: Pizza ausliefern für die Trattoria
var taxis: TaxiSync                ## Minijob „Human in the Loop“: Robotaxis, die nicht weiterwissen
var casino: Casino
var power_station: PowerStation    ## altes Atomkraftwerk hinter dem Umspannwerk
var bar: Bar                       ## „The Stand-up“ an der Birch Road
var reactor: ReactorSync           ## gemeinsames Hochfahren des Atomkraftwerks
var valley_lights: ValleyLights     ## Lichter im Tal bei Engpass, Ausfall und Notabschaltung
var van: Van
var blobs := {}          ## peer_id → Blob
var props := {}          ## uid → Prop
var local_blob: Blob
var sync: WorldSync
var hud: Hud
var phone: PhoneOverlay
var bench_card: BenchCard    ## Zeugnis eines fertig trainierten Modells
var devices: GarageDevices
var goals: GoalTracker
var saver: WorldSaver
var rack_work: RackWork
var options: StartOptions
var boards: BoardSync              ## Whiteboards in Garage und Halle
var fun: FunSync                   ## Bar und Spiele: Bestellungen zum Host
var pitch: PitchTable              ## Pitch & Guess an den Whiteboards
var wreck: BreakSync               ## Umfahren: was am Straßenrand kaputt ist
var talk: TalkSync                 ## Gespräche mit den Leuten und ihre Bitten
var darts: DartsSync                ## Dart in der Bar
var pool: PoolSync                 ## Billard: Partie, Bots und Netz; der Tisch steht in der Bar
var intern: InternSync             ## wer nach einer verlorenen Partie den Praktikanten-Hut trägt
var jump: JumpCourse               ## Park & Fly Open: Weitsprung mit dem Van
var finds: FindSync                ## Schatzsuche: Grabstellen, Wüsten-Rack, Schaufeln
var archery: ArcherySync            ## „Moving Targets“ am See: Bogenplatz
var curling: CurlingSync            ## „Rolling Release“: Curling mit Bürostühlen im Gewerbegebiet
var stack: StackSync                ## „Full Stack“: Pfannkuchenturm am Mesa Diner
var boats: BoatSync                ## fahrbare Boote, ihre Ladung und der Bootsverkehr
var fishing: FishingSync           ## „Gone Phishing“: Angeln, Fischmarkt und Schwärme
var cords: RackCords               ## Stromkabel der Racks
var turbines: TurbineSync          ## Gasturbinen auf Anhängern, Verleih und Tankanlage
var deliveries := Deliveries.new()
var traffic: Traffic               ## Autos auf den Straßen
var courier: CourierService        ## Paketbote mit Postvan
var decor_spots: DecorSpots        ## wo draußen Deko steht
var damage: DamageSync             ## Schäden an Van und Verkehrsautos
var sleep: SleepSync               ## Betten, Zeitraffer der Nacht, Aufwachen
var valley := ValleyLayout.new()   ## Karte von Valley County (Höhen, Bodenarten)
var town: TownPlan                 ## Händler, Halle und Kulisse je Zone
var places: Places                 ## benannte Orte (Karte, Wegweiser)
var terrain: Terrain3D
var ground: GroundPlan             ## Straßen, Auffahrten und Wege: Belag und Zustand
var _clip_target := Node3D.new()   ## folgt der aktiven Kamera; Terrain3D braucht es auch ohne Kamera
var _next_uid := 1
## Pausenmenü: Sitzung verlassen (quit = Spiel ganz beenden)
signal leave_requested(quit: bool)

var lamps: PorchLights   ## Außenlampen, headless null
var _pickups: Array = []   ## gerade bezahlte Abholware, bis zum Ende des Bildes
var _setup_t := 0.0                ## bis zur nächsten Meldung an die Simulation (report_setup)


func _ready() -> void:
	var from := Time.get_ticks_msec()
	add_to_group("world")
	SleepSpots.clear()
	WorldBake.open()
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
	house = House42.new()
	add_child(house)
	for bed: Transform3D in house.beds():
		SleepSpots.register(bed, SleepSpots.BED)
	house_sync = HouseSync.new(self)
	add_child(house_sync)
	hall = Hall.new()
	hall.turnkey.world = self
	add_child(hall)
	datacenter = Datacenter.new(self)
	add_child(datacenter)
	_build_bar()                       # vor den Whiteboards: Eins hängt dort
	stores = StoreSync.new(self)
	add_child(stores)
	gigs = GigSync.new(self)
	add_child(gigs)
	boards = BoardSync.new(self)
	add_child(boards)
	fun = FunSync.new(self)
	add_child(fun)
	pitch = PitchTable.new(self)
	add_child(pitch)
	wreck = BreakSync.new(self)
	add_child(wreck)
	garage.neighbors.join(wreck)
	talk = TalkSync.new(self)
	add_child(talk)
	darts = DartsSync.new(self)
	add_child(darts)
	pool = PoolSync.new(self)
	add_child(pool)
	pool.place(bar.inside(), Bar.POOL, Bar.INNER_H)
	intern = InternSync.new(self)
	add_child(intern)
	add_child(PropRescue.new(self))
	damage = DamageSync.new(self)
	add_child(damage)
	wreck.van_struck.connect(func(at: Vector3, dir: Vector3, power: float) -> void: van.damage.hit(at, dir, power))
	racks.append(garage.rack)
	racks.append_array(hall.racks)
	rack_work = RackWork.new(self)
	add_child(rack_work)
	if not saved_world.is_empty():
		saver.apply_rack(saved_world)
	for i in racks.size():
		racks[i].model.changed.connect(sync.host_rack_changed.bind(i))
		# Rack → Simulation: eingebaute Server und GPUs rechnen und ziehen Strom
		racks[i].model.changed.connect(_sync_rack_sim)
	cords = RackCords.new(self)
	add_child(cords)
	turbines = TurbineSync.new(self)
	add_child(turbines)
	_sync_rack_sim()
	garage.door.set_open(true, true)
	hall.door.set_open(false, true)
	devices = GarageDevices.new(self)
	add_child(devices)
	Game.sim_event.connect(_on_sim_event)
	town = TownPlan.new(valley)
	ground = GroundPlan.new(town)
	places = Places.new(valley, town)
	var signs := SignPlan.new(town, places.signed(), ground.ways)
	var street_plan := StreetPlan.new(town, ground, StreetPlan.SEED, signs)
	street = Street.new(street_plan)
	add_child(street)
	var look := GroundLook.new()
	var probe := GroundProbe.new(valley, terrain)
	add_child(RoadBuilder.new(ground, look, probe, Signposts.new(valley.roads, places.signed())))
	add_child(RoadSigns.new(valley, town, signs))
	add_child(Signals.new(valley, town, day_night.clock))
	add_child(RoadStructures.new(valley))
	add_child(GroundDetail.new(ground, look, probe))
	var scenery := Scenery.new(town)
	if not Args.is_headless():
		lamps = PorchLights.new()
		add_child(lamps)
		scenery.lamps = lamps
	add_child(scenery)
	var marks := Landmarks.new(valley, town, day_night.clock)
	add_child(marks)
	datacenter.claim_plot(marks.plots.get(Datacenter.SITE, []))
	RepairPoint.set_up(self)
	var nature := NaturePlan.new(valley, town)
	add_child(Nature.new(nature, ground))
	if not Args.is_headless():
		look.dress(terrain, GroundMask.paint(ground, nature, street_plan))
	add_child(Water.new(valley))
	shop = Shop.new()
	shop.position = TownPlan.SHOP
	add_child(shop)
	for lot in town.of_kind(&"store"):
		var store := Store.new(lot.store)
		store.transform = Store.place(lot)
		add_child(store)
		if lamps:
			lamps.add_building(store, store.porch(), ["Shell", "Sign"])
	if lamps:
		lamps.add_building(garage, PorchLights.GARAGE, ["Outside", "House"])
		lamps.add_building(hall, PorchLights.HALL, ["Shell"])
		lamps.add_building(shop, PorchLights.SHOP, ["Shell", "Sign"])
		lamps.add_building(bar, PorchLights.BAR, ["Outside", "Bulbs"])
	_build_casino()
	power_station = PowerStation.new()
	power_station.position = TownPlan.POWER_STATION + Vector3.UP * ValleyLayout.PLATEAU
	add_child(power_station)
	if Args.power_station != "":
		var want := Args.power_station.split(":")
		power_station.show_state(StringName(want[0]), float(want[1]) if want.size() > 1 else 1.0)
	decor_spots = DecorSpots.new(town, nature, street_plan)
	decor_spots.paving = look.paved
	add_child(Decor.new(decor_spots, garage, hall))
	finds = FindSync.new(self, decor_spots, saved_world.get("finds"))   # nach der Deko: nimmt, was frei blieb
	add_child(finds)
	reactor = ReactorSync.new(self)
	add_child(reactor)
	Van.ensure_input_actions()
	van = Van.new()
	van.name = "Van"
	van.surface_provider = floor_at
	van.dip_provider = ground.dip
	add_child(van)
	van.global_transform = VAN_START
	van.nav.start(self)
	van.seats.changed.connect(_on_van_seats)
	van.refresh_authority()
	add_child(WeatherView.new(self))
	valley_lights = ValleyLights.new(self)
	add_child(valley_lights)
	add_child(TownPower.new(self, decor_spots))
	jump = JumpCourse.new(self)
	add_child(jump)
	add_child(RenewablesWorld.new(self))
	archery = ArcherySync.new(self)
	add_child(archery)
	curling = CurlingSync.new(self)
	add_child(curling)
	stack = StackSync.new(self)
	add_child(stack)
	boats = BoatSync.new(self)
	add_child(boats)
	add_child(Harbor.new(self))
	fishing = FishingSync.new(self)
	add_child(fishing)
	options = StartOptions.new(self)
	add_child(options)
	traffic = Traffic.new(self)
	add_child(traffic)
	courier = CourierService.new(self)
	add_child(courier)
	taxis = TaxiSync.new(self)         # nach dem Verkehr: hängt sich an dessen Autos
	add_child(taxis)
	sleep = SleepSync.new(self)
	add_child(sleep)
	if not Args.is_headless():
		add_child(Reflections.new(self))
	Net.player_registered.connect(_on_player_registered)
	Net.players_changed.connect(_sync_remote_blobs)
	Net.player_left.connect(_on_player_left)
	if Net.is_host():
		boards.start_pictures()
		# Nur der Host legt Gegenstände an und vergibt uids; Gäste bekommen einen Snapshot
		if saved_world.is_empty():
			if Args.starter or Args.autotest or Args.smoke or Args.minigame != &"" or Args.cable != "":
				cords.start(CableDemo.starts_plugged(Args.cable))
				_spawn_start_props()
			else:
				garage.rack.set_built(false)   # Neues Spiel: leere Garage, alles andere kauft man im Tutorial
				cords.start(false)
		else:
			saver.apply_world(saved_world)
		_spawn_local_blob(spawn_transform(1))
		saver.apply_host_inventory()
		if not save.is_empty():
			print("SAVE geladen: %s, Tag %d, %.0f €, %d Gegenstände, %d Geräte im Rack, %d Server im Pool" % [
				Game.save_name, Game.sim.clock.day, Game.sim.ledger.cash, props.size(),
				rack_devices(), Game.sim.pool.servers.size()])
	_sync_remote_blobs()
	if Intro.wanted(saved_world.is_empty()):
		add_child(Intro.new(self))
	if Args.perf > 0.0:
		add_child(PerfProbe.new(self, Args.perf))
	if Args.perf_tour != "":
		add_child(PerfTour.new(self, Args.perf_tour))
	if Args.smoke:
		add_child(SmokeCheck.new(self))
	if Args.autotest:
		add_child(AutoTest.new(self))
	if Args.board_test:
		add_child(BoardCheck.new(self))
	if Args.pitch_test:
		add_child(PitchCheck.new(self))
	if Args.bar_test:
		add_child(BarCheck.new(self))
	if Args.sleep_test:
		add_child(SleepCheck.new(self))
	if Args.pool_test:
		add_child(PoolCheck.new(self))
	if Args.reactor_test:
		add_child(ReactorCheck.new(self))
	if Args.archery_test:
		add_child(ArcheryCheck.new(self))
	if Args.store_test:
		add_child(StoreCheck.new(self))
	if Args.curling_test:
		add_child(CurlingCheck.new(self))
	if Args.stack_test:
		add_child(StackCheck.new(self))
	if Args.pizza_test:
		add_child(GigCheck.new(self))
	if Args.fishing_test:
		add_child(FishingCheck.new(self))
	if Args.taxi_test:
		add_child(TaxiCheck.new(self))
	if Args.boat_test:
		add_child(BoatCheck.new(self))
	options.world_ready()
	WorldBake.close()
	print("WORLD bereit (%s), aufgebaut in %.1f s" % ["Host" if Net.is_host() else "Gast, warte auf Snapshot", (Time.get_ticks_msec() - from) / 1000.0])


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


## Esc: Pausenmenü öffnen.
func open_pause() -> bool:
	if local_blob == null or get_node_or_null("PauseMenu") != null:
		return false
	var o := PauseMenu.new(local_blob, self)
	add_child(o)
	o.open()
	return true


## Gelände-Detail folgt der Kamera, die gerade zeigt (Blob, Van, Laptop).
func _process(delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam:
		_clip_target.global_position = cam.global_position
	if Game.sim and not Game.mirror:
		_setup_t -= delta
		if _setup_t <= 0.0:
			_setup_t = 1.0
			report_setup()


## „The Lucky Token“ am Rathausplatz: Gebäude, die Bedienung der drei Automaten und der Tresen.
func _build_casino() -> void:
	casino = Casino.new()
	var at := TownPlan.CASINO
	casino.position = Vector3(at.x, valley.height(at.x, at.z), at.z)
	add_child(casino)
	var play := CasinoPlay.new()
	var spots: Array[Transform3D] = []
	for i in casino.machines.size():
		spots.append(casino.machine_transform(i))
	play.setup(casino.machines, spots)
	casino.add_child(play)
	casino.add_child(BarCounter.new(self))


## Belag an einem Weltpunkt; auf dem Gelände des Rechenzentrums hängt er vom Baufortschritt ab.
func floor_at(pos: Vector3) -> GroundSurface:
	var built := datacenter.ground_at(pos)
	return ground.surface_at(pos) if built == &"" else Surfaces.by_id(built)


## Bar „The Stand-up“: Gebäude mit Tresen, Eingang nach Westen zur Birch Road.
func _build_bar() -> void:
	bar = Bar.new()
	bar.transform = Transform3D(Basis(Vector3.UP, PI * 0.5), TownPlan.BAR + Vector3.UP * valley.height(TownPlan.BAR.x, TownPlan.BAR.z))
	add_child(bar)
	bar.add_child(BarCounter.new(self, [Bar.COUNTER, Bar.KEEPER_ROOM]))


## Untergrund für die Reifen (Van.Surface).
func surface_at(pos: Vector3, _collider: Object = null) -> int:
	match floor_at(pos).id:
		&"sand":
			return Van.Surface.SAND
		&"grass", &"earth", &"gravel":
			return Van.Surface.GRASS
	return Van.Surface.ASPHALT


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
	add_child(GasOverlay.new(local_blob))
	add_child(TipsyOverlay.new(local_blob))
	# Solange GaragOS offen ist, stört das HUD nur
	for l: Laptop in get_tree().get_nodes_in_group(Laptop.GROUP):
		l.opened.connect(func() -> void: hud.visible = false)
		l.closed.connect(func() -> void: hud.visible = true)
	phone = PhoneOverlay.new(local_blob, self)
	add_child(phone)
	bench_card = BenchCard.new()
	bench_card.blocked = func() -> bool:
		return not hud.visible or phone.is_open or (hud.minigame != null and is_instance_valid(hud.minigame)) \
			or (is_instance_valid(local_blob) and local_blob.nav_zoom.open)
	add_child(bench_card)
	pitch.show_card(bench_card.blocked)
	# Zielführung: nächster Schritt als Karte, Wegmarker und Meldung beim Abschließen
	goals = GoalTracker.new(self)
	for l: Laptop in get_tree().get_nodes_in_group(Laptop.GROUP):
		l.os.world_goal = func() -> Dictionary: return goals.goal
	add_child(goals)
	goals.step_done.connect(func(title: String) -> void:
		hud.toast(tr("Done: %s") % title, UiKit.MINT)
		Sfx.play("success", null, -8.0))
	Fx.start(self)
	options.blob_ready(xf)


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
	b.setup(id, is_local, Net.player_color(id), Net.player_name(id), intern.hat_of(id))
	b.transform = xf
	add_child(b)
	blobs[id] = b
	if van:
		_seat_blob(b)
	if boats:
		boats.seat_blob(b)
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
			if b.color != Net.player_color(id) or b.hat != intern.hat_of(id):
				b.set_look(Net.player_color(id), intern.hat_of(id))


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
		boards.host_player_left(id)
		pitch.host_player_left(id)
		cords.host_player_left(id)
		turbines.host_player_left(id)
		darts.host_player_left(id)
		reactor.host_player_left(id)
		boats.host_player_left(id)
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

## Gegenstand oder null, wenn es ihn nicht (mehr) gibt
func prop(uid: int) -> Prop:
	var p: Variant = props.get(uid)
	return p if is_instance_valid(p) else null


## Alle Gegenstände, die es gerade gibt
func all_props() -> Array[Prop]:
	var out: Array[Prop] = []
	for p: Variant in props.values():
		if is_instance_valid(p):
			out.append(p)
	return out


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
	var p := prop(uid)
	if p and local_blob and local_blob.carried == p:
		local_blob.let_go()              # sonst blieben die Hände für immer belegt
	props.erase(uid)
	if p:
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
		claim_delivery(p)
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
	if not is_instance_valid(crate) or not (crate.data is CrateData) or crate.is_unpaid():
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
	claim_delivery(crate)
	remove_prop(crate)
	if cd.by_hand:
		_unpack(crate.item, xf)
	var inner := make_item(cd.contents) if cd.contents != &"" else null
	if inner:
		inner.condition = condition
		spawn_prop(inner, Transform3D(Basis(Vector3.UP, xf.basis.get_euler().y), xf.origin + Vector3.UP * 0.05), vel + Vector3.UP * 0.8)
	sync.fx_all(&"crate", xf.origin, [cd.color, cd.size])


## Paket mit Kleinteilen: Alles hüpft heraus und landet nebeneinander, nie ineinander.
func _unpack(parcel: ItemInstance, xf: Transform3D) -> void:
	var floor_y := xf.origin.y - parcel.data.size.y * 0.5
	var place := Transform3D(Basis(Vector3.UP, xf.basis.get_euler().y), Vector3(xf.origin.x, floor_y, xf.origin.z))
	for e in Deliveries.inside(parcel):
		var item := make_item(e.id)
		item.condition = e.condition
		var at := free_place(place, item.data.size)
		at.origin.y += 0.05
		spawn_prop(item, at, Vector3.UP * 1.1)


## Effekte, die bei allen gleich ablaufen sollen.
func play_fx(kind: StringName, pos: Vector3, args: Array) -> void:
	match kind:
		&"crate":
			Fx.crate(pos, args[0], args[1])
		&"sound":
			Sfx.play(args[0], pos, args[1], args[2])


func rack_at(i: int) -> Rack:
	return racks[i] if i >= 0 and i < racks.size() else null


## Geräte in allen Racks (für Logs und den Smoke-Test).
func rack_devices() -> int:
	var n := 0
	for r in racks:
		n += r.model.devices.size()
	return n


## Startausstattung: Werkzeug auf der Werkbank, Lieferung in der Einfahrt
## (bis der Van sie bringt) und Ware beim Händler.
func _spawn_start_props() -> void:
	var at := func(pos: Vector3, yaw := 0.0) -> Transform3D:
		return Transform3D(Basis(Vector3.UP, yaw), pos)
	var bench := Vector3(-3.08, 1.0, -1.2)
	# Der Schrauber ist 22 cm hoch: tiefer gesetzt, bliebe er in der Tischplatte stecken
	spawn_prop(make_item(&"akkuschrauber"), at.call(bench + Vector3(0, 0.05, -0.7), 0.4))
	spawn_prop(make_item(&"cuttermesser"), at.call(bench + Vector3(0.1, 0, 0.32), 1.2))
	spawn_prop(make_item(&"antistatik_armband"), at.call(bench + Vector3(0, 0, 0.6)))
	spawn_prop(make_item(&"kiste_server"), van.cargo_transform(CARGO_CRATE))
	spawn_prop(make_item(&"karton_gpu"), at.call(Vector3(0.6, 0.2, 6.2), -0.3))
	spawn_prop(make_item(&"kiste_server"), shop.pickup_transform(0))
	spawn_prop(make_item(&"karton_gpu"), shop.pickup_transform(1))
	spawn_prop(make_item(&"karton_gpu"), shop.pickup_transform(2))
	# Ventilator steht schon neben dem Rack (zum Einstecken an Leiste 1), bläst dorthin und nicht auf sein Kabel
	spawn_prop(make_item(&"fan_frostbyte"), at.call(Vector3(2.9, 0.5, -1.9), 0.5))


## Host meldet der Simulation, was schon aufgebaut ist (fürs Tutorial). Werkzeug zählt,
## sobald es irgendwo ist: im Inventar eines Spielers oder als Gegenstand in der Welt.
func report_setup() -> void:
	if Game.sim == null or Game.mirror:
		return
	var tools := {}
	for p in all_props():
		if p.data is ToolData and not p.is_unpaid():
			tools[p.data.id] = true
		for e in Deliveries.inside(p.item):
			if ItemDB.get_item(e.id) is ToolData:
				tools[e.id] = true
	var invs: Array = saver.inventories.values()
	if local_blob:
		invs.append(local_blob.inventory.to_dict())
	for raw: Variant in invs:
		if not (raw is Dictionary):
			continue
		var inv := StoreSync.paid_only(raw)
		var all: Array = (inv.get("hotbar", []) as Array) + (inv.get("backpack", []) as Array)
		for e: Variant in all:
			if e is Dictionary and ItemDB.get_item(StringName((e as Dictionary).get("id", &""))) is ToolData:
				tools[StringName(e.id)] = true
	tools.erase(&"schaufel")   # kauft man nicht, zählt nicht zum Werkzeug des Tutorials
	var s: Dictionary = Game.sim.setup
	s.rack = garage.rack.built
	s.tools = maxi(int(s.get("tools", 0)), tools.size())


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


## Gebäude eines Standorts (Garage, Halle, Rechenzentrum) für Sicherungskasten, Tor und Licht.
func building_of(site: StringName) -> Node3D:
	return hall if site == Hall.SITE else datacenter if site == Datacenter.SITE else garage


func door_of(site: StringName) -> GarageDoor:
	return building_of(site).door


## Alle geflogenen Sicherungen eines Standorts wieder einschalten (vom Host angestoßen).
func reset_breakers(site := &"garage") -> void:
	var sim: GameSim = Game.sim
	if sim == null or not sim.sites.has_site(site):
		return
	var grid := sim.sites.grid_of(site)
	var any := false
	for c in range(-1, grid.circuits.size()):   # −1 = Hauptsicherung
		any = sim.reset_breaker(c, site).ok or any
	if any:
		var b := building_of(site)
		Sfx.play("clack", b.breaker.global_position, 0.0, 0.8)
		b.flicker(0.25)


func _on_sim_event(e: Dictionary) -> void:
	match e.get("type", &""):
		&"order_due":
			if Net.is_host():
				courier.send(e.order)
		&"breaker_tripped":
			var b := building_of(StringName(e.get("site", &"garage")))
			Sfx.play("breaker", b.breaker.global_position, 2.0, 1.0)
			b.flicker()
			var c := int(e.circuit)
			var what := tr("Main breaker") if c < 0 else EventNews.breaker_name(e)
			if bool(e.get("blackout", false)):
				hud.toast(tr("Grid outage! The main breaker is out. Reset it at the breaker box."), Palette.LED_RED)
			elif b == datacenter:
				hud.toast(tr("%s tripped in the data center! Reset it at the breaker box.") % what, Palette.LED_RED)
			elif b == hall:
				hud.toast(tr("%s tripped in the hall! Reset it at the breaker box.") % what, Palette.LED_RED)
			else:
				hud.toast(tr("%s tripped! Reset it at the breaker box.") % what, Palette.LED_RED)
		&"overheat":
			if StringName(e.get("site", &"garage")) == Hall.SITE:
				hud.toast(tr("The hall is overheating. Open the hall door or add cooling."), Palette.LED_RED)
			elif StringName(e.get("site", &"garage")) == Datacenter.SITE:
				hud.toast(tr("The data center is overheating. Check the breakers and open the gate."), Palette.LED_RED)
			else:
				hud.toast(tr("The rack is overheating. Open the door or add cooling."), Palette.LED_RED)
		&"training_done":
			if bench_card:
				bench_card.add(e.get("result", {}))
		&"order_arrived":
			# Fertige Racks stellt die Halle selbst auf, und was der Bote gebracht hat, steht schon da
			if Net.is_host() and e.order.get("kind", &"") != TurnkeyFloor.KIND and not e.get("handed", false):
				_deliver(e.order)


## Bestellung kommt in der Welt an: Kurier bringt Pakete an die Tür des Standorts (Garage, Halle oder
## Rechenzentrum), Abholware steht beim Händler in der gelben Zone.
func _deliver(order: Dictionary) -> void:
	if order.get("kind", &"paket") == OrderBook.IN_STORE:
		if _pickups.is_empty():
			_hand_out.call_deferred()
		_pickups.append(order)
		return
	var place := parcel_place(StringName(order.get("site", &"")))
	for piece in Deliveries.loads([order]):
		place_load(piece, free_place(place, ItemDB.get_item(piece.id).size))
	sync.fx_all(&"sound", place.origin + Vector3.UP * 1.5, ["bell", 0.0, 1.0])


## Alles, was im selben Moment bezahlt wurde, zusammen herausstellen: Kleinteile stecken dann in einem Paket.
func _hand_out() -> void:
	for piece in Deliveries.loads(_pickups):
		place_load(piece, pickup_place(ItemDB.get_item(piece.id).size))
	_pickups.clear()
	sync.fx_all(&"sound", shop.zone_transform().origin + Vector3.UP * 1.5, ["bell", 0.0, 1.0])


## Der erste freie Platz in der Abholzone, nie auf Ware, Blobs oder unter dem Van.
func pickup_place(size: Vector3) -> Transform3D:
	for i in Shop.SLOTS:
		var xf := shop.pickup_transform(i, size.y)
		if is_place_free(xf, size):
			return xf
	return free_place(shop.zone_transform(), size)


## Geliefertes Stück (siehe Deliveries.loads) hinstellen. Wer es anfasst, hat die Bestellung erhalten.
func place_load(piece: Dictionary, xf: Transform3D) -> void:
	var item := make_item(StringName(piece.id))
	if item == null:
		return
	item.condition = float(piece.condition)
	item.extra.merge((piece.extra as Dictionary).duplicate(true), true)
	var p := spawn_prop(item, xf)
	if p:
		deliveries.remember(p.uid(), int(piece.orders[0]))
		p.carriers_changed.connect(claim_delivery.bind(p))


## Abstellpunkt des Kuriers am Boden: vor dem Garagentor bzw. neben dem Hallentor.
func parcel_place(site: StringName) -> Transform3D:
	if site == Hall.SITE:
		return hall.global_transform * Transform3D(Basis(), Hall.PARCEL_SPOT * Vector3(1, 0, 1))
	if site == Datacenter.SITE:
		return datacenter.global_transform * Transform3D(Basis(), Datacenter.PARCEL_SPOT * Vector3(1, 0, 1))
	return garage.global_transform * Transform3D(Basis(), Garage.PARCEL_SPOT)


## Freie Stelle am Abstellpunkt für einen Gegenstand dieser Größe, leicht verdreht abgestellt.
func free_place(place: Transform3D, size: Vector3) -> Transform3D:
	var turned := Transform3D(Basis(Vector3.UP, randf_range(-0.4, 0.4)), Vector3.UP * (size.y * 0.5 + 0.03))
	var spot := Deliveries.free_spot(Deliveries.footprint(turned, size).size, taken_near(place))
	if spot == Vector2.INF:
		# Alles voll: obendrauf statt hinein
		var top := 0.0
		for p: Prop in all_props():
			var at := place.affine_inverse() * p.global_position
			if Vector2(at.x, at.z).length() < size.length() and absf(at.y) < 4.0:
				top = maxf(top, at.y + p.data.size.length() * 0.5)
		spot = Vector2.ZERO
		turned.origin.y += top
	turned.origin += Vector3(spot.x, 0.0, spot.y)
	return place * turned


## Ist dieser Platz am Boden noch frei?
func is_place_free(xf: Transform3D, size: Vector3) -> bool:
	var area := Deliveries.footprint(Transform3D(xf.basis, Vector3.ZERO), size)
	return not taken_near(Transform3D(Basis(), xf.origin)).any(func(r: Rect2) -> bool: return r.intersects(area))


## Was um diesen Punkt schon steht: Gegenstände, Blobs und der Van, als Flächen relativ dazu.
func taken_near(place: Transform3D, reach := 6.0) -> Array[Rect2]:
	var inv := place.affine_inverse()
	var out: Array[Rect2] = []
	for p: Prop in all_props():
		if p.global_position.distance_to(place.origin) < reach:
			out.append(Deliveries.footprint(inv * p.global_transform, p.data.size))
	for b: Node3D in get_tree().get_nodes_in_group("blobs"):
		if b.global_position.distance_to(place.origin) < reach:
			out.append(Deliveries.footprint(inv * Transform3D(Basis(), b.global_position), Vector3.ONE * Blob.RADIUS * 2.0))
	if van and van.global_position.distance_to(place.origin) < reach + 4.0:
		out.append(Deliveries.footprint(inv * van.global_transform, Vector3(VanBody.WIDTH, 2.0, VanBody.LENGTH)))
	return out


## Paket angefasst, eingesteckt oder geöffnet: Bestellung gilt als erhalten.
func claim_delivery(p: Prop) -> void:
	if not is_instance_valid(p):
		return
	for id in deliveries.claim_all(p.item):
		if Game.sim:
			Game.sim.collect_order(id)
