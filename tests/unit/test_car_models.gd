extends GutTest
## Fahrzeugmodelle aus Blender: Baukasten, Verkehrsmodell und Dreiecke im Rahmen.

const NEAR_MIN := 25000        ## Nahmodell mit vier Rädern
const NEAR_MAX := 60000
const FAR_MAX := 3000
const MODULAR_MAX := 81000     ## Baukasten, etwa wie der Van
const COMMON: Array[StringName] = [&"Frame", &"Floor", &"Body", &"Windscreen", &"WheelFL", &"WheelFR", &"WheelRL", &"WheelRR"]
const DRIVEN: Array[StringName] = [&"Engine", &"Dashboard", &"SteeringWheel"]      ## alles außer dem Robotaxi
const OWN := {
	&"compact": [&"DoorL", &"DoorR", &"Hood"],
	&"sedan": [&"DoorL", &"DoorR", &"Hood", &"TaxiSign"],
	&"suv": [&"DoorL", &"DoorR", &"Hood", &"Luggage"],
	&"roadster": [&"DoorL", &"DoorR", &"Hood"],
	&"pickup": [&"SeatBench", &"DoorL", &"DoorR", &"Hood", &"Bed", &"BedFloor", &"BedGate", &"Cargo"],
	&"truck": [&"DoorL", &"DoorR", &"Box", &"BoxFloor", &"BoxDoorL", &"BoxDoorR"],
	&"bus": [&"DoorFront", &"DoorMidA", &"DoorMidB"],
	&"wagon": [&"DoorL", &"DoorR", &"Hood", &"Tailgate", &"RoofBox"],
	&"camper": [&"DoorL", &"DoorR"],
	&"postvan": [&"DoorL", &"DoorR", &"DoorSlide", &"DoorBackL", &"DoorBackR", &"Parcels"],
	&"finback": [&"DoorL", &"DoorR", &"Hood", &"Trunk"],
	&"robotaxi": [&"Battery", &"Console", &"Sensors", &"Whiskers"],
	&"garbage": [&"DoorL", &"DoorR", &"Hopper", &"Scoop", &"BinLift", &"Teddy"],
	&"tow": [&"DoorL", &"DoorR", &"Hood", &"Mast", &"Boom", &"Hook", &"WheelLift"],
}


func _model(i: int) -> CarModel:
	var m := CarModel.new(CarLooks.car(i), CarLooks.look(i, 3))
	add_child_autofree(m)
	return m


static func _tris(mesh: Mesh) -> int:
	return mesh.get_faces().size() / 3


func test_bauteile_sind_einzeln_da() -> void:
	for i in CarLooks.cars().size():
		var m := _model(i)
		var id := CarLooks.car(i).id
		var none: Array[StringName] = []
		for p: StringName in COMMON + OWN[id] + (none if CarLooks.car(i).driverless else DRIVEN):
			assert_has(m.parts, p, "%s: Bauteil %s" % [id, p])
		assert_gte(m.parts.size(), 45, "%s: Zahl der Bauteile" % id)
		var tris := 0
		for p: StringName in m.parts:
			tris += _tris(m.part(p).mesh)
		assert_between(tris, NEAR_MIN, MODULAR_MAX, "%s: Dreiecke im Baukasten" % id)


func test_explosionsansicht_und_zurueck() -> void:
	for i in CarLooks.cars().size():
		var m := _model(i)
		var shut := {}
		for p: StringName in m.parts:
			shut[p] = m.part(p).position
		m.explosion = 1.0
		for p: StringName in m.parts:
			var way: Vector3 = m.part(p).position - shut[p]
			assert_almost_eq(way.distance_to(m.explode_vector(p)), 0.0, 0.002, "%s: %s am Ziel" % [m.data.id, p])
		m.explosion = 0.0
		for p: StringName in m.parts:
			assert_almost_eq(m.part(p).position.distance_to(shut[p]), 0.0, 0.001, "%s: %s zurück" % [m.data.id, p])


