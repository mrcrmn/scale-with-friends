class_name GameSim
extends RefCounted
## Wirtschafts- und Technik-Simulation der Firma, ohne Nodes und ohne Szene.
## Läuft nur auf dem Host. Die Welt meldet Spieleraktionen (Einbau, Stecker, Tor …),
## die Simulation liefert Zahlen und Ereignisse zurück (take_events).
##
## Konfiguration (später aus den .tres-Daten gebaut, in Tests als Dictionaries):
##   "catalog":    [{"id", "name", "price", "kind", "hours", "stock", "store" (Laden, in dem es auch steht)}]
##   "hardware":   {id: {"kind" (&"server"/&"gpu"), "ce", "idle_kw", "max_kw", "failure_rate", "gpu_slots"}},
##                 Kühlgeräte (&"fan"/&"ac") mit Werten wie in Cooling.STANDARD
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
## Billiger als dieser Anteil wird ein Training auch mit allen Forschungen nicht
const MIN_BUDGET_FACTOR := 0.3
## Ausreißer: Chance je Checkpoint (sinkt mit jedem Sicherheitspunkt um FLAW_SAFETY),
## Größe als Anteil der Checkpoint-Qualität
const FLAW_CHANCE := 0.3
const FLAW_SAFETY := 0.75
const FLAW_MIN := 0.06
const FLAW_MAX := 0.15
## Buchungstext und Ereignis je abgeschlossener Runde
const CLOSED := {
	&"seed": ["Seed round", &"seed_closed"],
	&"series_a": ["Series A", &"series_a_closed"],
	&"bridge": ["Bridge money", &"bridge_closed"],
}

var clock := DayClock.new(9.0, 20.0)
var time_h := 0.0
var rng := RandomNumberGenerator.new()

var ledger := Ledger.new()
var slots := SlotFloor.new()   ## Automaten im Casino
## Standorte; grid und cooling zeigen auf den Hauptstandort (Garage)
var sites := SiteRoster.new()
var grid := PowerGrid.new()
var cooling := Cooling.new()
var pool := ComputePool.new()
## Schlüsselfertige Racks auf den Stellplätzen der Halle
var floor_racks := TurnkeyFloor.new()
var market := InferenceMarket.new()
var rivals := RivalMarket.new()
## Zufalls- und Story-Ereignisse (Hitzewelle, Netzausfall …)
var events := WorldEvents.new()
var valley := ValleyGrid.new()   ## Stromnetz des Tals, geteilt mit der Stadt (Anbindung: ValleyLink)
var staff := Staff.new()
var orders := OrderBook.new()
var shelves := StoreShelf.new()   ## Läden zum Reingehen: was genommen, aber noch nicht bezahlt ist
var funding := Funding.new()
## Firmenkunden mit Vertrag und SLA (nach der Seed-Runde)
var clients := EnterpriseBook.new()
## Eigene Kraftwerke und Speicher (Strom, ab Etappe 3)
var sources := SourceRoster.new()
var gigs := GigBoard.new()          ## Minijobs: Touren, Tagesgrenzen, Lohn je Spieler
var fishing := FishBook.new()       ## Angeln: Marktpreis, Fangbuch, Pechsträhnen
var taxis := TaxiDesk.new()         ## Robotaxis, die auf einen Menschen warten
var power_market := PowerMarket.new()   ## Überschuss an die Stadt verkaufen (Anbindung: PowerSales)
## Firmenname, Modellfamilie, Logo-Farben (Etappe 7)
var brand := Brand.new()
var training: TrainingRun = null
var training_hours := TrainingHours.new()   ## nur mit günstigem Strom trainieren?
## Gewählter Sicherungsmodus, gilt auch für die nächsten Läufe
var save_mode: StringName = &"normal"
var tech := TechTree.new()
## Standortstufe (1 Garage, 2 Gewerbehalle, 3 Rechenzentrum): höchste gemietete Stufe
var site_tier := 1
var _base_tier := 1
## Veröffentlichte Versionen je Generation: major → {"minor": int, "quality": float (ohne Boni)}
var lineup := {}

## Angebote mit Preis und Tagesbestand
var shop := ShopCatalog.new()
var hardware := {}
var models := {}
var candidates: Array = []
## Kühlgeräte im Raum: uid → {"uid", "kind", "item" (Gegenstand oder nur die Art), "circuit", "powered", "site"}
var devices := {}
## Abweichung der Außentemperatur für den aktuellen Tag
var weather_offset := 0.0
## Wetterlagen und ihre Abfolge; weather_offset kommt als Tagesschwankung dazu
var weather: Weather

## Zuletzt berechnete Rechenleistung je Zweck (für Anzeigen)
var ce_total := 0.0
var ce_inference := 0.0
var ce_training := 0.0
var ce_research := 0.0
var ce_mining := 0.0
## Leistung, die gerade niemand abnimmt (weder Nutzer noch Training)
var ce_idle := 0.0
var coin: CoinMarket
var bench := BenchSuite.new()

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
	coin = CoinMarket.new(int(config.get("seed", 1)))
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
	hardware = (config.get("hardware", {}) as Dictionary).duplicate(true)
	shop = ShopCatalog.new(config.get("catalog", []), hardware)
	models = (config.get("models", {}) as Dictionary).duplicate(true)
	for c: Dictionary in config.get("candidates", []):
		candidates.append(c.duplicate())
	tech = TechTree.new(config.get("tech", []))
	_base_tier = int(config.get("site_tier", 1))
	site_tier = _base_tier
	rivals = RivalMarket.new(config.get("rivals", []), int(config.get("seed", 1)))
	bench = BenchSuite.new(config.get("benchmarks", []), rivals.rivals.map(func(r: Dictionary) -> StringName: return r.id),
		int(config.get("seed", 1)))
	events = WorldEvents.new(config.get("events", []), int(config.get("seed", 1)))
	weather = Weather.new(config.get("weather", {}), int(config.get("seed", 1)))
	events.enabled = bool(config.get("events_enabled", true))
	valley = ValleyGrid.new(config.get("valley", {}), int(config.get("seed", 1)))
	power_market = PowerMarket.new(config.get("power_market", {}), int(config.get("seed", 1)))
	clients = EnterpriseBook.new(int(config.get("seed", 1)))
	_sync_refs()
	_apply_tech()
	_last_day = clock.day
	_roll_weather()
	for s: Dictionary in sites.sites.values():
		(s.cooling as Cooling).temp = outside_temp()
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
	_step_power(dt)
	_step_events()
	PowerSales.step(self, dt)
	ValleyLink.step(self, dt)
	_step_compute(dt)
	_step_team(dt)
	_step_climate(dt)
	_step_failures(dt)
	_emit_all(orders.step(time_h))
	_step_sites()
	_step_turnkey()
	_step_money(dt)
	_check_unlocks()
	var offer := funding.watch_cash(ledger.available(), dt)
	if offer.is_empty():
		offer = funding.check(stats(), time_h)
	if not offer.is_empty():
		_emit(offer)


