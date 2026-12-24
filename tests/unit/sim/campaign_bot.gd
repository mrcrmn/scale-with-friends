extends RefCounted
## Spielt den ganzen Bogen: Garage, erster Release, Seed-Runde, Halle, v1, Firmenkunden, Series A, v2
## und danach weiter. Spielweise aus PROFILES; jede Handarbeit und jede Entscheidung kostet Zeit
## (Spielstunden; 1 h ≈ 50 s echt). Was dabei gemessen wurde, liefert report().

const STEP_H := 0.05
const SAMPLE_H := 0.5
## Handarbeit in Spielstunden, geteilt durch die Zahl der Hände, gestreckt mit profile.pace
const PICKUP_H := 3.0
## Was dazukommt, solange die Fahrt noch läuft: ein Regal mehr oder der Laden nebenan
const PICKUP_MORE_H := 0.5
const DOOR_H := 0.4
const INSTALL_SERVER_H := 1.2
const INSTALL_GPU_H := 0.8
const INSTALL_DEVICE_H := 1.0
const INSTALL_RACK_H := 2.5
const FIX_H := 0.4
const RACK_UNITS := 42

const RESEARCH_GOOD: Array[StringName] = [&"bigger_attention", &"scrape_everything", &"mixture_of_experts", &"synthetic_data",
	&"quantization", &"fast_network", &"distillation", &"red_teaming", &"liquid_cooling", &"thinks_before_talking",
	&"licensed_data_deals", &"cluster_scheduler", &"speculative_decoding", &"guardrails", &"alignment_lab"]
const RESEARCH_BAD: Array[StringName] = [&"red_teaming", &"quantization", &"bigger_attention", &"guardrails", &"scrape_everything",
	&"distillation", &"fast_network", &"synthetic_data", &"mixture_of_experts", &"liquid_cooling", &"licensed_data_deals",
	&"thinks_before_talking", &"alignment_lab", &"cluster_scheduler", &"speculative_decoding"]

## quality: Einbauqualität, pace: Tempo der Handgriffe (höher = langsamer), hands: wie viele gleichzeitig
## arbeiten, look: wie oft jemand auf den Laptop sieht (h), decide: Bedenkzeit (h), away: Anteil der Zeit,
## in der niemand etwas tut (Casino, Rundfahrt), spare: Anteil am Tagesverbrauch, der als Puffer bleibt,
## fill: wie voll Firmenverträge die Inferenz machen dürfen, tune: verteilt Leistung nach Bedarf,
## evaluate: prüft Modelle vor dem Release, eager: veröffentlicht schon halbfertige Checkpoints,
## research_ce: Anteil der Leistung für die Forschung nach der Seed-Runde, train_h: gewünschte Trainingsdauer,
## invest: Anteil des übrigen Geldes, der in Leistung auf Vorrat fließt,
## idle_research: Anteil der freien Leistung ohne Training, der in die Forschung geht (Rest schürft).
const PROFILES := {
	&"slow": {"quality": 45.0, "pace": 1.8, "hands": 1, "look": 3.0, "decide": 3.0, "away": 0.25, "spare": 0.1,
		"fill": 1.0, "tune": false, "evaluate": false, "eager": false, "research": RESEARCH_BAD, "research_ce": 0.0,
		"garage_gpus": 4, "train_h": 90.0, "invest": 0.15, "idle_research": 0.0},
	&"normal": {"quality": 70.0, "pace": 1.0, "hands": 2, "look": 1.0, "decide": 1.0, "away": 0.1, "spare": 0.5,
		"fill": 0.75, "tune": true, "evaluate": true, "eager": true, "research": RESEARCH_GOOD, "research_ce": 0.08,
		"garage_gpus": 4, "train_h": 60.0, "invest": 0.35, "idle_research": 0.4},
	&"skilled": {"quality": 90.0, "pace": 0.75, "hands": 3, "look": 0.4, "decide": 0.5, "away": 0.0, "spare": 0.4,
		"fill": 0.85, "tune": true, "evaluate": true, "eager": true, "research": RESEARCH_GOOD, "research_ce": 0.15,
		"garage_gpus": 8, "train_h": 40.0, "invest": 0.6, "idle_research": 0.9},
}
const MILESTONES: Array[StringName] = [&"release", &"seed", &"hall", &"v1", &"clients10", &"series_a", &"v2", &"v3", &"datacenter", &"v4"]

var sim: GameSim
var profile: Dictionary
var rng := RandomNumberGenerator.new()
var log: Array[String] = []
var verbose := false
var at := {}                 # Meilenstein -> Stunde
var samples: Array = []      # alle SAMPLE_H ein Dictionary
var counts := {}             # Ereignistyp -> Anzahl
var progress: Array = []     # [{t, what, big}]
## Schlüsselfertige KI-Racks für die Halle kaufen
var use_racks := true
## Bis zur Halle selbst in den Laden fahren, wenn es das dort gibt (tools/balance_check.gd --pickup)
var pickup := false
var _trip_end := -1.0           ## Spielstunde, zu der die letzte Einkaufsfahrt zurück ist
## Nur schürfen statt trainieren (Vergleich Mining gegen Inferenz)
var miner := false
## Solarfeld, Windräder und Batterien nach der Series A (tools/measure_balance.gd --green)
var green := false
## Geld, das in den ersten Stunden für Unsinn draufgeht (Belastungsprobe)
var waste := 0.0
## Meilenstein, nach dem das Geld draufgeht (leer = nach zehn Stunden)
var waste_after := &""
## Streckt Handgriffe und Entscheidungen zusätzlich (Belastungsprobe: trödelnde Gruppe)
var drag := 1.0
## Zwischenversionen (v0.1 …) entdeckt die Gruppe erst ab dieser Stunde
var minors_from := 0.0
## Ausgaben je Art, für den Bericht
var spent := {}

