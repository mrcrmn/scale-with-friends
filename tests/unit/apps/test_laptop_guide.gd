extends GutTest
## Führung im Laptop: welche App, welcher Knopf, und wann es in der Garage weitergeht.

const SHOP := {"id": &"tools", "step": 1, "total": 9, "title": "Buy tools", "body": "Still missing.", "app": &"shop",
	"items": [&"screwdriver", &"cutter"], "kind": &""}


func _step(extra := {}) -> Dictionary:
	return SHOP.merged(extra, true)


func test_falsche_app_fuehrt_zum_dock() -> void:
	var g := LaptopGuide.plan(SHOP, {"app": &"home"})
	assert_eq(g.app, &"shop")
	assert_eq(g.marks, [&"dock:shop"])


func test_im_shop_leuchten_die_fehlenden_artikel() -> void:
	var g := LaptopGuide.plan(SHOP, {"app": &"shop", "cart": {&"cutter": 1}})
	assert_eq(g.app, &"")
	assert_eq(g.marks, [&"item:screwdriver"], "Der Cutter liegt schon im Korb")


func test_voller_korb_fuehrt_zur_bestellung() -> void:
	var g := LaptopGuide.plan(SHOP, {"app": &"shop", "cart": {&"cutter": 1, &"screwdriver": 1}})
	assert_eq(g.marks, [&"order"])


func test_bei_hardware_genuegt_irgendein_angebot_der_art() -> void:
	var step := _step({"id": &"gpu", "items": [&"gpu_a"], "kind": &"gpu"})
	var kinds := {&"gpu_a": &"gpu", &"gpu_b": &"gpu", &"cutter": &"tool"}
	assert_eq(LaptopGuide.plan(step, {"app": &"shop", "cart": {&"gpu_b": 1}, "kinds": kinds}).marks, [&"order"])
	assert_eq(LaptopGuide.plan(step, {"app": &"shop", "cart": {&"cutter": 1}, "kinds": kinds}).marks, [&"item:gpu_a"])


func test_aufbau_schickt_weg_vom_laptop() -> void:
	var goal := {"title": "Unpack the server", "hint": "Hold LMB on the crate."}
	var g := LaptopGuide.plan(_step({"id": &"install", "items": [], "app": &"deliveries"}), {"app": &"shop", "goal": goal})
	assert_true(g.close)
	assert_eq(g.marks, [&"close"])
	assert_eq(g.title, "Unpack the server")


func test_warten_markiert_nichts() -> void:
	var g := LaptopGuide.plan(_step({"id": &"wait", "items": [], "app": &"deliveries", "wait": true}), {"app": &"shop"})
	assert_eq(g.marks, [])
	assert_eq(g.app, &"")


func test_dringendes_geht_vor() -> void:
	var g := LaptopGuide.plan(SHOP, {"app": &"shop", "goal": {"urgent": true, "title": "Reset the breaker", "hint": "x"}})
	assert_true(g.urgent and g.close)
	assert_eq(g.title, "Reset the breaker")


func test_nach_dem_letzten_schritt_ist_die_leiste_leer() -> void:
	assert_eq(LaptopGuide.plan({"done": true}, {}), {})
	assert_eq(LaptopGuide.plan({}, {}), {})


## Überbrückungsangebot: erst in die Nachrichten, dort zur richtigen Nachricht und zum Unterschreiben.
func test_ueberbrueckung_fuehrt_zu_messages() -> void:
	var snap := {"stats": {"offer": {"round": &"bridge", "investor": "Auntie Equity", "amount": 12000.0, "equity": 0.05}}}
	var plain := GoalSteps.next({"stats": {}})
	var step := GoalSteps.next(snap)
	assert_eq(step.id, &"bridge")
	assert_eq(step.app, &"messages")
	assert_eq(step.step, plain.step, "die Zählung der Schritte bleibt")
	assert_eq(step.main, plain.title)
	assert_eq(step.items, [], "der Einkauf wartet")
	assert_string_contains(step.body, "€12,000")
	assert_string_contains(step.body, "5%")
	assert_eq(LaptopGuide.plan(step, {"app": &"shop"}).marks, [&"dock:messages"])
	var g := LaptopGuide.plan(step, {"app": &"messages"})
	assert_eq(g.marks, [&"sign"])
	assert_eq(g.fallback, &"thread:Auntie Equity", "ist ein anderer Verlauf offen, leuchtet die Nachricht")
	assert_true(LaptopGuide.plan(step, {"app": &"messages", "goal": {"urgent": true}}).close, "Strom und Hitze gehen vor")


## Seed und Series A sind selbst ein Schritt: Das Angebot ändert dort nur, welche Nachricht leuchtet.
func test_andere_angebote_verdraengen_den_schritt_nicht() -> void:
	var step := GoalSteps.next({"stats": {"offer": {"round": &"seed", "investor": "Henrike Hebel", "amount": 1.0, "equity": 0.1}}})
	assert_ne(step.id, &"bridge")
	assert_eq(step.investor, "Henrike Hebel")
