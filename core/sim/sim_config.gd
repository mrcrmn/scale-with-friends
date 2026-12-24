class_name SimConfig
extends RefCounted
## Übersetzt die .tres-Daten (SiteData mit Katalog, Modellen, Kandidaten) in das
## Konfigurations-Dictionary der GameSim. So bleibt die Simulation frei von Resources.

const GARAGE := "res://data/sites/garage.tres"
const TECH := "res://data/tech/tech_tree.tres"
const VALLEY := "res://data/grid/valley.tres"
## Konkurrenten (feste Liste, damit es auch im Export ohne Verzeichnis-Scan geht)
const RIVALS := ["res://data/rivals/closedai.tres", "res://data/rivals/cheapseek.tres",
	"res://data/rivals/misanthropic.tres", "res://data/rivals/grokk.tres"]
## Benchmarks (Reihenfolge = Anzeige)
const BENCHMARKS := ["res://data/benchmarks/mmlol.tres", "res://data/benchmarks/gsm_ate.tres",
	"res://data/benchmarks/swe_wrench.tres", "res://data/benchmarks/hella_swagger.tres",
	"res://data/benchmarks/truthfulish.tres", "res://data/benchmarks/junkyard.tres",
	"res://data/benchmarks/last_homework.tres", "res://data/benchmarks/pelican.tres"]
## Weitere Standorte zum Mieten (Reihenfolge = Anzeige)
const SITES := ["res://data/sites/hall.tres", "res://data/sites/datacenter.tres"]
## Weitere Angebote je Warengruppe; hängen hinter denen der Standorte
const CATALOGS := ["res://data/catalog/gpus.tres", "res://data/catalog/servers.tres",
	"res://data/catalog/cooling.tres", "res://data/catalog/tools.tres",
	"res://data/catalog/extras.tres", "res://data/catalog/turnkey.tres",
	"res://data/catalog/rows.tres"]
## Zufalls- und Story-Ereignisse
const EVENTS := ["res://data/events/heat_wave.tres", "res://data/events/blackout.tres",
	"res://data/events/gpu_shortage.tres", "res://data/events/viral_moment.tres",
	"res://data/events/regulation.tres", "res://data/events/press_outage.tres",
	"res://data/events/investor_visit.tres", "res://data/events/conference.tres",
	"res://data/events/poaching.tres"]
## Wetterlagen und Tagesabläufe
const WEATHER := ["res://data/weather/clear.tres", "res://data/weather/cloudy.tres",
	"res://data/weather/windy.tres", "res://data/weather/overcast.tres",
	"res://data/weather/drizzle.tres", "res://data/weather/rain.tres",
	"res://data/weather/storm.tres", "res://data/weather/fog.tres", "res://data/weather/heat.tres"]
const WEATHER_DAYS := ["res://data/weather/days/sunny.tres", "res://data/weather/days/fair.tres",
	"res://data/weather/days/misty.tres", "res://data/weather/days/breezy.tres",
	"res://data/weather/days/grey.tres", "res://data/weather/days/rainy.tres",
	"res://data/weather/days/wet_night.tres", "res://data/weather/days/thunder.tres"]


static func load_site(path := GARAGE) -> SiteData:
	return load(path) as SiteData


static func from_site(site: SiteData, seed := 1, tech_path := TECH, extra: Array = SITES) -> Dictionary:
	var catalog: Array = []
	var hardware := {}
	_add_catalog(site.catalog, &"", catalog, hardware)
	# Angebote weiterer Standorte hängen hinten an und ersetzen dort gleiche Gegenstände
	var sites: Array = []
	for s: SiteData in _load_all(extra):
		sites.append(site_dict(s))
		_add_catalog(s.catalog, s.id, catalog, hardware)
	for p: String in CATALOGS:
		_add_catalog((load(p) as CatalogData).entries, &"", catalog, hardware)
	var models := {}
	for m: ModelData in site.models:
		models[m.id] = {"name": m.display_name, "major": m.major, "budget_ce_h": m.budget_ce_h,
			"max_quality": m.max_quality, "requires": m.requires.map(func(x: StringName) -> StringName: return x), "site_tier": m.min_site_tier,
			"desc": m.description}
	var candidates: Array = []
	for c: CandidateData in site.candidates:
		candidates.append({
			"id": c.id, "name": c.display_name, "role": c.role, "skill": c.skill, "salary": c.salary,
			"motivation": c.motivation, "traits": c.traits, "unlock": c.unlock, "bio": c.bio,
			"specialty": c.specialty,
		})
	return {
		"tech": tech_nodes(load(tech_path) as TechTreeData), "site_tier": site.tier,
		"seed": seed, "start_hour": site.start_hour, "cash": site.cash, "credit": site.credit,
		"circuits": site.circuits, "circuit_kw": site.circuit_kw, "site_kw": site.site_kw,
		"site_id": site.id, "site_name": site.display_name,
		"k_walls": site.k_walls, "k_door": site.k_door, "heat_capacity": site.heat_capacity,
		"backup_power": site.backup_power, "events": events(),
		"catalog": catalog, "hardware": hardware, "models": models, "candidates": candidates,
		"rivals": rivals(), "sites": sites, "benchmarks": benchmarks(),
		"weather": weather(), "valley": valley(load(VALLEY) as ValleyGridData),
		"power_market": PowerMarketData.config(),
	}