## Strom: Bedarf je Kreis, Sicherungen prüfen, Versorgung übernehmen.
func _step_power(dt: float) -> void:
	var ce_before := pool.total_ce()
	var any_tripped := false
	TurbineFleet.lift_limits(sites, sources)
	for s: Dictionary in sites.rented():
		var g: PowerGrid = s.grid
		for c: int in g.evaluate(_demand_by_circuit(s.id), dt):
			_emit({"type": &"breaker_tripped", "circuit": c, "site": s.id, "site_name": s.name, "outlet": c - g.sockets()})
			any_tripped = true
		pool.update_power(g, s.id)
		var running: Array = []
		for d: Dictionary in _devices_at(s.id):
			d.powered = g.is_powered(d.circuit)
			if d.powered:
				running.append(device_spec(d.item))
		running.append_array(SiteRoster.running_plants(s))
		(s.cooling as Cooling).units = running
	if any_tripped and pool.total_ce() < ce_before - 0.0001:
		_rollback(&"power")
	_step_sources(dt)


## Eigene Quellen decken den Verbrauch aller Standorte, der Rest kommt aus dem Netz.
func _step_sources(dt: float) -> void:
	var need := 0.0
	for s: Dictionary in sites.rented():
		need += (s.grid as PowerGrid).total_kw
	Renewables.weather(self)
	sources.step(dt, need, {"time_h": time_h, "hour": clock.hours, "sun": sun_share(), "wind": wind_share(), "price_kwh": power_price(),
		"turbine_kw": TurbineFleet.share(sites, sources), "spare_kw": ValleyLink.spare_kw(self)})
	TurbineFleet.watch(self)
	Renewables.step(self, dt)
	PlantDeal.watch(self)


## Verteilt die Rechenleistung auf Firmenkunden, Markt, Training und Forschung (jeder Standort
## rechnet mit seiner eigenen Hitzedrosselung) und bucht, was sie einbringt.
func _step_compute(dt: float) -> void:
	var training_on := training != null and training.is_busy()
	training_hours.step(time_h, clock.hours, sources.demand_kw, Renewables.free_kw(sources), training_on)
	training_on = training_on and (training_hours.open or training.is_evaluating())
	ce_total = 0.0
	for s: Dictionary in sites.rented():
		s.ce = pool.site_ce(s.id, (s.cooling as Cooling).throttle_factor()) * (1.0 + modifier(&"ce"))
		ce_total += float(s.ce)
	var inf := ce_total * float(pool.alloc[&"inference"])
	var trn := ce_total * float(pool.alloc[&"training"])
	ce_research = ce_total * float(pool.alloc[&"research"])
	ce_mining = ce_total * float(pool.alloc[&"mining"])
	if not training_on:
		inf += trn
		trn = 0.0
	if not market.released and training_on:
		trn += inf
		inf = 0.0
	# Firmenkunden zuerst: Verträge haben Vorrang vor Endnutzern und Entwicklern
	var ent_used := _step_clients(dt, inf)
	inf -= ent_used
	_step_rivals()
	var used_inf := _step_market(dt, inf)
	if training_on and inf > used_inf:
		trn += inf - used_inf   # freie Inferenz-Leistung fließt ins Training
	trn *= power_market.training_factor()   # der Stadt versprochen: Das Training läuft langsamer
	ce_idle = 0.0 if training_on else maxf(inf - used_inf, 0.0)
	ce_inference = used_inf + ent_used if market.released else 0.0
	ce_training = trn
	if training_on:
		_step_training(dt)
	_step_mining(dt)
	# Auslastung bestimmt den Stromverbrauch des nächsten Schritts
	pool.utilization = clampf((used_inf + trn + ce_research + ce_mining) / ce_total, 0.0, 1.0) if ce_total > 0.0 else 0.0


## Blobcoins schürfen: Der Ertrag wird sofort verkauft.
func _step_mining(dt: float) -> void:
	var evs := coin.step(dt)
	if pool.working_gpus() > 0:
		_emit_all(evs)   # Ohne Karten interessiert der Kurs niemanden
	if ce_mining > 0.0:
		ledger.book(coin.income_per_hour(ce_mining) * dt * ECON_SCALE, &"mining", "Blobcoin mining", time_h)


## Firmenkunden bedienen; gibt die verbrauchte Leistung zurück.
func _step_clients(dt: float, ce: float) -> float:
	clients.enabled = funding.seed_done and market.released
	clients.titans = sites.is_rented(TurnkeyFloor.DATACENTER)
	var r := clients.step(dt, time_h, ce, market.quality, staff.sales_skill())
	ledger.book(float(r.income) * ECON_SCALE, &"firmen", "Enterprise contracts", time_h)
	if float(r.credit) > 0.0:
		ledger.book(-float(r.credit), &"gutschrift", "SLA credits", time_h)
	_emit_all(r.events)
	return float(r.used_ce)


## Endnutzer und Entwickler bedienen; gibt die verbrauchte Leistung zurück.
func _step_market(dt: float, ce: float) -> float:
	var r := market.step(dt, ce)
	ledger.book(float(r.abo) * ECON_SCALE, &"abo", "Subscriptions", time_h)
	ledger.book(float(r.api) * ECON_SCALE, &"api", "API usage", time_h)
	return float(r.used_ce)


func _step_training(dt: float) -> void:
	_train_with(ce_training * staff.training_multiplier(), dt)


