class_name Renewables
extends RefCounted
## Sonne, Wind und Batterien: kaufen, pachten, bestellen, putzen, Bremse lösen. Nur statische Regeln; der
## Zustand steckt in den Quellen SolarSource, WindSource und BatterySource in sim.sources, damit Spielstand
## und Gäste ihn von selbst bekommen. Gibt es eine Quelle nicht, ist der Ort verlassen.

const SOLAR := &"solar"
const WIND := &"wind"
const BATTERY := &"battery"
const BATTERY_DC := &"battery_dc"        ## Batterien am Rechenzentrum
## Orte für Batterie-Container; ADD_BATTERY und GRID_CHARGE nennen den Platz in dieser Liste
const BATTERIES: Array[StringName] = [BATTERY, BATTERY_DC]

const BUY_FIELD := &"buy_field"
const ADD_ROWS := &"add_rows"            ## n = Anzahl
const LEASE := &"lease"                  ## n = Rad 0–4
const END_LEASE := &"end_lease"
const ADD_BATTERY := &"add_battery"      ## n = Ort aus BATTERIES
const GRID_CHARGE := &"grid_charge"      ## n = Ort · 2 + 1: laden nachts auch aus dem Netz, ohne die 1 nicht
const ACTIONS: Array[StringName] = [BUY_FIELD, ADD_ROWS, LEASE, END_LEASE, ADD_BATTERY, GRID_CHARGE]

const DUSTY := 0.7                       ## ab diesem mittleren Staub meldet sich das Telefon …
const CLEAN := 0.4                       ## … und darunter darf es das später wieder


static func solar(sources: SourceRoster) -> SolarSource:
	return sources.by_id(SOLAR) as SolarSource


static func wind(sources: SourceRoster) -> WindSource:
	return sources.by_id(WIND) as WindSource


## Batterien an einem Ort aus BATTERIES, null = noch keine
static func battery(sources: SourceRoster, place := BATTERY) -> BatterySource:
	return sources.by_id(place) as BatterySource


## Steht das Rechenzentrum? Erst dann gibt es dort Stellplätze.
static func has_datacenter(sim: GameSim) -> bool:
	return sim.sites.is_rented(TurnkeyFloor.DATACENTER)


## Vorhandene Quelle dieser Art, sonst eine neue
static func ensure(sources: SourceRoster, kind: StringName) -> PowerSource:
	if sources.by_id(kind) == null:
		sources.add(SourceRoster.make(kind))
	return sources.by_id(kind)


static func unlocked(sim: GameSim) -> bool:
	return sim.funding.series_a_done or [SOLAR, WIND, BATTERY, BATTERY_DC].any(func(id: StringName) -> bool: return sim.sources.by_id(id) != null)


## Für Laptop und Telefon, was nicht schon in stats().sources steht
static func public(sim: GameSim) -> Dictionary:
	return {"unlocked": unlocked(sim), "sun": snappedf(sim.sun_share(), 0.01), "wind": snappedf(sim.wind_share(), 0.01),
		"datacenter": has_datacenter(sim)}


# --- Laptop --------------------------------------------------------------------------------------

## Befehl aus der App. Ergebnis wie bei GameSim: {"ok", "reason"}
static func command(sim: GameSim, what: StringName, n: int) -> Dictionary:
	if not unlocked(sim):
		return _no("Investors want to see a Series A first")
	match what:
		BUY_FIELD:
			return _buy_field(sim)
		ADD_ROWS:
			return _add_rows(sim, n)
		LEASE:
			return _lease(sim, n)
		END_LEASE:
			return _end_lease(sim, n)
		ADD_BATTERY:
			return _add_battery(sim, n)
		GRID_CHARGE:
			var b := battery(sim.sources, BATTERIES[n >> 1]) if n >= 0 and n >> 1 < BATTERIES.size() else null
			if b == null:
				return _no("No batteries yet")
			b.grid_charge = n & 1 == 1
			return {"ok": true}
	return _no("Unknown command")


## Die alten Reihen laufen noch, sind aber völlig verdreckt: Es gibt sofort etwas zu putzen.
static func _buy_field(sim: GameSim) -> Dictionary:
	if solar(sim.sources) != null:
		return _no("The field is already yours")
	var d := RenewablesData.current()
	if not sim.ledger.spend(d.field_price, &"bau", "Solar field", sim.time_h):
		return _no("Not enough money")
	open_field(sim, d.old_rows)
	sim._emit({"type": &"green_field_bought", "rows": d.old_rows, "name": "Sunk Cost Solar"})
	return {"ok": true}


## Solarfeld ohne Bezahlung übernehmen (Kauf, Startargumente, Tests)
static func open_field(sim: GameSim, rows: int) -> SolarSource:
	var s := ensure(sim.sources, SOLAR) as SolarSource
	s.rows = clampi(rows, 0, s.data.rows)
	for i in s.data.old_rows * s.data.tables:
		s.dust[i] = 0.9
	return s


static func _add_rows(sim: GameSim, n: int) -> Dictionary:
	var s := solar(sim.sources)
	if s == null:
		return _no("Buy the solar field first")
	var count := clampi(n, 1, s.data.rows)
	if s.rows + s.queue + count > s.data.rows:
		return _no("The field is full")
	if not sim.ledger.spend(s.data.row_price * count, &"bau", "Solar panels", sim.time_h):
		return _no("Not enough money")
	s.queue += count
	sim._emit({"type": &"green_rows_ordered", "count": count, "hours": s.data.row_hours * count})
	return {"ok": true}


