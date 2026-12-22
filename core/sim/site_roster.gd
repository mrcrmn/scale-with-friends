class_name SiteRoster
extends RefCounted
## Standorte der Firma: die Garage von Anfang an, dazu mietbare Hallen.
## Jeder Standort hat ein eigenes Stromnetz und eine eigene Kühlung; der Rechenpool
## ist gemeinsam (Glasfaser zwischen den Standorten).
##
## Eintrag je Standort (Dictionary):
##   "id", "name", "tier", "rent_month" (€ pro Spieltag = Geschäftsmonat), "deposit",
##   "unlock" (&"" sofort, &"seed" nach der Seed-Runde), "racks", "rented", "announced",
##   "grid" (PowerGrid), "cooling" (Cooling), "ce" (zuletzt berechnete Rechenleistung)
##   "footprint" (Footprint, Nachbarschaft), "party_cost" (€ für ein Straßenfest)

## Ein Spieltag ist ein Geschäftsmonat (siehe GameSim.ECON_SCALE): Monatsmiete / 720 h
const HOURS_PER_MONTH := 720.0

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
	var s := {
		"id": id, "name": String(cfg.get("name", "")), "tier": int(cfg.get("tier", 1)),
		"rent_month": float(cfg.get("rent_month", 0.0)), "deposit": float(cfg.get("deposit", 0.0)),
		"unlock": StringName(cfg.get("unlock", &"")), "racks": int(cfg.get("racks", 1)),
		"rented": rented, "announced": rented, "ce": 0.0,
		"backup_power": bool(cfg.get("backup_power", false)),
		"grid": PowerGrid.new(int(cfg.get("circuits", 3)), float(cfg.get("circuit_kw", PowerGrid.CIRCUIT_KW)),
			float(cfg.get("site_kw", PowerGrid.SITE_KW)), int(cfg.get("feeds", 0)), float(cfg.get("feed_kw", 0.0))),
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


## Ist die Voraussetzung zum Mieten erfüllt? flags: {"seed": bool}
static func is_unlocked(s: Dictionary, flags: Dictionary) -> bool:
	match StringName(s.get("unlock", &"")):
		&"seed":
			return bool(flags.get("seed", false))
		_:
			return true


## Leer, wenn der Standort gemietet werden kann; sonst der Grund (englisch, für tr()).
func rent_problem(id: StringName, flags: Dictionary) -> String:
	var s := get_site(id)
	if s.is_empty():
		return "Unknown site"
	if s.rented:
		return "Already rented"
	if not is_unlocked(s, flags):
		return "Close the seed round first"
	return ""


func rent(id: StringName) -> bool:
	var s := get_site(id)
	if s.is_empty() or s.rented:
		return false
	s.rented = true
	s.announced = true
	return true


func to_dict() -> Dictionary:
	var out := {}
	for id: StringName in order:
		var s: Dictionary = sites[id]
		out[String(id)] = {"rented": s.rented, "announced": s.announced,
			"grid": (s.grid as PowerGrid).to_dict(), "cooling": (s.cooling as Cooling).to_dict(),
			"footprint": (s.footprint as Footprint).to_dict()}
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
