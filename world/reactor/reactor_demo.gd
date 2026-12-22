class_name ReactorDemo
extends RefCounted
## Startargument --reactor [stand]: Das Kraftwerk gehört der Firma und hat den gewünschten Stand, der
## eigene Blob steht dort, wo es etwas zu sehen gibt. Zum Prüfen, für Bilder und den Netzwerktest.
##   sale, ruin, building, fault, running   am Aushang neben dem Tor bzw. am Pult
##   idle                                   am Pult, Reaktor bereit
##   start (Standard)                       am Pult, das Hochfahren beginnt sofort
##   valve                                  am Ventil, ein Bot führt das Pult
##   sync                                   am Pult kurz vor dem Umlegen der Schalter

const GATE: Array[String] = ["sale", "ruin", "building"]


## Host: Simulation auf den gewünschten Stand bringen
static func prepare(what: String) -> void:
	var sim := Game.sim
	if sim == null:
		return
	sim.ledger.cash = maxf(sim.ledger.cash, 20000000.0)
	sim.sites.rent(PlantDeal.data().unlock_site)
	if what == "sale" or PlantDeal.plant(sim) != null:
		return
	sim.sources.add(SourceRoster.make(PlantSource.KIND))
	var p := PlantDeal.plant(sim)
	p.state = PlantSource.IDLE
	match what:
		"ruin":
			p.state = PlantSource.RUIN
		"building":
			p.state = PlantSource.RUIN
			p.restore(sim.time_h - p.data.build_h * 0.55)
		"running":
			p.go_online(128.0, 2)
		"fault":
			p.trip(sim.time_h)


## Eigener Blob ist da: hinstellen und, wenn gewünscht, loslegen.
static func begin(world: Node, what: String) -> void:
	var r: ReactorSync = world.reactor
	var tree := world.get_tree()
	if Args.reactor_bot >= 0.0:
		r.start_bot(Args.reactor_bot)
	if what == "":
		return
	await tree.create_timer(0.6).timeout
	if what in GATE:
		_at_the_gate(world, r)
		return
	var guest := not r.decides()
	var valve := 1 + me_slot() % StartupLogic.VALVES if guest else 3
	if guest or what == "valve":
		r.go_to(valve)
	else:
		r.go_to(StartupLogic.DESK)
	if guest or what in ["idle", "running", "fault"]:
		return
	await tree.create_timer(0.4).timeout
	if what == "valve":
		r.start_with_crew(valve)
		return
	r.ask_seat(StartupLogic.DESK)
	if what == "sync":
		var l := r.logic
		l.stage = StartupLogic.STAGES - 1
		l.phase = StartupLogic.Phase.SYNC
		l.power = 0.92
		l.rods = 0.92
		l.vent = 0.62
		l.pressure = 0.55


static func me_slot() -> int:
	return int((Net.players.get(Net.my_id(), {}) as Dictionary).get("color", 0))


static func _at_the_gate(world: Node, r: ReactorSync) -> void:
	var b: Blob = world.local_blob
	var xf := r.notice.global_transform
	b.velocity = Vector3.ZERO
	b.global_position = xf.origin + xf.basis.z * 1.9
	b.look_yaw = xf.basis.get_euler().y
	b.look_pitch = -0.02
	b.reset_physics_interpolation()
	if Args.reactor_crew < 0:
		return
	await world.get_tree().create_timer(1.6).timeout
	r.open_card(b)