var _queue: Array = []
var _hands: Array[float] = []
var _uid := 100
var _servers := {}           # uid -> {item, slots, units, site, circuit, kw, used}
var _floor := {}             # Stellplatz -> {ce, kw} der schlüsselfertigen Racks (nur mit TurnkeyFloor)
var _coming := {}            # item_id -> Stück unterwegs oder im Karton
var _boxes: Array = []       # Grafikkarten, die noch auf einen Steckplatz warten: {item, site}
var _cool_kw := {}           # Standort -> bestellte Klimaleistung
var _next_look := 0.0
var _away_until := 0.0
var _shipped := ""
var _max_ce := 0.0
var _max_mrr := 0.0


func _init(config: Dictionary, style := &"normal", seed_value := 1) -> void:
	sim = GameSim.new(config)
	profile = PROFILES[style]
	rng.seed = seed_value
	for i in int(profile.hands):
		_hands.append(0.0)


# --- Ablauf ------------------------------------------------------------------------

func run(max_h: float) -> void:
	var next_sample := 0.0
	while sim.time_h < max_h:
		sim.step(STEP_H)
		for e in sim.take_events():
			_on_event(e)
		if waste > 0.0 and (sim.time_h > 10.0 if waste_after == &"" else at.has(waste_after)):
			sim.ledger.book(-minf(waste, sim.ledger.available()), &"einkauf", "Unsinn", sim.time_h)
			waste = 0.0
		if sim.time_h >= _next_look:
			_next_look = sim.time_h + float(profile.look) * drag
			if rng.randf() < float(profile.away) * float(profile.look) / 6.0 and sim.time_h > 8.0:
				_next_look = sim.time_h + 6.0   # die Gruppe macht gerade etwas anderes
			_think()
		if sim.time_h >= next_sample:
			next_sample += SAMPLE_H
			_sample()
		var due := _queue.filter(func(q: Dictionary) -> bool: return q.at <= sim.time_h)
		for q: Dictionary in due:
			_queue.erase(q)
			note(q.what)
			q.fn.call()


func later(dt: float, what: String, fn: Callable) -> void:
	_queue.append({"at": sim.time_h + dt, "what": what, "fn": fn})


## Einmal je Name: dieselbe Entscheidung steht nicht doppelt an.
func decide(what: String, fn: Callable) -> void:
	if not _queue.any(func(q: Dictionary) -> bool: return q.what == what):
		later(float(profile.decide) * drag, what, fn)


## Handgriff: wartet, bis jemand frei ist, und bindet ihn für dt Stunden.
func work(dt: float, what: String, fn: Callable) -> void:
	var i := 0
	for j in _hands.size():
		if _hands[j] < _hands[i]:
			i = j
	_hands[i] = maxf(_hands[i], sim.time_h) + dt * float(profile.pace) * drag
	_queue.append({"at": _hands[i], "what": what, "fn": fn})


## Stunden, die an offener Handarbeit anstehen
func backlog() -> float:
	return maxf(_hands.min() - sim.time_h, 0.0)


func note(text: String) -> void:
	if verbose:
		var st := sim.stats()
		log.append("%6.1f h | %-34s | %8.0f € | %5.0f CE | Q %3.0f/%3.0f | Svc %3.0f %% | %7.0f MRR | %7.0f Kosten | %d Firmen" % [
			sim.time_h, text.left(34), st.cash, st.ce, st.quality, st.ref_quality, st.service * 100.0, st.mrr, st.opex_day, st.clients])


func reach(id: StringName) -> void:
	if not at.has(id):
		at[id] = sim.time_h
		step_forward(String(id), true)
		note("*** " + String(id))


## Etwas, das die Gruppe als Fortschritt sieht. big = Meilenstein, neues Modell oder fertige Forschung.
func step_forward(what: String, big := false) -> void:
	progress.append({"t": sim.time_h, "what": what, "big": big})


# --- Ereignisse --------------------------------------------------------------------

