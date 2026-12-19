class_name GameSim
extends RefCounted
## Wirtschafts- und Technik-Simulation der Firma, ohne Nodes und ohne Szene.
## Läuft nur auf dem Host. Die Welt meldet Spieleraktionen (Einbau, Stecker, Tor …),
## die Simulation liefert Zahlen und Ereignisse zurück (take_events).
##
## Konfiguration (später aus den .tres-Daten gebaut, in Tests als Dictionaries):
##   "catalog":    [{"id", "name", "price", "kind" (&"paket"/&"abholung"), "hours", "stock"}]
##   "hardware":   {id: {"kind" (&"server"/&"gpu"), "ce", "idle_kw", "max_kw", "failure_rate", "gpu_slots"}}
##   "models":     {id: {"name", "major", "budget_ce_h", "max_quality", "requires", "site_tier"}}
##   "candidates": [{"id", "name", "role", "skill", "salary", "motivation", "traits", "unlock", "specialty"}]
##   "tech":       [{"id", "name", "desc", "branch", "tier", "cost", "effects"}] (siehe TechTree)
##   "seed", "start_hour", "cash", "credit", "circuits", "circuit_kw", "site_kw", "site_tier"
##   "site_id", "site_name", "k_walls", "k_door", "heat_capacity" (Hauptstandort, sonst Garage)
##   "sites":      weitere mietbare Standorte (siehe SiteRoster.add), z. B. die Gewerbehalle
## Aus den .tres-Daten baut SimConfig.from_site() dieses Dictionary.

## Längster Teilschritt in Spielstunden (≈ 2,5 s Echtzeit bei 20-Minuten-Tagen)
const MAX_SUBSTEP_H := 0.05
## Ausfallrate steigt ab hier mit der Raumtemperatur
const HOT_FAILURE_FROM := 30.0
## Ein Spieltag (20 Minuten) ist ein Geschäftsmonat: Geldflüsse (Umsatz, Gehalt, Strom,
## Zinsen) laufen 30-mal schneller als die Spieluhr. Wachstum, Training und Ausfälle bleiben in Spielzeit.
const ECON_SCALE := 30.0
const DEVICE_KW := {&"fan": Cooling.FAN_POWER_KW, &"ac": Cooling.AC_POWER_KW}
## Minor-Versionen kosten diesen Anteil des Generationsbudgets und heben die Qualität
## nacheinander um diese Anteile, danach jeweils um MINOR_GAIN_LATE.
const MINOR_BUDGET := 0.15
const MINOR_GAINS: Array[float] = [0.08, 0.05, 0.03]
const MINOR_GAIN_LATE := 0.01
## Billiger als dieser Anteil wird ein Training auch mit allen Forschungen nicht
const MIN_BUDGET_FACTOR := 0.3
## Ausreißer: Chance je Checkpoint (sinkt mit jedem Sicherheitspunkt um FLAW_SAFETY),
## Größe als Anteil der Checkpoint-Qualität
const FLAW_CHANCE := 0.3
const FLAW_SAFETY := 0.75
const FLAW_MIN := 0.06
const FLAW_MAX := 0.15

var clock := DayClock.new(9.0, 20.0)
var time_h := 0.0
var rng := RandomNumberGenerator.new()

var ledger := Ledger.new()
## Standorte; grid und cooling zeigen auf den Hauptstandort (Garage)
var sites := SiteRoster.new()
var grid := PowerGrid.new()
var cooling := Cooling.new()
var pool := ComputePool.new()
var market := InferenceMarket.new()
var rivals := RivalMarket.new()
## Zufalls- und Story-Ereignisse (Hitzewelle, Netzausfall …)
var events := WorldEvents.new()
var staff := Staff.new()
var orders := OrderBook.new()
var funding := Funding.new()
## Firmenkunden mit Vertrag und SLA (nach der Seed-Runde)
var clients := EnterpriseBook.new()
## Firmenname, Modellfamilie, Logo-Farben (Etappe 7)
var brand := Brand.new()
var training: TrainingRun = null
## Gewählter Sicherungsmodus, gilt auch für die nächsten Läufe
var save_mode: StringName = &"normal"
var tech := TechTree.new()
## Standortstufe (1 Garage, 2 Gewerbehalle, 3 Rechenzentrum): höchste gemietete Stufe
var site_tier := 1
var _base_tier := 1
## Veröffentlichte Versionen je Generation: major → {"minor": int, "quality": float (ohne Boni)}
var lineup := {}

var catalog: Array = []
var hardware := {}
var models := {}
var candidates: Array = []
## Geräte im Raum: uid → {"uid", "kind", "circuit", "powered", "site"}
var devices := {}
## Abweichung der Außentemperatur für den aktuellen Tag
var weather_offset := 0.0

## Zuletzt berechnete Rechenleistung je Zweck (für Anzeigen)
var ce_total := 0.0
var ce_inference := 0.0
var ce_training := 0.0
var ce_research := 0.0

var _events: Array[Dictionary] = []
var _last_day := 1
var _overdrawn := false
var _unlocked := {}
## Abgeworbene Leute kommen nicht wieder
var _gone := {}
## Summen der Tech-Wirkungen (bei jeder fertigen Forschung neu berechnet)
var _mods := {}
## Was in der Welt schon aufgebaut ist (vom Host gemeldet, fürs Tutorial):
## {"rack": bool, "tools": int (Werkzeugarten im Besitz)}
var setup := {}


func _init(config: Dictionary = {}) -> void:
	rng.seed = int(config.get("seed", 1))
	clock = DayClock.new(float(config.get("start_hour", 9.0)), 20.0)
	ledger = Ledger.new(float(config.get("cash", 12000.0)), float(config.get("credit", 8000.0)))
	var main := config.duplicate()
	main.id = StringName(config.get("site_id", &"garage"))
	main.name = String(config.get("site_name", "Garage"))
	main.tier = int(config.get("site_tier", 1))
	sites.add(main, true)
	for s: Dictionary in config.get("sites", []):
		sites.add(s, false)
	grid = sites.main().grid
	cooling = sites.main().cooling
	for o: Dictionary in config.get("catalog", []):
		var c := o.duplicate()
		c.base_stock = int(c.get("stock", -1))
		c.base_price = float(c.get("price", 0.0))
		catalog.append(c)
	hardware = (config.get("hardware", {}) as Dictionary).duplicate(true)
	models = (config.get("models", {}) as Dictionary).duplicate(true)
	for c: Dictionary in config.get("candidates", []):
		candidates.append(c.duplicate())
	tech = TechTree.new(config.get("tech", []))
	_base_tier = int(config.get("site_tier", 1))
	site_tier = _base_tier
	rivals = RivalMarket.new(config.get("rivals", []), int(config.get("seed", 1)))
	events = WorldEvents.new(config.get("events", []), int(config.get("seed", 1)))
	events.enabled = bool(config.get("events_enabled", true))
	clients = EnterpriseBook.new(int(config.get("seed", 1)))
	_sync_refs()
	_apply_tech()
	_last_day = clock.day
	_roll_weather()
	for s: Dictionary in sites.sites.values():
		(s.cooling as Cooling).temp = Cooling.outside_temp(clock.hours, weather_offset)
	_check_unlocks()