static func _lease(sim: GameSim, i: int) -> Dictionary:
	var d := RenewablesData.current()
	if i < 0 or i >= d.turbines:
		return _no("No such turbine")
	var w := wind(sim.sources)
	if w != null and w.leased[i]:
		return _no("Already leased")
	if not sim.ledger.spend(d.lease_deposit, &"bau", "Wind turbine, lease deposit", sim.time_h):
		return _no("Not enough money")
	w = ensure(sim.sources, WIND)
	w.leased[i] = true
	w.locked[i] = true
	sim._emit({"type": &"green_leased", "turbine": i})
	return {"ok": true}


static func _end_lease(sim: GameSim, i: int) -> Dictionary:
	var w := wind(sim.sources)
	if w == null or i < 0 or i >= w.leased.size() or not w.leased[i]:
		return _no("No such turbine")
	w.leased[i] = false
	w.locked[i] = true
	if not w.leased.has(true):
		sim.sources.remove(WIND)
	return {"ok": true}


static func _add_battery(sim: GameSim, n: int) -> Dictionary:
	if n < 0 or n >= BATTERIES.size():
		return _no("Unknown command")
	var place := BATTERIES[n]
	if place == BATTERY and solar(sim.sources) == null:
		return _no("They need the concrete pads at the solar field. Buy it first")
	if place == BATTERY_DC and not has_datacenter(sim):
		return _no("The pads come with the data center. Finish it first")
	var b := battery(sim.sources, place)
	if b != null and b.units + b.queue >= b.slots():
		return _no("All pads are taken")
	if not sim.ledger.spend(RenewablesData.current().unit_price, &"bau", "Battery container", sim.time_h):
		return _no("Not enough money")
	b = ensure(sim.sources, place)
	b.queue += 1
	sim._emit({"type": &"green_battery_ordered", "hours": b.data.unit_hours, "place": place})
	return {"ok": true}


## Nummer des ersten Containers an diesem Ort: Am Rechenzentrum geht es hinter dem Solarfeld weiter.
static func first_battery(place: StringName) -> int:
	return 1 if place == BATTERY else RenewablesData.current().units + 1


# --- Vor Ort (die Welt prüft, ob jemand danebensteht) ---------------------------------------------

## Rotorbremse lösen
static func release_brake(sim: GameSim, i: int) -> Dictionary:
	var w := wind(sim.sources)
	if w == null or i < 0 or i >= w.leased.size() or not w.leased[i]:
		return _no("Lease this turbine on the laptop first")
	if not w.locked[i]:
		return _no("The brake is already off")
	w.locked[i] = false
	sim._emit({"type": &"green_started", "turbine": i})
	return {"ok": true}


## Tisch putzen. bonus sagt, dass mit ihm die ganze Reihe blank ist.
static func wipe(sim: GameSim, row: int, table: int) -> Dictionary:
	var s := solar(sim.sources)
	if s == null or not s.wipe(row, table):
		return _no("Nothing to wipe here")
	return {"ok": true, "row_done": s.mean_dust(row) < 0.05}


# --- Takt ----------------------------------------------------------------------------------------

## Vor dem Rechnen der Quellen: Regen und Sturm, die in der gemeinsamen Umgebung nicht vorkommen
static func weather(sim: GameSim) -> void:
	var s := solar(sim.sources)
	var w := wind(sim.sources)
	if s == null and w == null:
		return
	var now := sim.weather.at(sim.clock.total_hours())
	if s != null:
		s.rain = float(now.rain)
	if w != null:
		w.storm = float(now.storm)


## Danach: Baustellen, Lieferungen, Sturmabschaltung und was davon eine Meldung wert ist
static func step(sim: GameSim, dt: float) -> void:
	var s := solar(sim.sources)
	if s != null:
		if s.build(dt) > 0:
			sim._emit({"type": &"green_row_done", "rows": s.rows, "left": s.queue, "kw": s.capacity_kw()})
		var dust := s.mean_dust()
		if dust > DUSTY and not s.warned:
			sim._emit({"type": &"green_dusty", "loss": dust * s.data.dust_loss})
		s.warned = dust > DUSTY or (s.warned and dust > CLEAN)
	for place in BATTERIES:
		var b := battery(sim.sources, place)
		if b != null and b.deliver(dt) > 0:
			sim._emit({"type": &"green_battery_ready", "units": first_battery(place) + b.units - 1, "place": place})
	var w := wind(sim.sources)
	if w == null:
		return
	var was := w.halted
	var stuck := w.follow_storm(sim.rng.randf()) if w.halted or w.storm >= WindSource.STORM_AT else -1
	if w.halted and not was and w.leased.size() > w.locked.count(true):
		sim._emit({"type": &"green_storm"})
	elif stuck >= 0:
		sim._emit({"type": &"green_stuck", "turbine": stuck})


## Was Sonne und Wind gerade liefern (kW), vor Batterien und Turbinen
static func free_kw(sources: SourceRoster) -> float:
	var kw := 0.0
	for s in sources.sources:
		if s.priority == PowerSource.FREE:
			kw += s.output_kw
	return kw


static func _no(reason: String) -> Dictionary:
	return {"ok": false, "reason": reason}
