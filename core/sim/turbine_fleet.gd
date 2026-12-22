class_name TurbineFleet
extends RefCounted
## Die Gasturbinen der Firma: mieten, kaufen, zurückgeben, anschließen, tanken, dazu ihr Beitrag zum
## Anschluss des Rechenzentrums und ihr Lärm. Nur statische Regeln; der Zustand steckt in den
## TurbineSource-Einträgen von sim.sources, damit Spielstand und Gäste ihn von selbst bekommen.
##
## Geld in Geschäftszeit wie überall: Ein Spieltag ist ein Monat, die Spielstunde zählt 30-fach.

const KIND := &"turbine"
const SITE := TurnkeyFloor.DATACENTER
const MAX := 4
const RENT_DAY := 90000.0              ## € je Spieltag
const BUY := 900000.0
const SELL_SHARE := 0.4                ## Anteil des Kaufpreises, den eine gebrauchte bringt
const FUEL_KWH := 0.75                 ## € Sprit je kWh Strom bei Volllast (das Netz nimmt um 0,30)
const FILL_S := 14.0                   ## Sekunden an der Zapfpistole von leer bis voll
const NOISE := 25.0                    ## Lärm bei Volllast (Einheiten von Footprint, Kühlanlage auf dem Dach: 2)
const NOISE_IDLE := 0.55               ## Anteil davon im Leerlauf

const RENT := &"rent"
const PURCHASE := &"buy"
const GIVE_BACK := &"give_back"
const ON := &"on"
const OFF := &"off"
const ACTIONS: Array[StringName] = [RENT, PURCHASE, GIVE_BACK, ON, OFF]


static func all(sources: SourceRoster) -> Array[TurbineSource]:
	var out: Array[TurbineSource] = []
	for s in sources.sources:
		if s is TurbineSource:
			out.append(s)
	return out


static func by_id(sources: SourceRoster, id: StringName) -> TurbineSource:
	return sources.by_id(id) as TurbineSource


## Preis einer ganzen Tankfüllung in €
static func tank_price() -> float:
	return TurbineSource.KW * TurbineSource.TANK_H * GameSim.ECON_SCALE * FUEL_KWH


# --- Laptop --------------------------------------------------------------------------------------

## Leer, wenn man noch eine bekommt; sonst der Grund (englisch, für tr()).
static func order_problem(sim: GameSim) -> String:
	if not sim.sites.is_rented(SITE) and not sim.sites.is_building(SITE):
		return "Turbines are for the data center. Build it first"
	if all(sim.sources).size() >= MAX:
		return "The county allows four turbines, not five"
	return ""


## Befehl aus der App. Ergebnis wie bei GameSim: {"ok", "reason"}
static func command(sim: GameSim, what: StringName, id: StringName) -> Dictionary:
	if what in [RENT, PURCHASE]:
		return _order(sim, what == PURCHASE)
	var t := by_id(sim.sources, id)
	if t == null:
		return _no("No such turbine")
	match what:
		ON, OFF:
			t.enabled = what == ON
			lift_limits(sim.sites, sim.sources)
			sim._emit({"type": &"turbine_switched", "id": id, "name": t.title, "on": t.enabled})
			return {"ok": true}
		GIVE_BACK:
			if t.towed:
				return _no("Unhitch it from the van first")
			if t.socket >= 0:
				return _no("Unplug it first")
			sim.sources.remove(id)
			var back := roundf(BUY * SELL_SHARE) if t.owned else 0.0
			sim.ledger.book(back, &"bau", "Sold: %s" % t.title, sim.time_h)
			sim._emit({"type": &"turbine_returned", "id": id, "name": t.title, "owned": t.owned, "amount": back})
			return {"ok": true}
	return _no("Unknown command")


static func _order(sim: GameSim, buy: bool) -> Dictionary:
	var problem := order_problem(sim)
	if problem != "":
		return _no(problem)
	# Der erste Miettag ist sofort fällig, damit niemand sie nur zum Spaß bestellt
	if not sim.ledger.spend(BUY if buy else RENT_DAY, &"bau", "Gas turbine, bought" if buy else "Gas turbine, first day", sim.time_h):
		return _no("Not enough money")
	var n := 1
	while sim.sources.by_id(StringName("turbine_%d" % n)) != null:
		n += 1
	var t := add(sim, n, buy)
	sim._emit({"type": &"turbine_ordered", "id": t.id, "name": t.title, "owned": buy})
	return {"ok": true, "id": t.id}