# --- Takt --------------------------------------------------------------------

## Rückt die Simulation um dt_h Spielstunden vor.
func step(dt_h: float) -> void:
	var left := maxf(dt_h, 0.0)
	while left > 0.000001:
		var dt := minf(left, MAX_SUBSTEP_H)
		_substep(dt)
		left -= dt


func _substep(dt: float) -> void:
	clock.advance_hours(dt)
	time_h += dt
	if clock.day != _last_day:
		_last_day = clock.day
		_new_day()

	# Strom: Bedarf je Kreis, Sicherungen prüfen, Versorgung übernehmen
	var ce_before := pool.total_ce()
	var active := sites.rented()
	var any_tripped := false
	for s: Dictionary in active:
		var g: PowerGrid = s.grid
		var tripped := g.evaluate(_demand_by_circuit(s.id), dt)
		for c: int in tripped:
			_emit({"type": &"breaker_tripped", "circuit": c, "site": s.id, "site_name": s.name})
		any_tripped = any_tripped or not tripped.is_empty()
		pool.update_power(g, s.id)
		var fans := 0
		var acs := 0
		for d: Dictionary in devices.values():
			if StringName(d.get("site", sites.resolve(&""))) != s.id:
				continue
			d.powered = g.is_powered(d.circuit)
			if d.powered:
				fans += 1 if d.kind == &"fan" else 0
				acs += 1 if d.kind == &"ac" else 0
		(s.cooling as Cooling).fans = fans
		(s.cooling as Cooling).ac_units = acs
	if any_tripped and pool.total_ce() < ce_before - 0.0001:
		_rollback(&"power")
	_step_events()

	# Rechenleistung verteilen (jeder Standort mit seiner eigenen Hitzedrosselung)
	var training_on := training != null and training.is_busy()
	var ce_sum := 0.0
	for s: Dictionary in active:
		s.ce = pool.site_ce(s.id, (s.cooling as Cooling).throttle_factor()) * (1.0 + modifier(&"ce"))
		ce_sum += float(s.ce)
	ce_total = ce_sum
	var inf := ce_total * float(pool.alloc[&"inference"])
	var trn := ce_total * float(pool.alloc[&"training"])
	ce_research = ce_total * float(pool.alloc[&"research"])
	if not training_on:
		inf += trn
		trn = 0.0
	if not market.released and training_on:
		trn += inf
		inf = 0.0

	# Firmenkunden zuerst: Verträge haben Vorrang vor Endnutzern und Entwicklern
	clients.enabled = funding.seed_done and market.released
	var ent := clients.step(dt, time_h, inf, market.quality, staff.sales_skill())
	var ent_used := float(ent.used_ce)
	inf -= ent_used
	ledger.book(float(ent.income) * ECON_SCALE, &"firmen", "Enterprise contracts", time_h)
	if float(ent.credit) > 0.0:
		ledger.book(-float(ent.credit), &"gutschrift", "SLA credits", time_h)
	for e: Dictionary in ent.events:
		_emit(e)

	# Konkurrenz, dann Markt und Umsatz
	_step_rivals()
	var m := market.step(dt, inf)
	ledger.book(float(m.abo) * ECON_SCALE, &"abo", "Subscriptions", time_h)
	ledger.book(float(m.api) * ECON_SCALE, &"api", "API usage", time_h)
	var used_inf := float(m.used_ce)
	if training_on and inf > used_inf:
		trn += inf - used_inf   # freie Inferenz-Leistung fließt ins Training
		inf = used_inf
	ce_inference = used_inf + ent_used if market.released else 0.0
	ce_training = trn

	# Training
	if training_on:
		var evs := training.step(trn * staff.training_multiplier(), dt)
		if evs.any(func(e: Dictionary) -> bool: return e.type == &"checkpoint" or e.type == &"training_done"):
			_roll_flaw()
		for e: Dictionary in evs:
			_emit(e)

	# Team
	var paid := ledger.available() > 0.0
	ledger.book(-staff.salary_per_hour() * dt * ECON_SCALE, &"gehalt", "Salaries", time_h)
	staff.step(dt, paid)
	_research(dt)

	# Auslastung bestimmt den Stromverbrauch des nächsten Schritts
	pool.utilization = clampf((used_inf + trn + ce_research) / ce_total, 0.0, 1.0) if ce_total > 0.0 else 0.0

	# Wärme und Strom je Standort
	var outside := Cooling.outside_temp(clock.hours, weather_offset + events.offset(&"outside_temp"))
	var kwh := 0.0
	for s: Dictionary in active:
		var cool: Cooling = s.cooling
		var was_critical := cool.critical
		var heat := (pool.it_kw(s.id) + Cooling.FAN_POWER_KW * cool.fans) * maxf(0.2, 1.0 + modifier(&"heat"))
		cool.step(dt, heat, outside)
		if cool.critical and not was_critical:
			_emit({"type": &"overheat", "temp": cool.temp, "site": s.id, "site_name": s.name})
		elif was_critical and not cool.critical:
			_emit({"type": &"cooled_down", "temp": cool.temp, "site": s.id, "site_name": s.name})
		kwh += (s.grid as PowerGrid).total_kw * dt * ECON_SCALE
		_step_footprint(s, dt)
	ledger.book(-kwh * power_price(), &"strom", "Electricity", time_h)
	ledger.book(-sites.rent_per_hour() * dt * ECON_SCALE, &"miete", "Rent", time_h)

	# Ausfälle (Hitze zählt je Standort)
	var failed: Array[int] = []
	for s: Dictionary in active:
		var hot := 1.0 + maxf(0.0, (s.cooling as Cooling).temp - HOT_FAILURE_FROM) / 5.0
		failed.append_array(pool.roll_failures(dt, hot, rng, s.id))
	for uid: int in failed:
		_emit({"type": &"gpu_failed", "uid": uid})
	if not failed.is_empty():
		_rollback(&"gpu")

	# Lieferungen
	for e: Dictionary in orders.step(time_h):
		_emit(e)

	# Geld
	ledger.step(dt * ECON_SCALE, time_h)
	if ledger.available() < 0.0 and not _overdrawn:
		_overdrawn = true
		_emit({"type": &"overdrawn", "cash": ledger.cash})
	elif ledger.available() > 0.0:
		_overdrawn = false

	_check_unlocks()
	var offer := funding.check(stats(), time_h)
	if not offer.is_empty():
		_emit(offer)


