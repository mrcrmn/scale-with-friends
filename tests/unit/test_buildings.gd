extends GutTest
## Tests für die Gebäude- und Einrichtungsmodelle: Dateien laden, Teile sind da, Dreiecke im Rahmen,
## Maße passen zu den Kollisionen, und die Module des Bausatzes stoßen ohne Naht aneinander.

const MODELS := {
	"garage.glb": [["Outside", "GarageRoof", "Room", "Lamps", "Pane", "House", "HouseRoof"], 25000],
	"interior.glb": [["Workbench", "Pegboard", "Shelf", "WallDeco", "Rug", "Pizza"], 30000],
	"whiteboard.glb": [["BoardWall", "BoardRoll", "stift_schwarz", "stift_blau", "stift_rot", "stift_gruen", "schwamm"], 26000],
	"door.glb": [["GarageSection", "GarageGlazed", "GarageBottom", "GarageTrack", "HallSection", "HallGlazed", "HallBottom", "HallTrack", "Switch"], 15000],
	"laptop.glb": [["Base", "Lid"], 4000],
	"mirror.glb": [["Mirror"], 2500],
	"roof_sign.glb": [["RoofSign"], 1500],
	"hall.glb": [["Shell", "Roof", "Panes", "Room", "Steel", "Lamps", "Fittings", "ToLet"], 25000],
	"shop.glb": [["Shell", "Roof", "Sign", "Panes", "Glow"], 30000],
	"store_kit.glb": [["Track", "LeafL", "LeafR", "LeafGlass", "Gate", "GateLamp", "Soon"], 25000],
	"store_blitzbyte.glb": [["Room", "Inside", "Lamps"], 130000],
	"store_racklord.glb": [["Room", "Inside", "Lamps", "Hat", "Apron", "Shell", "Roof", "Sign", "Panes", "Glow"], 100000],
	"store_bliss.glb": [["Room", "Inside", "Lamps", "Hat", "Apron", "Shell", "Roof", "Sign", "Panes", "Glow"], 120000],
	"store_frostbyte.glb": [["Room", "Inside", "Lamps", "Hat", "Apron", "Shell", "Roof", "Sign", "Panes", "Glow"], 150000],
	"house42.glb": [["Shell", "Sashes", "Glass", "DoorFront", "DoorRoom", "DoorDoris", "Plug", "Hall", "Living", "Kitchen", "Bath", "Guest", "Kids", "Switches"], 160000],
}
## Teile des Bausatzes, die Scenery benutzt, mit ihrem Dreiecksbudget
const KIT := {
	&"wall": 600, &"wall_window": 1500, &"wall_shutter": 1500, &"wall_office": 1500, &"wall_door": 1500, &"wall_shop": 1500,
	&"plinth": 600, &"corner": 600, &"roof_gable": 600, &"roof_verge": 600, &"gable_end": 600, &"downpipe": 600,
	&"downpipe_ext": 600, &"downpipe_foot": 600, &"chimney": 600, &"awning": 600, &"parapet": 600, &"parapet_corner": 600,
	&"roof_unit": 600, &"signboard": 1500, &"table_set": 1500, &"mooring": 600, &"hall_wall": 600, &"hall_window": 600,
	&"hall_door": 1500, &"container": 1500, &"crane": 6000, &"transformer": 6000, &"pylon": 6000, &"fence": 600,
	&"water_tower": 6000, &"smokestack": 6000, &"wall_double": 1500, &"wall_small": 1500, &"wall_tall": 1500, &"wall_door_porch": 1500,
	&"gable_square": 600, &"dormer": 600, &"dormer_roof": 600,
}
## Module, die im 3-m-Raster nebeneinander stehen
const ROWS: Array[StringName] = [&"wall", &"wall_window", &"wall_shutter", &"wall_office", &"wall_door", &"wall_shop",
	&"wall_double", &"wall_small", &"wall_tall", &"wall_door_porch", &"plinth", &"roof_gable", &"parapet", &"hall_wall", &"hall_window"]


static func _triangles(mesh: Mesh) -> int:
	var n := 0
	for i in mesh.get_surface_count():
		n += (mesh as ArrayMesh).surface_get_array_index_len(i) / 3
	return n


func test_models_have_their_parts_and_stay_in_budget() -> void:
	for file: String in MODELS:
		var root := ModelLib.scene(file)
		assert_not_null(root, file)
		if root == null:
			continue
		var total := 0
		for mi in ModelLib.meshes(root):
			total += _triangles(mi.mesh)
		for part: String in MODELS[file][0]:
			assert_not_null(root.find_child(part, true, false), "%s: %s fehlt" % [file, part])
		assert_lte(total, MODELS[file][1], "%s: zu viele Dreiecke" % file)
		root.free()