## Stellt eine Turbine ohne Bezahlung hin (Bestellung, Startargumente, Tests).
static func add(sim: GameSim, n: int, buy := false) -> TurbineSource:
	var t := SourceRoster.make(KIND) as TurbineSource
	t.id = StringName("turbine_%d" % n)
	t.title = "Gas turbine %d" % n
	t.owned = buy
	t.rent_h = 0.0 if buy else RENT_DAY / SiteRoster.HOURS_PER_MONTH
	sim.sources.add(t)
	return t


static func _no(reason: String) -> Dictionary:
	return {"ok": false, "reason": reason}


# --- Handgriffe in der Welt (Host) ------------------------------------------------------------------

## Kabel steckt (socket 0–3) oder ist ab (−1). Zwei Turbinen teilen sich keinen Steckplatz.
static func plug(sim: GameSim, id: StringName, socket: int) -> bool:
	var t := by_id(sim.sources, id)
	if t == null or socket >= MAX or socket == t.socket:
		return false
	if socket >= 0 and (t.towed or not sim.sites.is_rented(SITE) or taken(sim.sources).has(socket)):
		return false
	t.socket = socket
	lift_limits(sim.sites, sim.sources)
	if socket >= 0:
		sim._emit({"type": &"turbine_plugged", "id": id, "name": t.title, "fuel": t.fuel, "kw": TurbineSource.KW})
	return true


static func taken(sources: SourceRoster) -> Array[int]:
	var out: Array[int] = []
	for t in all(sources):
		if t.socket >= 0:
			out.append(t.socket)
	return out


## Tankt share Tankfüllungen und bezahlt sie sofort. Gibt zurück, wie viel hineinging.
static func fill(sim: GameSim, id: StringName, share: float) -> float:
	var t := by_id(sim.sources, id)
	if t == null:
		return 0.0
	var into := minf(share, 1.0 - t.fuel)
	if into <= 0.0 or not sim.ledger.spend(into * tank_price(), &"strom", "Turbine fuel", sim.time_h):
		return 0.0
	t.fuel = minf(t.fuel + into, 1.0)
	if t.fuel > TurbineSource.LOW:
		t.warned = 0
	return into


# --- Takt --------------------------------------------------------------------------------------------

## Was die Turbinen dem Anschluss dieses Standorts hinzufügen (kW)
static func extra_kw(sources: SourceRoster, site: StringName) -> float:
	var kw := 0.0
	if site == SITE:
		for t in all(sources):
			kw += t.ready_kw()
	return kw


## Vor den Sicherungen: Anschluss des Rechenzentrums = Netz + angeschlossene Turbinen.
static func lift_limits(sites: SiteRoster, sources: SourceRoster) -> void:
	var s := sites.get_site(SITE)
	if not s.is_empty() and (s.hookup as Hookup).exists():
		(s.grid as PowerGrid).site_kw = (s.hookup as Hookup).kw() + extra_kw(sources, SITE)


## Anteil je laufender Turbine an dem, was der Netzanschluss nicht schafft (kW)
static func share(sites: SiteRoster, sources: SourceRoster) -> float:
	var s := sites.get_site(SITE)
	var n := all(sources).filter(func(t: TurbineSource) -> bool: return t.ready_kw() > 0.0).size()
	if s.is_empty() or n == 0:
		return 0.0
	return maxf((s.grid as PowerGrid).total_kw - (s.hookup as Hookup).kw(), 0.0) / n


## Lärm am Standort (Einheiten von Footprint)
static func noise(sources: SourceRoster, site: StringName) -> float:
	var sum := 0.0
	if site == SITE:
		for t in all(sources):
			if t.is_running():
				sum += NOISE * lerpf(NOISE_IDLE, 1.0, t.load_share())
	return sum


## Nach den Quellen: warnt rechtzeitig vor dem leeren Tank.
static func watch(sim: GameSim) -> void:
	for t in all(sim.sources):
		var level := 0 if t.fuel > TurbineSource.LOW else (1 if t.fuel > TurbineSource.RESERVE else 2)
		if t.state == TurbineSource.DRY:
			level = 3
		if t.socket < 0 or level <= t.warned:
			continue
		t.warned = level
		if level == 3:
			sim._emit({"type": &"turbine_dry", "id": t.id, "name": t.title})
		else:
			sim._emit({"type": &"turbine_low", "id": t.id, "name": t.title, "fuel": t.fuel, "hours": t.hours_left()})
