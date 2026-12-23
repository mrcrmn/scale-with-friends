class_name PlantDeal
extends RefCounted
## Kaufen, restaurieren, ans Netz bringen und abschalten: verbindet das Kraftwerk (PlantSource) mit Geld,
## Ereignissen und Regeln der Firma. Läuft nur auf dem Host; Mitspieler schicken den Befehl PLANT.

const BUY := &"buy"
const RESTORE := &"restore"
const STOP := &"stop"
const ACTIONS: Array[StringName] = [BUY, RESTORE, STOP]
## Merker in GameSim._unlocked: Das Angebot der Stadt ist schon verschickt
const OFFER := &"plant_offer"

static var _data: PlantData      ## festgehalten: load() läse die Datei sonst bei jedem Rechenschritt neu


static func data() -> PlantData:
	if _data == null:
		_data = load(PlantSource.DATA)
	return _data


## Das gekaufte Kraftwerk oder null
static func plant(sim: GameSim) -> PlantSource:
	return sim.sources.by_id(PlantSource.ID) as PlantSource


## Steht das Werk zum Verkauf?
static func unlocked(sim: GameSim) -> bool:
	return sim.sites.is_rented(data().unlock_site)


static func act(sim: GameSim, what: StringName) -> Dictionary:
	match what:
		BUY:
			return _buy(sim)
		RESTORE:
			return _restore(sim)
		STOP:
			return _stop(sim)
	return sim._fail("Unknown command")


static func _buy(sim: GameSim) -> Dictionary:
	var d := data()
	if plant(sim) != null:
		return sim._fail("You already own the plant")
	if not unlocked(sim):
		return sim._fail("The town only sells to someone with a data center")
	if not sim.ledger.spend(d.price, &"bau", "Purchase: %s" % d.display_name, sim.time_h):
		return sim._fail("Not enough money")
	sim.sources.add(SourceRoster.make(PlantSource.KIND))
	sim._emit({"type": &"plant_bought", "name": d.display_name, "cost": d.price})
	return {"ok": true}


static func _restore(sim: GameSim) -> Dictionary:
	var p := plant(sim)
	if p == null:
		return sim._fail("You don't own the plant")
	if p.state != PlantSource.RUIN:
		return sim._fail("The plant is already restored")
	if not sim.ledger.spend(p.data.restore_cost, &"bau", "Restoration: %s" % p.title, sim.time_h):
		return sim._fail("Not enough money")
	p.restore(sim.time_h)
	sim._emit({"type": &"plant_building", "name": p.title, "cost": p.data.restore_cost, "hours": p.data.build_h})
	return {"ok": true}


static func _stop(sim: GameSim) -> Dictionary:
	var p := plant(sim)
	if p == null or not p.stop():
		return sim._fail("The reactor isn't running")
	sim._emit({"type": &"plant_stopped", "name": p.title})
	return {"ok": true}


## Darf der Reaktor jetzt angefahren werden? Leer = ja, sonst der Grund.
static func start_problem(state: StringName) -> String:
	match state:
		&"", PlantSource.RUIN:
			return "The reactor is a ruin. Restore it first"
		PlantSource.BUILDING:
			return "Still under construction"
		PlantSource.FAULT:
			return "The reactor is still cooling down"
		PlantSource.RUNNING:
			return "The reactor is already running"
	return ""


## Hochfahren gelungen: ab jetzt 10 MW. Beim ersten Mal zahlt die Stadt eine Prämie.
static func online(sim: GameSim, seconds: float, rating: int, crew: int) -> bool:
	var p := plant(sim)
	if p == null or not p.go_online(seconds, rating):
		return false
	var first := p.starts == 1
	var grant := p.data.first_grant if first else 0.0
	if grant > 0.0:
		sim.ledger.book(grant, &"finanzierung", "Clean power grant", sim.time_h)
	sim._emit({"type": &"plant_online", "name": p.title, "kw": p.capacity_kw(), "seconds": seconds,
		"stars": clampi(rating, 1, 3), "crew": crew, "first": first, "grant": grant})
	return true


## Hochfahren verpatzt: Notabschaltung. reason ist ein kurzer englischer Grund.
static func scram(sim: GameSim, reason: String) -> bool:
	var p := plant(sim)
	if p == null or not p.trip(sim.time_h):
		return false
	sim._emit({"type": &"plant_scram", "name": p.title, "reason": reason, "hours": p.data.trip_pause_h, "trips": p.trips})
	return true


## Nach jedem Schritt der Quellen: meldet, was im Kraftwerk von selbst fertig wurde.
static func watch(sim: GameSim) -> void:
	var p := plant(sim)
	if p == null:
		if not sim._unlocked.has(OFFER) and unlocked(sim):
			sim._unlocked[OFFER] = true
			var d := data()
			sim._emit({"type": &"plant_offer", "name": d.display_name, "price": d.price, "kw": d.capacity_kw})
		return
	for e in p.news:
		sim._emit(e)
	p.news.clear()


## Stand für App, Aushang am Tor und Welt; auch auf Rechnern, die nur den Spiegel haben.
static func public(sim: GameSim) -> Dictionary:
	var d := data()
	var p := plant(sim)
	var out := {"owned": p != null, "unlocked": unlocked(sim), "price": d.price, "restore_cost": d.restore_cost,
		"build_h": d.build_h, "capacity_kw": d.capacity_kw, "cost_day": d.cost_h * GameSim.ECON_SCALE * 24.0,
		"pause_h": d.trip_pause_h, "name": d.display_name, "state": &"", "time_h": sim.time_h, "cash": sim.ledger.available()}
	if p != null:
		out.merge(p.public(), true)
	return out