## Rechnet den laufenden Lauf sofort bis zu diesem Anteil durch (Startoption --train).
func rush_training(share: float) -> void:
	if training == null or training.is_done():
		return
	var left := training.budget_ce_h * clampf(share, 0.0, 1.0) - training.progress_ce_h
	if left > 0.0:
		_train_with(left / (1.0 - training.overhead()) * 1.0001, 1.0)


func _train_with(ce: float, dt: float) -> void:
	var evs := training.step(ce, dt, staff.research_skill())
	for e: Dictionary in evs:
		if e.type == &"checkpoint" or e.type == &"training_done":
			_roll_flaw()
			e.quality = float(e.quality) + release_bonus()
			if e.type == &"training_done":
				e.result = training_result()
	_emit_all(evs)


func _step_team(dt: float) -> void:
	var paid := ledger.available() > 0.0
	ledger.book(-staff.salary_per_hour() * dt * ECON_SCALE, &"gehalt", "Salaries", time_h)
	staff.step(dt, paid)
	_research(dt)


## Wärme und Nachbarschaft je Standort, dazu Strom und Miete.
func _step_climate(dt: float) -> void:
	weather.step(dt, clock.total_hours())
	var outside := outside_temp()
	var kwh := sources.bought_kw * dt * ECON_SCALE
	for s: Dictionary in sites.rented():
		var cool: Cooling = s.cooling
		var was_critical := cool.critical
		var heat := (pool.heat_kw(s.id) + cool.fan_heat_kw()) * maxf(0.2, 1.0 + modifier(&"heat"))
		cool.step(dt, heat, outside)
		if cool.critical != was_critical:
			_emit({"type": &"overheat" if cool.critical else &"cooled_down", "temp": cool.temp, "site": s.id, "site_name": s.name})
		_step_footprint(s, dt)
	ledger.book(-kwh * power_price(), &"strom", "Electricity", time_h)
	ledger.book(-sources.cost_h * dt * ECON_SCALE, &"strom", "Own power plants", time_h)
	ledger.book(-sites.rent_per_hour() * dt * ECON_SCALE, &"miete", "Rent", time_h)


## GPU-Ausfälle (Hitze zählt je Standort)
func _step_failures(dt: float) -> void:
	var failed: Array[int] = []
	for s: Dictionary in sites.rented():
		var hot := 1.0 + maxf(0.0, (s.cooling as Cooling).temp - HOT_FAILURE_FROM) / 5.0
		failed.append_array(pool.roll_failures(dt, hot, rng, s.id))
	for uid: int in failed:
		if TurnkeyFloor.owns(uid):
			var spot := TurnkeyFloor.spot_of(uid)
			_emit({"type": &"tray_failed", "spot": spot, "name": floor_racks.at(spot).get("name", "")})
		else:
			_emit({"type": &"gpu_failed", "uid": uid})
	if not failed.is_empty():
		_rollback(&"gpu")


func _step_money(dt: float) -> void:
	ledger.step(dt * ECON_SCALE, time_h)
	if ledger.available() < 0.0 and not _overdrawn:
		_overdrawn = true
		_emit({"type": &"overdrawn", "cash": ledger.cash})
	elif ledger.available() > 0.0:
		_overdrawn = false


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


## Forschungspunkte sammeln und ins aktive Ziel stecken.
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
	shop.refill(events.factor(&"gpu_stock"))
	_emit({"type": &"new_day", "day": clock.day})


## Konkurrenten vorrücken; Releases kaufen knappe GPUs auf, Überraschungs-Releases
## kosten Kunden. Danach gelten die neuen Vergleichswerte im Markt.
func _step_rivals() -> void:
	rivals.watch(market.quality if market.released else 0.0, RivalPace.mercy(funding.seed_done, funding.series_a_done))
	var evs := rivals.step(time_h)
	if evs.is_empty():
		return
	for e: Dictionary in evs:
		if e.type == &"rival_released" and bool(e.shock) and market.released:
			market.shock()
		_emit(e)
		if e.type == &"rival_released":
			_gpu_buyout(e)
			bench.reroll_rival(e.rival)
			_sync_leads(e)
	_sync_refs()


func _sync_refs() -> void:
	market.ref_quality = rivals.ref_quality()
	market.ref_sub_price = rivals.ref_sub_price()
	market.ref_api_price = rivals.ref_api_price()


## Prüft, bei welchen Benchmarks das eigene Modell jetzt führt, und gibt den Bonus dafür weiter.
## cause ist das Release, das die Ränge verschoben hat; ohne Ursache (Laden) gibt es keine Meldung.
func _sync_leads(cause := {}) -> void:
	var change := bench.update_leads(bench_board())
	var count := bench.leads.size()
	market.crown_demand = 1.0 + BenchSuite.crown_demand(count)
	market.crown_premium = BenchSuite.crown_premium(count)
	if cause.is_empty():
		return
	if not (change.won as Array).is_empty():
		_emit({"type": &"bench_won", "names": change.won, "leads": count, "model": market.model_name,
			"demand": BenchSuite.crown_demand(count), "premium": BenchSuite.crown_premium(count)})
	if not (change.lost as Array).is_empty():
		_emit({"type": &"bench_lost", "names": change.lost, "leads": count, "by": String(cause.get("name", "")),
			"model": String(cause.get("model", ""))})


## Ranglisten aller Benchmarks mit dem veröffentlichten eigenen Modell (siehe BenchSuite.board).
func bench_board() -> Array:
	if not market.released:
		return bench.board(rivals.rivals)
	return bench.board(rivals.rivals, {"name": brand.company, "model": market.model_name, "quality": market.quality,
		"edge": bench.live_edge})


## Stärken des Modells, das gerade trainiert: erforschte Knoten, Spezialisten und das Glück des Laufs.
func _training_edge() -> Dictionary:
	var nodes := {}
	for id: StringName in tech.done:
		var branch: StringName = tech.nodes.get(id, {}).get("branch", &"")
		nodes[branch] = int(nodes.get(branch, 0)) + 1
	return BenchSuite.edges(bench.focus(nodes, staff.specialists()), training.bench_luck)


