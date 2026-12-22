class_name GridDemo
extends RefCounted
## Startargument --grid: Engpass und Überlast ansehen, ohne erst ein Rechenzentrum aufzubauen.
##   tight     Lichter flackern (Zustand bleibt festgehalten)
##   overload  das erste Viertel ist dunkel, die Nachbarn protestieren
##   dc        fertiges Rechenzentrum mit zwölf laufenden Reihen, das Netz rechnet echt
##   both      dc und überlastet

const MODES: Array[String] = ["tight", "overload", "dc", "both"]
const ROW := &"airow_pizzeria"
const ROWS := 12
const HOOKUP_LEVEL := 2


static func start(sim: GameSim, what: String) -> void:
	if what == "dc" or what == "both":
		_data_center(sim)
	if what == "tight":
		sim.valley.force(ValleyGrid.TIGHT)
	elif what == "overload" or what == "both":
		sim.valley.force(ValleyGrid.OVERLOAD)
	sim.step(0.1)


static func _data_center(sim: GameSim) -> void:
	var dc := TurnkeyFloor.DATACENTER
	sim.funding.seed_done = true
	sim.funding.series_a_done = true
	sim.ledger.cash += 8.0e6
	sim._open_site(dc)
	var s := sim.sites.get_site(dc)
	(s.hookup as Hookup).load_dict({"level": HOOKUP_LEVEL})
	(s.grid as PowerGrid).site_kw = (s.hookup as Hookup).kw()
	var data := load("res://data/hardware/%s.tres" % ROW) as HardwareData
	var spots := TurnkeyFloor.spots_at(dc)
	for i in mini(ROWS, spots.size()):
		sim.floor_racks.place(ROW, data.display_name, float(data.price), dc)
		sim.turnkey_action(spots[i], TurnkeyFloor.UNPACK)
		sim.turnkey_action(spots[i], TurnkeyFloor.POWER)
	sim.set_allocation(0.0, 0.0, 1.0)