func _on_event(e: Dictionary) -> void:
	counts[e.type] = int(counts.get(e.type, 0)) + 1
	match e.type:
		&"order_arrived":
			var o: Dictionary = e.order
			work(DOOR_H, "%s holen" % o.name, _unpack.bind(o))
		&"breaker_tripped":
			work(FIX_H, "Sicherung", _fix_breaker.bind(int(e.circuit), StringName(e.get("site", &""))))
		&"gpu_failed":
			work(INSTALL_GPU_H, "Defekte GPU raus", _remove_gpu.bind(int(e.uid)))
		&"turnkey_placed":
			work(INSTALL_RACK_H, "%s anschließen" % e.name, _power_floor_rack.bind(int(e.spot)))
		&"tray_failed":
			work(FIX_H, "Einschub tauschen", func() -> void: sim.turnkey_action(int(e.spot), &"service"))
		&"candidate_available":
			var id := StringName(e.candidate.id)
			decide("%s einstellen" % id, func() -> void:
				if sim.hire(id).ok:
					step_forward("hire"))
		&"seed_offer", &"series_a_offer":
			var ms: StringName = &"seed" if e.type == &"seed_offer" else &"series_a"
			decide("Angebot %s" % ms, func() -> void:
				if sim.accept_offer().ok:
					reach(ms))
		&"bridge_offer":
			decide("Überbrückung", func() -> void:
				if sim.accept_offer().ok:
					counts[&"bridge"] = int(counts.get(&"bridge", 0)) + 1)
		&"research_done":
			step_forward("research", true)
		&"checkpoint", &"training_done":
			step_forward("checkpoint")
		&"contract_signed":
			step_forward("contract")
			if sim.clients.paying() >= 10:
				reach(&"clients10")
		&"model_released":
			step_forward("release", true)
			reach(&"release")
			var top := int(sim.lineup.keys().max())
			if top >= 1:
				reach(StringName("v%d" % top))
		&"site_rented":
			if StringName(e.site) == TurnkeyFloor.DATACENTER:
				reach(&"datacenter")
		&"grid_tight", &"grid_overload":
			at.get_or_add(e.type, sim.time_h)
			counts[e.type] = int(counts.get(e.type, 0)) + 1
		&"new_day":
			pass


func _unpack(o: Dictionary) -> void:
	sim.collect_order(int(o.id))
	var item := StringName(o.item_id)
	var qty := int(o.get("qty", 1))
	if o.get("wrong", false) or o.get("damaged", false):
		later(float(profile.decide), "Reklamation", func() -> void: sim.return_order(int(o.id)))
		return
	var kind: StringName = sim.hardware.get(item, {}).get("kind", &"")
	match kind:
		&"server":
			for i in qty:
				work(INSTALL_SERVER_H, "Server eingebaut", _install_server.bind(item))
		&"gpu":
			for i in qty:
				work(INSTALL_GPU_H, "GPU eingesetzt", _install_gpu.bind(item))
		&"fan", &"ac":
			for i in qty:
				work(INSTALL_DEVICE_H, "Kühlung aufgestellt", _install_device.bind(item))


func _uid_next() -> int:
	_uid += 1
	return _uid


func _home() -> StringName:
	return &"hall" if sim.sites.is_rented(&"hall") else &"garage"


func _install_server(item: StringName) -> void:
	_coming[item] = int(_coming.get(item, 0)) - 1
	var spec: Dictionary = sim.hardware[item]
	var site := _home()
	if _units_free(site) < int(spec.get("units", 4)):
		site = &"garage"
	var uid := _uid_next()
	var c := _best_circuit(site)
	sim.add_server(uid, item, c, site)
	_servers[uid] = {"item": item, "slots": int(spec.get("gpu_slots", 4)), "units": int(spec.get("units", 4)), "site": site,
		"circuit": c, "kw": float(spec.get("idle_kw", 0.25)), "used": 0}


## Trägt der Kreis des Servers diese Karte noch?
func _fits(uid: int, item: StringName) -> bool:
	var s: Dictionary = _servers[uid]
	if s.site == &"hall":
		return true
	var kw := 0.0
	for other: Dictionary in _servers.values():
		kw += float(other.kw) if other.site == s.site and int(other.circuit) == int(s.circuit) else 0.0
	return kw + float(sim.hardware[item].get("max_kw", 0.4)) <= sim.sites.grid_of(s.site).circuit_kw


func _install_gpu(item: StringName) -> void:
	var best := -1
	for uid: int in _servers:
		if int(_servers[uid].used) < int(_servers[uid].slots) and _fits(uid, item) and (best < 0 or _servers[uid].site == &"hall"):
			best = uid
	if best < 0:
		# Server noch nicht da: später noch einmal
		later(1.0, "GPU wartet", _install_gpu.bind(item))
		return
	var q := clampf(float(profile.quality) + rng.randf_range(-15.0, 15.0), 0.0, 100.0)
	if sim.add_gpu(_uid_next(), best, item, q).ok:
		_coming[item] = int(_coming.get(item, 0)) - 1
		_servers[best].used += 1
		_servers[best].kw += float(sim.hardware[item].get("max_kw", 0.4))


## Schlüsselfertiges Rack auf seinem Stellplatz auspacken und einschalten.
func _power_floor_rack(spot: int) -> void:
	var item := StringName(sim.floor_racks.at(spot).get("item", &""))
	if item == &"":
		return
	sim.turnkey_action(spot, &"unpack")
	if not sim.turnkey_action(spot, &"power").ok:
		return
	_coming[item] = int(_coming.get(item, 0)) - 1
	_floor[spot] = {"ce": float(sim.hardware[item].ce), "kw": float(sim.hardware[item].max_kw)}
	step_forward("turnkey", true)
	counts["rack_%s" % item] = int(counts.get("rack_%s" % item, 0)) + 1


func _install_device(item: StringName) -> void:
	_coming[item] = int(_coming.get(item, 0)) - 1
	var site := _home() if float(sim.hardware[item].get("cool_kw", 0.0)) > 6.0 or _home() == &"garage" else &"garage"
	sim.add_device(_uid_next(), item, _best_circuit(site), site)


