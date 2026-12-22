class_name SiteRoster
extends RefCounted
## Standorte der Firma: die Garage von Anfang an, dazu mietbare Hallen und das Rechenzentrum, das
## nach dem Kauf erst gebaut wird.
## Jeder Standort hat ein eigenes Stromnetz und eine eigene Kühlung; der Rechenpool
## ist gemeinsam (Glasfaser zwischen den Standorten).
##
## Eintrag je Standort (Dictionary):
##   "id", "name", "tier", "rent_month" (€ pro Spieltag = Geschäftsmonat), "deposit",
##   "unlock" (&"" sofort, &"seed" nach der Seed-Runde), "unlock_tech" (nötige Forschung),
##   "racks", "rented", "announced",
##   "build_h" (Bauzeit), "ready_h" (Fertigstellung, −1 = keine Baustelle), "hookup" (Hookup),
##   "plants" (fest eingebaute Kühlanlagen, Werte wie Cooling.STANDARD, dazu "circuit"),
##   "grid" (PowerGrid), "cooling" (Cooling), "ce" (zuletzt berechnete Rechenleistung)
##   "footprint" (Footprint, Nachbarschaft), "party_cost" (€ für ein Straßenfest)

## Ein Spieltag ist ein Geschäftsmonat (siehe GameSim.ECON_SCALE): Monatsmiete / 720 h
const HOURS_PER_MONTH := 720.0
## Lärm einer eingebauten Kühlanlage: große, langsame Lüfter auf dem Dach
const NOISE_PLANT := 2.0
## Warum ein Standort noch gesperrt ist (für tr())
const LOCK_TEXT := {&"seed": "Close the seed round first", &"series_a": "Close the Series A first",
	&"liquid_cooling": "Research Liquid Cooling first"}

var sites := {}
## Reihenfolge der Anzeige; der erste Standort ist der Hauptstandort (Garage)
var order: Array[StringName] = []


## Legt einen Standort aus seiner Konfiguration an (Schlüssel wie in SimConfig.site_dict).
func add(cfg: Dictionary, rented := false) -> Dictionary:
	var id := StringName(cfg.get("id", &"garage"))
	var cooling := Cooling.new()
	cooling.k_walls = float(cfg.get("k_walls", Cooling.K_WALLS))
	cooling.k_door = float(cfg.get("k_door", Cooling.K_DOOR))
	cooling.heat_capacity = float(cfg.get("heat_capacity", Cooling.HEAT_CAPACITY))
	var hookup := Hookup.new(cfg.get("hookup", []))
	var grid := PowerGrid.new(int(cfg.get("circuits", 3)), float(cfg.get("circuit_kw", PowerGrid.CIRCUIT_KW)),
		float(cfg.get("site_kw", PowerGrid.SITE_KW)), int(cfg.get("feeds", 0)), float(cfg.get("feed_kw", 0.0)))
	if hookup.exists():
		grid.site_kw = hookup.kw()
	var plants: Array = []
	for i in int(cfg.get("plants", 0)):
		plants.append({"kind": &"ac", "cool_kw": float(cfg.get("plant_cool_kw", 0.0)),
			"power_kw": float(cfg.get("plant_power_kw", 0.0)), "airflow": 0.0, "noise": NOISE_PLANT,
			"inverter": true, "circuit": i})
	var s := {
		"id": id, "name": String(cfg.get("name", "")), "tier": int(cfg.get("tier", 1)),
		"rent_month": float(cfg.get("rent_month", 0.0)), "deposit": float(cfg.get("deposit", 0.0)),
		"unlock": StringName(cfg.get("unlock", &"")), "unlock_tech": StringName(cfg.get("unlock_tech", &"")),
		"build_h": float(cfg.get("build_h", 0.0)), "ready_h": -1.0, "hookup": hookup, "plants": plants,
		"racks": int(cfg.get("racks", 1)),
		"rented": rented, "announced": rented, "ce": 0.0,
		"backup_power": bool(cfg.get("backup_power", false)),
		"grid": grid,
		"cooling": cooling,
		"footprint": Footprint.new(float(cfg.get("neighbor_sensitivity", 1.0))),
		"party_cost": float(cfg.get("party_cost", 1500.0)),
	}
	sites[id] = s
	if not order.has(id):
		order.append(id)
	return s


func has_site(id: StringName) -> bool:
	return sites.has(id)


func get_site(id: StringName) -> Dictionary:
	return sites.get(id, {})


func main() -> Dictionary:
	return sites[order[0]] if not order.is_empty() else {}


## Standort-id; leer heißt Hauptstandort.
func resolve(id: StringName) -> StringName:
	return id if id != &"" else (order[0] if not order.is_empty() else &"")


func is_rented(id: StringName) -> bool:
	return bool((sites.get(id, {}) as Dictionary).get("rented", false))


func rented() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for id: StringName in order:
		if sites[id].rented:
			out.append(sites[id])
	return out


