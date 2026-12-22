extends GutTest
## Die Bar in der Welt: ebener Bauplatz an der Birch Road, Eingang und Parkplatz zur Straße, auf der Karte.

var layout: ValleyLayout
var town: TownPlan


func before_all() -> void:
	layout = ValleyLayout.new()
	town = TownPlan.new(layout)


## Punkt der Bar (Ursprung vorn in der Mitte, Eingang nach −Z) auf der Karte; das Haus ist um 90° gedreht.
func _at(x: float, z: float) -> Vector2:
	return Vector2(TownPlan.BAR.x + z, TownPlan.BAR.z - x)


func _house() -> Rect2:
	return Rect2(_at(Bar.HALF, -Bar.DECK.z), Vector2(Bar.DEPTH + Bar.DECK.z, Bar.HALF * 2.0))


func test_grundstueck_ist_eben_und_frei() -> void:
	var h := layout.height(TownPlan.BAR.x, TownPlan.BAR.z)
	var box := _house()
	assert_true(TownPlan.BAR_LOT.encloses(box), "Haus samt Terrasse steht auf seiner Parzelle")
	for x: float in [box.position.x, box.get_center().x, box.end.x]:
		for z: float in [box.position.y, box.get_center().y, box.end.y]:
			assert_almost_eq(layout.height(x, z), h, 0.03, "eben bei (%.1f, %.1f)" % [x, z])
			assert_false(layout.roads.on_road(x, z, 1.0), "nicht auf der Straße")
	for lot in town.lots:
		assert_false(TownPlan.footprint(lot).intersects(box), "%s steht in der Bar" % lot.id)


func test_eingang_zeigt_zur_strasse() -> void:
	var near := layout.roads.nearest(TownPlan.BAR.x, TownPlan.BAR.z)
	var road := layout.roads.point_at(near.road, near.s)
	assert_lt(road.x, _at(0.0, -Bar.DECK.z).x, "Straße liegt vor der Terrasse")
	assert_lt(float(near.dist), 36.0, "und ist nah")
	var yard := _at(0.0, -9.0)
	assert_eq(layout.ground(yard.x, yard.y), ValleyLayout.Ground.PAVED, "befestigter Parkplatz")


func test_steht_auf_der_karte() -> void:
	var p := Places.new(layout, town).get_place(&"bar")
	assert_false(p.is_empty())
	assert_lt((p.pos as Vector2).distance_to(_at(0.0, 0.0)), 12.0, "Ziel fürs Navi liegt vor dem Haus")
