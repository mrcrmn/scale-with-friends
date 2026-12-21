extends GutTest
## Modelle für draußen: nature.glb und street.glb laden, alle Teile sind da und sparsam.

## Teil → höchstens so viele Dreiecke
const NATURE := {
	"tree_round": 900, "tree_round_b": 900, "tree_round_c": 900, "tree_pine": 700, "tree_pine_b": 700,
	"bush": 400, "bush_b": 400, "rock": 250, "rock_b": 250, "cactus": 700, "cactus_b": 700,
	"grass_tuft": 60, "flower": 60, "mushroom": 80, "reed": 200, "stump": 200,
}
const STREET := {
	"lamp": 1200, "mailbox": 1200, "bin": 1200, "litter": 1200, "hydrant": 1200, "bench": 1200, "planter": 1200,
	"fence": 400, "fence_post": 120, "hedge": 300, "path_slab": 80, "manhole": 200,
	"guardrail": 200, "guardrail_end": 100, "guardrail_start": 100, "delineator": 80,
	"sign_post": 300, "sign_joint": 60, "sign_clamp": 120, "sign_yield": 300,
	"blade_mid": 60, "blade_end": 260, "finger_mid": 60, "finger_tip": 360, "finger_tail": 260,
	"note": 120, "yard_sign": 250, "protest_sign": 300, "banner": 600, "thermos": 400,
}


func _check(file: String, budget: Dictionary) -> void:
	var root := (load("res://assets/models/" + file) as PackedScene).instantiate()
	var found := {}
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		found[String(mi.name)] = mi.mesh
	root.free()
	assert_eq(found.size(), budget.size(), "Anzahl der Teile in %s" % file)
	for piece: String in budget:
		if not found.has(piece):
			fail_test("%s fehlt in %s" % [piece, file])
			continue
		var mesh: Mesh = found[piece]
		assert_lt(mesh.get_faces().size() / 3, int(budget[piece]) + 1, "%s bleibt im Rahmen" % piece)
		assert_eq(mesh.get_surface_count(), 1, "%s braucht nur einen Draw Call" % piece)
		var arrays := mesh.surface_get_arrays(0)
		assert_not_null(arrays[Mesh.ARRAY_COLOR], "%s hat Schattierung je Ecke" % piece)
		for uv: Vector2 in arrays[Mesh.ARRAY_TEX_UV]:
			if int(uv.x * 16.0) >= Instances.FIXED.size():
				fail_test("%s: unbekannte Farbnummer" % piece)
				break


func test_natur() -> void:
	_check("nature.glb", NATURE)


func test_strasse() -> void:
	_check("street.glb", STREET)


func test_teile_stehen_auf_dem_boden() -> void:
	for piece: StringName in [&"tree_round", &"tree_pine", &"cactus", &"lamp", &"mailbox", &"bin", &"hydrant", &"bench"]:
		var box := Kit.mesh(piece).get_aabb()
		assert_between(box.position.y, -0.6, 0.05, "%s beginnt am Boden" % piece)
	# Kollision und Bild passen zusammen: Größen wie im alten Bausatz
	assert_between(Kit.mesh(&"tree_round").get_aabb().end.y, 4.6, 6.2)
	assert_between(Kit.mesh(&"tree_pine").get_aabb().end.y, 5.8, 7.2)
	assert_between(Kit.mesh(&"cactus").get_aabb().end.y, 2.7, 3.5)


## Die Farbnummern stehen im UV der Modelle; Blender und Spiel brauchen dieselbe Reihenfolge.
func test_farbnummern_wie_in_blender() -> void:
	var source := FileAccess.get_file_as_string("res://tools/blender/swf_lib.py")
	var from := source.find("PACKED = (") + 10
	var names := source.substr(from, source.find(")", from) - from).replace("\"", "").replace("\n", "").replace(" ", "").split(",", false)
	assert_eq(Array(names), Array(Instances.FIXED))
