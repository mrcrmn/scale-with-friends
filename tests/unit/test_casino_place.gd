extends GutTest
## Das Casino in der Welt: ebener Bauplatz neben dem Rathaus, Eingang zur Straße, auf der Karte.

var layout: ValleyLayout
var town: TownPlan


func before_all() -> void:
	layout = ValleyLayout.new()
	town = TownPlan.new(layout)


func _corner(x: float, z: float) -> Vector2:
	return Vector2(TownPlan.CASINO.x + x, TownPlan.CASINO.z + z)


func test_grundstueck_ist_eben_und_frei() -> void:
	var h := layout.height(TownPlan.CASINO.x, TownPlan.CASINO.z)
	var box := Rect2(_corner(-Casino.SIZE.x * 0.5, Casino.FRONT), Casino.SIZE)
	for x: float in [box.position.x, box.get_center().x, box.end.x]:
		for z: float in [box.position.y, box.get_center().y, box.end.y]:
			assert_almost_eq(layout.height(x, z), h, 0.03, "eben bei (%.1f, %.1f)" % [x, z])
			assert_false(layout.roads.on_road(x, z, 1.0), "nicht auf der Straße")
	for lot in town.lots:
		assert_false(TownPlan.footprint(lot).intersects(box), "%s steht im Casino" % lot.id)


func test_eingang_zeigt_zur_strasse() -> void:
	var near := layout.roads.nearest(TownPlan.CASINO.x, TownPlan.CASINO.z)
	var road := layout.roads.point_at(near.road, near.s)
	assert_lt(road.y, TownPlan.CASINO.z + Casino.FRONT, "Straße liegt vor dem Eingang")
	assert_lt(float(near.dist), 16.0, "und ist nah")
	assert_eq(layout.ground(_corner(0.0, -4.0).x, _corner(0.0, -4.0).y), ValleyLayout.Ground.PAVED, "gepflasterter Vorplatz")


func test_steht_auf_der_karte() -> void:
	var p := Places.new(layout, town).get_place(&"casino")
	assert_false(p.is_empty())
	assert_eq(p.pos, _corner(0.0, 0.0))