func test_klappen_drehen_sich_am_gelenk() -> void:
	for e: Array in [[4, &"BedGate"], [5, &"BoxDoorL"], [5, &"BoxDoorR"], [0, &"DoorL"], [6, &"DoorFront"]]:
		var m := _model(e[0])
		var part: StringName = e[1]
		assert_has(m.hinged(), part, "%s: %s hat ein Gelenk" % [m.data.id, part])
		var before := m.part(part).transform
		m.open_part(part, 1.0)
		assert_eq(m.part(part).position, before.origin, "%s: das Gelenk bleibt am Platz" % part)
		assert_false(m.part(part).basis.is_equal_approx(before.basis), "%s dreht sich" % part)


func test_verkehrsmodell_im_dreiecksrahmen() -> void:
	for i in CarLooks.cars().size():
		var c := CarLooks.car(i)
		var most := 0
		for r in c.rims:
			most = maxi(most, _tris(TrafficVisual.wheel(r)))
		var near := _tris(TrafficVisual.mesh(c, "Near")) + most * 4
		var far := _tris(TrafficVisual.mesh(c, "Far"))
		gut.p("%s: nah %d, fern %d Dreiecke" % [c.id, near, far])
		assert_between(near, NEAR_MIN, NEAR_MAX, "%s nah" % c.id)
		assert_between(far, 300, FAR_MAX, "%s fern" % c.id)


## Ausmaße ohne das Zubehör, das nicht jedes Auto trägt.
static func _hull(mesh: Mesh) -> AABB:
	var box := AABB(Vector3.ZERO, Vector3.ZERO)
	for s in mesh.get_surface_count():
		var a := mesh.surface_get_arrays(s)
		var at: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
		for k in at.size():
			if uv[k].y < 0.5:
				box = box.expand(at[k])
	return box


func test_zubehoer_steht_wie_im_modell() -> void:
	for i in CarLooks.cars().size():
		var c := CarLooks.car(i)
		var root := (load(ModelLib.DIR + c.file("_lod")) as PackedScene).instantiate()
		var near := root.find_child("Near", true, false)
		var names := String((near.get_meta("extras") as Dictionary).accessories).split(",", false)
		assert_eq(Array(names), c.extras.keys().map(func(k: StringName) -> String: return k), "%s: ein Bit je Teil, in dieser Reihenfolge" % c.id)
		assert_lte(c.extras.size(), 8, "%s: mehr Zonen gibt es nicht" % c.id)
		root.free()
		var m := _model(i)
		for part: StringName in c.extras:
			assert_eq(m.part(part).visible, CarLooks.look(i, 3).wears(c, part), "%s: %s nur, wenn ausgewürfelt" % [c.id, part])


func test_farbplaetze_wie_in_blender() -> void:
	var py := FileAccess.get_file_as_string("res://tools/blender/car_kit.py")
	var list := py.substr(py.find("SLOTS = [") + 9)
	list = list.substr(0, list.find("]"))
	var names := Array(list.split(",")).map(func(s: String) -> String: return s.strip_edges().trim_prefix("\"").trim_suffix("\""))
	assert_eq(names, CarPaint.SLOTS.map(func(s: StringName) -> String: return s))


func test_masse_passen_zum_modell() -> void:
	for i in CarLooks.cars().size():
		var c := CarLooks.car(i)
		var box := _hull(TrafficVisual.mesh(c, "Near"))
		assert_almost_eq(box.position.z, c.span.x, 0.12, "%s: Bug" % c.id)
		assert_almost_eq(box.end.z, c.span.y, 0.12, "%s: Heck" % c.id)
		assert_false(c.seats.is_empty(), "%s: Sitze" % c.id)
		var at := _model(i).part(&"WheelFR").position
		assert_almost_eq(at.distance_to(Vector3(c.wheel_x, c.wheel_radius, c.front_z)), 0.0, 0.03, "%s: Vorderrad" % c.id)


func test_pickup_und_transporter_haben_laderaum() -> void:
	for i: int in [4, 5]:
		var c := CarLooks.car(i)
		assert_gt(c.cargo.get_volume(), 0.5, "%s: Laderaum" % c.id)
		assert_gte(c.seats.size(), 2, "%s: Fahrer und Beifahrer" % c.id)
