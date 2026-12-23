class_name RenewablesDemo
extends RefCounted
## Startargument --renewables: Solarfeld, Windkamm und Batterien ansehen, ohne erst eine Series A zu verdienen.
##   bought  gerade gekauft: zwei alte Reihen voller Sand, ein Windrad gepachtet, Bremse noch fest
##   site    Baustelle: vier Reihen, drei bestellt (eine halb fertig), ein Container steht, einer kommt
##   run     alles in Betrieb: zwölf Reihen, fünf Räder, vier Container
## Mit --datacenter 1 stehen bei site und run auch Container am Rechenzentrum.
##   wipe    wie bought, dazu ein Bot, der mit dem Wischer an der Reihe entlangläuft
## Mit --grid dc gibt es dazu jemanden, der den Strom verbraucht.

const MODES: Array[String] = ["bought", "site", "run", "wipe"]


static func start(sim: GameSim, what: String) -> void:
	sim.funding.seed_done = true
	sim.funding.series_a_done = true
	sim.ledger.cash = maxf(sim.ledger.cash, 2.0e6)
	match what:
		"site":
			var s := Renewables.open_field(sim, 4)
			s.queue = 3
			s.progress = 0.72
			_dust(s, 0.35)
			_turbines(sim, 3, 2)
			_batteries(sim, 1, 0.5).queue = 1
			if Renewables.has_datacenter(sim):
				_batteries(sim, 1, 0.5, Renewables.BATTERY_DC).queue = 1
		"run":
			var s := Renewables.open_field(sim, RenewablesData.current().rows)
			s.queue = 0
			s.progress = 0.0
			_dust(s, 0.12)
			_turbines(sim, 5, 5)
			_batteries(sim, 4, 0.68).queue = 0
			if Renewables.has_datacenter(sim):
				_batteries(sim, 3, 0.45, Renewables.BATTERY_DC).queue = 0
		_:
			if not MODES.has(what):
				push_warning("--renewables %s: unbekannt" % what)
			Renewables.open_field(sim, RenewablesData.current().old_rows)
			_turbines(sim, 1, 0)
	sim.step(0.02)


static func _dust(s: SolarSource, mean: float) -> void:
	for i in s.dust.size():
		s.dust[i] = clampf(mean * (0.4 + 1.2 * fposmod(i * 0.618, 1.0)), 0.0, 1.0)


static func _turbines(sim: GameSim, leased: int, free: int) -> void:
	var w := Renewables.ensure(sim.sources, Renewables.WIND) as WindSource
	for i in leased:
		w.leased[i] = true
		w.locked[i] = i >= free


static func _batteries(sim: GameSim, units: int, level: float, place := Renewables.BATTERY) -> BatterySource:
	var b := Renewables.ensure(sim.sources, place) as BatterySource
	b.units = units
	b.charge = b.size_kwh() * level
	return b


## Bot: Wischer in die Hand, vor die erste Reihe stellen und schrubbend nach Osten gehen
static func wipe_along(park: RenewablesWorld) -> void:
	var blob: Blob = park.world.local_blob
	blob.inventory.add(park.world.make_item(MopHand.ITEM))
	park.hand.select_mop()
	var bot := WipeBot.new(park)
	park.add_child(bot)


class WipeBot extends Node:
	const PACE := 3.2            ## m/s
	var park: RenewablesWorld
	var x := 0.0

	func _init(p: RenewablesWorld) -> void:
		park = p
		process_priority = -1    # vor dem Blob, damit Blick und Hand zum selben Bild gehören

	func _ready() -> void:
		x = park.plan.table(0, 0).x - 2.0

	func _process(delta: float) -> void:
		var blob: Blob = park.world.local_blob
		x = minf(x + PACE * delta, park.plan.row_span().y - 1.0)
		blob.global_position = Vector3(x, park.plan.y + 0.05, park.plan.row_z(0) + 2.35)
		blob.velocity = Vector3.ZERO
		blob.look_yaw = -0.22
		blob.look_pitch = -0.02
		park.hand.bot_use = true
