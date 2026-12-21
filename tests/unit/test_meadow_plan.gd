extends GutTest
## Wiese: Gras, Blumen und Pilze je Feld, überall gleich und nur auf freiem Boden.

var layout: ValleyLayout
var meadow: MeadowPlan


func before_all() -> void:
	layout = ValleyLayout.new()
	meadow = MeadowPlan.new(NaturePlan.new(layout, TownPlan.new(layout)))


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
				assert_false(Rect2(-2.3, 4.2, 4.6, 11.0).grow(-0.6).has_point(Vector2(p.x, p.z)), "Einfahrt bleibt frei")
	assert_true(kinds.has(&"grass_tuft") and kinds.has(&"flower"), "Gras und Blumen kommen vor")


func test_nicht_zu_viel_je_feld() -> void:
	for cx in range(-20, 20, 5):
		for cz in range(-20, 20, 5):
			assert_lt(meadow.items(Vector2i(cx, cz)).size(), MeadowPlan.TRIES * 5)