func _remove_gpu(uid: int) -> void:
	if not sim.pool.gpus.has(uid):
		return
	var g: Dictionary = sim.pool.gpus[uid]
	if _servers.has(g.server):
		_servers[g.server].used = maxi(int(_servers[g.server].used) - 1, 0)
		_servers[g.server].kw -= float(g.get("max_kw", 0.4))
	sim.remove_gpu(uid)


func _fix_breaker(c: int, site: StringName) -> void:
	if c >= 0:
		# Den kleinsten Server am Kreis umstecken, ganze Racks bleiben, wo sie sind
		var move := -1
		for uid: int in _servers:
			var s: Dictionary = _servers[uid]
			if s.site == site and int(s.circuit) == c and int(s.slots) > 0 and (move < 0 or float(s.kw) < float(_servers[move].kw)):
				move = uid
		var n := _best_circuit(site, c)
		if move >= 0 and n != c:
			sim.plug(move, n, site)
			_servers[move].circuit = n
	sim.reset_breaker(c, site)


# --- Platz und Strom -----------------------------------------------------------------

func _circuit_load(site: StringName, c: int) -> float:
	var kw := 0.0
	for s: Dictionary in _servers.values():
		if s.site == site and int(s.circuit) == c:
			kw += float(s.kw) + (int(s.slots) - int(s.used)) * (0.45 if site == &"garage" else 0.9)
	for d: Dictionary in sim.devices.values():
		if d.site == site and int(d.circuit) == c:
			kw += 1.0
	return kw


func _best_circuit(site: StringName, except := -1) -> int:
	var best := 0 if except != 0 else 1
	for c in _sockets(site):
		if c != except and _circuit_load(site, c) < _circuit_load(site, best):
			best = c
	return best


## Kreise mit Steckdosen, ohne die Abgänge der Stromschiene für schlüsselfertige Racks
func _sockets(site: StringName) -> int:
	var grid: Variant = sim.sites.grid_of(site)
	return grid.sockets() if grid.has_method("sockets") else grid.circuits.size()


func _units_free(site: StringName) -> int:
	var racks := int(sim.sites.get_site(site).get("racks", 1))
	var used := 0
	for s: Dictionary in _servers.values():
		used += int(s.units) if s.site == site else 0
	return racks * RACK_UNITS - used


func _site_kw(site: StringName) -> float:
	var kw := 0.0
	for s: Dictionary in _servers.values():
		kw += float(s.kw) if s.site == site else 0.0
	for spot: int in _floor:
		kw += float(_floor[spot].kw) if TurnkeyFloor.site_of(spot) == site else 0.0
	return kw


## Komplett-Racks unterwegs oder noch in der Kiste, nur für einen Standort
func _floor_coming(site: StringName, field := "") -> float:
	var sum := 0.0
	for id: StringName in _coming:
		if sim.hardware.get(id, {}).get("kind", &"") == &"turnkey" and StringName(sim.find_offer(id).get("site", &"hall")) == site:
			sum += float(_coming[id]) * (float(sim.hardware[id].get(field, 1.0)) if field != "" else 1.0)
	return sum


func _coming_kind(kind: StringName, field: String) -> float:
	var sum := 0.0
	for id: StringName in _coming:
		var spec: Dictionary = sim.hardware.get(id, {})
		if spec.get("kind", &"") == kind:
			sum += float(_coming[id]) * float(spec.get(field, 1.0))
	return sum


func _free_slots() -> int:
	var n := 0
	for s: Dictionary in _servers.values():
		# Lücken in der alten Garage zählen nach dem Umzug nicht mehr
		n += int(s.slots) - int(s.used) if s.site == _home() else 0
	return n + int(_coming_kind(&"server", "gpu_slots")) - _coming_count(&"gpu")


func _coming_count(kind: StringName) -> int:
	var n := 0
	for id: StringName in _coming:
		n += int(_coming[id]) if sim.hardware.get(id, {}).get("kind", &"") == kind else 0
	return n


func _order(id: StringName, qty: int) -> bool:
	var before := sim.ledger.cash
	if qty <= 0:
		return false
	var fetched := pickup and not sim.sites.is_rented(&"hall") and _fetch(id, qty)
	if not fetched and not sim.order(id, qty).ok:
		return false
	counts[&"fetched"] = int(counts.get(&"fetched", 0)) + (1 if fetched else 0)
	_coming[id] = int(_coming.get(id, 0)) + qty
	var kind := String(sim.hardware.get(id, {}).get("kind", &""))
	spent[kind] = float(spent.get(kind, 0.0)) + before - sim.ledger.cash
	return true


## Im Laden aus dem Regal nehmen und bezahlen; liegt nicht genug da, bleibt alles stehen.
func _fetch(id: StringName, qty: int) -> bool:
	var uids := range(qty).map(func(_i: int) -> int: return _uid_next())
	if not uids.all(func(uid: int) -> bool: return sim.take_from_shelf(id, uid).ok) or not sim.pay_store(StringName(sim.store_offer(id).store)).ok:
		sim.clear_carts()
		return false
	var o: Dictionary = sim.orders.orders.back()
	work(PICKUP_MORE_H if _trip_end > sim.time_h else PICKUP_H, "%s holen" % o.name, _unpack.bind(o))
	_trip_end = float(_queue.back().at)
	return true


