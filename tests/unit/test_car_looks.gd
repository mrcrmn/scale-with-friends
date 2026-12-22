extends GutTest
## Typen und Lacke: Der Seed bestimmt das Aussehen, die Gewichte die Häufigkeit, und zwei Autos
## hintereinander sehen nicht gleich aus.

const RIMS := [&"steel", &"spoke", &"disc", &"offroad", &"truck", &"whitewall", &"aero"]


func _rng() -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	return rng


func _index(id: StringName) -> int:
	for i in CarLooks.cars().size():
		if CarLooks.car(i).id == id:
			return i
	return -1


func test_typen_in_fester_reihenfolge() -> void:
	var ids := CarLooks.cars().map(func(c: CarData) -> StringName: return c.id)
	assert_eq(ids, [&"compact", &"sedan", &"suv", &"roadster", &"pickup", &"truck", &"bus",
		&"wagon", &"camper", &"finback", &"robotaxi", &"garbage", &"tow", &"postvan"])


func test_alle_lacke_und_felgen_gibt_es() -> void:
	for c in CarLooks.cars():
		assert_false(c.paints.is_empty(), "%s hat Lacke" % c.id)
		for id in c.paints:
			var p := CarLooks.paint(id)
			assert_not_null(p, "Lack %s von %s" % [id, c.id])
			assert_false(p.mains.is_empty(), "%s hat Farben" % id)
			assert_gt(p.weight, 0.0, "%s kommt vor" % id)
			for w in p.wears:
				assert_has(c.extras, w, "%s trägt %s" % [c.id, w])
			for r in p.rims:
				assert_has(RIMS, r, "Felge von %s" % id)
		for r in c.rims:
			assert_has(RIMS, r, "Felge von %s" % c.id)


func test_gleicher_seed_gleiches_auto() -> void:
	var fields := ["paint", "pattern", "main", "second", "accent", "gloss", "rim", "rim_color", "extras", "side_text", "front_text",
		"rear_text", "roof_text", "sticker", "dirt", "dent", "scatter", "odd_panel", "odd_color", "driver_color", "driver_hat"]
	for i in CarLooks.cars().size():
		for s: int in [0, 1, 777, 65535]:
			var a := CarLooks.look(i, s)
			CarLooks._looks.clear()             # neu würfeln statt aus dem Speicher
			var b := CarLooks.look(i, s)
			assert_ne(a, b, "wirklich neu gewürfelt")
			for f: String in fields:
				assert_eq(a.get(f), b.get(f), "%s, Seed %d: %s" % [CarLooks.car(i).id, s, f])


func test_lacke_kommen_nach_gewicht() -> void:
	var i := _index(&"compact")
	var count := {}
	for s in 4000:
		var id := CarLooks.look(i, s).paint
		count[id] = int(count.get(id, 0)) + 1
	var sum := 0.0
	for id in CarLooks.car(i).paints:
		sum += CarLooks.paint(id).weight
	for id in CarLooks.car(i).paints:
		var want := CarLooks.paint(id).weight / sum
		assert_almost_eq(float(count.get(id, 0)) / 4000.0, want, 0.03, "Anteil von %s" % id)


func test_typen_kommen_nach_haeufigkeit() -> void:
	var rng := _rng()
	var count := {}
	var sum := 0.0
	for _i in 6000:
		var c := CarLooks.pick_car(rng, 8.0)
		count[c] = int(count.get(c, 0)) + 1
	for c in CarLooks.cars():
		sum += c.frequency_at(12.0)
	for i in CarLooks.cars().size():
		assert_almost_eq(float(count.get(i, 0)) / 6000.0, CarLooks.car(i).frequency_at(12.0) / sum, 0.025, "Anteil von %s" % CarLooks.car(i).id)


func test_grosse_autos_meiden_schmale_strassen() -> void:
	var rng := _rng()
	for _i in 500:
		var c := CarLooks.car(CarLooks.pick_car(rng, 5.0))
		assert_lte(c.min_road_width, 5.0, "%s auf 5 m Breite" % c.id)


func test_nie_zweimal_dasselbe_auto_hintereinander() -> void:
	var rng := _rng()
	for i in CarLooks.cars().size():
		if CarLooks.variants(i) == 1:
			continue                               # der Postvan sieht immer gleich aus
		var few := CarLooks.variants(i) < 6            # wenige Farben: nur der direkte Vorgänger zählt
		var recent: Array[String] = []
		for _k in 200:
			var key := CarLooks.look(i, CarLooks.pick_seed(rng, i, recent)).key()
			assert_does_not_have(recent, key, "%s" % CarLooks.car(i).id)
			recent.append(key)
			if recent.size() > (1 if few else 4):
				recent.pop_front()