## Forschungspunkte sammeln und ins aktive Ziel stecken.
## Ausfall während des Trainings: zurück auf die letzte Sicherung.
func _rollback(reason: StringName) -> void:
	if training == null or not training.is_busy() or ce_training <= 0.0:
		return
	var evaluating := training.is_evaluating()
	var lost := training.rollback()
	if lost > 0.0001 or evaluating:
		_emit({"type": &"training_rollback", "reason": reason, "name": training.display_name,
			"lost": lost, "saved": training.saved_fraction(), "evaluation": evaluating})


## Würfelt für den gerade erreichten Checkpoint einen versteckten Ausreißer aus.
func _roll_flaw() -> void:
	var chance := FLAW_CHANCE * pow(FLAW_SAFETY, maxf(0.0, modifier(&"safety")))
	if rng.randf() < chance:
		training.flaw = training.best_quality() * rng.randf_range(FLAW_MIN, FLAW_MAX)


func _research(dt: float) -> void:
	var rate := staff.research_rate(tech.active_branch(), ce_research) * (1.0 + modifier(&"rp"))
	staff.research_points += rate * dt
	if tech.active == &"":
		return
	var r := tech.invest(staff.research_points)
	staff.research_points = float(r.left)
	var id := StringName(r.done)
	if id != &"":
		_apply_tech()
		_emit({"type": &"research_done", "node": id, "name": tech.nodes[id].name})


func _apply_tech() -> void:
	_mods.clear()
	for k: StringName in TechTree.EFFECTS:
		_mods[k] = tech.modifier(k)
	market.efficiency = 1.0 + modifier(&"tokens")
	market.trust = 1.0 + modifier(&"conversion")


## Summe einer Tech-Wirkung (siehe TechTree.EFFECTS).
func modifier(key: StringName) -> float:
	return float(_mods.get(key, 0.0))


func _new_day() -> void:
	_roll_weather()
	for o: Dictionary in catalog:
		if int(o.base_stock) >= 0:
			o.stock = maxi(int(o.stock), _stock_target(o))
	_emit({"type": &"new_day", "day": clock.day})


## Konkurrenten vorrücken; Releases kaufen knappe GPUs auf, Überraschungs-Releases
## kosten Kunden. Danach gelten die neuen Vergleichswerte im Markt.
func _step_rivals() -> void:
	var evs := rivals.step(time_h)
	if evs.is_empty():
		return
	for e: Dictionary in evs:
		if e.type == &"rival_released":
			if bool(e.shock) and market.released:
				market.shock()
			_emit(e)
			_gpu_buyout(e)
		else:
			_emit(e)
	_sync_refs()


func _sync_refs() -> void:
	market.ref_quality = rivals.ref_quality()
	market.ref_sub_price = rivals.ref_sub_price()
	market.ref_api_price = rivals.ref_api_price()


## Ein Konkurrenz-Release leert knappe GPU-Bestände (Anteil gpu_buyout, bis zum nächsten Tag).
func _gpu_buyout(release: Dictionary) -> void:
	var taken := 0
	for o: Dictionary in catalog:
		if int(o.base_stock) < 0 or int(o.stock) <= 0 or not _is_gpu(o):
			continue
		var n := mini(int(o.stock), ceili(int(o.stock) * float(release.get("gpu_buyout", 0.5))))
		if n <= 0:
			continue
		o.stock = int(o.stock) - n
		taken += n
	if taken > 0:
		_emit({"type": &"rival_gpu_buyout", "rival": release.rival, "name": release.name, "count": taken,
			"all": float(release.get("gpu_buyout", 0.5)) >= 1.0})


func _is_gpu(o: Dictionary) -> bool:
	return StringName((hardware.get(o.id, {}) as Dictionary).get("kind", &"")) == &"gpu"


## Tagesbestand eines Angebots (GPU-Knappheit halbiert ihn).
func _stock_target(o: Dictionary) -> int:
	var f := events.factor(&"gpu_stock") if _is_gpu(o) else 1.0
	return int(floor(int(o.base_stock) * f))


## Strompreis jetzt (Tageskurve mal Ereignisse wie Hitzewelle).
func power_price() -> float:
	return PowerGrid.price_at(clock.hours) * events.factor(&"power_price")


# --- Ereignisse ------------------------------------------------------------------

## Was für die Auslosung gerade gilt (siehe EventData.requires).
func event_flags() -> Dictionary:
	return {&"released": market.released, &"seed": funding.seed_done, &"team": staff.size() > 0,
		&"outage": market.released and market.service < 0.85, &"recruit": not _conference_candidate().is_empty()}


func _step_events() -> void:
	var evs := events.step(time_h, event_flags())
	for e: Dictionary in evs:
		_on_event(e)
	market.demand_boost = events.factor(&"demand")


## Startet ein Ereignis sofort (Startargument --event, Sandbox, Tests).
func force_event(id: StringName) -> Dictionary:
	if not events.defs.has(id):
		return _fail("Unknown event")
	_on_event(events.start(id, time_h))
	market.demand_boost = events.factor(&"demand")
	return {"ok": true}


func _on_event(e: Dictionary) -> void:
	var fx: Dictionary = e.get("effects", {})
	if e.type == &"event_ended":
		_apply_prices()
		_emit(e)
		if fx.has(&"grant"):
			_investor_result(float(fx[&"grant"]))
		return
	_apply_prices()
	if fx.has(&"gpu_stock"):
		for o: Dictionary in catalog:
			if int(o.base_stock) >= 0 and _is_gpu(o):
				o.stock = mini(int(o.stock), _stock_target(o))
	_emit(e)
	if fx.has(&"blackout"):
		_blackout()
	if fx.has(&"credits_days") or fx.has(&"churn"):
		var credits := ledger.revenue_per_day(time_h) * float(fx.get(&"credits_days", 0.0))
		if credits > 0.0:
			ledger.book(-credits, &"gutschrift", "Customer credits", time_h)
		var lost := market.lose(float(fx.get(&"churn", 0.0)))
		_emit({"type": &"press_fallout", "credits": credits, "users": lost})
	if fx.has(&"recruit"):
		var c := _conference_candidate()
		if not c.is_empty():
			_unlocked[StringName(c.id)] = true
			_emit({"type": &"candidate_available", "candidate": c, "conference": true})
	if fx.has(&"poach"):
		_poach()