func grid_of(id: StringName) -> PowerGrid:
	var s := get_site(resolve(id))
	return s.grid if not s.is_empty() else null


func cooling_of(id: StringName) -> Cooling:
	var s := get_site(resolve(id))
	return s.cooling if not s.is_empty() else null


## Höchste Standortstufe unter den gemieteten Standorten.
func max_tier() -> int:
	var t := 0
	for s: Dictionary in rented():
		t = maxi(t, int(s.tier))
	return t


## Miete aller gemieteten Standorte je Spielstunde in Geschäftszeit (vor ECON_SCALE).
func rent_per_hour() -> float:
	var sum := 0.0
	for s: Dictionary in rented():
		sum += float(s.rent_month) / HOURS_PER_MONTH
	return sum


## Was zum Mieten noch fehlt (Finanzierungsrunde, dann Forschung); leer = nichts.
## flags: {&"seed": bool, &"series_a": bool, dazu jede fertige Forschung}
static func missing(s: Dictionary, flags: Dictionary) -> StringName:
	for need: StringName in [StringName(s.get("unlock", &"")), StringName(s.get("unlock_tech", &""))]:
		if need != &"" and not bool(flags.get(need, false)):
			return need
	return &""


static func is_unlocked(s: Dictionary, flags: Dictionary) -> bool:
	return missing(s, flags) == &""


static func lock_text(need: StringName) -> String:
	return LOCK_TEXT.get(need, "Not available yet")


## Leer, wenn der Standort gemietet werden kann; sonst der Grund (englisch, für tr()).
func rent_problem(id: StringName, flags: Dictionary) -> String:
	var s := get_site(id)
	if s.is_empty():
		return "Unknown site"
	if s.rented:
		return "Already rented"
	if is_building(id):
		return "Already under construction"
	var need := missing(s, flags)
	return "" if need == &"" else lock_text(need)


func rent(id: StringName) -> bool:
	var s := get_site(id)
	if s.is_empty() or s.rented:
		return false
	s.rented = true
	s.announced = true
	s.ready_h = -1.0
	return true


## Beginnt den Bau eines Standorts mit Bauzeit; finished() meldet ihn später fertig.
func start_building(id: StringName, now: float) -> bool:
	var s := get_site(id)
	if s.is_empty() or s.rented or is_building(id) or float(s.build_h) <= 0.0:
		return false
	s.ready_h = now + float(s.build_h)
	s.announced = true
	return true


func is_building(id: StringName) -> bool:
	return float((sites.get(id, {}) as Dictionary).get("ready_h", -1.0)) >= 0.0


## Baufortschritt 0–1; fertige und gemietete Standorte 1.
func build_progress(id: StringName, now: float) -> float:
	var s := get_site(id)
	if s.is_empty():
		return 0.0
	if s.rented:
		return 1.0
	if not is_building(id):
		return 0.0
	return clampf(1.0 - (float(s.ready_h) - now) / maxf(float(s.build_h), 0.001), 0.0, 1.0)


## Baustellen, deren Bauzeit um ist (rent() macht daraus einen fertigen Standort).
func finished(now: float) -> Array[StringName]:
	var out: Array[StringName] = []
	for id: StringName in order:
		if is_building(id) and now >= float(sites[id].ready_h):
			out.append(id)
	return out


## Laufende Kühlanlagen eines Standorts (deren Kreis Strom hat).
static func running_plants(s: Dictionary) -> Array:
	return (s.plants as Array).filter(func(p: Dictionary) -> bool: return (s.grid as PowerGrid).is_powered(int(p.circuit)))


func to_dict() -> Dictionary:
	var out := {}
	for id: StringName in order:
		var s: Dictionary = sites[id]
		out[String(id)] = {"rented": s.rented, "announced": s.announced,
			"grid": (s.grid as PowerGrid).to_dict(), "cooling": (s.cooling as Cooling).to_dict(),
			"footprint": (s.footprint as Footprint).to_dict(),
			"ready_h": s.ready_h, "hookup": (s.hookup as Hookup).to_dict()}
	return out


func load_dict(d: Dictionary) -> void:
	for key in d:
		var s := get_site(StringName(key))
		if s.is_empty():
			continue
		var e: Dictionary = d[key]
		# Der Hauptstandort bleibt immer gemietet
		s.rented = bool(e.get("rented", s.rented)) or StringName(key) == resolve(&"")
		s.announced = bool(e.get("announced", s.rented))
		(s.grid as PowerGrid).load_dict(e.get("grid", {}))
		(s.cooling as Cooling).load_dict(e.get("cooling", {}))
		(s.footprint as Footprint).load_dict(e.get("footprint", {}))
		s.ready_h = -1.0 if s.rented else float(e.get("ready_h", -1.0))
		var hookup: Hookup = s.hookup
		hookup.load_dict(e.get("hookup", {}))
		if hookup.exists():
			(s.grid as PowerGrid).site_kw = hookup.kw()