## Wie gut der beste Checkpoint geworden ist, zusammengesetzt aus Plan, Glück, Forschung und Team,
## und wie er in den Benchmarks abschneidet. Leer ohne Checkpoint. Ein versteckter Ausreißer steckt
## nicht darin: Die Werte sind selbst gemessen, die Wahrheit zeigt erst die Evaluation.
func training_result() -> Dictionary:
	if training == null or training.reached <= 0:
		return {}
	var known_flaw := training.flaw if training.evaluated else 0.0
	var raw := training.best_quality()
	var team := staff.quality_bonus()
	var research := modifier(&"quality")
	var q := raw - known_flaw + team + research
	var plan := training.planned_quality()
	return {"name": brand.model_title(training.display_name), "done": training.is_done(),
		"quality": q, "plan": plan, "luck": raw - plan, "team": team, "research": research, "flaw": known_flaw,
		"span": training.luck_range(), "evaluated": training.evaluated,
		"live_quality": market.quality if market.released else 0.0,
		"board": bench.board(rivals.rivals, {"name": brand.company, "model": brand.model_title(training.display_name),
			"quality": q, "edge": _training_edge()})}


## Benchmarks für Snapshot und Apps
func bench_public() -> Dictionary:
	var count := bench.leads.size()
	return {"board": bench_board(), "leads": count, "demand": BenchSuite.crown_demand(count),
		"premium": BenchSuite.crown_premium(count)}


## Ein Konkurrenz-Release leert knappe GPU-Bestände (Anteil gpu_buyout, bis zum nächsten Tag).
func _gpu_buyout(release: Dictionary) -> void:
	var share := float(release.get("gpu_buyout", 0.5))
	var taken := shop.buy_out_gpus(share)
	if taken > 0:
		_emit({"type": &"rival_gpu_buyout", "rival": release.rival, "name": release.name, "count": taken, "all": share >= 1.0})


## Strompreis jetzt (Tageskurve mal Ereignisse wie Hitzewelle; Großkunden zahlen den Tagesmarkt).
func power_price() -> float:
	return PowerGrid.price_at(clock.hours) * events.factor(&"power_price") * ValleyLink.price_factor(self)


# --- Ereignisse ------------------------------------------------------------------

## Was für die Auslosung gerade gilt (siehe EventData.requires).
func event_flags() -> Dictionary:
	return {&"released": market.released, &"seed": funding.seed_done, &"team": staff.size() > 0,
		&"outage": market.released and market.service < 0.85, &"recruit": not conference_candidate().is_empty()}


func _step_events() -> void:
	var evs := events.step(time_h, event_flags())
	for e: Dictionary in evs:
		EventEffects.apply(self, e)
	weather.follow_heat(events.window(&"outside_temp"), clock.total_hours() - time_h, clock.total_hours())
	market.demand_boost = events.factor(&"demand")


## Startet ein Ereignis sofort (Startargument --event, Sandbox, Tests).
func force_event(id: StringName) -> Dictionary:
	if not events.defs.has(id):
		return _fail("Unknown event")
	EventEffects.apply(self, events.start(id, time_h))
	market.demand_boost = events.factor(&"demand")
	return {"ok": true}


## Wer auf der Konferenz ansprechbar ist (leer: niemand mehr)
func conference_candidate() -> Dictionary:
	for c: Dictionary in candidates:
		var id := StringName(c.id)
		if StringName(c.get("unlock", &"")) == &"conference" and not _unlocked.has(id) and not _gone.has(id):
			return c
	return {}


## Neue Modellgenerationen brauchen während einer Regulierung eine Evaluierung oder Sicherheitsforschung.
func regulation_blocks() -> bool:
	if not events.has(&"regulation") or training == null:
		return false
	if lineup.has(training.major) or training.evaluated:
		return false
	return modifier(&"safety") <= 0.0


func _roll_weather() -> void:
	weather_offset = rng.randf_range(-3.0, 3.0)


# Wetter für einen Zeitpunkt (Spielstunden seit Tag 1, ohne Angabe jetzt), z. B. für Solar und Wind

func sun_share(at := -1.0) -> float:
	return weather.sun_share(at if at >= 0.0 else clock.total_hours())


func wind_share(at := -1.0) -> float:
	return weather.wind_share(at if at >= 0.0 else clock.total_hours())


func outside_temp(at := -1.0) -> float:
	var t := at if at >= 0.0 else clock.total_hours()
	var today := weather_offset if Weather.day_of(t) == clock.day else 0.0
	return Cooling.outside_temp(fposmod(t, 24.0), today + events.offset(&"outside_temp") + float(weather.at(t).temp))


func _devices_at(site: StringName) -> Array:
	return devices.values().filter(func(d: Dictionary) -> bool: return d.site == site)


func _demand_by_circuit(site := &"") -> Dictionary:
	site = sites.resolve(site)
	var d := pool.demand_by_circuit(site)
	var cool := sites.cooling_of(site)
	for dev: Dictionary in _devices_at(site):
		if dev.circuit < 0:
			continue
		d[dev.circuit] = float(d.get(dev.circuit, 0.0)) + cool.draw_kw(device_spec(dev.item))
	for p: Dictionary in sites.get_site(site).get("plants", []):
		d[p.circuit] = float(d.get(p.circuit, 0.0)) + cool.draw_kw(p)
	return d


func _check_unlocks() -> void:
	for id: StringName in sites.order:
		var s: Dictionary = sites.sites[id]
		if s.rented or s.announced or not SiteRoster.is_unlocked(s, _site_flags()):
			continue
		s.announced = true
		_emit({"type": &"site_available", "site": id, "name": s.name, "tier": s.tier,
			"rent_month": s.rent_month, "deposit": s.deposit, "build_h": s.build_h})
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
		&"conference", &"favor":
			return false
		_:
			return true


## Jemand aus dem Tal empfiehlt einen Bewerber (Dank für einen Gefallen).
func recommend(id: StringName) -> void:
	var c := find_candidate(id)
	if c.is_empty() or _unlocked.has(id) or _gone.has(id):
		return
	_unlocked[id] = true
	_emit({"type": &"candidate_available", "candidate": c, "favor": true})


## Ereignis aus der Welt für Telefon und Meldungen.
func report(e: Dictionary) -> void:
	_emit(e)


