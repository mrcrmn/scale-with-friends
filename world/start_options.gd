class_name StartOptions
extends Node
## Startargumente, die in der fertigen Welt etwas auslösen (Liste in CLAUDE.md): Klappen, Sitzplatz,
## Werkzeug, Testblob, Apps, Minigame … Meist mit kurzer Wartezeit, damit vorher alles steht.

const TOOLS: Array[StringName] = [&"akkuschrauber", &"cuttermesser", &"antistatik_armband"]

var world: Node


func _init(w: Node) -> void:
	world = w
	name = "StartOptions"


func _ready() -> void:
	set_process(Args.drive > 0.0)


## --drive: Autopilot folgt der nächsten Straße, auf der rechten Spur (Gegenverkehr).
func _process(_delta: float) -> void:
	var van: Van = world.van
	if Args.jump:
		_run_up(van)
	elif van and not van.auto_input.is_empty() and Args.ram == &"":
		var fwd := -van.global_transform.basis.z
		var right := Vector3(-fwd.z, 0.0, fwd.x)
		van.auto_input = RoadPilot.controls(world.valley.roads, van.global_position - right * 1.75, Vector2(fwd.x, fwd.z).normalized(), van.speed, Args.drive)


## --jump mit --drive: geradeaus über die Mitte der Rampe, nach der Landung ausrollen.
func _run_up(van: Van) -> void:
	if van == null or van.auto_input.is_empty():
		return
	var over := van.global_position.z < JumpCourse.LIP
	var steer := clampf((JumpCourse.MID.x - van.global_position.x) * 0.15 + van.global_basis.z.x * 2.0, -1.0, 1.0)
	var rolls := absf(van.speed) > 2.0         # Bremsen im Stand hieße rückwärtsfahren
	van.auto_input = {"throttle": 0.0 if over else Args.drive, "steer": 0.0 if over else steer,
		"brake": 0.5 if over and rolls and van.wheels_down() > 2 else 0.0, "handbrake": 0.0 if not over or rolls else 1.0}


func _after(seconds: float, action: Callable) -> void:
	get_tree().create_timer(seconds).timeout.connect(action)


## Die Welt ist aufgebaut (beim Gast noch ohne eigenen Blob, der kommt mit dem Snapshot).
func world_ready() -> void:
	if (Args.trunk != "" or Args.open != "") and (not multiplayer.has_multiplayer_peer() or multiplayer.is_server()):
		_after(0.3, _set_panels)
	if Args.explode > 0.0:
		world.van.model.explosion = Args.explode
	if Args.damage > 0.0 and Net.is_host():
		world.damage.demo_van(minf(Args.damage, 1.0))
	if Args.cars != "":
		world.add_child(CarLineup.new(Args.cars, world.valley.height))
	if Args.laptop != "":
		_after(0.6, _open_laptop)
	if Args.phone != "":
		_after(0.8, func() -> void:
			if world.phone:
				world.phone.open(StringName(Args.phone)))
	if Args.turbine in TurbineCheck.MODES:
		world.add_child(TurbineCheck.new(world))
	elif Args.turbine != "" and Net.is_host():
		TurbineDemo.set_up(world, Args.turbine)
	if Args.wardrobe:
		_after(0.8, func() -> void:
			if world.garage and world.garage.mirror and world.local_blob:
				world.garage.mirror.open_for(world.local_blob))
	if Args.weather != "" and Net.is_host():
		if Game.sim.weather.knows(StringName(Args.weather)):
			Game.sim.weather.set_hold(StringName(Args.weather), Game.sim.clock.total_hours())
		else:
			push_warning("--weather %s: unbekannt" % Args.weather)
	if Args.train >= 0.0 and Net.is_host():
		_after(1.5, _train)
	if Args.turnkey != "" and Net.is_host():
		_turnkey(Args.turnkey)
	if Args.grid != "" and Net.is_host():
		GridDemo.start(Game.sim, Args.grid)
	if Args.datacenter >= 0.0 and Net.is_host():
		_datacenter(clampf(Args.datacenter, 0.0, 1.0))
	if Net.is_host():
		PowerSales.apply_args(Game.sim, Args.surplus, Args.town_stage, StringName(Args.plea))
		if Args.town_stage == PowerSales.PULL:
			get_tree().create_timer(6.0).timeout.connect(Game.command.bind(AppCommands.town_power(PowerSales.SWITCH)))
	if Args.renewables != "" and Net.is_host():
		RenewablesDemo.start(Game.sim, Args.renewables)
		world.get_node("Renewables").refresh()
	if Args.reactor != "" and Net.is_host():
		ReactorDemo.prepare(Args.reactor)
	if Args.cable != "":
		world.add_child(CableDemo.new(world, Args.cable))
	if Args.pause:
		_after(0.9, world.open_pause)
	if Args.friends:
		_after(0.8, world.open_friends.bind(true))