# --- Entscheidungen ------------------------------------------------------------------

func _think() -> void:
	var st := sim.stats()
	if miner:
		sim.set_allocation(0.0, 0.0, 0.0, 1.0)
		_think_cooling(st)
		_think_hardware(st, INF)
		return
	_think_training(st)
	_think_release(st)
	_think_site(st)
	_think_research(st)
	_think_leads(st)
	_think_cooling(st)
	_think_allocation(st)
	_think_hardware(st, _wanted_ce(st))
	if green:
		_think_renewables(st)


func _think_training(_st: Dictionary) -> void:
	if sim.pool.working_gpus() == 0 or (sim.training != null and sim.training.running):
		return
	if sim.training != null and sim.training.can_release() and _better():
		return   # erst veröffentlichen
	var ce: float = maxf(sim.ce_total * 0.6 * sim.staff.training_multiplier(), 1.0)
	var pick := {}
	for v: Dictionary in sim.version_options():
		if not v.available or (int(v.minor) > 0 and sim.time_h < minors_from):
			continue
		# Eine neue Generation lohnt, sobald sie in vertretbarer Zeit fertig wird; sonst eine Zwischenversion
		var hours: float = float(v.budget_ce_h) / ce
		var limit: float = 110.0 if int(v.minor) == 0 else 60.0
		# Zwischenversionen, die kaum noch etwas bringen oder hinter dem laufenden Modell bleiben, lohnen nur, wenn sonst nichts geht
		var gain: float = float(v.target_quality) / maxf(float(v.base_quality), 1.0) - 1.0
		var behind: bool = float(v.target_quality) + sim.release_bonus() <= sim.market.quality + 0.3
		if int(v.minor) > 0 and (gain < 0.02 or behind) and sim.version_options().any(func(o: Dictionary) -> bool: return o.available and int(o.minor) == 0):
			continue
		if hours <= limit or pick.is_empty():
			pick = v
	if pick.is_empty():
		return
	decide("Training %s" % pick.label, func() -> void: sim.start_training(pick.model))


## Was schon draußen ist: Version und Checkpoint. Derselbe Stand wird nicht noch einmal veröffentlicht.
func _shipped_key() -> String:
	return "%s %d" % [sim.training.display_name, sim.training.reached]


## Wäre der neueste Checkpoint besser als das, was draußen ist? Einen gefundenen Makel rechnet auch release_model() ab.
func _better() -> bool:
	if _shipped == _shipped_key():
		return false
	var known := sim.training.flaw if sim.training.evaluated else 0.0
	return sim.training.best_quality() - known + sim.release_bonus() > sim.market.quality + 0.3


func _think_release(_st: Dictionary) -> void:
	var t := sim.training
	if t == null or not t.can_release() or t.is_evaluating():
		return
	if sim.market.released and not _better():
		return
	if not bool(profile.eager) and t.running and not t.is_done():
		return
	if bool(profile.evaluate) and not t.evaluated or sim.regulation_blocks():
		decide("Evaluation", func() -> void: sim.evaluate_model())
	else:
		decide("Release", func() -> void:
			var key := _shipped_key()
			if sim.release_model().ok:
				_shipped = key)


func _think_site(st: Dictionary) -> void:
	if st.seed_done and not sim.sites.is_rented(&"hall"):
		decide("Halle mieten", func() -> void:
			if sim.rent_site(&"hall").ok:
				reach(&"hall"))
	var dc := TurnkeyFloor.DATACENTER
	if use_racks and st.series_a_done and sim.sites.has_site(dc) and not sim.sites.is_rented(dc):
		if sim.sites.rent_problem(dc, sim._site_flags()) == "" and float(st.cash) > float(sim.sites.get_site(dc).deposit) * (1.0 + float(profile.spare)):
			decide("Rechenzentrum bauen", func() -> void:
				if sim.rent_site(dc).ok:
					step_forward("build", true))


func _think_research(st: Dictionary) -> void:
	if (st.team == 0 and not st.seed_done) or sim.tech.active != &"":
		return
	for id: StringName in profile.research:
		if sim.tech.can_research(id) and not sim.tech.is_done(id):
			decide("Forschung", func() -> void: sim.set_research(id))
			return


func _think_leads(st: Dictionary) -> void:
	var share := float(sim.pool.alloc[&"inference"])
	if bool(profile.tune):
		share = 0.8
	var free: float = float(st.ce) * share * float(profile.fill) - float(st.client_ce)
	for l: Dictionary in sim.clients.leads:
		if float(l.min_q) <= float(st.quality) and float(l.ce) <= free:
			var id := int(l.id)
			decide("Vertrag %d" % id, func() -> void: sim.accept_lead(id))
			free -= float(l.ce)