func _emit(e: Dictionary) -> void:
	e.t = time_h
	_events.append(e)


func _emit_all(list: Array) -> void:
	for e: Dictionary in list:
		_emit(e)


## Holt alle Ereignisse seit dem letzten Aufruf ab.
func take_events() -> Array[Dictionary]:
	var out := _events
	_events = []
	return out


# --- Spieleraktionen ---------------------------------------------------------
## Alle Aktionen geben {"ok": bool, "reason": String, …} zurück.

func _fail(reason: String) -> Dictionary:
	return {"ok": false, "reason": reason}


## Gültiges Angebot für einen Gegenstand (leer: gibt es nicht).
func find_offer(item_id: StringName) -> Dictionary:
	return shop.find(item_id, sites, _shop_flags())


## Angebote, die der Shop gerade zeigt (je Gegenstand das gültige).
func shop_offers() -> Array:
	return shop.visible(sites, _shop_flags())


## Was Angebote mit „unlock“ freischaltet: Meilensteine und fertige Forschung.
func _shop_flags() -> Dictionary:
	var flags := milestone_flags()
	for id: StringName in tech.done:
		flags[id] = true
	return flags


## to: gewünschter Standort; ob die Ware dorthin darf, entscheidet ShipTo.
func order(item_id: StringName, qty := 1, to := &"") -> Dictionary:
	var offer := find_offer(item_id)
	if offer.is_empty():
		return _fail("Not for sale")
	qty = maxi(qty, 1)
	var turnkey := StringName(offer.get("kind", &"")) == TurnkeyFloor.KIND
	if turnkey and free_floor(StringName(offer.get("site", TurnkeyFloor.HALL))) < qty:
		return _fail("No free floor spot. Trade in an old rack first")
	var total := float(offer.price) * qty
	if not ledger.spend(total, &"einkauf", "%d× %s" % [qty, offer.name], time_h):
		return _fail("Not enough money")
	# Die Schwerlast-Spedition kommt pünktlich und verwechselt nichts
	var o := orders.place(offer, qty, time_h, null if turnkey else rng, 1.0 if turnkey else events.factor(&"delivery"),
		ShipTo.target(offer, StringName((hardware.get(item_id, {}) as Dictionary).get("kind", &"")), sites.rented(), to))
	_emit({"type": &"order_placed", "order": o})
	return {"ok": true, "order": o}


## Angebot im Regal eines Ladens (leer: gibt es dort nicht oder noch nicht)
func store_offer(item_id: StringName) -> Dictionary:
	return shop.in_store(item_id, sites, _shop_flags())


## Im Laden ein Stück aus dem Regal nehmen; uid ist die Nummer des Gegenstands in der Welt.
func take_from_shelf(item_id: StringName, uid: int) -> Dictionary:
	var offer := store_offer(item_id)
	if offer.is_empty():
		return _fail("Not for sale")
	return {"ok": true} if shelves.take(uid, offer) else _fail("Sold out. Back tomorrow")


## Genommenes, das niemand bezahlt hat, steht wieder im Regal.
func put_back(uid: int) -> bool:
	return shelves.cart.has(uid) and shelves.put_back(uid, store_offer(shelves.cart[uid].item))


## Kasse: Alles, was die Gruppe in diesem Laden genommen hat, zusammen bezahlen oder gar nichts.
## Ergebnis: {ok, uids, total, count}
func pay_store(store: StringName) -> Dictionary:
	var bill := shelves.bill(store)
	if int(bill.count) == 0:
		return _fail("Nothing to pay")
	if not ledger.can_afford(float(bill.total)):
		return _fail("Not enough money")
	for line: Dictionary in bill.lines:
		ledger.book(-float(line.total), &"einkauf", "%d× %s" % [line.qty, line.name], time_h)
		orders.add_bought(line, StoreShelf.title(store), time_h)
	_emit({"type": &"store_paid", "store": store, "total": bill.total, "count": bill.count})
	return {"ok": true, "uids": shelves.clear(store), "total": bill.total, "count": bill.count}


## Nach dem Laden eines Spielstands: Unbezahltes liegt wieder im Regal.
func clear_carts() -> void:
	for uid: int in shelves.cart.keys():
		put_back(uid)


## Freie Stellplätze an einem Standort abzüglich der Racks, die schon dorthin unterwegs sind.
func free_floor(site: StringName) -> int:
	return floor_racks.free_spots(orders.pending(TurnkeyFloor.KIND, site), site)


## Stellt angekommene Komplett-Racks auf freie Plätze. Steht der Van im Weg, wartet die Spedition.
func _step_turnkey() -> void:
	for o: Dictionary in orders.orders:
		if o.kind != TurnkeyFloor.KIND or o.status != OrderBook.ANGEKOMMEN:
			continue
		var offer_name := String(o.name)
		var site := StringName(o.get("site", &""))
		if site == &"":
			site = TurnkeyFloor.HALL   # Bestellung aus einem älteren Spielstand
		while int(o.get("placed", 0)) < int(o.qty):
			var spot := floor_racks.place(o.item_id, offer_name, float(o.total) / maxi(int(o.qty), 1), site)
			if spot < 0:
				if not bool(o.get("waiting", false)):
					o.waiting = true
					_emit({"type": &"turnkey_blocked", "name": offer_name, "site": site})
				break
			o.placed = int(o.get("placed", 0)) + 1
			_emit({"type": &"turnkey_placed", "spot": spot, "name": offer_name, "item": o.item_id, "site": site})
		if int(o.get("placed", 0)) >= int(o.qty):
			orders.mark_received(o.id)


