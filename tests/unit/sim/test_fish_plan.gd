extends GutTest
## Stellen, Seltenheiten, Markt und Fangbuch.

var valley: ValleyLayout


func before_all() -> void:
	valley = ValleyLayout.new()


func _depth(x: float, z: float) -> float:
	return ValleyLayout.WATER_LEVEL - valley.height(x, z) if valley.water_weight(x, z) > 0.0 else 0.0


func _where(over := {}) -> Dictionary:
	var d := {"depth": 6.0, "hour": 12.0, "rain": 0.0, "river": false, "pier": false, "luck": 0.0, "legends": true}
	d.merge(over, true)
	return d


func test_stellen_liegen_frei_und_wandern() -> void:
	var counts := []
	var river := 0
	var shiny := 0
	for s in 6:
		for slot in 4:
			var list := FishPlan.spots(s + 1, slot * FishPlan.SLOT_H + 1.0, _depth)
			counts.append(list.size())
			for e in list:
				var p: Vector2 = e.pos
				river += int(e.river)
				shiny += int(e.shiny)
				assert_gte(_depth(p.x, p.y), FishPlan.MIN_DEPTH - 0.01)
				for id: StringName in FleetPlan.ROUTES:
					if e.river and id == &"row":
						continue
					var way := FleetPlan.route(id)
					assert_gte(way.at(way.nearest(p)).distance_to(p), FishPlan.CLEAR_ROUTE - 0.01, "abseits von %s" % id)
	gut.p("Stellen je Abschnitt %s, Fluss %d, schimmernd %d" % [counts, river, shiny])
	assert_gte(counts.min(), 3, "immer genug zur Auswahl")
	assert_gt(river, 12, "auch im Fluss")
	assert_between(shiny, 3, 18)
	assert_eq(FishPlan.spots(4, 1.0, _depth), FishPlan.spots(4, 5.9, _depth), "bleibt den ganzen Abschnitt")
	assert_ne(FishPlan.spots(4, 1.0, _depth), FishPlan.spots(4, 6.1, _depth), "danach woanders")


func _shares(where: Dictionary, n := 6000) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = 99
	var out := [0.0, 0.0, 0.0, 0.0, 0.0]
	for i in n:
		out[FishPlan.draw(FishBook.fish(), where, rng).rarity] += 100.0 / n
	return out


func test_seltenheit_folgt_dem_glueck() -> void:
	var plain := _shares(_where())
	var spot := _shares(_where({"luck": FishPlan.SPOT_LUCK}))
	var shiny := _shares(_where({"luck": FishPlan.SHINY_LUCK}))
	for row: Array in [["frei", plain], ["Stelle", spot], ["schimmernd", shiny]]:
		gut.p("%-11s Common %4.1f  Uncommon %4.1f  Rare %4.1f  Epic %4.1f  Legendary %4.2f %%" % ([row[0]] + row[1]))
	assert_between(plain[0], 55.0, 68.0)
	assert_between(plain[4], 0.3, 1.5)
	for tier in [2, 3, 4]:
		assert_gt(spot[tier], plain[tier] * 1.3)
		assert_gt(shiny[tier], spot[tier] * 1.2)
	assert_lt(shiny[4], 9.0, "auch dort bleibt Legendary etwas Besonderes")


func test_vom_steg_nur_kleine_und_legendary_nur_einmal() -> void:
	var pier := _shares(_where({"pier": true, "depth": 3.0, "luck": 1.0}), 3000)
	assert_eq(pier[3] + pier[4], 0.0)
	assert_gt(pier[0], 55.0)
	assert_eq(_shares(_where({"legends": false, "luck": 2.0}), 3000)[4], 0.0)


func test_uhrzeit_regen_und_tiefe() -> void:
	var eel := FishBook.find(&"zero_day_eel")
	assert_gt(FishPlan.taste(eel, _where({"hour": 23.0})), FishPlan.taste(eel, _where()) * 3.0, "der Aal beißt nachts")
	var salmon := FishBook.find(&"spam_salmon")
	assert_gt(FishPlan.taste(salmon, _where({"rain": 1.0})), FishPlan.taste(salmon, _where()) * 1.5)
	assert_eq(FishPlan.taste(FishBook.find(&"the_whale"), _where({"depth": 2.0})), 0.0, "im Flachen kein Wal")
	assert_eq(FishPlan.taste(FishBook.find(&"the_whale"), _where({"river": true})), 0.0, "und keiner im Fluss")


