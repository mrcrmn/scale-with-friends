extends GutTest
## Bessere Werkzeuge (Profi, Industrie): Werte steigen, sie wirken überall, wo das Werkzeug zählt,
## und im Shop gibt es sie erst ab ihrem Meilenstein, ohne den ersten Einkauf zu verändern.

const DT := 1.0 / 60.0
const FAMILIES := {
	&"screwdriver": [&"akkuschrauber", &"akkuschrauber_profi", &"akkuschrauber_industrie"],
	&"cutter": [&"cuttermesser", &"cuttermesser_profi", &"cuttermesser_industrie"],
	&"esd_strap": [&"antistatik_armband", &"antistatik_profi"],
}


class FakeBlob:
	extends Node
	var carried: Prop
	var inventory := Inventory.new()
	var focus_point := Vector3.INF


func _tool(id: StringName) -> ToolData:
	return ItemDB.get_item(id) as ToolData


func _with(ids: Array) -> Inventory:
	var inv := Inventory.new()
	for i in ids.size():
		assert_true(inv.add(ItemInstance.new(ItemDB.get_item(ids[i]), i + 1)), "%s passt ins Inventar" % ids[i])
	return inv


func test_stufen_werden_besser_und_teurer() -> void:
	for kind: StringName in FAMILIES:
		var before: ToolData = null
		for id: StringName in FAMILIES[kind]:
			var t := _tool(id)
			assert_not_null(t, "%s in der ItemDB" % id)
			assert_eq(t.tool_kind, kind)
			assert_eq(t.passive, kind == &"esd_strap", "%s" % id)
			assert_true(ResourceLoader.exists("res://assets/ui/icons/%s.svg" % t.icon), "Symbol %s" % t.icon)
			if before:
				assert_eq(int(t.tier), int(before.tier) + 1, "Stufe %s" % id)
				assert_gt(t.speed_factor, before.speed_factor, "schneller: %s" % id)
				assert_gte(t.tolerance_factor, before.tolerance_factor, "verzeihender: %s" % id)
				assert_gt(t.price, before.price, "teurer: %s" % id)
			before = t


func test_modelle_im_budget() -> void:
	for kind: StringName in FAMILIES:
		for id: StringName in FAMILIES[kind]:
			var model: Node3D = autofree(ItemVisual.build(_tool(id)))
			assert_between(_triangles(model), 100, 4400, "Dreiecke %s" % id)
	assert_not_null((autofree(ItemVisual.build(_tool(&"cuttermesser_industrie"))) as Node3D).get_node_or_null("Blade"), "Scheibe zum Drehen")


func test_beste_stufe_gilt_im_minigame() -> void:
	var hw := ItemDB.get_item(&"server_racklord_2u") as HardwareData
	var inv := _with([&"akkuschrauber", &"akkuschrauber_industrie", &"antistatik_armband", &"antistatik_profi"])
	assert_eq(MinigameFactory.server(hw, 1.0, inv, 0, 7).tool.id, &"akkuschrauber_industrie")
	assert_true(MinigameFactory.missing_tools(MinigameFactory.SERVER, inv).is_empty())
	var plain := MinigameFactory.gpu(1.0, _with([&"antistatik_armband"]), 3)
	var pro := MinigameFactory.gpu(1.0, inv, 3)
	assert_true(pro.esd_protected)
	assert_gt(pro.zone_half(), plain.zone_half(), "größere Trefferzone an der Klammer")
	assert_true(MinigameFactory.missing_tools(MinigameFactory.GPU, _with([&"antistatik_profi"])).is_empty())


func test_bessere_werkzeuge_sparen_zeit() -> void:
	var hw := ItemDB.get_item(&"server_racklord_2u") as HardwareData
	var last := INF
	for id: StringName in FAMILIES[&"screwdriver"]:
		var t := _play(func(seed_value: int) -> MinigameLogic: return MinigameFactory.server(hw, 1.0, _with([id]), 0, seed_value))
		assert_lt(t, last, "Server mit %s" % id)
		last = t
	last = INF
	for id: StringName in FAMILIES[&"esd_strap"]:
		var t := _play(func(seed_value: int) -> MinigameLogic: return MinigameFactory.gpu(1.0, _with([id]), seed_value))
		assert_lt(t, last, "GPU mit %s" % id)
		last = t


func test_kiste_und_rack_nehmen_jede_stufe() -> void:
	for id: StringName in FAMILIES[&"cutter"]:
		assert_eq(_with([id]).best_tool(&"cutter", true).id, id, "ausgewählt schneidet %s" % id)
	for id: StringName in FAMILIES[&"screwdriver"]:
		var rack := Rack.new()
		rack.built = false
		add_child_autofree(rack)
		var blob := FakeBlob.new()
		add_child_autofree(blob)
		blob.carried = Prop.create(ItemInstance.new(ItemDB.get_item(&"rack_kit"), 7))
		add_child_autofree(blob.carried)
		blob.inventory = _with([id])
		assert_eq(rack.interaction_prompt(blob), "E: Build the rack", "Rack mit %s" % id)


func test_angebote_erst_ab_meilenstein() -> void:
	var sim := GameSim.new(SimConfig.from_site(SimConfig.load_site(), 7))
	var better := [&"akkuschrauber_profi", &"cuttermesser_profi", &"antistatik_profi", &"akkuschrauber_industrie", &"cuttermesser_industrie"]
	for id: StringName in better:
		assert_true(sim.find_offer(id).is_empty(), "%s am Anfang noch nicht" % id)
	sim.market.released = true
	for id: StringName in better:
		assert_eq(sim.find_offer(id).is_empty(), _tool(id).tier == ToolData.Tier.INDUSTRIE, "nach dem Release: %s" % id)
	var second: StringName = SimConfig.from_site(SimConfig.load_site(), 7).sites[0].id
	assert_true(sim.sites.rent(second))
	for id: StringName in better:
		assert_false(sim.find_offer(id).is_empty(), "mit zweitem Standort: %s" % id)


func test_erster_einkauf_zaehlt_nur_die_grundstufe() -> void:
	var sim := GameSim.new(SimConfig.from_site(SimConfig.load_site(), 7))
	sim.setup = {"tools": 3, "rack": true}
	assert_eq(GoalSteps.next(AppSnapshot.build(sim)).title, "Buy a server")
	sim.market.released = true
	assert_eq(GoalSteps.next(AppSnapshot.build(sim)).title, "Buy a server", "bessere Werkzeuge verschieben das Tutorial nicht")
	for o: Dictionary in AppViews.shop(AppSnapshot.build(sim)):
		if o.id == &"akkuschrauber_profi":
			assert_has(o.specs, "Pro tool")


## Mittlere Dauer über mehrere Durchgänge mit einem geübten Bot
func _play(make: Callable) -> float:
	var total := 0.0
	for seed_value in 12:
		var g: MinigameLogic = make.call(seed_value)
		var t := 0.0
		while not g.is_done() and t < 120.0:
			g.step(DT, g.bot_input(0.9))
			t += DT
		total += t
	return total / 12.0


func _triangles(n: Node) -> int:
	var out := 0
	for m: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false) + ([n] if n is MeshInstance3D else []):
		for i in m.mesh.get_surface_count():
			out += (m.mesh.surface_get_arrays(i)[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
	return out