## Stromnetz des Tals für ValleyGrid
static func valley(v: ValleyGridData) -> Dictionary:
	return {"capacity_kw": v.capacity_kw, "town_night_kw": v.town_night_kw, "town_day_kw": v.town_day_kw,
		"town_evening_kw": v.town_evening_kw, "evening_hour": v.evening_hour, "evening_width_h": v.evening_width_h,
		"cut_share": v.cut_share, "day_swing": v.day_swing,
		"districts": range(v.districts.size()).map(func(i: int) -> Dictionary: return {"id": v.districts[i], "name": v.district_names[i]})}


static func _add_catalog(entries: Array[CatalogEntry], site_id: StringName, catalog: Array, hardware: Dictionary) -> void:
	for e: CatalogEntry in entries:
		if e == null or e.item == null:
			continue
		var o := {
			"id": e.item.id, "name": e.item.display_name, "shop": e.shop, "price": float(e.price()),
			"kind": e.delivery_kind(), "hours": e.hours, "stock": e.stock, "desc": e.item.description,
		}
		var at := site_id if site_id != &"" else e.site
		if at != &"":
			o.site = at
		if e.unlock != &"":
			o.unlock = e.unlock
		if e.enterprise:
			o.enterprise = true
		if e.store != &"":
			o.store = e.store
		catalog.append(o)
		var spec := hardware_spec(e.item)
		if not spec.is_empty():
			hardware[e.item.id] = spec


## Konfiguration eines mietbaren Standorts für SiteRoster.add.
static func site_dict(s: SiteData) -> Dictionary:
	return {
		"id": s.id, "name": s.display_name, "tier": s.tier, "rent_month": s.rent_month,
		"deposit": s.deposit, "unlock": s.unlock, "racks": s.racks, "circuits": s.circuits,
		"feeds": s.feeds, "feed_kw": s.feed_kw,
		"circuit_kw": s.circuit_kw, "site_kw": s.site_kw, "k_walls": s.k_walls,
		"k_door": s.k_door, "heat_capacity": s.heat_capacity, "backup_power": s.backup_power,
		"neighbor_sensitivity": s.neighbor_sensitivity, "party_cost": s.party_cost,
		"unlock_tech": s.unlock_tech, "build_h": s.build_h,
		"hookup": s.hookup.map(func(v: Vector3) -> Dictionary: return {"kw": v.x, "cost": v.y, "hours": v.z}),
		"plants": s.plants, "plant_cool_kw": s.plant_cool_kw, "plant_power_kw": s.plant_power_kw,
	}


## Alle Resources, die sich laden lassen
static func _load_all(paths: Array) -> Array:
	return paths.map(func(p: String) -> Resource: return load(p)).filter(func(r: Resource) -> bool: return r != null)


static func events(paths: Array = EVENTS) -> Array:
	return _load_all(paths).map(event_dict)


static func event_dict(e: EventData) -> Dictionary:
	return {
		"id": e.id, "name": e.display_name, "desc": e.description, "end_text": e.end_text, "app": e.app, "icon": e.icon,
		"weight": e.weight, "duration_min_h": e.duration_h.x, "duration_max_h": maxf(e.duration_h.x, e.duration_h.y),
		"cooldown_h": e.cooldown_h, "once": e.once,
		"requires": Array(e.requires).map(func(x: String) -> StringName: return StringName(x)), "effects": _effects(e.effects),
	}


