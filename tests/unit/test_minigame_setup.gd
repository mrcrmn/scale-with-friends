extends GutTest
## Aufbau der Minigames aus Inventar und Hardware sowie Umrechnung der Eingaben.

var inv: Inventory


func before_each() -> void:
	inv = Inventory.new()


func _give(id: StringName, uid: int) -> void:
	assert_true(inv.add(ItemInstance.new(ItemDB.get_item(id), uid)))


func test_server_minigame_uebernimmt_gewicht_und_schrauben() -> void:
	var hw := ItemDB.get_item(&"server_racklord_2u") as HardwareData
	_give(&"akkuschrauber", 1)
	var g := MinigameFactory.server(hw, 1.0, inv, 0, 7)
	assert_eq(g.weight_kg, hw.weight_kg)
	assert_eq(g.screw_count, hw.screw_count)
	assert_not_null(g.tool, "Akkuschrauber aus dem Inventar wird benutzt")


func test_server_ohne_akkuschrauber_bleibt_unverschraubt() -> void:
	var hw := ItemDB.get_item(&"server_racklord_2u") as HardwareData
	assert_eq(MinigameFactory.missing_tools(MinigameFactory.SERVER, inv), PackedStringArray(["Cordless drill"]))
	var g := MinigameFactory.server(hw, 1.0, inv, 0, 7)
	assert_null(g.tool)
	for i in 4000:
		g.step(1.0 / 120.0, g.bot_input(1.0))
		if g.is_done():
			break
	assert_true(g.is_done())
	assert_has(g.result().notes, "Not screwed in without a drill")


func test_helfer_machen_schwere_server_ruhiger() -> void:
	var hw := ItemDB.get_item(&"server_racklord_2u") as HardwareData
	var allein := MinigameFactory.server(hw, 1.0, inv, 0, 1)
	var zu_zweit := MinigameFactory.server(hw, 1.0, inv, 1, 1)
	assert_lt(zu_zweit.drift_strength(), allein.drift_strength())


func test_gpu_armband_wirkt_aus_dem_rucksack() -> void:
	assert_false(MinigameFactory.gpu(1.0, inv, 3).esd_protected)
	_give(&"antistatik_armband", 2)
	assert_true(MinigameFactory.gpu(1.0, inv, 3).esd_protected)
	assert_true(MinigameFactory.missing_tools(MinigameFactory.GPU, inv).is_empty())


func test_eingabe_maus_wird_zu_korrektur() -> void:
	var m := MinigameInput.new()
	var dt := 1.0 / 120.0
	var d := {}
	# Maus gleichmäßig nach oben und rechts bewegen
	for i in 60:
		m.add_mouse(Vector2(4.0, -4.0))
		d = m.take(dt)
	var move: Vector2 = d.move
	assert_gt(move.x, 0.5, "rechts")
	assert_gt(move.y, 0.5, "Maus hoch hebt an")
	assert_lte(move.x, 1.0)
	# Maus steht: Korrektur klingt ab
	for i in 60:
		d = m.take(dt)
	assert_lt((d.move as Vector2).length(), 0.05)


func test_eingabe_druck_nur_einmal() -> void:
	var m := MinigameInput.new()
	m.press()
	m.rotate(-1)
	m.held = true
	var d := m.take(0.01)
	assert_true(d.press)
	assert_eq(d.rotate, -1)
	assert_eq(d.push, 1.0)
	d = m.take(0.01)
	assert_false(d.press)
	assert_eq(d.rotate, 0)