func test_derselbe_typ_selten_zweimal_hintereinander() -> void:
	var rng := _rng()
	var with := 0
	var without := 0
	for _i in 4000:
		with += int(CarLooks.pick_car(rng, 8.0, 12.0, [0]) == 0)
		without += int(CarLooks.pick_car(rng, 8.0) == 0)
	assert_lt(float(with), without * 0.6)


func test_tagesplan() -> void:
	var garbage := CarLooks.car(_index(&"garbage"))
	assert_eq(garbage.frequency_at(3.0), 0.0, "nachts schläft die Müllabfuhr")
	assert_gt(garbage.frequency_at(7.0), garbage.frequency, "morgens kommt sie")
	assert_eq(garbage.frequency_at(17.0), 0.0)
	var robo := CarLooks.car(_index(&"robotaxi"))
	assert_gt(robo.frequency_at(1.0), robo.frequency_at(12.0) * 2.0, "nachts fahren vor allem Robotaxis")
	var compact := CarLooks.car(0)
	assert_eq(compact.frequency_at(3.0), compact.frequency, "ohne Plan immer gleich")
	for c in CarLooks.cars():
		if c.day.is_empty():
			continue
		assert_eq(c.day[0].x, 0.0, "%s: Plan ab Mitternacht" % c.id)
		assert_eq(c.day[-1].x, 24.0, "%s: Plan bis Mitternacht" % c.id)
		assert_almost_eq(c.day[0].y, c.day[-1].y, 0.001, "%s: kein Sprung um Mitternacht" % c.id)
		for k in range(1, c.day.size()):
			assert_gt(c.day[k].x, c.day[k - 1].x, "%s: Stunden steigen" % c.id)


func test_sondertypen_bleiben_selten() -> void:
	var rng := _rng()
	var tow := _index(&"tow")
	for _k in 400:
		assert_ne(CarLooks.pick_car(rng, 8.0, 8.0, [], {tow: CarLooks.car(tow).most}), tow, "nie mehr als erlaubt")
	for hour in [3.0, 8.0, 13.0, 18.0, 22.0]:
		var special := 0.0
		var sum := 0.0
		for c in CarLooks.cars():
			sum += c.frequency_at(hour)
			special += c.frequency_at(hour) if c.order >= 8 else 0.0
		assert_lt(special / sum, 0.25, "um %d Uhr überwiegen gewöhnliche Autos" % int(hour))


func test_zubehoer_je_platz_nur_eins() -> void:
	for i in CarLooks.cars().size():
		var c := CarLooks.car(i)
		var count := {}
		for s in 600:
			var l := CarLooks.look(i, s)
			var places := {}
			for part: StringName in c.extras:
				if l.wears(c, part):
					var place := c.extras[part].y
					assert_false(place > 0.0 and places.has(place), "%s, Seed %d: zwei Teile am selben Platz" % [c.id, s])
					places[place] = true
					count[part] = count.get(part, 0) + 1
			for part in CarLooks.paint(l.paint).wears:
				assert_true(l.wears(c, part), "%s: %s immer mit %s" % [c.id, l.paint, part])
		for part: StringName in c.extras:
			assert_gt(count.get(part, 0), 5, "%s: %s kommt vor" % [c.id, part])
			if c.extras[part].y == 0.0:
				assert_almost_eq(count.get(part, 0) / 600.0, c.extras[part].x, 0.07, "%s: Häufigkeit von %s" % [c.id, part])


func test_gebrauchsspuren_bleiben_im_rahmen() -> void:
	var dented := 0
	var odd := 0
	var glued := 0
	for s in 2000:
		var l := CarLooks.look(0, s)
		assert_between(l.dirt, 0.0, 1.0)
		dented += int(l.dent > 0.0)
		odd += int(l.odd_panel > 0)
		glued += int(l.sticker != "")
	assert_between(dented, 200, 450, "Beulen haben einige")
	assert_between(odd, 80, 220, "eine fremde Tür wenige")
	assert_between(glued, 420, 780, "Aufkleber etwa jeder dritte")


func test_jeder_typ_hat_genug_varianten() -> void:
	for i in CarLooks.cars().size():
		gut.p("%s: %d Farbkombinationen" % [CarLooks.car(i).id, CarLooks.variants(i)])
		# Wer nur auf Bestellung kommt (der Postvan), trägt immer dieselbe Firmenfarbe
		var least := 4 if CarLooks.car(i).frequency > 0.0 else 1
		assert_gte(CarLooks.variants(i), least, "%s" % CarLooks.car(i).id)


func test_gewichte_null_ergeben_keine_wahl() -> void:
	assert_eq(CarLooks.weighted(_rng(), PackedFloat32Array([0.0, 0.0])), -1)
	assert_eq(CarLooks.weighted(_rng(), PackedFloat32Array([0.0, 2.0])), 1)
