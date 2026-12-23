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
			if FindPlan.kind(id) == FindPlan.Kind.HAUL:
				assert_false(spots.is_taken(p, k.radius), "%s bei %s ist frei" % [id, p])
			else:
				assert_true(spots.is_free(p, k.radius), "%s bei %s ist frei" % [id, p])
			var road := town.layout.roads.nearest(p.x, p.y)
			if road.road < 0:
				assert_true(plan._road_around(p, k.road.y), "%s: in Reichweite einer Straße" % id)
			else:
				assert_between(road.dist, float(k.road.x), float(k.road.y), "%s: in Reichweite einer Straße" % id)
			assert_gt(town.layout.height(p.x, p.y), ValleyLayout.WATER_LEVEL + 0.2, "%s: trocken" % id)
			gut.p("%s %s: %s (%.0f m zur Garage)" % [id, p, FindPlan.where(id, p, places), p.distance_to(Places.GARAGE)])


func test_rack_steht_in_der_wueste() -> void:
	for p: Vector2 in plan.choices[&"rack"]:
		assert_gt(town.layout.desert_weight(p.x, p.y), 0.5)


## Vom Pflock aus liegt das Fass im flachen Wasser, und der Grund steigt bis zum Ufer.
func test_fass_liegt_im_flachen_wasser() -> void:
	for p: Vector2 in plan.choices[&"sunk"]:
		var yaw := FindPlan.to_water(town.layout, p)
		var far := FindPlan.haul_from(town.layout, p, yaw)
		assert_between(far, FindPlan.HAUL_FROM.x, FindPlan.HAUL_FROM.y)
		var at := p + Vector2(-sin(yaw), -cos(yaw)) * far
		assert_between(ValleyLayout.WATER_LEVEL - town.layout.height(at.x, at.y), FindPlan.HAUL_DEPTH.x, FindPlan.HAUL_DEPTH.y)
		assert_eq(town.layout.river_weight(at.x, at.y), 0.0, "nicht in der Mündung")


## Der Lieferwagen passt hin und kam zwischen den Bäumen durch, im Wald piept es zwischen Bäumen.
func test_lieferwagen_steht_im_wald() -> void:
	for id: StringName in [&"van", &"beep"]:
		for p: Vector2 in plan.choices[id]:
			assert_true(plan._in_woods(p), "%s bei %s steht im Wald" % [id, p])
	for p: Vector2 in plan.choices[&"van"]:
		var road := plan._lane(p)
		assert_ne(road, Vector2.INF, "%s: Schneise frei" % p)
		var into := (p - road).normalized()
		for d: float in [0.0, 1.5, 3.4]:
			assert_true(spots.is_free(p + into * d, 1.2), "%s: Platz für den Wagen" % p)


func test_tresor_liegt_beim_wohngebiet() -> void:
	var homes := Vector2(town.layout.flat(&"wohngebiet").center)
	for p: Vector2 in plan.choices[&"safe"]:
		assert_lt(p.distance_to(homes), 430.0)


## Neue Funde kommen hinten dazu: Die Stellen der ersten vier dürfen sich dadurch nicht verschieben, sonst
## lägen in alten Spielständen plötzlich andere Löcher.
func test_alte_stellen_bleiben() -> void:
	assert_eq(FindPlan.FINDS.keys().slice(0, 4), [&"tree", &"lake", &"hill", &"rack"])
	var list := plan.pick(7)
	assert_eq(list.slice(0, 4).map(func(s: Dictionary) -> StringName: return s.id), [&"tree", &"lake", &"hill", &"rack"])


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


## Gebraucht, Einsteigerklasse und zusammen höchstens zwei neue Starterkarten; Bargeld und Kleinkram zählen mit.
func test_obergrenze() -> void:
	var ce := 0.0
	var value := 0.0
	var starter: HardwareData = ItemDB.get_item(&"gpu_verdia")
	for id: StringName in FindPlan.FINDS:
		assert_gt(FindPlan.value(id), 0, "%s ist etwas wert" % id)
		value += FindPlan.value(id)
		for what in FindPlan.loot(id):
			assert_not_null(ItemDB.get_item(what), "%s gibt es" % what)
			var data := ItemDB.get_item(what)
			assert_true(data.is_small() or data is CrateData and (data as CrateData).contents != &"")
			assert_true(FindPlan.has_card(id) and what == FindPlan.FINDS[id].item or not data is HardwareData, "Karten stehen als item da und zählen als CE")
		if not FindPlan.has_card(id):
			continue
		var k: Dictionary = FindPlan.FINDS[id]
		var card: HardwareData = ItemDB.get_item(k.item)
		assert_lt(card.compute_ce, starter.compute_ce, "%s ist schwächer als die erste neue Karte" % k.item)
		assert_lt(card.price, starter.price * 0.5, "%s ist Einsteigerklasse" % k.item)
		assert_between(float(k.condition), 0.2, 0.5, "%s ist gebraucht" % id)
		ce += card.compute_ce
	gut.p("Alle Funde zusammen: %.0f CE, %.0f €" % [ce, value])
	assert_lte(ce, FindPlan.MAX_CE)
	assert_lte(value, FindPlan.MAX_VALUE)
