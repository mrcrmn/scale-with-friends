extends GutTest
## Wiese: Gras, Blumen und Pilze je Feld, überall gleich und nur auf freiem Boden.

var layout: ValleyLayout
var meadow: MeadowPlan
var ground: GroundPlan


func before_all() -> void:
	layout = ValleyLayout.new()
	var town := TownPlan.new(layout)
	ground = GroundPlan.new(town)
	meadow = MeadowPlan.new(NaturePlan.new(layout, town), ground)


func test_feld_ist_unabhaengig_von_der_reihenfolge() -> void:
	var cell := Vector2i(3, -4)
	var first := meadow.items(cell)
	meadow.items(Vector2i(9, 9))
	assert_eq(meadow.items(cell), first, "Host und Gast sehen dieselbe Wiese")


func test_alles_steht_auf_freiem_boden() -> void:
	var kinds := {}
	for cx in range(-6, 7):
		for cz in range(-3, 4):
			var cell := Vector2i(cx, cz)
			for it in meadow.items(cell):
				var p: Vector3 = it.pos
				kinds[it.piece] = true
				assert_false(layout.roads.on_road(p.x, p.z), "%s bei %s auf der Straße" % [it.piece, p])
				assert_almost_eq(p.y, layout.height(p.x, p.z), 0.5, "%s bei %s schwebt" % [it.piece, p])
				assert_true(ground.ways.at(Vector2(p.x, p.z), -0.3).is_empty(), "%s bei %s wächst auf einem Weg" % [it.piece, p])
	assert_true(kinds.has(&"grass_tuft") and kinds.has(&"flower"), "Gras und Blumen kommen vor")


## Beete, Teiche und Hecken melden ihre Fläche bei der Natur an; Häuser und Mauern kennt die Wiese selbst.
func test_nichts_waechst_durch_haeuser_beete_und_hecken() -> void:
	var town := TownPlan.new(layout)
	var nature := NaturePlan.new(layout, town)
	var street := StreetPlan.new(town)
	var spots := DecorSpots.new(town, nature, street)
	GardenPlan.new(spots).publish()
	CityPlan.new(spots)
	var plan := MeadowPlan.new(nature, street.ground)
	var before := 0
	var after := 0
	for cx in range(-3, 4):
		for cz in range(-3, 4):
			before += meadow.items(Vector2i(cx, cz)).size()
			for it in plan.items(Vector2i(cx, cz)):
				after += 1
				var p := Vector2(it.pos.x, it.pos.z)
				assert_false(nature.is_covered(p), "%s in Beet oder Hecke bei %s" % [it.piece, p])
				assert_false(nature.near_lot(p.x, p.y, 0.05) and not TownPlan.RESERVED[0].has_point(p), "%s im Haus bei %s" % [it.piece, p])
				assert_false(GroundPlan.GARAGE.has_point(p) or GroundPlan.HOME.has_point(p), "%s in der Garage bei %s" % [it.piece, p])
	assert_lt(after, before)
	assert_gt(after, before * 0.8, "die Wiese bleibt dicht")


func test_gras_haengt_ueber_die_kanten() -> void:
	var at_way := 0
	for cell: Vector2i in meadow._fringe:
		for p: Vector2 in meadow._fringe[cell]:
			assert_eq(MeadowPlan.cell_of(p.x, p.y), cell)
			if not ground.ways.at(p, 0.2).is_empty():
				at_way += 1
	assert_gt(at_way, 60, "auch an Auffahrten und Wegen")


func test_nicht_zu_viel_je_feld() -> void:
	for cx in range(-20, 20, 5):
		for cz in range(-20, 20, 5):
			assert_lt(meadow.items(Vector2i(cx, cz)).size(), MeadowPlan.TRIES * 5)