func _think_allocation(st: Dictionary) -> void:
	if not st.released or float(st.ce) <= 0.0:
		return
	var researching := sim.tech.active != &""
	if not bool(profile.tune):
		# Unerfahren: Regler stehen lange auf halb und halb, erst mit Firmenkunden wird nachgezogen
		if st.clients >= 3 or (sim.training != null and sim.training.is_done()):
			var r := 0.1 if researching and st.seed_done else 0.0
			sim.set_allocation(0.7 - r, 0.3, r)
		return
	var need := clampf(float(st.demand_ce) * 1.1 / float(st.ce), 0.05, 0.95)
	var free := 1.0 - need
	if sim.training != null and sim.training.is_busy():
		var share := minf(float(profile.research_ce), free) if researching and st.seed_done else 0.0
		sim.set_allocation(need, free - share, share)
	elif researching:
		sim.set_allocation(need, 0.0, free * float(profile.idle_research), free * (1.0 - float(profile.idle_research)))
	else:
		sim.set_allocation(need, 0.0, 0.0, free)


## Leistung, die die Gruppe haben möchte: Nachfrage, offene Anfragen und das nächste große Training
func _wanted_ce(st: Dictionary) -> float:
	if not st.released:
		return 10.0 if float(profile.quality) < 85.0 else 20.0
	var want := float(st.demand_ce) * 1.2 + 5.0
	for l: Dictionary in sim.clients.leads:
		want += float(l.ce) * 1.2 if float(l.min_q) <= float(st.quality) else 0.0
	var budget := 0.0
	for v: Dictionary in sim.version_options():
		if v.available:
			budget = maxf(budget, float(v.budget_ce_h))
	if sim.training != null and sim.training.running:
		budget = maxf(sim.training.budget_ce_h - sim.training.progress_ce_h, budget * 0.5)
	# Liegt viel Geld auf dem Konto, steckt die Gruppe einen Teil davon in Reserve-Leistung
	want += maxf(float(st.cash) - 50000.0, 0.0) * float(profile.invest) / 400.0
	return want + budget / float(profile.train_h) / sim.staff.training_multiplier()


func _think_cooling(st: Dictionary) -> void:
	for site: StringName in [&"garage", &"hall"]:
		if not sim.sites.is_rented(site):
			continue
		var cool := sim.sites.cooling_of(site)
		var hot := cool.is_throttling()
		var plan := _site_kw(site) - float(_cool_kw.get(site, 0.0))
		if hot and not cool.door_open:
			work(FIX_H, "Tor auf", func() -> void: sim.set_door(true, site))
		var room := 16.0 if site == &"hall" else 2.6
		if not (hot and _coming_count(&"ac") == 0) and not (bool(profile.tune) and plan > room):
			continue
		var order: Array = [&"ac_industrial", &"ac_row"] if site == &"hall" else [&"ac_split", &"ac_portable", &"fan_frostbyte"]
		for id: StringName in order:
			var offer := sim.find_offer(id)
			if offer.is_empty() or float(offer.price) > float(st.available) - 500.0:
				continue
			if site == &"garage" and float(_cool_kw.get(site, 0.0)) >= 7.0:
				continue
			_order(id, 1)
			_cool_kw[site] = float(_cool_kw.get(site, 0.0)) + float(sim.hardware[id].get("cool_kw", 0.0))
			break


func _think_hardware(st: Dictionary, want: float) -> void:
	var site := _home()
	var have := sim.pool.nominal_ce() + _coming_kind(&"gpu", "ce") + _coming_kind(&"turnkey", "ce")
	var keep: float = maxf(float(st.opex_day) - float(st.revenue_day), 0.0) * float(profile.spare) + 1200.0
	if sim.time_h < 12.0:
		keep = 0.0
	var cash: float = float(st.available) - keep
	if st.seed_done and site != &"hall":
		return   # erst umziehen
	if have >= want or backlog() > 10.0:
		return
	if use_racks and sim.sites.is_rented(TurnkeyFloor.DATACENTER):
		if _buy_row(cash, want - have):
			return
	if use_racks and site == &"hall":
		if _buy_floor_rack(cash, want - have):
			return
	var grid := sim.sites.grid_of(site)
	var cap_kw := minf(0.85 * _sockets(site) * grid.circuit_kw, 0.75 * grid.site_kw)
	var planned := _site_kw(site) + _coming_kind(&"gpu", "max_kw") + _floor_coming(site, "max_kw")
	if planned >= cap_kw:
		return
	if site == &"garage" and _servers_and_boxes() * 4 >= int(profile.garage_gpus) and _free_slots() <= 0:
		return
	var slots := _free_slots()
	if slots <= 0:
		_buy_server(site, cash)
		return
	var best := {}
	var best_score := INF
	for o: Dictionary in sim.shop_offers():
		var spec: Dictionary = sim.hardware.get(StringName(o.id), {})
		if spec.get("kind", &"") != &"gpu" or float(o.price) > cash:
			continue
		# Platz und Handgriffe zählen mit, je voller die Kasse, desto mehr
		var score: float = (float(o.price) + 1500.0 + maxf(float(st.cash), 0.0) * 0.003) / float(spec.ce)
		if score < best_score:
			best_score = score
			best = o
	if best.is_empty():
		return
	var ce1 := float(sim.hardware[StringName(best.id)].ce)
	var qty := mini(slots, ceili((want - have) / ce1))
	qty = mini(qty, mini(int(cash / float(best.price)), maxi(int(best.get("stock", 4)), 1)))
	_order(StringName(best.id), clampi(qty, 1, 24))