## Netzausfall: Hauptsicherung fällt überall, wo keine USV steht.
func _blackout() -> void:
	var before := pool.total_ce()
	var hit: Array = []
	for s: Dictionary in sites.rented():
		if bool(s.get("backup_power", false)):
			continue
		var g: PowerGrid = s.grid
		if g.main_tripped:
			continue
		g.main_tripped = true
		g.evaluate(_demand_by_circuit(s.id), 0.0)
		pool.update_power(g, s.id)
		for d: Dictionary in devices.values():
			if StringName(d.get("site", sites.resolve(&""))) == s.id:
				d.powered = false
		hit.append(s.name)
		_emit({"type": &"breaker_tripped", "circuit": -1, "site": s.id, "site_name": s.name, "blackout": true})
	if pool.total_ce() < before - 0.0001:
		_rollback(&"power")
	_emit({"type": &"blackout", "sites": hit, "saved": sites.rented().size() - hit.size()})


## Investoren-Besuch vorbei: Scheck, wenn alles rund lief.
func _investor_result(amount: float) -> void:
	var hot := false
	var dark := false
	for s: Dictionary in sites.rented():
		hot = hot or (s.cooling as Cooling).critical
		dark = dark or (s.grid as PowerGrid).main_tripped
	var ok := market.service >= 0.9 and not hot and not dark and pool.working_gpus() > 0
	if ok:
		ledger.book(amount, &"finanzierung", "Investor grant", time_h)
	_emit({"type": &"investor_result", "ok": ok, "amount": amount if ok else 0.0,
		"why": &"hot" if hot else (&"dark" if dark else (&"slow" if market.service < 0.9 else &""))})


## Konkurrenz wirbt ab: am ehesten die Unzufriedenen.
func _poach() -> void:
	if staff.size() == 0:
		return
	var m: Dictionary = staff.members[0]
	for x: Dictionary in staff.members:
		if float(x.motivation) < float(m.motivation):
			m = x
	var chance := clampf((1.0 - float(m.motivation)) * 1.5, 0.05, 0.9)
	var rival := ""
	if not rivals.rivals.is_empty():
		rival = String(rivals.rivals[rng.randi() % rivals.rivals.size()].display_name)
	if rng.randf() < chance:
		staff.fire(StringName(m.id))
		_gone[StringName(m.id)] = true
		_emit({"type": &"staff_poached", "id": m.id, "name": m.name, "rival": rival})
	else:
		m.motivation = minf(1.0, float(m.motivation) + 0.05)
		_emit({"type": &"poach_failed", "id": m.id, "name": m.name, "rival": rival})


func _conference_candidate() -> Dictionary:
	for c: Dictionary in candidates:
		var id := StringName(c.id)
		if StringName(c.get("unlock", &"")) == &"conference" and not _unlocked.has(id) and not _gone.has(id):
			return c
	return {}


## GPU-Preise folgen den laufenden Ereignissen.
func _apply_prices() -> void:
	var f := events.factor(&"gpu_price")
	for o: Dictionary in catalog:
		o.price = float(o.base_price) * (f if _is_gpu(o) else 1.0)


## Neue Modellgenerationen brauchen während einer Regulierung eine Evaluierung oder Sicherheitsforschung.
func regulation_blocks() -> bool:
	if not events.has(&"regulation") or training == null:
		return false
	if lineup.has(training.major) or training.evaluated:
		return false
	return modifier(&"safety") <= 0.0


func _roll_weather() -> void:
	weather_offset = rng.randf_range(-3.0, 3.0)


func _demand_by_circuit(site := &"") -> Dictionary:
	site = sites.resolve(site)
	var d := pool.demand_by_circuit(site)
	var cool := sites.cooling_of(site)
	for dev: Dictionary in devices.values():
		if dev.circuit < 0 or StringName(dev.get("site", sites.resolve(&""))) != site:
			continue
		var kw := float(DEVICE_KW.get(dev.kind, 0.0))
		if dev.kind == &"ac":
			kw *= maxf(cool.ac_load, 0.05)
		d[dev.circuit] = float(d.get(dev.circuit, 0.0)) + kw
	return d


func _check_unlocks() -> void:
	for id: StringName in sites.order:
		var s: Dictionary = sites.sites[id]
		if s.rented or s.announced or not SiteRoster.is_unlocked(s, _site_flags()):
			continue
		s.announced = true
		_emit({"type": &"site_available", "site": id, "name": s.name, "tier": s.tier,
			"rent_month": s.rent_month, "deposit": s.deposit})
	for c: Dictionary in candidates:
		var id := StringName(c.id)
		if _unlocked.has(id) or _gone.has(id) or not _is_unlocked(c):
			continue
		_unlocked[id] = true
		_emit({"type": &"candidate_available", "candidate": c})


func _is_unlocked(c: Dictionary) -> bool:
	match StringName(c.get("unlock", &"")):
		&"released":
			return market.released
		&"training":
			return training != null
		&"seed":
			return funding.seed_done
		&"conference":
			return false
		_:
			return true


func _emit(e: Dictionary) -> void:
	e.t = time_h
	_events.append(e)


## Holt alle Ereignisse seit dem letzten Aufruf ab.
func take_events() -> Array[Dictionary]:
	var out := _events
	_events = []
	return out


# --- Spieleraktionen ---------------------------------------------------------
## Alle Aktionen geben {"ok": bool, "reason": String, …} zurück.

func _fail(reason: String) -> Dictionary:
	return {"ok": false, "reason": reason}


## Gültiges Angebot für einen Gegenstand. Angebote gemieteter Standorte (Großhandel
## der Halle) stehen hinter denen der Garage im Katalog und ersetzen sie.
func find_offer(item_id: StringName) -> Dictionary:
	var found := {}
	for o: Dictionary in catalog:
		if o.id == item_id and offer_open(o):
			found = o
	return found


## Angebote, die der Shop gerade zeigt (je Gegenstand das gültige).
func shop_offers() -> Array:
	var out: Array = []
	for o: Dictionary in catalog:
		if offer_open(o) and is_same(find_offer(o.id), o):
			out.append(o)
	return out


