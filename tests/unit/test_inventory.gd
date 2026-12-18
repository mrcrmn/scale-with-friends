extends GutTest

var inv: Inventory
var _uid := 0


func before_each() -> void:
	inv = Inventory.new()
	_uid = 0


func _item(id: StringName) -> ItemInstance:
	_uid += 1
	return ItemInstance.new(ItemDB.get_item(id), _uid)


func _tool(kind: StringName, tier: int) -> ItemInstance:
	var t := ToolData.new()
	t.id = StringName("test_%s_%d" % [kind, tier])
	t.category = ItemData.Category.TOOL
	t.tool_kind = kind
	t.tier = tier
	_uid += 1
	return ItemInstance.new(t, _uid)


func test_daten_werden_geladen() -> void:
	assert_not_null(ItemDB.get_item(&"akkuschrauber"))
	assert_not_null(ItemDB.get_item(&"cuttermesser"))
	assert_not_null(ItemDB.get_item(&"antistatik_armband"))
	assert_not_null(ItemDB.get_item(&"server_racklord_2u"))
	assert_not_null(ItemDB.get_item(&"gpu_verdia"))
	assert_true(ItemDB.get_item(&"akkuschrauber") is ToolData)
	assert_true(ItemDB.get_item(&"kiste_server") is CrateData)


func test_hotbar_hat_sechs_plaetze() -> void:
	assert_eq(inv.hotbar.size(), 6)
	for i in 6:
		assert_true(inv.add(_tool(&"screwdriver", 0)))
	assert_eq(inv.count(), 6)
	assert_false(inv.add(_tool(&"cutter", 0)), "Werkzeug passt nicht in den Rucksack")


func test_kleinteile_landen_im_rucksack_wenn_hotbar_voll() -> void:
	for i in 6:
		inv.add(_tool(&"screwdriver", 0))
	assert_true(inv.add(_item(&"gpu_verdia")))
	assert_eq(inv.backpack.size(), 1)
	assert_almost_eq(inv.backpack_weight(), 1.8, 0.001)


func test_rucksack_begrenzt_nach_gewicht() -> void:
	for i in 6:
		inv.add(_tool(&"screwdriver", 0))
	var added := 0
	for i in 10:
		if inv.add(_item(&"gpu_verdia")):
			added += 1
	assert_eq(added, 3, "6 kg / 1,8 kg = 3 GPUs")
	assert_false(inv.can_add(ItemDB.get_item(&"gpu_verdia")))


func test_grosse_objekte_nicht_ins_inventar() -> void:
	assert_false(inv.add(_item(&"server_racklord_2u")))
	assert_false(inv.can_add(ItemDB.get_item(&"kiste_server")))
	assert_eq(inv.count(), 0)


func test_haende_nur_ein_objekt() -> void:
	assert_true(inv.hold(_item(&"server_racklord_2u")))
	assert_true(inv.hands_full())
	assert_false(inv.hold(_item(&"kiste_server")))
	var it := inv.release()
	assert_eq(it.data.id, &"server_racklord_2u")
	assert_false(inv.hands_full())


func test_auswahl_mit_umlauf() -> void:
	inv.select(0)
	inv.select_next(-1)
	assert_eq(inv.selected, 5)
	inv.select_next(1)
	assert_eq(inv.selected, 0)
	inv.select(99)
	assert_eq(inv.selected, 5)


func test_ausgewaehltes_item() -> void:
	inv.add(_item(&"cuttermesser"))
	inv.add(_item(&"akkuschrauber"))
	inv.select(1)
	assert_eq(inv.selected_item().data.id, &"akkuschrauber")
	inv.select(2)
	assert_null(inv.selected_item())


func test_bestes_werkzeug_nach_stufe() -> void:
	inv.add(_tool(&"screwdriver", ToolData.Tier.BAUMARKT))
	inv.add(_tool(&"screwdriver", ToolData.Tier.INDUSTRIE))
	inv.add(_tool(&"screwdriver", ToolData.Tier.PROFI))
	assert_eq(inv.best_tool(&"screwdriver").tier, ToolData.Tier.INDUSTRIE)
	assert_null(inv.best_tool(&"cutter"))
	assert_true(inv.has_tool(&"screwdriver"))


func test_werkzeug_muss_ausgewaehlt_sein() -> void:
	inv.add(_item(&"cuttermesser"))
	inv.add(_item(&"akkuschrauber"))
	inv.select(0)
	assert_null(inv.best_tool(&"screwdriver", true))
	inv.select(1)
	assert_not_null(inv.best_tool(&"screwdriver", true))


func test_entfernen_und_doppelte_uid() -> void:
	var gpu := _item(&"gpu_verdia")
	assert_true(inv.add(gpu))
	assert_false(inv.add(gpu), "gleiche uid nicht doppelt")
	assert_eq(inv.find_hardware(&"gpu").uid, gpu.uid)
	assert_eq(inv.remove_uid(gpu.uid), gpu)
	assert_null(inv.find_uid(gpu.uid))
	assert_null(inv.remove_uid(12345))


func test_signal_bei_aenderung() -> void:
	watch_signals(inv)
	inv.add(_item(&"cuttermesser"))
	assert_signal_emitted(inv, "changed")


func test_tauschen() -> void:
	var a := _item(&"cuttermesser")
	inv.add(a)
	inv.swap(0, 3)
	assert_null(inv.hotbar[0])
	assert_eq(inv.hotbar[3], a)


func test_item_instanz_serialisierung() -> void:
	var it := _item(&"gpu_verdia")
	it.condition = 0.7
	var copy := ItemInstance.from_dict(it.to_dict())
	assert_eq(copy.data, it.data)
	assert_eq(copy.uid, it.uid)
	assert_almost_eq(copy.condition, 0.7, 0.0001)
	assert_null(ItemInstance.from_dict({"id": &"gibt_es_nicht"}))


func test_ausgebauter_server_behaelt_seine_gpus() -> void:
	var it := _item(&"server_racklord_2u")
	it.extra = {"gpus": [{"uid": 77, "hw": &"gpu_verdia", "quality": 0.8, "damaged": false}]}
	var copy := ItemInstance.from_dict(it.to_dict())
	assert_eq(copy.gpus().size(), 1)
	assert_eq(int(copy.gpus()[0].uid), 77)
	# Ohne Zusatzdaten bleibt das Paket schlank
	assert_false(_item(&"gpu_verdia").to_dict().has("extra"))