## Eigener Strom: soviel, wie die Firma im Mittel verbraucht; geputzt und entriegelt wird vor Ort
func _think_renewables(st: Dictionary) -> void:
	if not Renewables.unlocked(sim) or backlog() > 6.0:
		return
	var d := RenewablesData.current()
	var cash: float = float(st.available) * (1.0 - float(profile.spare))
	var need: float = maxf(float(st.power_kw), 60.0)
	var solar := Renewables.solar(sim.sources)
	var wind := Renewables.wind(sim.sources)
	var battery := Renewables.battery(sim.sources)
	if solar == null or solar.rows == 0:
		if cash > d.field_price:
			Renewables.command(sim, Renewables.BUY_FIELD, 0)
		return
	if solar.mean_dust() > 0.55:
		work(2.0, "Paneele putzen", func() -> void: solar.dust.fill(0.0))
	if wind == null or wind.leased.count(true) * d.turbine_kw * 0.4 < need and wind.leased.count(false) > 0:
		if cash > d.lease_deposit * 4.0:
			Renewables.command(sim, Renewables.LEASE, 0 if wind == null else wind.leased.find(false))
	if wind and not wind.waiting().is_empty():
		var i: int = wind.waiting()[0]
		work(1.5, "Bremse lösen", func() -> void: Renewables.release_brake(sim, i))
	if (solar.rows + solar.queue) * d.row_kw * 0.3 < need and solar.rows + solar.queue < d.rows and cash > d.row_price * 2.0:
		Renewables.command(sim, Renewables.ADD_ROWS, 1)
	var units := battery.units + battery.queue if battery else 0
	if units < mini(d.units, 1 + int(need / 300.0)) and cash > d.unit_price * 2.0:
		Renewables.command(sim, Renewables.ADD_BATTERY, 0)


func _servers_and_boxes() -> int:
	return _servers.size() + _coming_count(&"server")


func _buy_server(site: StringName, cash: float) -> void:
	var units := _units_free(site) - int(_coming_kind(&"server", "units"))
	var best := {}
	var best_score := INF
	for o: Dictionary in sim.shop_offers():
		var spec: Dictionary = sim.hardware.get(StringName(o.id), {})
		if spec.get("kind", &"") != &"server" or int(spec.get("units", 4)) > units:
			continue
		if float(o.price) + 2800.0 > cash and _servers.size() > 0 or float(o.price) > cash:
			continue
		var score: float = (float(o.price) + 2000.0) / float(spec.gpu_slots)
		if score < best_score:
			best_score = score
			best = o
	if not best.is_empty():
		_order(StringName(best.id), 1 if cash < 60000.0 else 2)


## Preis samt Handarbeit und Platz: je voller die Kasse, desto mehr zählt ein gesparter Handgriff.
func _effort_price(offer: Dictionary, cash: float) -> float:
	return float(offer.price) + 1500.0 + maxf(cash, 0.0) * 0.003


func _best_card_score(cash: float) -> float:
	var best := INF
	for o: Dictionary in sim.shop_offers():
		var spec: Dictionary = sim.hardware.get(StringName(o.id), {})
		if spec.get("kind", &"") == &"gpu" and float(o.price) <= cash:
			best = minf(best, _effort_price(o, cash) / float(spec.ce))
	return best


## Schlüsselfertiges Rack für die Stellplätze der Halle. Sind alle belegt, geht das schwächste in Zahlung,
## sobald ein mindestens doppelt so starkes bezahlbar ist.
func _buy_floor_rack(cash: float, missing: float) -> bool:
	var coming := int(_floor_coming(&"hall"))
	var limit := 0.9 * sim.sites.grid_of(&"hall").site_kw - _site_kw(&"hall") - _floor_coming(&"hall", "max_kw")
	var weakest := -1
	for spot: int in _floor:
		if TurnkeyFloor.site_of(spot) != TurnkeyFloor.HALL:
			continue
		if weakest < 0 or float(_floor[spot].ce) < float(_floor[weakest].ce):
			weakest = spot
	var full: bool = sim.floor_racks.used(TurnkeyFloor.HALL) + coming >= TurnkeyFloor.spots_at(TurnkeyFloor.HALL).size()
	if full and weakest >= 0:
		limit += float(_floor[weakest].kw)
	var best := {}
	var best_score := INF
	for o: Dictionary in sim.shop_offers():
		var spec: Dictionary = sim.hardware.get(StringName(o.id), {})
		if spec.get("kind", &"") != &"turnkey" or StringName(o.site) != &"hall" or float(o.price) > cash or float(spec.max_kw) > limit:
			continue
		if float(spec.ce) > maxf(missing * 3.0, 300.0):
			continue
		if full and (weakest < 0 or float(spec.ce) < 2.0 * float(_floor[weakest].ce)):
			continue
		var score := _effort_price(o, cash) / float(spec.ce)
		if score < best_score:
			best_score = score
			best = o
	# Einzelne Karten bleiben die bessere Wahl, solange sie samt Handarbeit je CE günstiger sind
	if best.is_empty() or (not full and _free_slots() + _units_free(&"hall") > 0 and _best_card_score(cash) < best_score):
		return false
	if full:
		sim.turnkey_action(weakest, &"trade_in")
		_floor.erase(weakest)
		counts[&"replaced"] = int(counts.get(&"replaced", 0)) + 1
	return _order(StringName(best.id), 1)


