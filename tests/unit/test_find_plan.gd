extends GutTest
## Schatzsuche: Es gibt zu jedem Fund mehrere freie, ebene, erreichbare Stellen, der Seed des Spielstands wählt
## aus, und alles zusammen bleibt unter der Obergrenze.

var town: TownPlan
var spots: DecorSpots
var plan: FindPlan
var places: Places


func before_all() -> void:
	town = TownPlan.new(ValleyLayout.new())
	spots = DecorSpots.new(town, NaturePlan.new(town.layout, town))
	var t := Time.get_ticks_msec()
	plan = FindPlan.new(spots)
	gut.p("Suche: %d ms" % (Time.get_ticks_msec() - t))
	places = Places.new(town.layout, town)


func test_mehrere_stellen_je_fund() -> void:
	for id: StringName in FindPlan.FINDS:
		assert_gte((plan.choices[id] as Array).size(), 3, "%s: genug Auswahl" % id)
		for p: Vector2 in plan.choices[id]:
			var k: Dictionary = FindPlan.FINDS[id]
			assert_true(spots.is_free(p, k.radius), "%s bei %s ist frei" % [id, p])
			var road := town.layout.roads.nearest(p.x, p.y)
			assert_between(road.dist, float(k.road.x), float(k.road.y), "%s: in Reichweite einer Straße" % id)
			assert_gt(town.layout.height(p.x, p.y), ValleyLayout.WATER_LEVEL + 0.2, "%s: trocken" % id)
			gut.p("%s %s: %s (%.0f m zur Garage)" % [id, p, FindPlan.where(id, p, places), p.distance_to(Places.GARAGE)])


func test_rack_steht_in_der_wueste() -> void:
	for p: Vector2 in plan.choices[&"rack"]:
		assert_gt(town.layout.desert_weight(p.x, p.y), 0.5)


func test_seed_bestimmt_die_stellen() -> void:
	var a := plan.pick(7)
	assert_eq(a.size(), FindPlan.FINDS.size(), "jeder Fund hat eine Stelle")
	assert_eq(a, plan.pick(7), "gleicher Spielstand, gleiche Stellen")
	assert_eq(FindPlan.new(spots).pick(7), a, "auch nach dem Neuladen")
	var seen := {}
	for s in 40:
		var list := plan.pick(s)
		for i in list.size():
			seen.get_or_add(list[i].id, {})[list[i].pos] = true
			for j in i:
				assert_gt(Vector2(list[i].pos).distance_to(list[j].pos), FindPlan.APART, "Funde liegen auseinander")
	for id: StringName in seen:
		assert_gte((seen[id] as Dictionary).size(), 3, "%s wechselt je Spielstand" % id)


func test_ort_in_worten() -> void:
	var p := Vector2(places.get_place(&"old_town").pos) + Vector2(0, -30)
	assert_eq(FindPlan.where(&"tree", p, places), "north of Old Town")
	assert_eq(FindPlan.where(&"rack", p, places), "in the desert")
	for id: StringName in FindPlan.FINDS:
		assert_between(FindPlan.hints(id).size(), 2, 4, "%s: zwei bis vier Sätze" % id)
		for i in 4:
			var line := FindPlan.hint(id, "north of Old Town", i)
			assert_false(line.contains("%"), line)
			assert_gt(line.length(), 10)


## Gebraucht, Einsteigerklasse und zusammen höchstens zwei neue Starterkarten.
func test_obergrenze() -> void:
	var ce := 0.0
	var value := 0.0
	var starter: HardwareData = ItemDB.get_item(&"gpu_verdia")
	for id: StringName in FindPlan.FINDS:
		var k: Dictionary = FindPlan.FINDS[id]
		var card: HardwareData = ItemDB.get_item(k.item)
		assert_lt(card.compute_ce, starter.compute_ce, "%s ist schwächer als die erste neue Karte" % k.item)
		assert_lt(card.price, starter.price * 0.5, "%s ist Einsteigerklasse" % k.item)
		assert_between(float(k.condition), 0.2, 0.5, "%s ist gebraucht" % id)
		ce += card.compute_ce
		value += card.price
	assert_lte(ce, FindPlan.MAX_CE)
	assert_lte(value, FindPlan.MAX_VALUE)