## Unbekannte Namen würden still weiß; deshalb muss ModelLib jeden Namen aus Blender kennen.
func test_every_material_name_is_known() -> void:
	var known := FileAccess.get_file_as_string("res://core/model_lib.gd")
	for file: String in MODELS:
		var packed := load(ModelLib.DIR + file) as PackedScene
		var root := packed.instantiate()
		for mi in ModelLib.meshes(root):
			for i in mi.mesh.get_surface_count():
				var key := mi.mesh.surface_get_material(i).resource_name.trim_prefix("swf_")
				assert_true(known.contains("\"%s\":" % key), "%s/%s: Material %s" % [file, mi.name, key])
		root.free()


func test_kit_has_every_piece_in_budget() -> void:
	for piece: StringName in KIT:
		var mesh := Kit.mesh(piece)
		assert_not_null(mesh, "Bauteil fehlt: %s" % piece)
		if mesh:
			assert_lte(_triangles(mesh), KIT[piece], "%s: zu viele Dreiecke" % piece)


## Naht zwischen zwei Modulen: durchlaufende Flächen reichen knapp über das Raster, am Stoß liegt
## keine Stirnfläche, und die Normalen kippen dort nicht zur Seite (sonst Haarlinien im Licht).
func test_modules_meet_without_a_seam() -> void:
	var edge := TownPlan.MODULE * 0.5
	for piece in ROWS:
		var mesh := Kit.mesh(piece)
		var reach := Vector2.ZERO
		var tilted := 0
		for i in mesh.get_surface_count():
			var arrays := mesh.surface_get_arrays(i)
			var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
			for k in points.size():
				reach = Vector2(minf(reach.x, points[k].x), maxf(reach.y, points[k].x))
				if absf(points[k].x) > edge + 0.0005 and absf(normals[k].x) > 0.02:
					tilted += 1
		assert_between(reach.y - edge, 0.0005, 0.01, "%s reicht rechts nicht bis zum Nachbarn" % piece)
		assert_between(-reach.x - edge, 0.0005, 0.01, "%s reicht links nicht bis zum Nachbarn" % piece)
		assert_eq(tilted, 0, "%s: Stirnfläche oder schiefe Normalen am Stoß" % piece)


## Kulissen sind innen hohl: Ohne Laibung sieht man neben Fenster und Tür durch das Haus hindurch.
func test_openings_have_a_reveal_facing_inwards() -> void:
	for piece: StringName in [&"wall_window", &"wall_shutter", &"wall_office", &"wall_door", &"wall_shop", &"wall_double", &"wall_small", &"wall_tall", &"wall_door_porch"]:
		var mesh := Kit.mesh(piece)
		var sides := Vector2i.ZERO
		for i in mesh.get_surface_count():
			if mesh.surface_get_material(i) != Kit.material("kit_wall"):
				continue
			var arrays := mesh.surface_get_arrays(i)
			for k in (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size():
				var v: Vector3 = arrays[Mesh.ARRAY_VERTEX][k]
				var n: Vector3 = arrays[Mesh.ARRAY_NORMAL][k]
				if v.z < -0.05 and absf(n.x) > 0.9:
					sides.x += 1 if v.x < 0.0 and n.x > 0.0 else 0
					sides.y += 1 if v.x > 0.0 and n.x < 0.0 else 0
		assert_gt(mini(sides.x, sides.y), 0, "%s: Laibung fehlt oder zeigt nach außen" % piece)


func test_door_opening_and_floor_match_the_garage() -> void:
	var root := ModelLib.scene("garage.glb")
	var room := root.find_child("Room", true, false) as MeshInstance3D
	var box := room.mesh.get_aabb()
	assert_lt(box.end.y, Garage.INNER.y + 0.05)
	assert_lt(box.position.y + box.size.y, 2.9)
	var floor_top := 0.0
	for i in room.mesh.get_surface_count():
		if room.mesh.surface_get_material(i).resource_name == "swf_floor":
			for v: Vector3 in room.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]:
				floor_top = maxf(floor_top, v.y)
	assert_almost_eq(floor_top, 0.01, 0.002, "Bodenhöhe wie bisher")
	root.free()


## Der Bildschirm ist ein eigenes Rechteck; der Deckel darf nirgends davor stehen.
func test_laptop_lid_leaves_the_screen_free() -> void:
	var root := ModelLib.scene("laptop.glb")
	var lid := root.find_child("Lid", true, false) as MeshInstance3D
	var half := Laptop.SCREEN * 0.5
	for i in lid.mesh.get_surface_count():
		for v: Vector3 in lid.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]:
			var inside := absf(v.x) < half.x - 0.001 and absf(v.y - 0.13) < half.y - 0.001
			assert_false(inside and v.z > 0.0004, "Deckel ragt vor das Bild")
	root.free()
