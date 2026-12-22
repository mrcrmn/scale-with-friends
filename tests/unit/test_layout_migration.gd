extends GutTest
## Alte Spielstände auf der Karte mit Höhen: nichts landet unter dem Gelände oder im Wasser.

var layout: ValleyLayout
var town: TownPlan


func before_all() -> void:
	layout = ValleyLayout.new()
	town = TownPlan.new(layout)


func _at(x: float, y: float, z: float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, 0.4), Vector3(x, y, z))


func test_garage_haendler_und_halle_bleiben() -> void:
	var move := LayoutMigration.new(layout, town, 2)
	for xf: Transform3D in [_at(-3.08, 1.0, -1.2), _at(0.6, 0.2, 6.2), _at(TownPlan.HALL.x + 2.0, 0.6, TownPlan.HALL.z),
			_at(TownPlan.SHOP.x, 0.3, TownPlan.SHOP.z + 3.0)]:
		assert_eq(move.prop_place(xf), xf)


func test_aktueller_stand_bleibt_unveraendert() -> void:
	var under := _at(0, -5, 215)
	var van := _at(30, 0.4, 150)
	var move := LayoutMigration.new(layout, town, TownPlan.LAYOUT_VERSION, van)
	assert_eq(move.prop_place(under), under)
	assert_eq(move.van_place(), van)


func test_nichts_bleibt_unter_dem_gelaende() -> void:
	# Alte Karte: überall ungefähr Höhe 0 bis 8
	var move := LayoutMigration.new(layout, town, 2)
	for x in range(-600, 601, 75):
		for z in range(-600, 601, 75):
			var out := move.prop_place(_at(x, 0.4, z)).origin
			var ground := move._floor(Vector2(out.x, out.z))
			assert_gte(out.y, ground, "unter dem Boden bei %s" % out)
			assert_lt(out.y, ground + LayoutMigration.FLOAT_MAX + 0.01, "schwebt bei %s" % out)
			if is_nan(layout.roads.road_height(out.x, out.z)):
				assert_false(layout.is_wet(out.x, out.z), "im Wasser bei %s" % out)


func test_van_steht_frei_und_aufrecht() -> void:
	for x in range(-600, 601, 100):
		for z in range(-600, 601, 100):
			var van := LayoutMigration.new(layout, town, 2, _at(x, 0.5, z)).van_place()
			var p := Vector2(van.origin.x, van.origin.z)
			assert_almost_eq(van.basis.y.y, 1.0, 0.001)
			for lot in town.lots:
				if lot.kind not in TownPlan.LOOSE:
					assert_false(TownPlan.footprint(lot).has_point(p), "Van in %s" % lot.id)
			assert_gt(van.origin.y, move_floor(p) + 0.1)


func move_floor(p: Vector2) -> float:
	return LayoutMigration.new(layout, town, 2)._floor(p)


func test_ladung_faehrt_mit() -> void:
	# Der Van stand auf der Wiese, auf der heute die Altstadt steht
	var van := _at(2, 0.4, 239)
	var move := LayoutMigration.new(layout, town, 2, van)
	assert_ne(move.van_place().origin, van.origin, "der alte Platz ist bebaut")
	var crate := van * Transform3D(Basis(), Vector3(0.2, 0.8, 1.2))
	var moved := move.prop_place(crate)
	var lp := move.van_place().affine_inverse() * moved.origin
	assert_almost_eq(lp.distance_to(Vector3(0.2, 0.8, 1.2)), 0.0, 0.001, "liegt noch an derselben Stelle im Laderaum")


func test_erste_version_zieht_weiter_um() -> void:
	var move := LayoutMigration.new(layout, town, 1)
	var out := move.prop_place(_at(TownPlan.OLD_HALL.x + 2.0, 0.5, TownPlan.OLD_HALL.z))
	assert_almost_eq(out.origin.distance_to(TownPlan.HALL + Vector3(2, 0.5, 0)), 0.0, 0.001)
