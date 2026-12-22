class_name TurbineDemo
extends RefCounted
## --turbine <was>: bringt die Gasturbinen in eine Lage zum Ansehen (Host/offline).
## yard = gemietet, der Van steht davor · towed = am Haken auf der Mill Road · pad = auf Platz 1, Kabel aufgerollt
## cable = Kabel in der Hand · fuel = es wird getankt · run = alle vier laufen, die letzte ist fast leer

const MODES: Array[String] = ["yard", "towed", "pad", "cable", "fuel", "run"]


## Sobald die Welt steht, vor dem ersten Abgleich von TurbineSync.
static func set_up(world: Node, what: String) -> void:
	if what not in MODES:
		push_warning("--turbine %s: unbekannt (%s)" % [what, ", ".join(MODES)])
		return
	var sim := Game.sim
	sim.funding.seed_done = true
	sim.funding.series_a_done = true
	sim.ledger.cash += 20000000.0
	_open_house(sim)
	var ground: Callable = world.turbines.ground
	for n in (TurbineFleet.MAX if what == "run" else 1):
		var t := TurbineFleet.by_id(sim.sources, StringName("turbine_%d" % (n + 1)))
		if t == null:
			t = TurbineFleet.add(sim, n + 1)
		if what == "yard":
			world.van.place(_before(TurbinePlan.bay(n, ground), 2.6))
		elif what == "towed":
			var road := VanRescue.spot(world.valley.roads, Transform3D(Basis(), Vector3(-422.0, world.valley.height(-422.0, -50.0), -50.0)), func(_x: Transform3D) -> bool: return true)
			world.van.place(road)
			t.towed = true
			t.at = TurbineSource.pack_pose(_behind(road))
		else:
			t.at = TurbineSource.pack_pose(TurbinePlan.pad(n))
			t.fuel = 0.35 if what == "fuel" else 0.85
			if what != "pad" and what != "cable":
				TurbineFleet.plug(sim, t.id, n)
			if n == 3:
				t.fuel = 0.12
			t.run_h = 24.0 * (3 + n * 9)
	if what == "run":
		_fill_house(sim)
	if what == "cable":
		world.get_tree().create_timer(1.5).timeout.connect(func() -> void: world.turbines.request_grab(world.turbines.unit_of(1).line))
	if what == "fuel":
		world.get_tree().create_timer(1.5).timeout.connect(func() -> void:
			world.turbines.request_grab(world.turbines.station.line)
			world.get_tree().create_timer(0.6).timeout.connect(func() -> void: world.turbines.request_fuel(world.turbines.unit_of(1))))


## So viele Reihen, dass der Netzanschluss nicht reicht und die Turbinen ziehen müssen.
static func _fill_house(sim: GameSim) -> void:
	var id := &"airow_monolith"
	var data := load("res://data/hardware/%s.tres" % id) as HardwareData
	sim.set_allocation(0.0, 0.0, 0.0, 1.0)         # ohne Modell rechnen sie sonst nichts und ziehen kaum Strom
	for i in 12:
		if data == null or sim.floor_racks.free_spots(0, TurbineFleet.SITE) <= 0:
			return
		var spot := sim.floor_racks.place(id, data.display_name, float(data.price), TurbineFleet.SITE)
		sim.turnkey_action(spot, TurnkeyFloor.UNPACK)
		sim.turnkey_action(spot, TurnkeyFloor.POWER)


## Rechenzentrum fertig, wie nach dem Bau.
static func _open_house(sim: GameSim) -> void:
	var s := sim.sites.get_site(TurbineFleet.SITE)
	if s.is_empty() or sim.sites.is_rented(TurbineFleet.SITE):
		return
	sim.rent_site(TurbineFleet.SITE)
	s["ready_h"] = sim.time_h
	sim.sites.rent(TurbineFleet.SITE)


## Der Van steht so weit vor der Deichsel, dass man nur noch zurückstoßen muss.
static func _before(trailer: Transform3D, gap: float) -> Transform3D:
	return Transform3D(trailer.basis, trailer * (Trailer.HITCH - Trailer.BALL + Vector3(0, 0.15, -gap)))


static func _behind(van: Transform3D) -> Transform3D:
	return Transform3D(van.basis, van * (Trailer.BALL - Trailer.HITCH))
