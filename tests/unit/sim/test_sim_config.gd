extends GutTest
## Tests für die Spieldaten der Garage (.tres) und ihre Übersetzung in die GameSim-Konfiguration.

const SimFixture := preload("res://tests/unit/sim/sim_fixture.gd")

var site: SiteData
var config: Dictionary


func before_each() -> void:
	site = SimConfig.load_site()
	config = SimConfig.from_site(site, 7)


func test_garage_laedt_mit_katalog_modell_und_kandidaten() -> void:
	assert_not_null(site)
	assert_eq(config.seed, 7)
	assert_eq(site.catalog.size(), 8, "Hardware, Kühlung, Werkzeug und Rack")
	assert_true(config.models.has(&"v0_mini"))
	assert_gt(config.candidates.size(), 0)
	for o: Dictionary in config.catalog:
		assert_gt(float(o.price), 0.0, "%s hat einen Preis" % o.id)
		assert_true(ItemDB.get_item(o.id) != null, "%s ist ein bekannter Gegenstand" % o.id)


## Die Balancing-Tests laufen mit SimFixture. Die echten Daten müssen dieselben Werte haben,
## sonst gilt das Balancing nicht für das Spiel.
func test_daten_entsprechen_den_balancing_werten() -> void:
	var fix := SimFixture.config()
	for id: StringName in fix.hardware:
		var want: Dictionary = fix.hardware[id]
		var have: Dictionary = config.hardware.get(id, {})
		for k: String in want:
			assert_eq(have.get(k), want[k], "%s.%s" % [id, k])
	for id: StringName in fix.models:
		var have_m: Dictionary = config.models.get(id, {})
		for k: String in fix.models[id]:
			assert_eq(have_m.get(k), fix.models[id][k], "Modell %s.%s" % [id, k])
	for n: Dictionary in fix.tech:
		var have_n := _tech(n.id)
		for k: String in n:
			assert_eq(have_n.get(k), n[k], "Forschung %s.%s" % [n.id, k])
	for o: Dictionary in fix.catalog:
		var have := _offer(o.id)
		for k: String in ["price", "kind", "hours", "stock"]:
			assert_eq(have.get(k), o[k], "%s.%s" % [o.id, k])
	var jonas: Dictionary = fix.candidates[0]
	var have_jonas := _candidate(jonas.id)
	for k: String in ["role", "skill", "salary", "motivation", "unlock", "specialty"]:
		assert_eq(have_jonas.get(k), jonas[k], "Jonas.%s" % k)
	for k: String in ["cash", "credit", "start_hour", "circuits", "site_tier"]:
		assert_eq(config[k], fix[k], k)


## Ein voll ausgelasteter Server hält, Server plus Klima auf einem Kreis werfen die Sicherung.
func test_klima_und_server_auf_einem_kreis_werfen_die_sicherung() -> void:
	var gpu: Dictionary = config.hardware[&"gpu_verdia"]
	var server: Dictionary = config.hardware[&"server_racklord_2u"]
	var full := float(server.idle_kw) + float(server.gpu_slots) * float(gpu.max_kw)
	var g := PowerGrid.new(int(config.circuits), float(config.circuit_kw), float(config.site_kw))
	assert_true(g.evaluate({0: full + Cooling.FAN_POWER_KW}, 1.0).is_empty(), "Server mit Ventilator hält")
	assert_eq(g.evaluate({0: full + Cooling.AC_POWER_KW}, 0.05), [0] as Array[int])
	assert_true(g.evaluate({1: Cooling.AC_POWER_KW}, 1.0).is_empty(), "Klima auf eigenem Kreis hält")


func test_sim_startet_aus_den_daten() -> void:
	var sim := GameSim.new(config)
	assert_almost_eq(sim.grid.circuit_kw, 2.3, 0.0001)
	assert_true(sim.order(&"gpu_verdia").ok)
	sim.step(30.0)
	assert_false(sim.take_events().is_empty())


func test_tech_tree_aus_den_daten() -> void:
	var t := TechTree.new(config.tech)
	assert_eq(t.order.size(), 15, "fünf Zweige mit je drei Stufen")
	for b: StringName in TechTree.BRANCHES:
		for tier in [1, 2, 3]:
			assert_true(t.order.any(func(id: StringName) -> bool: return t.nodes[id].branch == b and int(t.nodes[id].tier) == tier),
				"%s Stufe %d" % [b, tier])
	for id: StringName in config.models:
		for r in config.models[id].requires:
			assert_true(t.nodes.has(StringName(r)), "%s braucht bekannte Forschung %s" % [id, r])


func _tech(id: StringName) -> Dictionary:
	for n: Dictionary in config.tech:
		if n.id == id:
			return n
	return {}


func _offer(id: StringName) -> Dictionary:
	for o: Dictionary in config.catalog:
		if o.id == id:
			return o
	return {}


func _candidate(id: StringName) -> Dictionary:
	for c: Dictionary in config.candidates:
		if c.id == id:
			return c
	return {}


func test_gewerbehalle_ist_mietbar_und_stufe_2() -> void:
	assert_eq(config.sites.size(), 2)
	var hall: Dictionary = config.sites[0]
	assert_eq(hall.id, &"hall")
	assert_eq(int(hall.tier), 2)
	assert_eq(hall.unlock, &"seed")
	assert_gt(float(hall.rent_month), 0.0)
	assert_gt(float(hall.site_kw), float(config.site_kw) * 10.0, "Halle hat viel mehr Anschluss")
	var wholesale: Array = config.catalog.filter(func(o: Dictionary) -> bool: return o.get("site", &"") == &"hall")
	assert_gt(wholesale.size(), 0, "Großhandel nur für die Halle")
	var sim := GameSim.new(config)
	assert_eq(sim.sites.order.size(), 3)
	assert_eq(sim.sites.main().id, &"garage")


func test_rechenzentrum_wird_gebaut_und_waechst_am_netz() -> void:
	var dc: Dictionary = config.sites[1]
	assert_eq(dc.id, TurnkeyFloor.DATACENTER)
	assert_eq(int(dc.tier), 3)
	assert_eq(dc.unlock, &"series_a")
	assert_eq(dc.unlock_tech, &"liquid_cooling")
	assert_has(config.tech.map(func(t: Dictionary) -> StringName: return t.id), dc.unlock_tech, "die Forschung gibt es")
	assert_gt(float(dc.build_h), 24.0, "Bau dauert mehrere Spieltage")
	var kw := 0.0
	for step: Dictionary in dc.hookup:
		assert_gt(float(step.kw), kw, "jede Stufe bringt mehr")
		kw = float(step.kw)
	assert_eq(float((dc.hookup as Array)[0].kw), float(dc.site_kw), "Bau und erste Stufe passen zusammen")
	assert_gt(kw, float(dc.feeds) * 125.0, "voll ausgebaut laufen alle Reihen")