## Angebote eines Standorts (z. B. Großhandel für die Halle) gibt es erst nach dem Mieten.
func offer_open(o: Dictionary) -> bool:
	var site := StringName(o.get("site", &""))
	return site == &"" or sites.is_rented(site)


func order(item_id: StringName, qty := 1) -> Dictionary:
	var offer := find_offer(item_id)
	if offer.is_empty():
		return _fail("Not for sale")
	qty = maxi(qty, 1)
	var total := float(offer.price) * qty
	if not ledger.spend(total, &"einkauf", "%d× %s" % [qty, offer.name], time_h):
		return _fail("Not enough money")
	var o := orders.place(offer, qty, time_h, rng, events.factor(&"delivery"))
	_emit({"type": &"order_placed", "order": o})
	return {"ok": true, "order": o}


## Ware an der Tür aufgenommen bzw. beim Händler abgeholt.
func collect_order(order_id: int) -> Dictionary:
	if not orders.mark_received(order_id):
		return _fail("Nothing to pick up")
	return {"ok": true, "order": orders.get_order(order_id)}


## Falsch oder beschädigt: zurückschicken, Ersatz kommt kostenlos.
func return_order(order_id: int) -> Dictionary:
	var o := orders.get_order(order_id)
	if o.is_empty():
		return _fail("Unknown order")
	var r := orders.send_back(order_id, time_h, find_offer(o.item_id))
	if r.is_empty():
		return _fail("Nothing to return")
	_emit({"type": &"order_placed", "order": r})
	return {"ok": true, "order": r}


func add_server(uid: int, item_id: StringName, circuit := -1, site := &"") -> Dictionary:
	var spec: Dictionary = hardware.get(item_id, {})
	if spec.get("kind", &"") != &"server":
		return _fail("Not a server")
	site = sites.resolve(site)
	if not sites.has_site(site):
		return _fail("Unknown site")
	pool.add_server(uid, float(spec.get("idle_kw", 0.25)), circuit, site)
	pool.servers[uid].slots = int(spec.get("gpu_slots", 4))
	return {"ok": true}


func remove_server(uid: int) -> Dictionary:
	if not pool.servers.has(uid):
		return _fail("Unknown server")
	pool.remove_server(uid)
	return {"ok": true}


func add_gpu(uid: int, server_uid: int, item_id: StringName, quality: float, damaged := false) -> Dictionary:
	var spec: Dictionary = hardware.get(item_id, {})
	if spec.get("kind", &"") != &"gpu":
		return _fail("Not a GPU")
	if not pool.servers.has(server_uid):
		return _fail("Unknown server")
	var used := 0
	for g: Dictionary in pool.gpus.values():
		used += 1 if g.server == server_uid else 0
	if used >= int(pool.servers[server_uid].get("slots", 4)):
		return _fail("No free slot")
	pool.add_gpu(uid, server_uid, spec, quality, damaged)
	return {"ok": true}


func remove_gpu(uid: int) -> Dictionary:
	if not pool.gpus.has(uid):
		return _fail("Unknown GPU")
	pool.remove_gpu(uid)
	return {"ok": true}


func add_device(uid: int, kind: StringName, circuit := -1, site := &"") -> Dictionary:
	if not DEVICE_KW.has(kind):
		return _fail("Unknown device")
	devices[uid] = {"uid": uid, "kind": kind, "circuit": circuit, "powered": false, "site": sites.resolve(site)}
	return {"ok": true}


func remove_device(uid: int) -> Dictionary:
	if not devices.erase(uid):
		return _fail("Unknown device")
	return {"ok": true}


## Steckt einen Server oder ein Gerät in einen Stromkreis (-1 = ausstecken).
## site leer = Standort bleibt; sonst zieht das Gerät dorthin um (Steckdosenleiste der Halle).
func plug(uid: int, circuit: int, site := &"") -> Dictionary:
	var at := site
	if at == &"":
		if pool.servers.has(uid):
			at = StringName(pool.servers[uid].get("site", &""))
		elif devices.has(uid):
			at = StringName(devices[uid].get("site", &""))
	var g := sites.grid_of(at)
	if g == null or circuit >= g.circuits.size():
		return _fail("No such circuit")
	if pool.set_circuit(uid, circuit):
		if site != &"":
			pool.servers[uid].site = site
		return {"ok": true}
	if devices.has(uid):
		devices[uid].circuit = circuit
		devices[uid].site = sites.resolve(at)
		return {"ok": true}
	return _fail("Unknown device")


func set_door(open: bool, site := &"") -> Dictionary:
	var c := sites.cooling_of(site)
	if c == null:
		return _fail("Unknown site")
	c.door_open = open
	return {"ok": true}


func reset_breaker(circuit: int, site := &"") -> Dictionary:
	var g := sites.grid_of(site)
	if g == null or not g.reset(circuit):
		return _fail("Breaker is fine")
	return {"ok": true}


func _site_flags() -> Dictionary:
	return {"seed": funding.seed_done, "series_a": funding.series_a_done}


## Mietet einen weiteren Standort: Kaution sofort, Miete laufend je Spieltag.
## Die Standortstufe steigt (Gewerbehalle schaltet v2 frei).
func rent_site(id: StringName) -> Dictionary:
	var problem := sites.rent_problem(id, _site_flags())
	if problem != "":
		return _fail(problem)
	var s := sites.get_site(id)
	if not ledger.spend(float(s.deposit), &"kaution", "Deposit: %s" % s.name, time_h):
		return _fail("Not enough money")
	sites.rent(id)
	(s.cooling as Cooling).temp = Cooling.outside_temp(clock.hours, weather_offset)
	site_tier = maxi(_base_tier, sites.max_tier())
	_emit({"type": &"site_rented", "site": id, "name": s.name, "tier": s.tier, "rent_month": s.rent_month})
	return {"ok": true}


## Nachbarschaft: Lärm und Strom des Standorts bewegen seinen Fußabdruck; ein Stufenwechsel
## wird zur Meldung (Zettel, Schilder, Protest – oder wieder Ruhe).
func _step_footprint(s: Dictionary, dt: float) -> void:
	var fp: Footprint = s.footprint
	var cool: Cooling = s.cooling
	var before := fp.stage
	var inputs := {"fans": cool.fans, "acs": cool.ac_units, "it_kw": pool.it_kw(s.id),
		"power_kw": (s.grid as PowerGrid).total_kw, "door_open": cool.door_open, "hour": clock.hours}
	if fp.step(dt, inputs):
		_emit({"type": &"neighbors", "site": s.id, "site_name": s.name, "stage": fp.stage, "up": fp.stage > before,
			"main": s.id == sites.resolve(&"")})


