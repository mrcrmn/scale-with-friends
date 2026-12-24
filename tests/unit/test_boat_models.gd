extends GutTest
## Bootsmodelle aus Blender: alle Teile da, Gelenke am richtigen Ort, sparsam in der Ferne, und keine Flächen, die flimmern.

const LIFT := 0.0012
const DIR := "res://assets/models/boats/"
## Teile, die das Spiel bewegt oder beleuchtet
const NEED := {
	"dinghy": ["Hull", "Motor", "Mount", "Prop", "Screen", "LampPort", "LampStarboard", "LampWhite", "Mast", "Lid", "Far"],
	"workboat": ["Hull", "Console", "Glass", "Wheel", "Lever", "Rudder", "Prop", "Radar", "Searchlight", "SearchBulb", "NeedleSpeed", "NeedleRpm", "NeedleFuel", "NeedleRudder", "Screen", "Far"],
	"pedalo": ["Hull", "Crank0", "Crank1", "Paddle", "Rudder", "Tiller", "LampWhite", "Far"],
}


func _tris(mesh: Mesh) -> int:
	return mesh.get_faces().size() / 3


func test_fahrbare_boote_sind_vollstaendig() -> void:
	for file: String in NEED:
		var m := BoatModel.new(file + ".glb")
		for part: String in NEED[file]:
			assert_not_null(m.part(StringName(part)), "%s: %s" % [file, part])
		var far := _tris(m.part(&"Far").mesh)
		assert_lt(far, 700, "%s: Fernfassung" % file)
		assert_lt(far * 15, _tris(m.part(&"Hull").mesh), "%s: Fernfassung spart wirklich" % file)
		m.free()


func test_schraube_sitzt_wo_die_physik_schiebt() -> void:
	for file: String in ["dinghy", "workboat"]:
		var tune: BoatTuning = load("res://data/boats/%s.tres" % file)
		var m := BoatModel.new(file + ".glb")
		add_child_autofree(m)
		var at := m.part(&"Prop").global_position
		assert_lt(at.distance_to(tune.prop), 0.35, "%s: %s statt %s" % [file, at, tune.prop])


func test_sitze_liegen_ueber_dem_rumpf_und_im_boot() -> void:
	for file: String in NEED:
		var tune: BoatTuning = load("res://data/boats/%s.tres" % file)
		var m := BoatModel.new(file + ".glb")
		var box := m.part(&"Hull").mesh.get_aabb()
		for s in tune.seats:
			assert_true(box.grow(0.05).has_point(Vector3(s.x, box.get_center().y, s.z)), "%s: Sitz %s" % [file, s])
			assert_gt(s.y, 0.05, "%s: über der Wasserlinie" % file)
		assert_true(box.has_point(tune.hold.get_center()) or tune.hold.get_center().y < box.end.y + 0.5, file)
		m.free()


func test_verkehrsboote_haben_ihre_teile() -> void:
	for id: StringName in FleetPlan.KINDS:
		var k: Dictionary = FleetPlan.KINDS[id]
		var m := BoatModel.new(k.get("file", FleetPlan.FILE), k.part, PackedStringArray(k.get("more", [])))
		assert_false(m.parts.is_empty(), id)
		for part: String in k.get("more", []):
			assert_not_null(m.part(StringName(part)), "%s: %s" % [id, part])
		assert_not_null(m.part(&"Hull" if k.part == "" else &"Body"), "%s: Rumpf" % id)
		if id != &"board":
			assert_not_null(m.part(&"Far"), "%s: Fernfassung" % id)
		m.free()


func test_kollision_passt_zum_modell() -> void:
	for id: StringName in FleetPlan.KINDS.keys() + [&"houseboat"]:
		var k := FleetPlan.kind_of(id)
		var m := BoatModel.new(k.get("file", FleetPlan.FILE), k.part, PackedStringArray(k.get("more", [])))
		var box := m.part(&"Hull" if k.part == "" else &"Body").mesh.get_aabb().grow(0.12)
		for b: Array in k.boxes:
			var solid := AABB((b[0] as Vector3) - (b[1] as Vector3) * 0.5, b[1])
			assert_lt(solid.end.x, box.end.x + 0.05, "%s: Kasten breiter als der Rumpf" % id)
			assert_lt(solid.end.z, box.end.z + 0.05, "%s: Kasten länger als der Rumpf" % id)
			assert_gt(solid.position.z, box.position.z - 0.05, "%s: Kasten länger als der Rumpf" % id)
		m.free()


func test_nichts_flimmert() -> void:
	var bad := PackedStringArray()
	for file: String in ["dinghy", "workboat", "pedalo", "fleet", "docks"]:
		var root := (load(DIR + file + ".glb") as PackedScene).instantiate() as Node3D
		for mi: MeshInstance3D in ModelLib.meshes(root):
			var alone := Node3D.new()
			var copy := MeshInstance3D.new()
			copy.name = mi.name
			copy.mesh = mi.mesh
			alone.add_child(copy)
			var hits := FaceOverlap.find(alone, LIFT)
			for pair: String in hits:
				if float(hits[pair].area) > 0.00025:                 # darunter: Nähte zwischen zwei Stoffbahnen
					bad.append("%s/%s: %s (%.5f m² bei %s, Richtung %s)" % [file, mi.name, pair, hits[pair].area, hits[pair].at, hits[pair].n])
			alone.free()
		root.free()
	assert_eq("\n".join(bad), "")


func test_abziehbilder_gibt_es() -> void:
	for id: String in ["boat_algae", "boat_coffee", "boat_gull", "boat_prints", "boat_puddle", "boat_rust", "boat_scrape", "boat_sticker_anchor", "boat_sticker_cloud", "boat_sticker_duck", "boat_sticker_heart"]:
		assert_true(ResourceLoader.exists("res://assets/decals/%s.svg" % id), id)
