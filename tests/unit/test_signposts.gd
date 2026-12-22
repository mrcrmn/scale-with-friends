extends GutTest
## Orte, Wegweiser und Kartenbild von Valley County.

var layout: ValleyLayout
var town: TownPlan
var places: Places
var posts: Signposts


func before_all() -> void:
	layout = ValleyLayout.new()
	town = TownPlan.new(layout)
	places = Places.new(layout, town)
	posts = Signposts.new(layout.roads, places.signed())


func test_orte_vorhanden() -> void:
	for id: StringName in [&"garage", &"shop", &"hall", &"cafe", &"diner", &"old_town", &"lighthouse", &"dam", &"hafen", &"industrie", &"lake"]:
		assert_false(places.get_place(id).is_empty(), "Ort %s" % id)
	assert_eq(places.get_place(&"shop").name, "Blitzbyte")


func test_jedes_ziel_ist_erreichbar() -> void:
	for p in places.signed():
		if p.id != &"garage":
			assert_lt(posts.road_distance(&"garage", p.id), 4000.0, "Garage → %s" % p.name)


func test_jede_kreuzung_zeigt_ziele() -> void:
	var shown := {}
	for ji in layout.roads.junctions.size():
		var ex := posts.exits(ji)
		assert_gt(ex.size(), 1, "Kreuzung %d hat mehrere Ausfahrten" % ji)
		for e in ex:
			for t: Dictionary in e.targets:
				shown[t.id] = true
				assert_gte(float(t.dist), Signposts.MIN_DIST)
	for p in places.signed():
		assert_true(shown.has(p.id), "%s steht auf mindestens einem Wegweiser" % p.name)


func test_ziel_nur_in_einer_richtung() -> void:
	for ji in layout.roads.junctions.size():
		var seen := {}
		for e in posts.exits(ji):
			for t: Dictionary in e.targets:
				assert_false(seen.has(t.id), "%s doppelt an Kreuzung %d" % [t.name, ji])
				seen[t.id] = true


func test_hafen_ueber_lakeshore() -> void:
	# An der Kreuzung Main Street / Lakeshore Road zeigt die Lakeshore Road zum Hafen
	var lake := layout.roads.road_index(&"lakeshore")
	var found := false
	for ji in layout.roads.junctions.size():
		for e in posts.exits(ji):
			if e.road == lake:
				for t: Dictionary in e.targets:
					found = found or t.id == &"hafen"
	assert_true(found)


func test_kartenbild() -> void:
	var img := MapPainter.paint(layout, town, 64)
	assert_eq(img.get_width(), 64)
	# See in Wasserfarbe, Wüste sandig, Ecke im Randgebirge nicht Wasser
	var lake := MapPainter.to_uv(ValleyLayout.LAKE.center) * 64.0
	var c := img.get_pixelv(Vector2i(lake))
	assert_gt(c.b, c.r, "See ist blau")
	var desert := MapPainter.to_uv(layout.flat(&"wueste").center) * 64.0
	var d := img.get_pixelv(Vector2i(desert))
	assert_gt(d.r, d.b, "Wüste ist sandig")
	assert_almost_eq(MapPainter.from_uv(MapPainter.to_uv(Vector2(123, -45))), Vector2(123, -45), Vector2(0.01, 0.01))
