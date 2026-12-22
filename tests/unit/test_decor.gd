extends GutTest
## Deko: Platzsuche hält Straßen, Wasser und Gebäude frei, gleiche Modelle werden gebündelt gezeichnet.

var town: TownPlan
var spots: DecorSpots


func before_all() -> void:
	town = TownPlan.new(ValleyLayout.new())


func before_each() -> void:
	spots = DecorSpots.new(town)


func test_strasse_und_gebaeude_sind_nicht_frei() -> void:
	var road := town.layout.roads.point_at(0, 100.0)
	assert_false(spots.is_free(road, 0.5), "auf der Fahrbahn")
	assert_false(spots.is_free(Vector2(town.lots[0].pos), 0.5), "auf einer Parzelle")
	assert_false(spots.is_free(Vector2(TownPlan.HALL.x, TownPlan.HALL.z), 0.5), "in der Halle")
	assert_false(spots.is_free(ValleyLayout.LAKE.center, 0.5), "im See")


func test_belegte_plaetze_bleiben_belegt() -> void:
	var p := _free_place()
	assert_true(spots.take(p, 1.0))
	assert_false(spots.take(p + Vector2(1.5, 0), 1.0), "überschneidet sich")
	assert_false(spots.is_taken(p + Vector2(2.1, 0), 1.0), "daneben ist Platz")


func test_boden_liegt_auf_dem_gelaende() -> void:
	var p := _free_place()
	assert_almost_eq(spots.ground(p).origin.y, town.layout.height(p.x, p.y), 0.001)


func test_gleiche_modelle_teilen_sich_einen_zeichenaufruf() -> void:
	var set := DecorSet.new()
	add_child_autofree(set)
	set.file = ItemVisual.FILE
	for i in 5:
		set.put(&"paket", Transform3D(Basis(), Vector3(i * 2.0, 0, 0)), Vector3.ONE * 0.4, Palette.CARDBOARD)
	set.commit()
	var drawn := set.find_children("*", "MultiMeshInstance3D", true, false)
	assert_eq(drawn.size(), 1)
	assert_eq((drawn[0] as MultiMeshInstance3D).multimesh.instance_count, 5)
	assert_eq(set.find_children("*", "StaticBody3D", true, false).size(), 1, "ein Körper je Kachel")
	assert_eq(set.find_children("*", "CollisionShape3D", true, false).size(), 5)


func _free_place() -> Vector2:
	for x in range(-400, 400, 7):
		if spots.is_free(Vector2(x, 60.0), 4.0):
			return Vector2(x, 60.0)
	fail_test("kein freier Platz gefunden")
	return Vector2.ZERO


func test_low_in_kennt_buesche_und_kleine_deko() -> void:
	var valley := ValleyLayout.new()
	var plan := TownPlan.new(valley)
	var wild := NaturePlan.new(valley, plan)
	var free := DecorSpots.new(plan, wild)
	var bush: Dictionary = wild.items.filter(func(it: Dictionary) -> bool: return it.kind == &"bush")[0]
	var at := Vector2(bush.pos.x, bush.pos.z)
	var hits := func() -> Array: return free.low_in(Rect2(at - Vector2.ONE, Vector2.ONE * 2.0)).filter(func(s: Vector3) -> bool: return Vector2(s.x, s.y).is_equal_approx(at))
	assert_eq(hits.call().size(), 1, "der Busch")
	free.claim(at, 0.3)
	assert_eq(hits.call().size(), 1, "belegt heißt nur, dass dort nichts Neues hinkommt")
	free.mark_low(Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(at.x, 3, at.y)), Rect2(-1.5, -0.25, 3.0, 0.5))
	var row := free.low_in(Rect2(at - Vector2.ONE * 2.0, Vector2.ONE * 4.0)).slice(0, 6)
	assert_eq(row.size(), 6, "ein Beet wird zu einer Reihe Kreise")
	for s: Vector3 in row:
		assert_almost_eq(s.x, at.x, 0.01, "gedreht läuft es nach z")
		assert_almost_eq(s.z, 0.3, 0.001)
	assert_almost_eq(absf(row[0].y - row[5].y), 2.5, 0.01)
	assert_eq(free.low_in(Rect2(at + Vector2(50000, 0), Vector2.ONE)).size(), 0)