## Der eigene Blob steht bei xf.
func blob_ready(xf: Transform3D) -> void:
	var blob: Blob = world.local_blob
	if Args.flop:
		_after(1.5, func() -> void: blob.flop())
	if Args.jump and Net.is_host():
		_after(0.4, func() -> void:
			var at := JumpCourse.START
			world.van.place(Transform3D(Basis(), Vector3(at.x, world.valley.height(at.x, at.y) + 0.5, at.y))))
	if Args.ram != &"":
		add_child(BreakRam.new(world, Args.ram))
	if (Args.seat >= 0 or Args.jump or not Args.ram in [&"", BreakRam.WATCH]) and world.van:
		_after(0.5, _take_seat)
	if Args.tools:
		_after(0.5, _give.bind(TOOLS))
	if Args.kit and Net.is_host():
		_after(1.0, _carry_rack_kit)
	if Args.gas:
		_after(0.5, _inhale)
	if Args.drunk >= 0:
		_after(0.5, _drink)
	if Args.minigame != &"":
		_after(0.8, func() -> void:
			_give([&"akkuschrauber", &"antistatik_armband"])
			world.rack_work.practice(Args.minigame, Args.minigame_bot))
	if Args.talk != "" or Args.favor != &"":
		world.add_child(TalkDemo.new(world))
	if Args.renewables == "wipe":
		_after(1.0, func() -> void: RenewablesDemo.wipe_along(world.get_node("Renewables")))
	if Args.dummy:
		_add_dummy(xf)
	if Args.hat == InternSync.HAT and world.intern.decides():
		world.intern.give([world.intern.me()])
	if Args.pool != "":
		_after(1.0, func() -> void: PoolCheck.show(world, Args.pool))
	if Args.whiteboard != "":
		_after(0.6, _at_the_board)
	if Args.pitch != "" and Net.is_host():
		_after(0.6, PitchBot.demo.bind(world, Args.pitch))
	if Args.finds != "":
		_after(0.5, func() -> void: world.add_child(FindDemo.new(world, Args.finds)))
	if Args.store != "":
		_after(0.6, _in_the_store)
	if Args.pizza != "":
		_after(0.8, func() -> void: GigCheck.show(world, Args.pizza))
	if Args.fishing != "":
		_after(0.8, func() -> void: FishingCheck.show(world, Args.fishing))
	if Args.robotaxi != "":
		_after(0.8, func() -> void: TaxiCheck.show(world, Args.robotaxi))
	if Args.bar != "":
		_after(0.6, _in_the_bar)
	if Args.sleep != "":
		_go_to_bed()
	if Args.reactor != "" or Args.reactor_bot >= 0.0:
		ReactorDemo.begin(world, Args.reactor)
	if Args.archery != "":
		_after(0.5, func() -> void: world.add_child(ArcheryBot.new(world, Args.archery)))
	if Args.curling != "":
		_after(0.5, CurlingCheck.show.bind(world, Args.curling))
	if Args.stack != "":
		_after(0.5, StackCheck.show.bind(world, Args.stack))
	if Args.boat != "":
		_after(0.4, func() -> void: world.add_child(BoatDemo.new(world, Args.boat)))


func _give(ids: Array[StringName]) -> void:
	for id in ids:
		world.local_blob.inventory.add(world.make_item(id))


## --sleep: neben Sofa oder Bett stellen und hinlegen. Der Test-Blob nimmt danach ein Feldbett, in Nr. 42 das Bett daneben.
func _go_to_bed() -> void:
	var kind := StringName(Args.sleep.get_slice(",", 0))
	var home := kind == SleepSpots.BED
	var spots := SleepSpots.all().filter(func(spot: Dictionary) -> bool: return spot.kind == kind)
	world.local_blob.global_position = HousePlan.bed_exit(0).origin if home else Vector3(-1.3, 0.1, 1.3)
	world.sleep.held = Args.sleep.ends_with("still")
	_after(1.0, func() -> void:
		world.sleep.request_bed(SleepSpots.COT if spots.is_empty() else spots[0].key)
		_after(0.3, func() -> void: world.local_blob.sleep.outside = Args.car_cam))
	if Args.dummy and Net.is_host():
		_after(1.2, func() -> void:
			for id: int in world.blobs:
				if world.blobs[id].has_meta("dummy"):
					world.sleep._give_bed(id, spots[1].key if home else SleepSpots.COT))


