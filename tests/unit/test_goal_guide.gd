extends GutTest
## Zielführung: welcher Gegenstand in der Welt beim jeweiligen Schritt markiert wird.


func _step(n: int, app := &"shop", done := false) -> Dictionary:
	return {"step": n, "total": 9, "title": "x", "app": app, "done": done}


func test_ohne_hardware_fuehrt_schritt_eins_zum_laptop() -> void:
	var g := GoalGuide.plan(_step(1), {})
	assert_eq(g.target, GoalGuide.LAPTOP)
	assert_eq(g.title, "", "Titel des Schritts bleibt stehen")


func test_kiste_in_der_welt_geht_vor_dem_kaufen() -> void:
	var g := GoalGuide.plan(_step(1), {"loose": {"server_crate": 1}})
	assert_eq(g.target, GoalGuide.SERVER_CRATE)
	assert_ne(g.title, "")


func test_ohne_messer_erst_das_messer_holen() -> void:
	var w := {"loose": {"server_crate": 1, "cutter": 1}}
	assert_eq(GoalGuide.plan(_step(1), w).target, GoalGuide.CUTTER)
	w.has_cutter = true
	assert_eq(GoalGuide.plan(_step(1), w).target, GoalGuide.SERVER_CRATE)


func test_ausgepackter_server_vor_der_kiste() -> void:
	var g := GoalGuide.plan(_step(1), {"loose": {"server_crate": 2, "server": 1}})
	assert_eq(g.target, GoalGuide.SERVER)


func test_getragener_server_fuehrt_zum_rack() -> void:
	var g := GoalGuide.plan(_step(1), {"carrying_server": true, "loose": {"server": 1}})
	assert_eq(g.target, GoalGuide.RACK)


func test_nach_dem_server_kommt_die_gpu() -> void:
	var w := {"rack_servers": 1, "free_gpu_slots": 4, "loose": {"gpu_crate": 1, "server_crate": 1}}
	assert_eq(GoalGuide.plan(_step(2), w).target, GoalGuide.GPU_CRATE)
	w.loose.gpu = 1
	assert_eq(GoalGuide.plan(_step(2), w).target, GoalGuide.GPU)
	w.holding_gpu = true
	assert_eq(GoalGuide.plan(_step(2), w).target, GoalGuide.RACK)


func test_mit_gpu_im_rack_geht_es_am_laptop_weiter() -> void:
	var w := {"rack_servers": 1, "gpus_installed": 1, "free_gpu_slots": 3, "loose": {"gpu": 2}}
	assert_eq(GoalGuide.plan(_step(4, &"models"), w).target, GoalGuide.LAPTOP)


func test_ohne_freie_plaetze_keine_gpu_jagd() -> void:
	var w := {"rack_servers": 1, "free_gpu_slots": 0, "loose": {"gpu": 1}}
	assert_eq(GoalGuide.plan(_step(2), w).target, GoalGuide.LAPTOP)


func test_lieferung_unterwegs_zeigt_auf_lieferungen() -> void:
	var g := GoalGuide.plan(_step(5, &"deliveries"), {"rack_servers": 0})
	assert_eq(g.target, GoalGuide.LAPTOP)
	assert_string_contains(g.hint, "Deliveries")


func test_sicherung_draussen_ist_dringend() -> void:
	var g := GoalGuide.plan(_step(1), {"tripped": true, "loose": {"server": 1}})
	assert_eq(g.target, GoalGuide.BREAKER)
	assert_true(g.urgent)


func test_hitze_bei_geschlossenem_tor() -> void:
	var w := {"rack_servers": 1, "temp": 33.0, "door_open": false}
	assert_eq(GoalGuide.plan(_step(5, &"compute"), w).target, GoalGuide.DOOR)
	w.door_open = true
	assert_eq(GoalGuide.plan(_step(5, &"compute"), w).target, GoalGuide.LAPTOP)


func test_hitze_ohne_server_ist_egal() -> void:
	var w := {"rack_servers": 0, "temp": 35.0, "door_open": false}
	assert_eq(GoalGuide.plan(_step(1), w).target, GoalGuide.LAPTOP)


func test_fertig_ohne_ziel() -> void:
	var g := GoalGuide.plan(_step(9, &"bank", true), {"rack_servers": 1, "gpus_installed": 1})
	assert_eq(g.target, GoalGuide.NONE)


func test_geliefertes_werkzeug_zuerst_aufheben() -> void:
	var g := GoalGuide.plan(_step(2), {"loose": {"tool": 2, "server_crate": 1}})
	assert_eq(g.target, GoalGuide.TOOL)
	g = GoalGuide.plan(_step(2), {"loose": {"cutter": 1}})
	assert_eq(g.target, GoalGuide.CUTTER, "nur noch das Messer liegt herum")


func test_ohne_rack_erst_aufbauen() -> void:
	var w := {"rack_built": false, "loose": {"rack_kit": 1, "server_crate": 1}}
	assert_eq(GoalGuide.plan(_step(5), w).target, GoalGuide.RACK_KIT, "Bausatz vor der Serverkiste")
	w.carrying_rack_kit = true
	var g := GoalGuide.plan(_step(5), w)
	assert_eq(g.target, GoalGuide.RACK_SPOT)
	assert_string_contains(g.hint, "drill", "ohne Akkuschrauber weist er darauf hin")
	w.has_drill = true
	assert_string_contains(GoalGuide.plan(_step(5), w).hint, "taped spot")


func test_ohne_rack_und_ohne_bausatz_zum_laptop() -> void:
	var g := GoalGuide.plan(_step(2), {"rack_built": false, "loose": {"server": 1}})
	assert_eq(g.target, GoalGuide.LAPTOP)
