class_name SimConfig
extends RefCounted
## Übersetzt die .tres-Daten (SiteData mit Katalog, Modellen, Kandidaten) in das
## Konfigurations-Dictionary der GameSim. So bleibt die Simulation frei von Resources.

const GARAGE := "res://data/sites/garage.tres"
const TECH := "res://data/tech/tech_tree.tres"
## Konkurrenten (feste Liste, damit es auch im Export ohne Verzeichnis-Scan geht)
const RIVALS := ["res://data/rivals/closedai.tres", "res://data/rivals/cheapseek.tres",
	"res://data/rivals/misanthropic.tres", "res://data/rivals/grokk.tres"]
## Weitere Standorte zum Mieten (Reihenfolge = Anzeige)
const SITES := ["res://data/sites/hall.tres"]
## Zufalls- und Story-Ereignisse
const EVENTS := ["res://data/events/heat_wave.tres", "res://data/events/blackout.tres",
	"res://data/events/gpu_shortage.tres", "res://data/events/viral_moment.tres",
	"res://data/events/regulation.tres", "res://data/events/press_outage.tres",
	"res://data/events/investor_visit.tres", "res://data/events/conference.tres",
	"res://data/events/poaching.tres"]


static func load_site(path := GARAGE) -> SiteData:
	return load(path) as SiteData


static func from_site(site: SiteData, seed := 1, tech_path := TECH, extra: Array = SITES) -> Dictionary:
	var catalog: Array = []
	var hardware := {}
	_add_catalog(site, &"", catalog, hardware)
	# Angebote weiterer Standorte hängen hinten an (Spielstände speichern den Bestand je Index)
	var sites: Array = []
	for p: String in extra:
		var s := load(p) as SiteData
		if s == null:
			continue
		sites.append(site_dict(s))
		_add_catalog(s, s.id, catalog, hardware)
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
		"rivals": rivals(), "sites": sites,
	}


static func _add_catalog(site: SiteData, site_id: StringName, catalog: Array, hardware: Dictionary) -> void:
	for e: CatalogEntry in site.catalog:
		if e == null or e.item == null:
			continue
		var o := {
			"id": e.item.id, "name": e.item.display_name, "shop": e.shop, "price": float(e.price()),
			"kind": e.delivery_kind(), "hours": e.hours, "stock": e.stock, "desc": e.item.description,
		}
		if site_id != &"":
			o.site = site_id
		catalog.append(o)
		var spec := hardware_spec(e.item)
		if not spec.is_empty():
			hardware[e.item.id] = spec


## Konfiguration eines mietbaren Standorts für SiteRoster.add.
static func site_dict(s: SiteData) -> Dictionary:
	return {
		"id": s.id, "name": s.display_name, "tier": s.tier, "rent_month": s.rent_month,
		"deposit": s.deposit, "unlock": s.unlock, "racks": s.racks, "circuits": s.circuits,
		"circuit_kw": s.circuit_kw, "site_kw": s.site_kw, "k_walls": s.k_walls,
		"k_door": s.k_door, "heat_capacity": s.heat_capacity, "backup_power": s.backup_power,
		"neighbor_sensitivity": s.neighbor_sensitivity, "party_cost": s.party_cost,
	}


static func events(paths: Array = EVENTS) -> Array:
	var out: Array = []
	for p: String in paths:
		var e := load(p) as EventData
		if e != null:
			out.append(event_dict(e))
	return out


static func event_dict(e: EventData) -> Dictionary:
	var fx := {}
	for k in e.effects:
		fx[StringName(k)] = float(e.effects[k])
	return {
		"id": e.id, "name": e.display_name, "desc": e.description, "end_text": e.end_text, "app": e.app, "icon": e.icon,
		"weight": e.weight, "duration_min_h": e.duration_h.x, "duration_max_h": maxf(e.duration_h.x, e.duration_h.y),
		"cooldown_h": e.cooldown_h, "once": e.once,
		"requires": Array(e.requires).map(func(x: String) -> StringName: return StringName(x)), "effects": fx,
	}


static func rivals(paths: Array = RIVALS) -> Array:
	var out: Array = []
	for p: String in paths:
		var r := load(p) as RivalData
		if r != null:
			out.append(rival_dict(r))
	return out


static func rival_dict(r: RivalData) -> Dictionary:
	return {
		"id": r.id, "display_name": r.display_name, "desc": r.description, "strategy": StringName(r.strategy),
		"model_name": r.model_name, "start_version": r.start_version, "start_quality": r.start_quality,
		"sub_price": r.sub_price, "api_price": r.api_price, "min_sub_price": r.min_sub_price,
		"price_cut": r.price_cut, "brand": r.brand, "brand_gain": r.brand_gain, "first_h": r.first_h,
		"release_every_h": r.release_every_h, "release_jitter_h": r.release_jitter_h,
		"gain_min": r.gain_min, "gain_max": r.gain_max, "announce_every_h": r.announce_every_h,
		"promise": r.promise, "drama_chance": r.drama_chance, "drama_delay_h": r.drama_delay_h,
		"catch_up_min": r.catch_up_min, "catch_up_max": r.catch_up_max,
		"brand_loss": r.brand_loss, "gpu_buyout": r.gpu_buyout,
	}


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
		return {"kind": h.hardware_kind, "idle_kw": h.idle_kw, "gpu_slots": h.gpu_slots,
			"failure_rate": h.base_failure_rate}
	if item is ToolData:
		return {"kind": &"tool"}
	if item is RackKitData:
		return {"kind": &"rack"}
	if item is DeviceData:
		var d := item as DeviceData
		return {"kind": d.device_kind}
	return {}