## --trunk und --open: Klappen des Vans beim Start setzen.
func _set_panels() -> void:
	if Args.trunk != "":
		world.sync.request_panel(Van.Flap.TRUNK, Args.trunk == "open")
	for what in Args.open.split(",", false):
		for p: String in Van.Flap:
			if what == "all" or what == p.to_lower():
				world.sync.request_panel(Van.Flap[p], true)


## --seat mit --carcam, --navi, --drive und --bail
func _take_seat() -> void:
	world.sync.request_seat(maxi(Args.seat, 0))
	world.local_blob._outside_cam = Args.car_cam
	if Args.drive > 0.0:
		world.van.auto_input = {"throttle": Args.drive, "steer": 0.0}
	if Args.navi:
		_after(1.0, func() -> void: world.local_blob._toggle_nav())
	if Args.bail >= 0.0:
		_after(Args.bail, func() -> void:
			world.van.auto_input = {}          # der Autopilot steigt mit aus
			world.sync.request_seat(-1))


## --kit: Bausatz in die Hände, Werkzeug in die Taschen, dann E drücken.
func _carry_rack_kit() -> void:
	var blob: Blob = world.local_blob
	if not Args.tools:
		_give(TOOLS)
	blob.pick_up(world.spawn_prop(world.make_item(&"rack_kit"), Transform3D(blob.global_basis, blob.hold_point())))
	_after(2.0, blob.interact)


## --gas: Flasche in die Hand und nach zwei Sekunden ein Zug, der Testblob macht mit.
func _inhale() -> void:
	var blob: Blob = world.local_blob
	var bottle: ItemInstance = world.make_item(&"lachgas")
	blob.inventory.add(bottle)
	blob.inventory.select(blob.inventory.hotbar.find(bottle))
	_after(2.0, func() -> void:
		blob.inhale(bottle)
		if world.blobs.has(99):
			(world.blobs[99] as Blob).visual.hold_item(bottle)
			(world.blobs[99] as Blob).gas.start())


## --drunk: Bier in die Hand, Rausch auf diese Stufe und nach zwei Sekunden ein Schluck; der Testblob macht mit.
func _drink() -> void:
	var blob: Blob = world.local_blob
	var glass: ItemInstance = world.make_item(&"beer")
	blob.inventory.add(glass)
	blob.inventory.select(blob.inventory.hotbar.find(glass))
	blob.tipsy.set_stage(Args.drunk)
	var dummy: Blob = world.blobs.get(99)
	if dummy:
		dummy.visual.hold_item(glass)
		dummy.tipsy.follow(Args.drunk)
	_after(2.0, func() -> void:
		blob.sip(glass)
		if dummy:
			dummy.tipsy.start_sip())


## --dummy: Testblob, der den Spieler anschaut, damit man Gesicht und Wackeln sieht.
func _add_dummy(xf: Transform3D) -> void:
	var blob: Blob = world.local_blob
	var d: Blob = world.spawn_blob(99, false, Transform3D(Basis(Vector3.UP, PI), xf.origin + Vector3(0.6, 0, -3.4 if Args.gas else (-2.4 if Args.drunk >= 0 else -1.7))))
	d.visual.set_name_tag("Dummy")
	d.set_meta("dummy", true)
	if Args.hat != "":
		d.set_look(Palette.blob(2), StringName(Args.hat))
	blob.look_pitch = -0.25
	# Nach kurzer Zeit einen Server in die Hände legen: zeigt Tragepose und Durchhängen
	if Net.is_host() and not Args.gas and Args.drunk < 0 and Args.sleep == "" and Args.archery + Args.curling + Args.stack == "":
		_after(1.0, func() -> void:
			blob.pick_up(world.spawn_prop(world.make_item(&"server_racklord_2u"), Transform3D(Basis(), blob.hold_point()))))