## Straßenfest am Standort sponsern: kostet sofort, bringt ein paar Tage Wohlwollen.
func sponsor_party(id: StringName) -> Dictionary:
	var s := sites.get_site(sites.resolve(id))
	if s.is_empty() or not s.rented:
		return _fail("Unknown site")
	var fp: Footprint = s.footprint
	if not fp.can_party(time_h):
		return _fail("The neighbors are still recovering from the last party")
	var cost := float(s.party_cost)
	if not ledger.spend(cost, &"gemeinde", "Street party: %s" % s.name, time_h):
		return _fail("Not enough money")
	var before := fp.stage
	fp.sponsor_party(time_h)
	_emit({"type": &"street_party", "site": s.id, "site_name": s.name, "cost": cost, "stage": fp.stage, "before": before,
		"main": s.id == sites.resolve(&"")})
	return {"ok": true}


## Debug (--footprint): Nachbarschaft eines Standorts sofort auf eine Stufe setzen.
func force_footprint(stage: int, id: StringName = &"") -> void:
	var s := sites.get_site(sites.resolve(id))
	if s.is_empty():
		return
	var fp: Footprint = s.footprint
	var before := fp.stage
	fp.force_stage(stage)
	if fp.stage != before:
		_emit({"type": &"neighbors", "site": s.id, "site_name": s.name, "stage": fp.stage, "up": fp.stage > before,
			"main": s.id == sites.resolve(&"")})


## Öffentlicher Stand der Standorte (für Snapshot, Apps und Welt).
func sites_public() -> Array:
	var out: Array = []
	var flags := _site_flags()
	for id: StringName in sites.order:
		var s: Dictionary = sites.sites[id]
		var g: PowerGrid = s.grid
		var c: Cooling = s.cooling
		var tripped := 0
		for ci: Dictionary in g.circuits:
			tripped += 1 if ci.tripped else 0
		var n := pool.site_counts(id)
		var fp: Footprint = s.footprint
		out.append({"id": id, "name": s.name, "tier": int(s.tier), "rented": bool(s.rented),
			"available": SiteRoster.is_unlocked(s, flags), "unlock": s.unlock,
			"rent_month": float(s.rent_month), "deposit": float(s.deposit), "racks": int(s.racks),
			"circuits": g.circuits.size(), "circuit_kw": g.circuit_kw, "site_kw": g.site_kw,
			"power_kw": g.total_kw, "tripped": tripped, "main_tripped": g.main_tripped,
			"temp": c.temp, "throttle": c.throttle_factor(), "critical": c.critical, "door_open": c.door_open,
			"ce": float(s.ce), "gpus": int(n.gpus), "servers": int(n.servers),
			"neighbors": fp.stage, "acceptance": fp.acceptance(), "noise": fp.noise, "goodwill": fp.goodwill,
			"party_cost": float(s.party_cost), "party_in_h": maxf(0.0, fp.party_ready_h - time_h)})
	return out


func set_research(node: StringName) -> Dictionary:
	if node != &"" and not tech.nodes.has(node):
		return _fail("Unknown research")
	if not tech.set_active(node):
		return _fail("Not available yet")
	return {"ok": true}


## Trainiert die nächste Version der Generation model_id (v1 → v1.1 → v1.2 …).
func start_training(model_id: StringName) -> Dictionary:
	if training != null and training.running:
		return _fail("A training run is already going")
	var v := version_spec(model_id)
	if v.is_empty():
		return _fail("Unknown model")
	if not v.available:
		return _fail("Not unlocked yet")
	training = TrainingRun.new({"id": model_id, "name": v.name, "budget_ce_h": v.budget_ce_h,
		"max_quality": v.target_quality, "base_quality": v.base_quality, "major": v.major, "minor": v.minor,
		"save_mode": save_mode})
	training.running = true
	_emit({"type": &"training_started", "model": model_id, "name": v.name})
	return {"ok": true}


## Veröffentlicht den besten erreichten Checkpoint (ab 50 %). Ein nicht evaluierter Ausreißer
## kostet Qualität und löst einen Skandal aus; ein evaluierter nur FLAW_FIX Punkte.
func release_model() -> Dictionary:
	if training == null or not training.can_release():
		return _fail("No releasable checkpoint yet")
	if training.is_evaluating():
		return _fail("Evaluation still running")
	if regulation_blocks():
		return _fail("New regulation: evaluate first")
	var raw := training.best_quality()
	if market.released and raw + release_bonus() <= market.quality + 0.01:
		return _fail("The live model is already this good")
	var flaw := training.flaw
	var scandal := flaw > 0.0 and not training.evaluated
	var q := raw - flaw + release_bonus()
	var first := not market.released
	var new_major := not lineup.has(training.major)
	var title := brand.model_title(training.display_name)
	market.release(title, q, new_major)
	lineup[training.major] = {"minor": training.minor, "quality": raw - flaw}
	_emit({"type": &"model_released", "model": training.model_id, "name": title,
		"quality": q, "first": first, "major": new_major, "flaw": flaw, "company": brand.company})
	if scandal:
		market.scandal()
		_emit({"type": &"release_scandal", "name": title, "flaw": flaw})
	return {"ok": true, "quality": q, "scandal": scandal}


## Firmenauftritt ändern. Neue Modelle heißen danach „<Familie> v1 Base“, alte behalten ihren Namen.
func set_brand(company: Variant, family: Variant, primary: Variant, secondary: Variant) -> Dictionary:
	var before := brand.company
	var r := brand.set_identity(company, family, primary, secondary)
	if not r.ok:
		return _fail(r.reason)
	if brand.company != before:
		_emit({"type": &"rebrand", "old": before, "name": brand.company})
	return {"ok": true}


## Was Hüte und andere Kleinigkeiten freischaltet (bleibt, einmal erreicht, erreicht).
func milestone_flags() -> Dictionary:
	return {&"released": market.released or not lineup.is_empty(), &"seed": funding.seed_done,
		&"team": staff.size() > 0, &"second_site": sites.rented().size() > 1, &"series_a": funding.series_a_done}


## Prüft den besten Checkpoint auf Ausreißer (kostet Compute, pausiert das Training).
func evaluate_model() -> Dictionary:
	if training == null or training.reached <= 0:
		return _fail("No checkpoint to evaluate")
	if training.is_evaluating():
		return _fail("Evaluation already running")
	if training.evaluated:
		return _fail("Already evaluated")
	training.start_evaluation()
	_emit({"type": &"evaluation_started", "name": training.display_name})
	return {"ok": true}


