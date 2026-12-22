extends GutTest
## Wahrzeichen aus town.glb und Körper aus SolidBuilder: Teile da, Größe plausibel, Budget eingehalten.

## Teil → höchstens so viele Dreiecke
const BUDGET := {
	&"TownHall": 16000, &"Fountain": 1600, &"Pavilion": 2200, &"Lighthouse": 2600, &"LighthouseLamp": 400,
	&"TurbineTower": 1000, &"TurbineRotor": 400, &"CoolingTower": 2800, &"GasStation": 4500, &"RockArch": 3000,
	&"ParkFly": 1500, &"SolarPanel": 300, &"Lantern": 200, &"Bench": 600, &"Telescope": 900, &"Billboard": 700,
}

var _root: Node3D


func before_each() -> void:
	_root = ModelLib.scene(Landmarks.FILE)
	add_child_autofree(_root)


func test_teile_und_dreiecke() -> void:
	var total := 0
	for part: StringName in BUDGET:
		var mi := _root.find_child(part, true, false) as MeshInstance3D
		assert_not_null(mi, "Teil %s" % part)
		if mi == null:
			continue
		var tris := mi.mesh.get_faces().size() / 3
		total += tris
		assert_between(tris, 50, BUDGET[part], "%s" % part)
	assert_lt(total, 36000)


func test_wahrzeichen_sind_weithin_sichtbar() -> void:
	for want: Array in [[&"TownHall", 22.0], [&"Lighthouse", 16.0], [&"TurbineTower", 25.0], [&"CoolingTower", 20.0], [&"RockArch", 12.0]]:
		var mi := _root.find_child(want[0], true, false) as MeshInstance3D
		assert_gt(mi.mesh.get_aabb().end.y, want[1], "Höhe von %s" % want[0])


func test_felsbogen_laesst_den_van_durch() -> void:
	var mi := _root.find_child(&"RockArch", true, false) as MeshInstance3D
	for v in mi.mesh.get_faces():
		assert_false(absf(v.x) < 5.0 and v.y > 0.6 and v.y < 5.0, "Fels in der Fahrbahn bei %s" % v)


func test_jede_wahrzeichen_parzelle_hat_ihr_teil() -> void:
	for kind: StringName in Landmarks.SOLIDS:
		assert_not_null(_root.find_child(Landmarks.SOLIDS[kind][0], true, false), "%s" % kind)


func test_solid_builder() -> void:
	var b := SolidBuilder.new()
	b.box(Vector3(0, 1, 0), Vector3(2, 2, 4), Color.RED)
	b.rod(Vector3.ZERO, Vector3(0, 0, 3), 0.1, Color.BLUE, 6, true)
	var node := b.build("Test")
	add_child_autofree(node)
	var mi := node.get_node("Mesh") as MeshInstance3D
	assert_eq(mi.mesh.get_surface_count(), 1, "alle matten Farben in einer Fläche")
	assert_eq(node.get_node("Kollision").get_child_count(), 2, "Quader und Stab")
	# Normalen des Quaders zeigen nach außen
	var arrays := mi.mesh.surface_get_arrays(0)
	var pts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var red := 0
	var want: Color = Palette.mat(Color.RED).albedo_color
	for i in pts.size():
		# Das Mesh speichert Farben mit 8 Bit je Kanal
		if absf(colors[i].r - want.r) + absf(colors[i].g - want.g) + absf(colors[i].b - want.b) < 0.012:
			red += 1
			assert_gt((pts[i] - Vector3(0, 1, 0)).dot(normals[i]), 0.5)
	assert_eq(red, 36, "Quader: zwölf Dreiecke in seiner Farbe")
	assert_gt(pts.size(), red, "der Stab behält seine eigene")


func test_leuchtende_farben_bleiben_fuer_sich() -> void:
	var b := SolidBuilder.new()
	b.box(Vector3.ZERO, Vector3.ONE, Color.RED)
	b.box(Vector3.UP * 3.0, Vector3.ONE, Color.BLUE)
	var node := b.build("Test", {Color.BLUE: 1.0})
	add_child_autofree(node)
	var mesh := (node.get_node("Mesh") as MeshInstance3D).mesh
	assert_eq(mesh.get_surface_count(), 2)
	var glowing := 0
	for i in 2:
		if (mesh.surface_get_material(i) as StandardMaterial3D).emission_enabled:
			glowing += 1
	assert_eq(glowing, 1)


func test_zusammengelegtes_modell_behaelt_dreiecke_und_groesse() -> void:
	var root := ModelLib.scene(Landmarks.FILE)
	add_child_autofree(root)
	for part: StringName in [&"TownHall", &"Lighthouse", &"Bench"]:
		var mi := root.find_child(part, true, false) as MeshInstance3D
		var mats: Array[Material] = []
		var want := 0
		for i in mi.mesh.get_surface_count():
			mats.append(mi.get_active_material(i))
			want += (mi.mesh.surface_get_arrays(i)[Mesh.ARRAY_INDEX] as PackedInt32Array).size()
		var one := SolidBuilder.merged(mi.mesh, mats)
		var got := 0
		for i in one.get_surface_count():
			got += (one.surface_get_arrays(i)[Mesh.ARRAY_INDEX] as PackedInt32Array).size()
		assert_eq(got, want, "%s: Dreiecke" % part)
		assert_lt(one.get_surface_count(), mi.mesh.get_surface_count(), "%s: weniger Flächen" % part)
		assert_almost_eq(one.get_aabb().size.y, mi.mesh.get_aabb().size.y, 0.05, "%s: Höhe" % part)
