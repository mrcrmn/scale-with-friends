extends GutTest
## Anlegestellen: Boote schwimmen an ihrem Platz, Stege stehen nicht ineinander, alles ist zu Fuß und mit dem Van
## erreichbar, und aus dem Wasser kommt man überall wieder heraus.

var valley := ValleyLayout.new()
var docks: Array[Dictionary]


func before_all() -> void:
	docks = HarborPlan.docks(valley.height)


func test_drei_anlegestellen_mit_allem_was_dazugehoert() -> void:
	assert_eq(docks.map(func(d: Dictionary) -> StringName: return d.id), [&"marina", &"lake_pier", &"landing"])
	for d in docks:
		var models: Array = d.parts.map(func(p: Dictionary) -> StringName: return p.model)
		assert_has(models, &"RingPost", "%s: Rettungsring" % d.id)
		assert_gt(d.lamps.size(), 1, "%s: Licht" % d.id)
		assert_has(models, &"Ladder", "%s: Leiter" % d.id)
		assert_lt(HarborPlan.DECK - ValleyLayout.WATER_LEVEL, BlobSwim.LIFT, "auf den Steg zieht man sich auch ohne Leiter")
		assert_gt(d.texts.size(), 1, "%s: Schilder" % d.id)
		assert_gt(d.wear.size(), 3, "%s: Spuren" % d.id)
		assert_gt(d.solids.size(), 3, "%s: Kollision" % d.id)
		for p: Dictionary in d.parts:
			assert_true(ModelShelf.has(p.file, p.model), "%s/%s" % [p.file, p.model])


func test_an_der_hohen_kaimauer_haengen_leitern() -> void:
	assert_gt(HarborPlan.QUAY - ValleyLayout.WATER_LEVEL, BlobSwim.LIFT, "sonst brauchte es keine")
	assert_gt(docks[0].ladders.size(), 5)
	for l: Array in docks[0].ladders:
		assert_lt((l[0] as Vector3).y, ValleyLayout.WATER_LEVEL)
		assert_almost_eq((l[1] as Vector3).y, HarborPlan.QUAY, 0.01)
		assert_true(HarborPlan.floats_at(valley, l[0]), "Fuß im Wasser: %s" % l[0])


func test_boote_schwimmen_an_ihrem_platz() -> void:
	for b in HarborPlan.berths():
		var tune: BoatTuning = load("res://data/boats/%s.tres" % b.boat)
		for z: float in [-0.5, 0.0, 0.5]:
			for x: float in [-0.5, 0.5]:
				var p: Vector3 = b.xf * Vector3(x * tune.beam, 0, z * tune.length)
				assert_gt(ValleyLayout.WATER_LEVEL - valley.height(p.x, p.z), -tune.keel_y + 0.15, "%s liegt auf" % b.title)
		assert_true(HarborPlan.floats_at(valley, b.xf.origin), b.title)
		assert_has(docks.map(func(d: Dictionary) -> StringName: return d.id), b.dock, "%s gehört zu einem Steg" % b.title)
		for t: Vector3 in b.ties:
			assert_lt(t.distance_to(b.xf.origin), tune.length * 0.5 + 2.5, "%s: Leine zu lang" % b.title)


func test_nichts_liegt_ineinander() -> void:
	var boxes: Array = []
	for b in HarborPlan.berths():
		var tune: BoatTuning = load("res://data/boats/%s.tres" % b.boat)
		boxes.append([b.title, _corners(b.xf, tune.beam * 0.5 + maxf(tune.tube_width * 0.5, 0.0), tune.length * 0.5)])
	for m in FleetPlan.moored():
		var k := FleetPlan.kind_of(m.kind)
		boxes.append([m.title, _corners(m.xf, k.beam * 0.5, k.length * 0.5)])
	for i in boxes.size():
		for j in range(i + 1, boxes.size()):
			assert_true(Geometry2D.intersect_polygons(boxes[i][1], boxes[j][1]).is_empty(), "%s liegt in %s" % [boxes[i][0], boxes[j][0]])
	for d in docks:
		for s: Array in d.solids:
			var top: float = (s[0] as Transform3D).origin.y + s[1].y * 0.5
			if top < ValleyLayout.WATER_LEVEL - 0.5:
				continue
			var flat := _corners(s[0], s[1].x * 0.5, s[1].z * 0.5)
			for b: Array in boxes:
				for piece: PackedVector2Array in Geometry2D.intersect_polygons(flat, b[1]):
					assert_lt(_area(piece), 0.12, "%s liegt in %s (%s)" % [b[0], d.id, s[0].origin])


static func _corners(xf: Transform3D, x: float, z: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for c: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		var p := xf * Vector3(c.x * x, 0, c.y * z)
		out.append(Vector2(p.x, p.z))
	return out


static func _area(poly: PackedVector2Array) -> float:
	var sum := 0.0
	for i in poly.size():
		sum += poly[i].cross(poly[(i + 1) % poly.size()])
	return absf(sum) * 0.5


func test_anfahrt_liegt_an_einer_strasse() -> void:
	var town := TownPlan.new(valley)
	var places := Places.new(valley, town)
	for d in docks:
		var p := places.get_place(d.id)
		assert_eq(p.pos, d.pin, d.id)
		assert_eq(p.icon, "boat")
		var near := INF
		for ri in valley.roads.roads.size():
			near = minf(near, valley.roads.nearest_on(ri, d.pin).dist)
		assert_lt(near, 30.0 if d.id == &"marina" else 60.0, "%s: mit dem Van bis fast ans Boot" % d.id)


func test_flaechen_bleiben_frei_und_ausser_reichweite_der_anderen_plaetze() -> void:
	for r in HarborPlan.LAND:
		assert_false(r.intersects(TownPlan.JUMP), "Sprungschneise")
		assert_false(r.intersects(Rect2(TownPlan.ARCHERY.x - 17.0, TownPlan.ARCHERY.z - 24.0, 52.0, 48.0)), "Bogenplatz")
	var nature := NaturePlan.new(valley, TownPlan.new(valley))
	var inside := 0
	for t in nature.items:
		for r in HarborPlan.LAND:
			inside += int(r.has_point(Vector2(t.pos.x, t.pos.z)))
	assert_eq(inside, 0, "keine Bäume auf dem Steg")


func test_fundkiste_steht_auf_dem_kai() -> void:
	var p := HarborPlan.lost_spot().origin
	assert_almost_eq(valley.height(p.x, p.z), HarborPlan.YARD, 0.15)
	assert_true(HarborPlan.LAND[0].has_point(Vector2(p.x, p.z)))