func set_save_mode(mode: StringName) -> Dictionary:
	if not TrainingRun.SAVE_MODES.has(mode):
		return _fail("Unknown save mode")
	save_mode = mode
	if training != null:
		training.set_save_mode(mode)
	return {"ok": true}


## Qualitätspunkte, die Team und Forschung beim Veröffentlichen draufpacken.
func release_bonus() -> float:
	return staff.quality_bonus() + modifier(&"quality")


# --- Versionen -------------------------------------------------------------------

static func version_label(major: int, minor: int) -> String:
	return "v%d" % major if minor <= 0 else "v%d.%d" % [major, minor]


## Qualität der Version minor einer Generation mit Höchstqualität max_q (ohne Boni).
static func target_quality(max_q: float, minor: int) -> float:
	var gain := 0.0
	for i in maxi(minor, 0):
		gain += MINOR_GAINS[i] if i < MINOR_GAINS.size() else MINOR_GAIN_LATE
	return max_q * (1.0 + gain)


func budget_factor() -> float:
	return maxf(MIN_BUDGET_FACTOR, 1.0 + modifier(&"budget"))


## Die nächste trainierbare Version der Generation model_id:
## {"model", "major", "minor", "label", "name", "family", "budget_ce_h", "base_quality",
##  "target_quality", "available", "lock" (&"", &"previous", &"research", &"site"),
##  "missing" (Namen fehlender Forschungen), "site_tier", "desc"}
func version_spec(model_id: StringName) -> Dictionary:
	var spec: Dictionary = models.get(model_id, {})
	if spec.is_empty():
		return {}
	var g := int(spec.get("major", 0))
	var max_q := float(spec.get("max_quality", 50.0))
	var budget := float(spec.get("budget_ce_h", 300.0))
	var minor := 0
	var base_q := 0.0
	if lineup.has(g):
		minor = int(lineup[g].minor) + 1
		base_q = minf(float(lineup[g].quality), target_quality(max_q, minor - 1))
		budget *= MINOR_BUDGET
	var lock := &""
	var missing: Array = []
	if minor == 0:
		for id in spec.get("requires", []):
			if not tech.is_done(StringName(id)):
				missing.append(String(tech.nodes.get(StringName(id), {}).get("name", id)))
		if g > 0 and not lineup.has(g - 1) and _has_major(g - 1):
			lock = &"previous"
		elif not missing.is_empty():
			lock = &"research"
		elif site_tier < int(spec.get("site_tier", 1)):
			lock = &"site"
	var label := version_label(g, minor)
	return {
		"model": model_id, "major": g, "minor": minor, "label": label,
		"name": "%s %s" % [label, spec.get("name", "")], "family": String(spec.get("name", "")),
		"budget_ce_h": budget * budget_factor(), "base_quality": base_q,
		"target_quality": target_quality(max_q, minor), "available": lock == &"",
		"lock": lock, "missing": missing, "site_tier": int(spec.get("site_tier", 1)),
		"desc": String(spec.get("desc", "")),
	}


func _has_major(g: int) -> bool:
	for spec: Dictionary in models.values():
		if int(spec.get("major", 0)) == g:
			return true
	return false


## Nächste Versionen aller Generationen, nach Generation sortiert.
func version_options() -> Array:
	var out: Array = []
	for id: StringName in models:
		out.append(version_spec(id))
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.major) < int(b.major))
	return out


func set_prices(sub: float, api: float) -> Dictionary:
	market.set_prices(sub, api)
	return {"ok": true}


func set_free_tier(on: bool) -> Dictionary:
	market.free_tier = on
	return {"ok": true}


func set_allocation(inference: float, train: float, research: float) -> Dictionary:
	pool.set_allocation(inference, train, research)
	return {"ok": true}


func find_candidate(id: StringName) -> Dictionary:
	for c: Dictionary in candidates:
		if StringName(c.id) == id:
			return c
	return {}


func available_candidates() -> Array:
	return candidates.filter(func(c: Dictionary) -> bool: return _unlocked.has(StringName(c.id)) and not _gone.has(StringName(c.id)) and not staff.has(StringName(c.id)))


func hire(id: StringName) -> Dictionary:
	var c := find_candidate(id)
	if c.is_empty() or not _unlocked.has(id):
		return _fail("Not available")
	if not staff.hire(c):
		return _fail("Already on the team")
	_emit({"type": &"hired", "id": id, "name": c.get("name", "")})
	return {"ok": true}


func accept_offer() -> Dictionary:
	var round_id := StringName(funding.offer.get("round", &"seed"))
	var amount := funding.accept()
	if amount <= 0.0:
		return _fail("No offer")
	var a := round_id == &"series_a"
	ledger.book(amount, &"finanzierung", "Series A" if a else "Seed round", time_h)
	_emit({"type": &"series_a_closed" if a else &"seed_closed", "amount": amount})
	_check_unlocks()
	return {"ok": true, "amount": amount, "round": round_id}


## Firmenanfrage annehmen: Ab jetzt reserviert der Vertrag Inferenz-Leistung.
func accept_lead(id: int) -> Dictionary:
	var r := clients.accept(id, market.quality, time_h)
	if not r.ok:
		return _fail(r.reason)
	var c: Dictionary = r.contract
	_emit({"type": &"contract_signed", "company": c.company, "ce": c.ce, "price": c.price, "sla": c.sla,
		"clients": clients.paying()})
	return {"ok": true, "company": c.company}


func decline_lead(id: int) -> Dictionary:
	if not clients.decline(id):
		return _fail("This request is gone")
	return {"ok": true}


func decline_offer() -> Dictionary:
	if funding.offer.is_empty():
		return _fail("No offer")
	funding.decline(time_h)
	return {"ok": true}


# --- Kennzahlen ----------------------------------------------------------------