## Handgriffe am Komplett-Rack: auspacken, einschalten, Einschübe tauschen, in Zahlung geben.
func turnkey_action(spot: int, what: StringName) -> Dictionary:
	var rack := floor_racks.at(spot)
	if rack.is_empty():
		return _fail("Nothing on this spot")
	var title := String(rack.name)
	match what:
		TurnkeyFloor.UNPACK:
			if not floor_racks.unpack(spot):
				return _fail("Already unpacked")
		TurnkeyFloor.POWER:
			var at := TurnkeyFloor.site_of(spot)
			var g := sites.grid_of(at)
			var feed := TurnkeyFloor.feed_of(spot)
			if g == null or feed >= g.feeds:
				return _fail("No busbar here")
			if rack.state != TurnkeyFloor.OPEN:
				return _fail("Unpack it first" if rack.state == TurnkeyFloor.CRATE else "Already running")
			var spec: Dictionary = hardware.get(rack.item, {})
			if not _hookup_carries(at, spec):
				return _fail("The grid connection can't carry this. Order a bigger one in the Property app")
			floor_racks.power_up(spot, spec, pool, g.sockets() + feed)
		TurnkeyFloor.SERVICE:
			var dead := floor_racks.dead_trays(spot, pool)
			if dead == 0:
				return _fail("All trays are fine")
			if not ledger.spend(floor_racks.service_cost(spot, pool), &"einkauf", "%d× tray, %s" % [dead, title], time_h):
				return _fail("Not enough money")
			floor_racks.service(spot, pool)
		TurnkeyFloor.TRADE_IN:
			ledger.book(floor_racks.trade_in_value(spot), &"einkauf", "Trade-in, %s" % title, time_h)
			floor_racks.clear(spot, pool)
		_:
			return _fail("Unknown command")
	_emit({"type": &"turnkey_changed", "spot": spot, "what": what, "name": title})
	return {"ok": true}


## Casino: ein Automat dreht. Den Gewinn bucht step_slots, wenn die Walzen stehen.
func play_slots(machine: int, bet: int) -> Dictionary:
	var r := slots.play(machine, bet, ledger, time_h)
	if r.ok:
		_emit({"type": &"slot_spin", "machine": machine, "bet": bet, "stops": r.stops, "payout": r.payout})
	return r


## Bar: ein Getränk aus der Firmenkasse. Wer es bekommt, regelt die Welt (FunSync).
func order_drink(id: StringName) -> Dictionary:
	return BarTab.order(id, ledger, time_h)


## Van reparieren (DamageSync): nur mit Geld, das da ist.
func pay_repair(price: int) -> Dictionary:
	if ledger.cash < price:
		return _fail("Not enough cash to fix the van")
	ledger.book(-float(price), &"van", "Van repair", time_h)
	return {"ok": true}


## Nur Host, echte Sekunden: laufende Drehungen zu Ende bringen.
func step_slots(seconds: float) -> void:
	for r in slots.step(seconds, ledger, time_h):
		if r.win > 0.0:
			_emit({"type": &"slot_win", "machine": r.machine, "bet": r.bet, "amount": r.win, "payout": r.payout})


## Der Paketbote hat die Ware an die Tür gestellt.
func order_delivered(order_id: int) -> Dictionary:
	if not orders.hand_over(order_id):
		return _fail("Nothing to deliver")
	var o := orders.get_order(order_id)
	_emit({"type": &"order_arrived", "order": o, "handed": true})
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
	pool.servers[uid].wear = ComputePool.wear_of(spec)
	pool.servers[uid].heat_share = float(spec.get("heat_share", 1.0))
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


## Werte eines Kühlgeräts nach der id des Gegenstands; die bloße Art (&"fan", &"ac") steht für das
## Standardgerät. Leer, wenn es kein Kühlgerät ist.
func device_spec(item: StringName) -> Dictionary:
	var spec: Dictionary = hardware.get(item, {})
	return spec if Cooling.STANDARD.has(spec.get("kind", &"")) else Cooling.STANDARD.get(item, {})


## Stellt ein Kühlgerät auf; item wie in device_spec.
func add_device(uid: int, item: StringName, circuit := -1, site := &"") -> Dictionary:
	var spec := device_spec(item)
	if spec.is_empty():
		return _fail("Unknown device")
	devices[uid] = {"uid": uid, "kind": spec.kind, "item": item, "circuit": circuit, "powered": false, "site": sites.resolve(site)}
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


## Was Standorte freischaltet: Finanzierungsrunden und fertige Forschung.
func _site_flags() -> Dictionary:
	var flags := {&"seed": funding.seed_done, &"series_a": funding.series_a_done}
	for id: StringName in tech.done:
		flags[id] = true
	return flags


## Volllast eines Standorts mit ausbaubarem Anschluss (kW): alle laufenden Rack-Reihen samt Kühlung,
## dazu wahlweise eine weitere. Danach richtet sich, ob der Anschluss noch reicht.
func planned_kw(site: StringName, plus: Dictionary = {}) -> float:
	var s := sites.get_site(site)
	if s.is_empty():
		return 0.0
	var specs: Array = [plus] if not plus.is_empty() else []
	for i: int in TurnkeyFloor.spots_at(site):
		if floor_racks.state(i) == TurnkeyFloor.ON:
			specs.append(hardware.get(floor_racks.at(i).item, {}))
	var kw := 0.0
	var heat := 0.0
	for spec: Dictionary in specs:
		kw += float(spec.get("max_kw", 0.0))
		heat += float(spec.get("max_kw", 0.0)) * float(spec.get("heat_share", 1.0))
	var cool_kw := 0.0
	var plant_kw := 0.0
	for p: Dictionary in s.plants:
		cool_kw += float(p.cool_kw)
		plant_kw += float(p.power_kw)
	return kw + (plant_kw * clampf(heat / cool_kw, Cooling.STANDBY, 1.0) if cool_kw > 0.0 else 0.0)


## Trägt der Netzanschluss eine weitere Rack-Reihe? Ein fester Hausanschluss wird nicht geprüft,
## dort fliegt wie gewohnt die Sicherung.
func _hookup_carries(site: StringName, spec: Dictionary) -> bool:
	var s := sites.get_site(site)
	return not (s.hookup as Hookup).exists() or planned_kw(site, spec) <= (s.grid as PowerGrid).site_kw


## Baustellen und bestellte Netzausbauten, deren Zeit um ist
func _step_sites() -> void:
	for id: StringName in sites.finished(time_h):
		_open_site(id)
	for s: Dictionary in sites.rented():
		var hookup: Hookup = s.hookup
		if hookup.step(time_h):
			(s.grid as PowerGrid).site_kw = hookup.kw() + TurbineFleet.extra_kw(sources, s.id)
			_emit({"type": &"hookup_ready", "site": s.id, "site_name": s.name, "kw": hookup.kw()})