func test_pech_wird_belohnt() -> void:
	assert_eq(FishPlan.luck({}, 12.0, 0.0, 0), 0.0)
	assert_eq(FishPlan.luck({}, 12.0, 0.0, 3), 0.0)
	assert_gt(FishPlan.luck({}, 12.0, 0.0, 9), 1.0)
	assert_lte(FishPlan.luck({}, 12.0, 0.0, 99), FishPlan.PITY_MAX)
	assert_gt(FishPlan.luck({"shiny": true}, 20.5, 1.0, 0), FishPlan.luck({"shiny": false}, 12.0, 0.0, 0))


func test_preis_faellt_und_erholt_sich() -> void:
	var b := FishBook.new()
	var cod := {"id": &"cache_cod", "kg": 2.0}
	var first: float = b.sell([cod], 1, 12.0).sum
	var second: float = b.sell([cod], 1, 13.0).sum
	assert_lt(second, first)
	for i in 12:
		b.sell([cod], 1, 14.0)
	assert_almost_eq(b.market(1, 15.0), FishBook.FLOOR, 0.001)
	assert_eq(b.market(1, 15.0, true), 1.0, "das Restaurant zahlt für Epic weiter voll")
	assert_almost_eq(b.market(2, 2.0), FishBook.FLOOR, 0.001, "die Nacht gehört zum Vortag")
	assert_eq(b.market(2, 8.0), 1.0, "am nächsten Morgen ist wieder Platz")
	assert_eq(b.sell([cod], 2, 8.0).sum, first)
	for i in FishBook.FULL:
		b.sell([cod], 2, 9.0)
	assert_almost_eq(b.market(2, 9.0), FishBook.REST, 0.001, "irgendwann sind die Kisten voll")


func test_das_wertvollste_zuerst() -> void:
	var b := FishBook.new()
	var q := b.quote([{"id": &"deprecated_boot", "kg": 1.0}, {"id": &"phishing_pike", "kg": 7.0}, {"id": &"cache_cod", "kg": 2.0}], 1, 12.0)
	assert_eq(q.rows[0][0], &"phishing_pike")
	assert_eq(q.rows[2][0], &"deprecated_boot")
	assert_eq(b.sold_today(1, 12.0), 0, "ein Angebot verkauft noch nichts")
	assert_eq(b.sell([{"id": &"pizza", "kg": 1.0}], 1, 12.0).sum, 0.0, "nur Fisch")


func test_fangbuch_und_spielstand() -> void:
	var b := FishBook.new()
	var cod := FishBook.find(&"cache_cod")
	assert_eq(b.caught(cod, 1.5, "Marco"), &"first")
	assert_eq(b.caught(cod, 1.2, "Nina"), &"")
	assert_eq(b.caught(cod, 2.5, "Nina"), &"record")
	assert_eq(b.dry("Nina"), 2)
	b.caught(FishBook.find(&"zero_day_eel"), 2.0, "Nina")
	assert_eq(b.dry("Nina"), 0)
	assert_true(b.legends_left(3, 12.0))
	b.hooked(FishBook.find(&"the_whale"), 3, 12.0)
	assert_false(b.legends_left(3, 20.0))
	assert_true(b.legends_left(4, 9.0))
	b.sell([{"id": &"cache_cod", "kg": 2.0}], 3, 12.0)
	var c := FishBook.new()
	c.load_dict(JSON.parse_string(JSON.stringify(b.to_dict())))
	assert_eq(c.entry(&"cache_cod").who, "Nina")
	assert_eq(int(c.entry(&"cache_cod").n), 3)
	assert_eq(c.species(), 2)
	assert_eq(c.total(), 4)
	assert_eq(c.sold_today(3, 13.0), 1)
	assert_false(c.legends_left(3, 20.0))


func test_daten_sind_vollstaendig() -> void:
	var tiers := {}
	for f: FishData in FishBook.fish():
		tiers[f.rarity] = int(tiers.get(f.rarity, 0)) + 1
		assert_ne(f.line, "", "%s hat einen Satz" % f.id)
		assert_lt(f.kg.x, f.kg.y)
		assert_eq(f.needs_net, f.category == ItemData.Category.LARGE and f.rarity >= FishRarity.Tier.EPIC, "%s: Kescher" % f.id)
	assert_eq(tiers.size(), 5, "jede Stufe hat Fische")
	assert_gte(tiers[FishRarity.Tier.LEGENDARY], 2)