static func weather(paths: Array = WEATHER, day_paths: Array = WEATHER_DAYS) -> Dictionary:
	return {
		"states": _load_all(paths).map(weather_dict),
		"days": _load_all(day_paths).map(func(d: WeatherDayData) -> Dictionary: return {"id": d.id,
			"weight": d.weight, "friendly": d.friendly, "states": d.states, "hours": d.hours}),
	}


static func weather_dict(w: WeatherData) -> Dictionary:
	return {
		"id": w.id, "name": w.display_name, "icon": w.icon, "quips": Array(w.quips), "fade_h": w.fade_h,
		"clouds": w.clouds, "veil": w.veil, "haze": w.haze, "sun": w.sun, "wind": w.wind,
		"rain": w.rain, "storm": w.storm, "temp": w.temp, "warm": w.warm,
	}


static func rivals(paths: Array = RIVALS) -> Array:
	return _load_all(paths).map(rival_dict)


static func rival_dict(r: RivalData) -> Dictionary:
	return {
		"id": r.id, "display_name": r.display_name, "desc": r.description, "strategy": StringName(r.strategy),
		"model_name": r.model_name, "start_version": r.start_version, "start_quality": r.start_quality,
		"sub_price": r.sub_price, "api_price": r.api_price, "min_sub_price": r.min_sub_price,
		"price_cut": r.price_cut, "brand": r.brand, "brand_gain": r.brand_gain, "first_h": r.first_h,
		"release_every_h": r.release_every_h, "release_jitter_h": r.release_jitter_h,
		"gain_min": r.gain_min, "gain_max": r.gain_max, "chase": r.chase, "announce_every_h": r.announce_every_h,
		"promise": r.promise, "drama_chance": r.drama_chance, "drama_delay_h": r.drama_delay_h,
		"catch_up_min": r.catch_up_min, "catch_up_max": r.catch_up_max,
		"brand_loss": r.brand_loss, "gpu_buyout": r.gpu_buyout, "bench_focus": r.bench_focus.duplicate(),
	}


static func benchmarks(paths: Array = BENCHMARKS) -> Array:
	return _load_all(paths).map(benchmark_dict)


static func benchmark_dict(b: BenchmarkData) -> Dictionary:
	return {"id": b.id, "name": b.display_name, "desc": b.description, "half": b.half_score, "branch": b.branch}


static func tech_nodes(tree: TechTreeData) -> Array:
	var out: Array = []
	if tree == null:
		return out
	for n: TechNodeData in tree.nodes:
		if n == null:
			continue
		out.append({"id": n.id, "name": n.display_name, "desc": n.description, "branch": n.branch,
			"tier": n.tier, "cost": n.cost_rp, "effects": _effects(n.effects)})
	return out


static func _effects(raw: Dictionary) -> Dictionary:
	var out := {}
	for k in raw:
		out[StringName(k)] = float(raw[k])
	return out


## Simulationswerte eines Gegenstands; leer, wenn er für die Simulation keine Rolle spielt.
static func hardware_spec(item: ItemData) -> Dictionary:
	if item is HardwareData:
		var h := item as HardwareData
		if h.hardware_kind == &"gpu":
			return {"kind": &"gpu", "ce": h.compute_ce, "idle_kw": h.idle_kw, "max_kw": h.max_kw,
				"failure_rate": h.base_failure_rate}
		if h.hardware_kind == TurnkeyFloor.KIND:
			return {"kind": h.hardware_kind, "ce": h.compute_ce, "idle_kw": h.idle_kw, "max_kw": h.max_kw, "trays": h.gpu_slots,
				"failure_rate": h.base_failure_rate, "heat_share": h.heat_share, "weight_kg": h.weight_kg}
		return {"kind": h.hardware_kind, "idle_kw": h.idle_kw, "gpu_slots": h.gpu_slots,
			"failure_rate": h.base_failure_rate, "units": h.height_units, "weight_kg": h.weight_kg}
	if item is ToolData:
		return {"kind": &"tool", "tier": (item as ToolData).tier}
	if item is RackKitData:
		return {"kind": &"rack"}
	if item is BoostData:
		var b := item as BoostData
		return {"kind": &"boost", "puffs": b.puffs, "seconds": b.duration_s,
			"speed": b.speed_factor, "strength": b.strength_factor}
	if item is DeviceData:
		var d := item as DeviceData
		return {"kind": d.device_kind, "name": d.display_name, "cool_kw": d.cool_kw, "power_kw": d.power_kw, "airflow": d.airflow,
			"noise": d.noise, "inverter": d.inverter}
	return {}