## Bestellt die nächste Ausbaustufe des Netzanschlusses.
func order_hookup(id: StringName) -> Dictionary:
	var s := sites.get_site(id)
	if s.is_empty() or not s.rented:
		return _fail("Unknown site")
	var hookup: Hookup = s.hookup
	var problem := hookup.problem()
	if problem != "":
		return _fail(problem)
	var up := hookup.next()
	if not ledger.spend(float(up.cost), &"bau", "Grid connection: %s" % s.name, time_h):
		return _fail("Not enough money")
	hookup.order(time_h, ValleyLink.wait_factor(self, id))
	_emit({"type": &"hookup_ordered", "site": id, "site_name": s.name, "kw": up.kw, "hours": hookup.ready_h - time_h})
	return {"ok": true}


## Mietet einen weiteren Standort: Kaution sofort, Miete laufend je Spieltag. Ein Standort mit Bauzeit
## wird erst gebaut; dann ist deposit der Baupreis und die Miete läuft ab der Fertigstellung.
func rent_site(id: StringName) -> Dictionary:
	var problem := sites.rent_problem(id, _site_flags())
	if problem != "":
		return _fail(problem)
	var s := sites.get_site(id)
	var build := float(s.build_h) > 0.0
	if not ledger.spend(float(s.deposit), &"bau" if build else &"kaution", ("Construction: %s" if build else "Deposit: %s") % s.name, time_h):
		return _fail("Not enough money")
	if build:
		sites.start_building(id, time_h)
		_emit({"type": &"site_building", "site": id, "name": s.name, "tier": s.tier, "hours": s.build_h})
	else:
		_open_site(id)
	return {"ok": true}


## Der Standort gehört ab jetzt dazu. Die Standortstufe steigt (Gewerbehalle schaltet v2 frei).
func _open_site(id: StringName) -> void:
	var s := sites.get_site(id)
	sites.rent(id)
	(s.cooling as Cooling).temp = outside_temp()
	site_tier = maxi(_base_tier, sites.max_tier())
	_emit({"type": &"site_rented", "site": id, "name": s.name, "tier": s.tier, "rent_month": s.rent_month,
		"built": float(s.build_h) > 0.0})


## Nachbarschaft: Lärm und Strom des Standorts bewegen seinen Fußabdruck; ein Stufenwechsel
## wird zur Meldung (Zettel, Schilder, Protest – oder wieder Ruhe).
func _step_footprint(s: Dictionary, dt: float) -> void:
	var fp: Footprint = s.footprint
	var cool: Cooling = s.cooling
	var before := fp.stage
	var inputs := {"device_noise": cool.noise() + TurbineFleet.noise(sources, s.id), "it_kw": pool.it_kw(s.id),
		"power_kw": (s.grid as PowerGrid).total_kw, "door_open": cool.door_open, "hour": clock.hours}
	if fp.step(dt, inputs):
		_emit_neighbors(s, before)


func _emit_neighbors(s: Dictionary, before: int) -> void:
	var stage: int = (s.footprint as Footprint).stage
	_emit({"type": &"neighbors", "site": s.id, "site_name": s.name, "stage": stage, "up": stage > before,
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
		_emit_neighbors(s, before)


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
		var hookup: Hookup = s.hookup
		var up := hookup.next()
		out.append({"id": id, "name": s.name, "tier": int(s.tier), "rented": bool(s.rented),
			"available": SiteRoster.is_unlocked(s, flags), "missing": SiteRoster.missing(s, flags),
			"build_h": float(s.build_h), "building": sites.is_building(id), "progress": sites.build_progress(id, time_h),
			"ready_in_h": maxf(float(s.ready_h) - time_h, 0.0),
			"hookup": {} if not hookup.exists() else {"kw": hookup.kw(), "planned_kw": planned_kw(id),
				"next_kw": float(up.get("kw", 0.0)), "cost": float(up.get("cost", 0.0)), "hours": float(up.get("hours", 0.0)) * ValleyLink.wait_factor(self, id),
				"pending": hookup.is_pending(), "ready_in_h": maxf(hookup.ready_h - time_h, 0.0), "progress": hookup.progress(time_h)},
			"feeds": g.feeds, "feed_kw": g.feed_kw,
			"rent_month": float(s.rent_month), "deposit": float(s.deposit), "racks": int(s.racks),
			"circuits": g.sockets(), "circuit_kw": g.circuit_kw, "site_kw": g.site_kw,
			"power_kw": g.total_kw, "tripped": tripped, "main_tripped": g.main_tripped,
			"temp": c.temp, "throttle": c.throttle_factor(), "critical": c.critical, "door_open": c.door_open,
			"ce": float(s.ce), "gpus": int(n.gpus), "servers": int(n.servers), "turnkey": int(n.turnkey),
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
		"save_mode": save_mode, "fortune": bench.roll_fortune(), "bench_luck": bench.roll_luck()})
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
	if training.shipped >= training.reached:
		return _fail("This checkpoint is already live")
	var known := training.flaw if training.evaluated else 0.0
	if market.released and raw - known + release_bonus() <= market.quality + 0.01:
		return _fail("The live model is already this good")
	training.shipped = training.reached
	var flaw := training.flaw
	var scandal := flaw > 0.0 and not training.evaluated
	var q := raw - flaw + release_bonus()
	var first := not market.released
	var new_major := not lineup.has(training.major)
	var title := brand.model_title(training.display_name)
	if not market.released or q >= market.quality:
		bench.live_edge = _training_edge()
	market.release(title, q, new_major)
	lineup[training.major] = {"minor": training.minor, "quality": raw - flaw}
	_emit({"type": &"model_released", "model": training.model_id, "name": title,
		"quality": q, "first": first, "major": new_major, "flaw": flaw, "company": brand.company})
	if scandal:
		market.scandal()
		_emit({"type": &"release_scandal", "name": title, "flaw": flaw})
	_sync_leads({"name": brand.company, "model": title})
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
		&"team": staff.size() > 0, &"second_site": sites.rented().size() > 1, &"series_a": funding.series_a_done,
		&"taxi_hero": taxis.helped >= TaxiDesk.HERO}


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

func budget_factor() -> float:
	return maxf(MIN_BUDGET_FACTOR, 1.0 + modifier(&"budget"))


## Die nächste trainierbare Version der Generation model_id (siehe ModelVersions.next), leer = unbekannt
func version_spec(model_id: StringName) -> Dictionary:
	return ModelVersions.next(model_id, models, lineup, tech, site_tier, budget_factor())


## Nächste Versionen aller Generationen, nach Generation sortiert.
func version_options() -> Array:
	var out := models.keys().map(version_spec)
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.major) < int(b.major))
	return out


