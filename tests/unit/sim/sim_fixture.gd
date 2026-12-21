extends RefCounted
## Feste Spieldaten für Simulationstests (unabhängig von den .tres-Daten).


static func config(seed := 1) -> Dictionary:
	return {
		"seed": seed, "start_hour": 9.0, "cash": 12000.0, "credit": 8000.0, "circuits": 3,
		"catalog": [
			{"id": &"gpu_verdia", "name": "Verdia T40", "price": 2800.0, "kind": &"paket", "hours": 3.0, "stock": 3},
			{"id": &"server_racklord_2u", "name": "RackLord 2U", "price": 4200.0, "kind": &"paket", "hours": 1.5, "stock": 2},
			{"id": &"fan_frostbyte", "name": "Frostbyte-Ventilator", "price": 90.0, "kind": &"paket", "hours": 2.0, "stock": -1},
			{"id": &"ac_split", "name": "Split-Klima", "price": 1600.0, "kind": &"paket", "hours": 8.0, "stock": -1},
		],
		"hardware": {
			&"gpu_verdia": {"kind": &"gpu", "ce": 10.0, "idle_kw": 0.03, "max_kw": 0.45, "failure_rate": 0.006},
			&"server_racklord_2u": {"kind": &"server", "idle_kw": 0.25, "gpu_slots": 4},
		},
		"models": {
			&"v0_mini": {"name": "Mini", "major": 0, "budget_ce_h": 340.0, "max_quality": 55.0, "requires": [], "site_tier": 1},
			&"v1_base": {"name": "Base", "major": 1, "budget_ce_h": 3400.0, "max_quality": 75.0, "requires": [], "site_tier": 1},
			&"v2_pro": {"name": "Pro", "major": 2, "budget_ce_h": 30000.0, "max_quality": 100.0,
				"requires": [&"mixture_of_experts", &"synthetic_data"], "site_tier": 2},
		},
		"candidates": [
			{"id": &"studienfreund", "name": "Jonas", "role": &"researcher", "skill": 3, "salary": 1500.0,
				"motivation": 0.9, "unlock": &"released", "specialty": &"architecture"},
		],
		"site_tier": 1,
		"tech": [
			{"id": &"bigger_attention", "name": "Bigger Attention", "branch": &"architecture", "tier": 1, "cost": 60.0, "effects": {&"quality": 3.0}},
			{"id": &"mixture_of_experts", "name": "Mixture of Experts", "branch": &"architecture", "tier": 2, "cost": 180.0, "effects": {&"quality": 4.0, &"budget": -0.1}},
			{"id": &"scrape_everything", "name": "Scrape Everything", "branch": &"data", "tier": 1, "cost": 60.0, "effects": {&"budget": -0.1}},
			{"id": &"synthetic_data", "name": "Synthetic Data", "branch": &"data", "tier": 2, "cost": 180.0, "effects": {&"quality": 3.0}},
			{"id": &"quantization", "name": "Quantization", "branch": &"efficiency", "tier": 1, "cost": 60.0, "effects": {&"tokens": 0.25}},
			{"id": &"fast_network", "name": "Fast Network", "branch": &"infrastructure", "tier": 1, "cost": 60.0, "effects": {&"ce": 0.05}},
		],
	}


## Wie config(), dazu eine mietbare Halle mit Großhandels-GPU.
static func config_with_hall(seed := 1) -> Dictionary:
	var c := config(seed)
	c.sites = [{"id": &"hall", "name": "Hall", "tier": 2, "rent_month": 6000.0, "deposit": 18000.0,
		"unlock": &"seed", "racks": 4, "circuits": 6, "circuit_kw": 32.0, "site_kw": 250.0,
		"k_walls": 2.0, "k_door": 4.0, "heat_capacity": 3.0}]
	c.catalog.append({"id": &"gpu_verdia", "name": "Verdia T40", "price": 2550.0, "kind": &"paket",
		"hours": 10.0, "stock": 24, "site": &"hall"})
	return c


## Server 1 mit GPU 2 an Stromkreis 1: das kleinste Rack, das rechnet.
static func with_server(s: GameSim) -> GameSim:
	s.add_server(1, &"server_racklord_2u", 0)
	s.add_gpu(2, 1, &"gpu_verdia", 80.0)
	return s


## Arten der Ereignisse, in ihrer Reihenfolge
static func types(events: Array) -> Array:
	return events.map(func(e: Dictionary) -> StringName: return e.type)


static func of_type(events: Array, type: StringName) -> Array:
	return events.filter(func(e: Dictionary) -> bool: return e.type == type)
