extends GutTest
## Was jemand in der rechten Hand hält, sehen alle: Übertragung als [id, Züge] und Anzeige am Blob.

var sync: Node


func before_each() -> void:
	sync = autofree(load("res://world/world_sync.gd").new(null))


func _item(id: StringName) -> ItemInstance:
	return ItemInstance.new(ItemDB.get_item(id))


func test_jeder_kleine_gegenstand_kommt_an() -> void:
	for d: ItemData in ItemDB.all():
		var state: Array = sync.held_state(ItemInstance.new(d))
		var shown: ItemInstance = sync.held_item(state)
		if d.is_small():
			assert_same(shown.data, d, d.id)
			assert_eq(sync.held_state(shown), state, "%s: hin und zurück gleich" % d.id)
		else:
			assert_null(shown, "%s trägt man in beiden Händen" % d.id)


func test_fuellstand_der_flasche_kommt_mit() -> void:
	var bottle := _item(&"lachgas")
	bottle.extra.puffs = 1
	var state: Array = sync.held_state(bottle)
	assert_eq(state, [&"lachgas", 1])
	assert_eq((bottle.data as BoostData).puffs_left(sync.held_item(state)), 1)


func test_schlucke_im_glas_kommen_mit() -> void:
	var beer := _item(&"beer")
	beer.extra.sips = 2
	var state: Array = sync.held_state(beer)
	assert_eq(state, [&"beer", 2])
	assert_eq((beer.data as DrinkData).sips_left(sync.held_item(state)), 2)


func test_leere_hand_und_unbekannte_id() -> void:
	assert_eq(sync.held_state(null), [&"", -1])
	assert_null(sync.held_item([&"", -1]))
	assert_null(sync.held_item([&"gibt_es_nicht", -1]), "ältere Version kennt den Gegenstand nicht")


func test_mitspieler_zeigt_den_gemeldeten_gegenstand() -> void:
	var b := Blob.new()
	b.peer_id = 7
	b.visual = BlobVisual.new(Color.CORAL, null)
	add_child_autofree(b.visual)
	sync._show_held(b)
	assert_null(b.visual.held())
	sync.held[7] = [&"akkuschrauber", -1]     # aus dem Snapshot oder per Meldung
	sync._show_held(b)
	assert_eq(b.visual.held().data.id, &"akkuschrauber")
	assert_not_null(b.visual.model.arms[1].item)
	var drill := b.visual.held()
	sync._show_held(b)
	assert_same(b.visual.held(), drill, "ohne Wechsel nichts neu bauen")
	sync.held[7] = [&"", -1]
	sync._show_held(b)
	assert_null(b.visual.held())
	assert_null(b.visual.model.arms[1].item)
	b.free()


func test_eigener_blob_wirft_nur_den_schatten_des_gegenstands() -> void:
	var v := BlobVisual.new(Color.CORAL, null)
	add_child_autofree(v)
	v.set_first_person(true)
	v.hold_item(_item(&"akkuschrauber"))
	for mi in ModelLib.meshes(v.model.arms[1].item):
		assert_eq(mi.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY)
	v.set_first_person(false)
	for mi in ModelLib.meshes(v.model.arms[1].item):
		assert_ne(mi.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY, "im Spiegel sichtbar")