func stats() -> Dictionary:
	var it := pool.it_kw()
	var power := 0.0
	var cooling_kw := 0.0
	for s: Dictionary in sites.rented():
		power += (s.grid as PowerGrid).total_kw
		cooling_kw += (s.cooling as Cooling).power_kw()
	return {
		"time_h": time_h, "day": clock.day, "hour": clock.hours,
		"cash": ledger.cash, "available": ledger.available(), "credit_used": ledger.credit_used(),
		"revenue_day": ledger.revenue_per_day(time_h), "opex_day": ledger.opex_per_day(time_h),
		"burn_day": ledger.burn_per_day(time_h), "runway_days": ledger.runway_days(time_h),
		"released": market.released, "model": market.model_name, "quality": market.quality,
		"users": market.users, "subscribers": market.subscribers, "devs": market.devs,
		"mrr": market.mrr() + clients.mrr(), "service": market.service, "demand_ce": market.demand_ce() + clients.reserved_ce(),
		"sub_price": market.sub_price, "api_price": market.api_price, "free_tier": market.free_tier,
		"training": training.public_dict() if training != null else {},
		"training_eta_h": training.eta_hours(ce_training * staff.training_multiplier()) if training != null else INF,
		"ce": ce_total, "ce_nominal": pool.nominal_ce(), "ce_inference": ce_inference,
		"ce_training": ce_training, "ce_research": ce_research, "gpus": pool.working_gpus(),
		"temp": cooling.temp, "outside": cooling.outside, "throttle": cooling.throttle_factor(),
		"critical": cooling.critical, "door_open": cooling.door_open,
		"power_kw": power, "price_kwh": power_price(), "events": events.active_public(),
		"regulation": events.has(&"regulation"), "regulation_blocks": regulation_blocks(),
		"pue": Cooling.pue(it, cooling_kw), "sites_rented": sites.rented().size(),
		"team": staff.size(), "rp": staff.research_points, "research": tech.active,
		"rp_rate": staff.research_rate(tech.active_branch(), ce_research) * (1.0 + modifier(&"rp")),
		"tech_done": tech.done.size(), "site_tier": site_tier,
		"top_major": int(lineup.keys().max()) if not lineup.is_empty() else 0,
		"seed_done": funding.seed_done, "series_a_done": funding.series_a_done, "round": funding.current_round(),
		"offer": funding.offer, "equity": funding.founder_equity,
		"clients": clients.paying(), "client_mrr": clients.mrr(), "client_ce": clients.reserved_ce(),
		"open_orders": orders.open_orders().size(),
		"ref_quality": market.ref_quality, "ref_sub": market.ref_sub_price, "ref_api": market.ref_api_price,
	}


## Öffentlicher Stand der Konkurrenz mit Marktanteilen (für Snapshot und Apps).
func rivals_public() -> Dictionary:
	return rivals.public({"released": market.released, "model": market.model_name, "quality": market.quality,
		"sub": market.sub_price, "api": market.api_price, "users": market.users})


## Kriterien der laufenden Runde (Seed, danach Series A).
func round_criteria() -> Array[Dictionary]:
	return Funding.criteria_a(stats()) if funding.current_round() == &"series_a" else Funding.criteria(stats())


func seed_criteria() -> Array[Dictionary]:
	return Funding.criteria(stats())


# --- Speichern -----------------------------------------------------------------

func to_dict() -> Dictionary:
	return {
		"time_h": time_h, "day": clock.day, "hours": clock.hours, "rng_state": rng.state,
		"ledger": ledger.to_dict(), "grid": grid.to_dict(), "cooling": cooling.to_dict(),
		"pool": pool.to_dict(), "market": market.to_dict(), "staff": staff.to_dict(),
		"orders": orders.to_dict(), "funding": funding.to_dict(),
		"training": training.to_dict() if training != null else {},
		"devices": devices.duplicate(true), "weather": weather_offset,
		"stock": catalog.map(func(o: Dictionary) -> int: return int(o.get("stock", -1))),
		"unlocked": _unlocked.keys(), "tech": tech.to_dict(),
		"lineup": lineup.duplicate(true), "save_mode": save_mode, "rivals": rivals.to_dict(),
		"sites": sites.to_dict(), "events": events.to_dict(), "gone": _gone.keys(),
		"brand": brand.to_dict(), "setup": setup.duplicate(), "clients": clients.to_dict(),
	}


func load_dict(d: Dictionary) -> void:
	time_h = float(d.get("time_h", 0.0))
	clock.day = int(d.get("day", 1))
	clock.hours = float(d.get("hours", 9.0))
	_last_day = clock.day
	rng.state = int(d.get("rng_state", rng.state))
	ledger.load_dict(d.get("ledger", {}))
	grid.load_dict(d.get("grid", {}))
	cooling.load_dict(d.get("cooling", {}))
	sites.load_dict(d.get("sites", {}))
	site_tier = maxi(_base_tier, sites.max_tier())
	pool.load_dict(d.get("pool", {}))
	market.load_dict(d.get("market", {}))
	staff.load_dict(d.get("staff", {}))
	orders.load_dict(d.get("orders", {}))
	funding.load_dict(d.get("funding", {}))
	clients.load_dict(d.get("clients", {}))
	brand.load_dict(d.get("brand", {}))
	setup = (d.get("setup", {}) as Dictionary).duplicate()
	var t: Dictionary = d.get("training", {})
	training = TrainingRun.from_dict(t) if not t.is_empty() else null
	save_mode = StringName(d.get("save_mode", &"normal"))
	if not TrainingRun.SAVE_MODES.has(save_mode):
		save_mode = &"normal"
	devices.clear()
	for dev: Dictionary in (d.get("devices", {}) as Dictionary).values():
		var at := sites.resolve(StringName(dev.get("site", &"")))
		var dg := sites.grid_of(at)
		devices[int(dev.uid)] = {"uid": int(dev.uid), "kind": StringName(dev.kind), "circuit": int(dev.circuit),
			"powered": dg != null and dg.is_powered(int(dev.circuit)), "site": at}
	weather_offset = float(d.get("weather", 0.0))
	var stock: Array = d.get("stock", [])
	for i in mini(stock.size(), catalog.size()):
		catalog[i].stock = int(stock[i])
	_unlocked.clear()
	for id in d.get("unlocked", []):
		_unlocked[StringName(id)] = true
	_gone.clear()
	for id in d.get("gone", []):
		_gone[StringName(id)] = true
	tech.load_dict(d.get("tech", {}))
	rivals.load_dict(d.get("rivals", {}))
	events.load_dict(d.get("events", {}))
	_apply_prices()
	market.demand_boost = events.factor(&"demand")
	_sync_refs()
	_apply_tech()
	lineup.clear()
	var lu: Dictionary = d.get("lineup", {})
	for k in lu:
		lineup[int(k)] = {"minor": int(lu[k].get("minor", 0)), "quality": float(lu[k].get("quality", 0.0))}
	if not d.has("lineup") and market.released:
		# Spielstand aus M2: das veröffentlichte Modell war ein v0
		lineup[0] = {"minor": 0, "quality": market.quality - staff.quality_bonus()}