func set_prices(sub: float, api: float) -> Dictionary:
	market.set_prices(sub, api)
	return {"ok": true}


func set_free_tier(on: bool) -> Dictionary:
	market.free_tier = on
	return {"ok": true}


func set_allocation(inference: float, train: float, research: float, mining := 0.0) -> Dictionary:
	pool.set_allocation(inference, train, research, mining)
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
	var closed: Array = CLOSED[round_id]
	ledger.book(amount, &"finanzierung", closed[0], time_h)
	_emit({"type": closed[1], "amount": amount})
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
		"ce_training": ce_training, "ce_research": ce_research, "ce_mining": ce_mining, "ce_idle": ce_idle,
		"coin": {"price": coin.price(), "trend": coin.trend(), "history": coin.history.duplicate(),
			"income_h": coin.income_per_hour(ce_mining) * ECON_SCALE,
			# Was eine zusätzliche CE gerade einbrächte und was ihr Strom kostet
			"earn_ce": (coin.income_per_hour(ce_mining + 1.0) - coin.income_per_hour(ce_mining)) * ECON_SCALE,
			"power_ce": pool.load_kw_per_ce() * power_price() * ECON_SCALE},
		"gpus": pool.working_gpus(),
		"temp": cooling.temp, "outside": cooling.outside, "throttle": cooling.throttle_factor(),
		"critical": cooling.critical, "door_open": cooling.door_open,
		"power_kw": power, "price_kwh": power_price(), "own_kw": sources.own_kw, "source_cost_h": sources.cost_h, "surplus_kw": sources.surplus_kw, "sources": sources.public(), "events": events.active_public(),
		"regulation": events.has(&"regulation"), "regulation_blocks": regulation_blocks(),
		"pue": Cooling.pue(it, cooling_kw), "sites_rented": sites.rented().size(),
		"team": staff.size(), "rp": staff.research_points, "research": tech.active,
		"rp_rate": staff.research_rate(tech.active_branch(), ce_research) * (1.0 + modifier(&"rp")),
		"tech_done": tech.done.size(), "site_tier": site_tier,
		"top_major": int(lineup.keys().max()) if not lineup.is_empty() else 0,
		"seed_done": funding.seed_done, "series_a_done": funding.series_a_done, "round": funding.current_round(),
		"offer": funding.offer, "equity": funding.founder_equity,
		"clients": clients.paying(), "client_mrr": clients.mrr(), "client_ce": clients.reserved_ce(),
		"open_orders": orders.open_orders().size(), "training_hours": training_hours.to_dict(),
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
		"devices": devices.duplicate(true), "weather": weather_offset, "sky": weather.to_dict(),
		"stock": shop.stock(), "carts": shelves.to_dict(),
		"unlocked": _unlocked.keys(), "tech": tech.to_dict(),
		"lineup": lineup.duplicate(true), "save_mode": save_mode, "rivals": rivals.to_dict(),
		"sites": sites.to_dict(), "events": events.to_dict(), "gone": _gone.keys(),
		"brand": brand.to_dict(), "setup": setup.duplicate(), "clients": clients.to_dict(),
		"slots": slots.to_dict(), "coin": coin.to_dict(), "bench": bench.to_dict(),
		"floor_racks": floor_racks.to_dict(),
		"sources": sources.to_dict(), "valley": valley.to_dict(), "power_market": power_market.to_dict(),
		"training_hours": training_hours.to_dict(), "gigs": gigs.to_dict(),
		"fishing": fishing.to_dict(), "taxis": taxis.to_dict(),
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
	floor_racks.load_dict(d.get("floor_racks", {}))
	sources.load_dict(d.get("sources", {}))
	TurbineFleet.lift_limits(sites, sources)
	training_hours.load_dict(d.get("training_hours", {}))
	market.load_dict(d.get("market", {}))
	staff.load_dict(d.get("staff", {}))
	orders.load_dict(d.get("orders", {}))
	funding.load_dict(d.get("funding", {}))
	clients.load_dict(d.get("clients", {}))
	slots.load_dict(d.get("slots", {}))
	coin.load_dict(d.get("coin", {}))
	brand.load_dict(d.get("brand", {}))
	valley.load_dict(d.get("valley", {}))
	power_market.load_dict(d.get("power_market", {}))
	gigs.load_dict(d.get("gigs", {}))
	fishing.load_dict(d.get("fishing", {}))
	taxis.load_dict(d.get("taxis", {}))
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
		# Ältere Spielstände kennen nur die Art, andere nennen vielleicht ein Gerät, das es nicht mehr gibt
		var item := StringName(dev.get("item", dev.kind))
		if device_spec(item).is_empty():
			item = StringName(dev.kind)
		devices[int(dev.uid)] = {"uid": int(dev.uid), "kind": StringName(dev.kind), "item": item, "circuit": int(dev.circuit),
			"powered": dg != null and dg.is_powered(int(dev.circuit)), "site": at}
	weather_offset = float(d.get("weather", 0.0))
	weather.load_dict(d.get("sky", {}))
	shop.load_stock(d.get("stock", []))
	shelves.load_dict(d.get("carts", {}))
	_unlocked = _id_set(d.get("unlocked", []))
	_gone = _id_set(d.get("gone", []))
	tech.load_dict(d.get("tech", {}))
	rivals.load_dict(d.get("rivals", {}))
	events.load_dict(d.get("events", {}))
	shop.reprice(events.factor(&"gpu_price"))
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
	bench.load_dict(d.get("bench", {}))
	_sync_leads()


## Spielstände speichern Mengen als Liste von ids.
static func _id_set(ids: Array) -> Dictionary:
	var out := {}
	for id in ids:
		out[StringName(id)] = true
	return out
