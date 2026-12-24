extends GutTest
## Modelle für Technik und Gegenstände: jede Datei lädt, die Teile sind da, die Maße passen zu den
## Daten und Kollisionen, und die Dreiecke bleiben im Budget.

const BUDGET := {
	&"akkuschrauber": 3000, &"cuttermesser": 3000, &"antistatik_armband": 3000, &"server_racklord_2u": 6000, &"gpu_verdia": 4000,
	&"kiste_server": 1500, &"karton_gpu": 1500, &"karton_fan": 1500, &"karton_ac": 1500, &"rack_kit": 1500, &"paket": 1500,
	&"fan_frostbyte": 5200, &"ac_split": 5000,
}


func test_jeder_gegenstand_hat_ein_modell_im_mass() -> void:
	for data: ItemData in ItemDB.all():
		if data is HardwareData and data.hardware_kind == TurnkeyFloor.KIND:
			continue   # fertige Racks trägt niemand, ihre Modelle prüft test_ai_rack_models.gd
		assert_true(ModelShelf.has(ItemVisual.file_of(data.id), data.id), "Modell für %s" % data.id)
		var visual: Node3D = autofree(ItemVisual.build(data))
		assert_eq(String(visual.name), "Visual")
		var box := _bounds(visual)
		for axis in 3:
			assert_lte(box.end[axis], data.size[axis] * 0.5 + 0.001, "%s ragt nicht heraus" % data.id)
			assert_gte(box.position[axis], data.size[axis] * -0.5 - 0.001, "%s ragt nicht heraus" % data.id)
			assert_gt(box.size[axis], data.size[axis] * 0.75, "%s füllt sein Maß aus" % data.id)


func test_dreiecke_im_budget() -> void:
	for id: StringName in BUDGET:
		var model: Node3D = autofree(ModelShelf.take(ItemVisual.FILE, id))
		assert_not_null(model, "Modell %s" % id)
		assert_between(_triangles(model), 100, BUDGET[id], "Dreiecke %s" % id)
	var rack: Node3D = autofree(ModelShelf.take(Rack.MODELS, &"RackFrame"))
	assert_between(_triangles(rack), 100, 8000, "Dreiecke Rack")
	var box: BreakerBox = autofree(BreakerBox.new())
	add_child(box)
	assert_between(_triangles(box), 100, 3000, "Dreiecke Sicherungskasten")


func test_bewegliche_teile_und_kabel() -> void:
	var fan: Node3D = autofree(ItemVisual.build(ItemDB.get_item(&"fan_frostbyte")))
	assert_not_null(fan.get_node_or_null("Head/Blades"), "Rotor zum Drehen")
	var ac: Node3D = autofree(ItemVisual.build(ItemDB.get_item(&"ac_split")))
	assert_not_null(ac.get_node_or_null("Led"), "Leuchte am Klimagerät")
	assert_ne(ItemVisual.cord(fan), Vector3.ZERO, "Kabelausgang am Ventilator")
	assert_ne(ItemVisual.cord(ac), Vector3.ZERO, "Kabelausgang am Klimagerät")


func test_rack_passt_zu_kollision_und_einheiten() -> void:
	var frame: Node3D = autofree(ModelShelf.take(Rack.MODELS, &"RackFrame"))
	var box := _bounds(frame)
	assert_almost_eq(box.size.x, Rack.WIDTH, 0.004)
	assert_almost_eq(box.size.z, Rack.DEPTH, 0.008)
	assert_between(box.end.y, Rack.HEIGHT - 0.002, Rack.HEIGHT + 0.006)
	assert_almost_eq(box.position.y, 0.0, 0.002)
	for part: StringName in [&"StatusLed", &"GpuLed", &"RackSpot"]:
		assert_true(ModelShelf.has(Rack.MODELS, part), "Teil %s" % part)


func test_strom_teile() -> void:
	for part: StringName in [&"PowerStrip", &"StripLed", &"Plug", &"WallSocket", &"BreakerField", &"BreakerLever", &"BreakerLed",
			&"BreakerEndLeft", &"BreakerEndRight", &"BreakerTrim"]:
		assert_true(ModelShelf.has(PowerStripVisual.MODELS, part), "Teil %s" % part)
	var field: Node3D = autofree(ModelShelf.take(BreakerBox.MODELS, &"BreakerField"))
	assert_almost_eq(_bounds(field).size.x, BreakerBox.PITCH, 0.0005, "Felder schließen nahtlos an")


func test_leiste_hat_fuer_jedes_geraet_einen_platz() -> void:
	var room := Node3D.new()
	add_child_autofree(room)
	var led := PowerStripVisual.build(room, Vector3(3, 0.03, 1), 2, PI * 0.5)
	var strip := PowerStripVisual.at(get_tree(), Vector3(3, 0.03, 1))
	assert_not_null(strip)
	assert_eq(led, strip.led)
	assert_null(PowerStripVisual.at(get_tree(), Vector3(3, 0.03, 2)))
	var seen := {}
	for i in PowerStripVisual.SOCKETS.size():
		var plug := strip.plug_at(i, Vector3(5, 0, 1))
		seen[plug.origin.snapped(Vector3.ONE * 0.001)] = true
		assert_gt(plug.basis.z.dot(Vector3.RIGHT), 0.99, "Kabel geht zum Gerät hin ab")
	assert_eq(seen.size(), PowerStripVisual.SOCKETS.size())


func _bounds(root: Node3D) -> AABB:
	var out := AABB()
	var first := true
	for mi in ModelLib.meshes(root):
		var xf := Transform3D()
		var n: Node = mi
		while n != root:
			xf = (n as Node3D).transform * xf
			n = n.get_parent()
		var box := xf * mi.get_aabb()
		out = box if first else out.merge(box)
		first = false
	return out


func _triangles(root: Node) -> int:
	var sum := 0
	for mi: MeshInstance3D in ([root] if root is MeshInstance3D else []) + root.find_children("*", "MeshInstance3D", true, false):
		if mi.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
			continue                 # Schattennetz (ShadeNet), zeigt keine Kamera
		@warning_ignore("integer_division")
		sum += mi.mesh.get_faces().size() / 3
	return sum