## --turnkey: Halle gemietet, Racks auf den Stellplätzen. full = alle laufen, mix = jeder Zustand einmal,
## crate = nur Kisten, unpack = eine Kiste geht nach 6 s auf und das Rack läuft an.
func _turnkey(what: String) -> void:
	var sim := Game.sim
	sim.funding.seed_done = true
	sim.ledger.cash += 5000000.0
	sim.rent_site(TurnkeyFloor.HALL)
	world.hall.door.set_open(true, true)
	var models: Array[StringName] = [&"airack_hive", &"airack_cathedral", &"airack_wafer", &"airack_colossus"]
	var last := 1 if what == "unpack" else TurnkeyFloor.spots_at(TurnkeyFloor.HALL).size()
	for i in last:
		var id := models[(i + i / 4) % 4] if what != "unpack" else &"airack_cathedral"
		var data := load("res://data/hardware/%s.tres" % id) as HardwareData
		sim.floor_racks.place(id, data.display_name, float(data.price))
		if what == "full" or what == "mix" and i > 1:
			sim.turnkey_action(i, TurnkeyFloor.UNPACK)
		if what == "full" or what == "mix" and i > 2:
			sim.turnkey_action(i, TurnkeyFloor.POWER)
	if what == "mix":
		for t in 2:
			sim.pool.gpus[TurnkeyFloor.uid_of(3) + 1 + t].failed = true
	if what == "unpack":
		_after(6.0, func() -> void: Game.command(AppCommands.turnkey(0, TurnkeyFloor.UNPACK)))
		_after(9.0, func() -> void: Game.command(AppCommands.turnkey(0, TurnkeyFloor.POWER)))


## --datacenter: Bezahlt und so weit gebaut. 1 = fertig, der Anschluss ausgebaut, Reihen in jedem Zustand:
## zwei Drittel laufen (eine mit defekten Einschüben), dahinter ausgepackte und verpackte, der Rest ist frei.
func _datacenter(built: float) -> void:
	var sim := Game.sim
	sim.funding.seed_done = true
	sim.funding.series_a_done = true
	sim.tech.done[&"liquid_cooling"] = true
	sim.ledger.cash += 20000000.0
	sim.rent_site(Datacenter.SITE)
	var s := sim.sites.get_site(Datacenter.SITE)
	if not s.rented:   # --turbine hat es vielleicht schon fertiggestellt
		s.ready_h = sim.time_h + float(s.build_h) * (1.0 - built)
	if built < 1.0:
		return
	sim.sites.rent(Datacenter.SITE)
	(s.hookup as Hookup).level = 3
	(s.grid as PowerGrid).site_kw = (s.hookup as Hookup).kw()
	var models: Array[StringName] = [&"airow_colony", &"airow_pizzeria", &"airow_superpodcast", &"airow_monolith"]
	for i in 17:
		var id := models[(i + i / 4) % 4]
		var data := load("res://data/hardware/%s.tres" % id) as HardwareData
		var spot := sim.floor_racks.place(id, data.display_name, float(data.price), Datacenter.SITE)
		if i < 14:
			sim.turnkey_action(spot, TurnkeyFloor.UNPACK)
		if i < 12:
			sim.turnkey_action(spot, TurnkeyFloor.POWER)
	for t in 2:
		sim.pool.gpus[TurnkeyFloor.uid_of(int(TurnkeyFloor.spots_at(Datacenter.SITE)[4])) + 1 + t].failed = true


## --train: Das erste Modell trainiert schon und steht bei diesem Anteil; bei 1 ist es fertig und das Zeugnis erscheint.
func _train() -> void:
	var sim := Game.sim
	if sim.training == null:
		sim.start_training(&"v0_mini")
	sim.rush_training(Args.train)


## --laptop [app] und --scroll: GaragOS am nächsten Laptop sofort öffnen (zum Prüfen und für Screenshots).
func _open_laptop() -> void:
	if world.local_blob == null:
		return
	var laptop := Laptop.nearest(world.get_tree(), world.local_blob.global_position)
	if laptop == null:
		return
	laptop.open(world.local_blob, StringName(Args.laptop) if Args.laptop != "1" else &"")
	if Args.scroll > 0:
		_after(0.8, func() -> void: laptop.os.scroll_to(Args.scroll))


## --store: in einen begehbaren Laden stellen; carry und gate haben schon unbezahlte Ware in den Händen.
func _in_the_store() -> void:
	var want := Args.store.split(":")
	var id: Variant = StoreShelf.PLACES.find_key(StringName(want[0]))
	var s: Store = world.stores.stores.get(id if id != null else StringName(want[0]))
	if s == null:
		push_warning("--store %s: unbekannt" % Args.store)
		return
	var mode := want[1] if want.size() > 1 else "door"
	var bay := s.bays[mini(int(want[2]) if want.size() > 2 else 0, s.bays.size() - 1)]
	var at := Vector3(0, 0, -1.0)
	var to := Vector3(0, 1.2, s.plan.back)
	match mode:
		"shelf", "carry":
			at = bay.position + bay.basis.z * (float(bay.plan.z1) + 1.15)
			to = bay.position + Vector3.UP * 0.9
		"till":
			at = s.till.position + s.till.basis.z * 1.3
			to = s.till.position + Vector3.UP * 1.0
		"street":
			at = Vector3(1.2, 0, 7.0)
			to = Vector3(0, 1.8, 0)
	var blob: Blob = world.local_blob
	var from := s.to_global(at + Vector3.UP * (StorePlan.FLOOR + 0.02))
	var dir := s.to_global(to) - from - Vector3.UP * Blob.EYE_HEIGHT
	blob.global_position = from
	blob.look_yaw = atan2(-dir.x, -dir.z)
	blob.look_pitch = atan2(dir.y, Vector2(dir.x, dir.z).length())
	blob.reset_physics_interpolation()
	if mode in ["carry", "gate"]:
		_after(1.0, func() -> void: world.stores.take(s.id, bay.item))


