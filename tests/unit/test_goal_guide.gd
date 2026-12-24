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


func test_einkaufsschritt_nennt_was_fehlt() -> void:
	var step := _step(1)
	step.body = "Still missing: box cutter."
	assert_string_contains(GoalGuide.plan(step, {}).hint, "box cutter")


func test_angekommene_lieferung_geht_vor_dem_laptop() -> void:
	var w := {"arrived": {"pickup": false, "title": "Rack kit"}}
	var g := GoalGuide.plan(_step(5, &"deliveries"), w)
	assert_eq(g.target, GoalGuide.PARCEL)
	assert_string_contains(g.hint, "Rack kit")
	w.arrived = {"pickup": true, "title": "Rack kit", "shop": "Volt & Sons"}
	assert_eq(GoalGuide.plan(_step(5, &"deliveries"), w).target, GoalGuide.PICKUP)
	w.arrived.count = 4
	assert_string_contains(GoalGuide.plan(_step(5, &"deliveries"), w).hint, "4 items")


func test_beim_warten_gibt_es_keinen_marker() -> void:
	var step := _step(5, &"deliveries")
	step.wait = true
	step.body = "Rack kit arrives around 14:00."
	var g := GoalGuide.plan(step, {})
	assert_eq(g.target, GoalGuide.NONE)
	assert_string_contains(g.hint, "14:00")


func test_hinweis_nennt_die_taste_bis_das_werkzeug_in_der_hand_ist() -> void:
	var w := {"loose": {"server_crate": 1}, "has_cutter": true, "cutter_slot": 2}
	assert_string_contains(GoalGuide.plan(_step(5), w).hint, "Press 2")
	w.cutter_ready = true
	assert_eq(GoalGuide.plan(_step(5), w).hint, "Hold LMB on the crate.")


func test_fehlendes_messer_nennt_die_lieferung() -> void:
	var w := {"loose": {"server_crate": 1}, "has_cutter": false, "cutter_eta": "11:30"}
	assert_string_contains(GoalGuide.plan(_step(5), w).hint, "11:30")


func test_weite_wege_empfehlen_den_van() -> void:
	var near := GoalGuide.plan(_step(1), {})
	var before: String = near.hint
	GoalGuide.add_travel(near, 10.0, false)
	assert_eq(near.hint, before)
	GoalGuide.add_travel(near, 200.0, true)
	assert_eq(near.hint, before, "Wer schon fährt, braucht den Hinweis nicht")
	GoalGuide.add_travel(near, 200.0, false)
	assert_string_contains(near.hint, "van")


func test_aufgebautes_rack_will_eingesteckt_werden() -> void:
	var w := {"rack_built": true, "rack_plugged": false}
	assert_eq(GoalGuide.plan(_step(2), w).target, GoalGuide.PLUG)
	w.holding_plug = true
	assert_eq(GoalGuide.plan(_step(2), w).target, GoalGuide.SOCKET)
	w.holding_plug = false
	w.rack_plugged = true
	assert_eq(GoalGuide.plan(_step(2), w).target, GoalGuide.LAPTOP)


func test_werkzeug_und_getragener_server_gehen_vor_dem_stecker() -> void:
	assert_eq(GoalGuide.plan(_step(1), {"rack_plugged": false, "loose": {"tool": 1}}).target, GoalGuide.TOOL)
	assert_eq(GoalGuide.plan(_step(1), {"rack_plugged": false, "carrying_server": true}).target, GoalGuide.RACK)
	assert_ne(GoalGuide.plan(_step(1), {"rack_built": false, "rack_plugged": false}).target, GoalGuide.PLUG,
			"ohne Rack gibt es keinen Stecker")


func test_dunkles_rack_mit_servern_ist_spaeter_dringend() -> void:
	var g := GoalGuide.plan(_step(8, &"bank"), {"dark_rack": true, "rack_servers": 2})
	assert_eq(g.target, GoalGuide.PLUG)
	assert_true(g.urgent)
	assert_eq(GoalGuide.plan(_step(8, &"bank"), {"rack_plugged": false}).target, GoalGuide.LAPTOP,
			"ein leeres Rack drängt nicht")


func test_paket_mit_werkzeug_wird_erst_geoeffnet() -> void:
	var g := GoalGuide.plan(_step(2), {"loose": {"tool_parcel": 1, "server_crate": 1}, "arrived": {"title": "x"}})
	assert_eq(g.target, GoalGuide.TOOL_PARCEL, "geht vor Kiste und Lieferung")
	assert_string_contains(g.hint, "no knife")
	g = GoalGuide.plan(_step(2), {"loose": {"tool_parcel": 1, "tool": 1}})
	assert_eq(g.target, GoalGuide.TOOL, "was schon herumliegt, zuerst")


func test_beim_ersten_training_lockt_die_schatzsuche() -> void:
	var step := {"id": &"checkpoint", "step": 7, "total": 16, "title": "x", "body": "b", "app": &"compute", "wait": true}
	var g := GoalGuide.plan(step, {"finds": 4})
	assert_eq([g.target, g.title], [GoalGuide.SHOVELS, "Look around the valley"])
	assert_eq(GoalGuide.plan(step, {"finds": 4, "has_shovel": true}).target, GoalGuide.NONE, "wohin, verrät die Zielführung nicht")
	assert_eq(GoalGuide.plan(step, {"finds": 0}).title, "", "alles gefunden: der Schritt selbst")
	step.wait = false
	assert_eq(GoalGuide.plan(step, {"finds": 4}).title, "", "ohne Rechenleistung geht der Regler vor")


func test_ueberbrueckung_schickt_an_den_laptop() -> void:
	var step := _step(5, &"messages").merged({"id": &"bridge", "body": "Auntie Equity offers money."})
	var g := GoalGuide.plan(step, {"loose": {"server_crate": 1}})
	assert_eq(g.target, GoalGuide.LAPTOP, "auch wenn noch Kisten herumstehen")
	assert_eq(g.hint, "Auntie Equity offers money.")
	assert_eq(GoalGuide.plan(step, {"carrying_server": true}).target, GoalGuide.RACK, "wer trägt, stellt erst ab")
	assert_eq(GoalGuide.plan(step, {"tripped": true}).target, GoalGuide.BREAKER, "ohne Strom geht nichts")