## Rack-Reihe fürs Rechenzentrum: die beste je Euro, die der Netzanschluss noch trägt. Reicht er nicht,
## bestellt die Gruppe die nächste Ausbaustufe.
func _buy_row(cash: float, missing: float) -> bool:
	var dc := TurnkeyFloor.DATACENTER
	var grid := sim.sites.grid_of(dc)
	var hookup: Hookup = sim.sites.get_site(dc).hookup
	var planned := sim.planned_kw(dc) + _floor_coming(dc, "max_kw") * 1.1
	var best := {}
	var best_score := INF
	var too_big := false
	for o: Dictionary in sim.shop_offers():
		var spec: Dictionary = sim.hardware.get(StringName(o.id), {})
		if spec.get("kind", &"") != &"turnkey" or StringName(o.site) != dc or float(o.price) > cash:
			continue
		if planned + float(spec.max_kw) * 1.1 > grid.site_kw:
			too_big = true
			continue
		var score := _effort_price(o, cash) / float(spec.ce)
		if score < best_score:
			best_score = score
			best = o
	if too_big and hookup.problem() == "" and cash > float(hookup.next().cost) * 2.0:
		decide("Netzanschluss ausbauen", func() -> void: sim.order_hookup(dc))
	if best.is_empty() or sim.free_floor(dc) <= 0 or missing < float(sim.hardware[StringName(best.id)].ce) * 0.3:
		return false
	return _order(StringName(best.id), 1)


# --- Messung -------------------------------------------------------------------------

func _sample() -> void:
	var st := sim.stats()
	var best_rival := sim.rivals.frontier()
	samples.append({"t": sim.time_h, "cash": st.cash, "available": st.available, "rev": st.revenue_day, "cost": st.opex_day,
		"ce": st.ce, "train": st.ce_training, "idle": st.ce_idle, "q": st.quality, "ref": st.ref_quality, "front": best_rival,
		"service": st.service, "mrr": st.mrr, "clients": st.clients, "users": st.users, "released": st.released,
		"share": float(sim.rivals_public().share), "earn_ce": st.coin.earn_ce, "power_ce": st.coin.power_ce,
		"kw": st.power_kw, "temp": st.temp, "rp": st.rp_rate, "client_ce": st.client_ce, "demand": st.demand_ce,
		"crowns": _crowns()})
	if float(st.ce_nominal) > _max_ce * 1.1 + 1.0:
		_max_ce = st.ce_nominal
		step_forward("ce")
	if float(st.mrr) > _max_mrr * 1.15 + 200.0:
		_max_mrr = st.mrr
		step_forward("mrr")


## Benchmarks, in denen das eigene Modell gerade vorn liegt (0, solange die Simulation keine kennt)
func _crowns() -> int:
	var bench: Variant = sim.get("bench")
	return bench.leads.size() if bench != null else 0


## Kennzahlen eines Laufs: Meilensteine, schlechtestes Verhältnis zur Konkurrenz je Abschnitt,
## Schulden, längste Durststrecke und Endstand.
func report() -> Dictionary:
	var out := {"at": at, "end_h": sim.time_h, "spent": spent, "counts": counts}
	var r := {}
	for s: Dictionary in samples:
		if not s.released:
			continue
		var phase := phase_at(s.t)
		var p: Dictionary = r.get_or_add(phase, {"ref": INF, "front": INF, "lead_h": 0.0, "hours": 0.0, "crown_h": 0.0, "crowns": 0.0})
		p.ref = minf(p.ref, s.q / s.ref)
		p.front = minf(p.front, s.q / s.front)
		p.hours += SAMPLE_H
		p.lead_h += SAMPLE_H if s.q > s.front else 0.0
		p.crown_h += SAMPLE_H if s.crowns > 0 else 0.0
		p.crowns += s.crowns * SAMPLE_H
	out.ratio = r
	out.min_cash = samples.map(func(s: Dictionary) -> float: return s.cash).min()
	out.debt_h = _hours(func(s: Dictionary) -> bool: return s.cash < 0.0)
	out.broke_h = _hours(func(s: Dictionary) -> bool: return s.available <= 0.0)
	out.longest_broke_h = _longest(func(s: Dictionary) -> bool: return s.available <= 0.0)
	out.gap = _gap(false)
	out.big_gap = _gap(true)
	out.last = samples.back()
	return out


func phase_at(t: float) -> StringName:
	if t < float(at.get(&"hall", INF)):
		return &"garage"
	if t < float(at.get(&"v1", INF)):
		return &"startup"
	if t < float(at.get(&"v2", INF)):
		return &"v1"
	return &"v2"


func _hours(test: Callable) -> float:
	return samples.filter(test).size() * SAMPLE_H


func _longest(test: Callable) -> float:
	var best := 0.0
	var run_h := 0.0
	for s: Dictionary in samples:
		run_h = run_h + SAMPLE_H if test.call(s) else 0.0
		best = maxf(best, run_h)
	return best


## Längste Strecke ohne Fortschritt: {"h", "from"}
func _gap(big: bool) -> Dictionary:
	var last := 0.0
	var best := {"h": 0.0, "from": 0.0}
	for p: Dictionary in progress + [{"t": sim.time_h, "big": true}]:
		if big and not p.big:
			continue
		if p.t - last > best.h:
			best = {"h": p.t - last, "from": last}
		last = p.t
	return best