## --bar: in die Bar stellen; am Tresen bestellen oder einen Bot Dart spielen lassen.
func _in_the_bar() -> void:
	var blob: Blob = world.local_blob
	var at := Vector4(2.2, 0.9, -1.0, 6.0)                   # x und z, dann der Punkt, auf den man schaut
	match Args.bar:
		"beer":
			at = Vector4(3.85, 7.05, 3.85, 8.6)
		"pool":
			at = Vector4(Bar.POOL.origin.x + 1.0, 6.0, Bar.POOL.origin.x, Bar.POOL.origin.z)
	var from: Vector3 = world.bar.to_global(Vector3(at.x, Bar.FLOOR_Y + 0.02, at.y))
	var to: Vector3 = world.bar.to_global(Vector3(at.z, 0.0, at.w)) - from
	blob.global_position = from
	blob.look_yaw = atan2(-to.x, -to.z)
	blob.look_pitch = -0.12
	blob.reset_physics_interpolation()
	if Args.bar == "beer":
		_after(1.0, func() -> void: world.fun.order_drink(BarTab.MENU[0]))
	elif Args.bar in ["darts", "aim"]:
		var bot := DartBot.new(world)
		bot.skill = 0.8
		bot.hold = Args.bar == "aim"
		world.add_child(bot)
		bot.go()
		world.darts.ask(&"join")
		world.darts.ask(&"start")


## --whiteboard: ans Board stellen und je nach Wunsch malen, wischen, alles löschen oder nur schauen.
## Mit --spawn bleiben hall und full bei der Kamera, die man gewählt hat.
func _at_the_board() -> void:
	var boards: BoardSync = world.boards
	var what := Args.whiteboard
	var b := boards.boards[0]
	if what == "hall":
		b = boards.boards[1]
		(world.hall.find_child("Einrichtung", true, false) as HallDecor)._apply(HallPlan.Stage.TEAM)
	if what == "full":
		if boards._decides():
			boards.apply_state({"list": [{"key": String(b.key), "ink": BoardBot.crowded(tr).to_text()}]})
		world.hud.visible = false
	if Args.spawn.x != INF and what in ["full", "hall"]:
		return
	var bot := BoardBot.new(world)
	world.add_child(bot)
	bot.go(b)
	var middle := Vector2(BoardLog.SIZE) * 0.5
	if Args.is_headless() and Net.is_host():
		# Ohne Fenster malt der Host für einen Gast: warten, bis der zusieht
		while Net.players.size() < 2:
			await world.get_tree().process_frame
		await world.get_tree().create_timer(4.0).timeout
	match what:
		"tray":
			bot.look(Vector2(1020, 1990))
			bot._aim(b.to_global(Vector3(-0.25, -0.545, 0.05)))
		"full":
			bot.go(b, 0.0, 1.5)
			bot.look(middle + Vector2(0, 60))
		"hold":
			await bot.grab(BoardScript.RED)
			bot._aim(b.to_global(Vector3(-1.6, -0.2, 0.4)))
		"wipe", "clear":
			await bot.grab(BoardLog.WIPE)
			if what == "clear":
				await bot.wipe_everything()
				return
			bot.speed = 1.4
			bot.hold_last = true
			await bot.draw([PackedVector2Array([Vector2(140, 260), Vector2(1500, 300), Vector2(180, 480), Vector2(1560, 560), Vector2(200, 740), Vector2(1540, 820), Vector2(260, 960), Vector2(1200, 1010)])])
		_:
			await bot.grab(BoardScript.BLUE)
			bot.speed = 1.1
			bot.hold_last = true
			await bot.draw(BoardBot.lines_of(BoardBot.sketch(Vector2(1540, 1420), 0.85) if what != "hall" else BoardBot.sketch(Vector2(2060, 940))))
