extends GutTest
## Begehbare Läden: Jede Ware hat ein Fach, jedes Schild einen Text, und zu Fuß kommt man überall hin.

const STEP := 0.15                      ## Raster der Wege (m)
const CLIMB := 0.25                     ## niedriger als das hält niemanden auf
const SELF_WRITTEN := ["till", "clock"]   ## beschriftet Store selbst, dazu bay_ und tv_


func _plans() -> Array[StorePlan]:
	var out: Array[StorePlan] = []
	for id: StringName in StoreShelf.NAMES:
		var p := StorePlan.of(id)
		assert_not_null(p, "%s: Modell fehlt" % id)
		if p:
			out.append(p)
	return out


func test_jede_ware_hat_ihr_fach() -> void:
	var sim := GameSim.new(SimConfig.from_site(SimConfig.load_site(), 7))
	var seen := {}
	for o: Dictionary in sim.shop.offers:
		var store := StringName(o.get("store", &""))
		if store == &"":
			continue
		var plan := StorePlan.of(store)
		assert_not_null(plan, "Laden %s" % store)
		assert_gt(plan.bay_of(o.id) if plan else -1, -1, "%s steht bei %s in keinem Fach" % [o.id, store])
		seen[o.id] = true
	for plan in _plans():
		assert_eq(plan.bays.size(), (StorePlan.GOODS[plan.store] as Array).size(), "%s: Fächer und Waren" % plan.store)
		for bay in plan.bays:
			assert_true(seen.has(bay.item), "%s: %s verkauft niemand" % [plan.store, bay.item])


func test_ware_passt_in_ihr_fach() -> void:
	for plan in _plans():
		for bay in plan.bays:
			var d := ItemDB.get_item(Deliveries.crate_for(bay.item))
			assert_not_null(d, "%s" % bay.item)
			if d == null:
				continue
			assert_lte(d.size.y, float(bay.room) + 0.001, "%s zu hoch" % bay.item)
			assert_lte(d.size.x, float(bay.w) + 0.001, "%s zu breit" % bay.item)
			assert_lte(d.size.z, float(bay.z1) - float(bay.z0) + 0.05, "%s zu tief" % bay.item)
			var many := StorePlan.pile(d.size, bay, -1, not d.is_small())
			assert_between(many.size(), 1, StorePlan.SHOWN)
			assert_eq(StorePlan.pile(d.size, bay, 1).size(), 1)
			assert_eq(StorePlan.pile(d.size, bay, 0).size(), 0, "ausverkauft")


func test_jedes_schild_hat_einen_text() -> void:
	for plan in _plans():
		var words := StoreTexts.of(plan.store)
		var used := {}
		for key: String in plan.texts:
			if key in SELF_WRITTEN or key.begins_with("bay_") or key.begins_with("tag_") or key.begins_with("tv_"):
				continue
			var base := key if words.has(key) else key.trim_suffix("_0").trim_suffix("_1")
			assert_true(words.has(base) and String(words[base][0]) != "", "%s: Schild „%s“ ist leer" % [plan.store, key])
			used[base] = true
		for key: String in words:
			assert_true(used.has(key), "%s: Text „%s“ steht auf keinem Schild" % [plan.store, key])


func test_abziehbilder_gibt_es() -> void:
	for plan in _plans():
		assert_gt(plan.decals.size(), 15, "%s: Abziehbilder" % plan.store)
		for d: Array in plan.decals:
			assert_true(ResourceLoader.exists("res://assets/decals/%s.svg" % d[0]), "%s: %s" % [plan.store, d[0]])


## Von der Straße durch die Tür: Welche Rasterpunkte erreicht ein Blob?
func _walk(plan: StorePlan) -> Dictionary:
	var seen := {}
	var open: Array[Vector2i] = [Vector2i(0, roundi(0.9 / STEP))]
	while not open.is_empty():
		var c: Vector2i = open.pop_back()
		if seen.has(c) or not _free(plan, Vector2(c) * STEP):
			continue
		seen[c] = true
		for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			open.append(c + d)
	return seen


func _free(plan: StorePlan, p: Vector2) -> bool:
	var r := Blob.RADIUS
	if absf(p.x) > plan.half - r or p.y < plan.back + r or p.y > 1.2:
		return false
	if p.y > plan.front - r and absf(p.x) > StoreDoor.HALF - r:
		return false
	for s in plan.solids:
		var size: Vector3 = s.size
		var at: Transform3D = s.at
		if at.origin.y - size.y * 0.5 > Blob.HEIGHT or at.origin.y + size.y * 0.5 < StorePlan.FLOOR + CLIMB:
			continue
		var q := at.affine_inverse() * Vector3(p.x, at.origin.y, p.y)
		var gap := Vector2(maxf(absf(q.x) - size.x * 0.5, 0.0), maxf(absf(q.z) - size.z * 0.5, 0.0))
		if gap.length() < r:
			return false
	for c in plan.rounds:
		if c.at.y - c.height * 0.5 < Blob.HEIGHT and p.distance_to(Vector2(c.at.x, c.at.z)) < r + float(c.radius):
			return false
	return true


func test_alles_im_laden_ist_zu_erreichen() -> void:
	for plan in _plans():
		var way := _walk(plan)
		var room := plan.half * 2.0 * (plan.front - plan.back)
		assert_gt(way.size() * STEP * STEP, room * 0.25, "%s: Platz zum Laufen" % plan.store)
		var goals := {"Kasse": plan.spot("till") * Vector3(0, 0.9, 0)}
		for bay in plan.bays:
			goals[String(bay.item)] = (bay.at as Transform3D) * Vector3(0, 1.0, float(bay.z1))
		for what: String in goals:
			var at: Vector3 = goals[what]
			var near := INF
			for c: Vector2i in way:
				near = minf(near, Vector3(c.x * STEP, StorePlan.FLOOR + Blob.EYE_HEIGHT, c.y * STEP).distance_to(at))
			assert_lt(near, Blob.REACH - 0.4, "%s: %s zu weit weg" % [plan.store, what])


func test_vor_jedem_fach_ist_platz_fuer_zwei() -> void:
	for plan in _plans():
		for bay in plan.bays:
			var front: Vector3 = (bay.at as Transform3D) * Vector3(0, 0, float(bay.z1) + Blob.RADIUS + 0.15)
			assert_true(_free(plan, Vector2(front.x, front.z)), "%s: %s ist zugestellt" % [plan.store, bay.item])


func test_schranke_und_raum() -> void:
	for plan in _plans():
		assert_true(plan.holds(Vector3(0, 0.1, -3.0)))
		assert_true(plan.holds(Vector3(0, 0.1, 0.0)), "die Schwelle gehört dazu")
		assert_false(plan.holds(Vector3(0, 0.1, 1.0)), "draußen")
		assert_true(plan.at_gate(Vector3(0, 0.1, -0.8)))
		assert_false(plan.at_gate(Vector3(0, 0.1, -4.0)))
		assert_true(plan.spot("clerk").origin.distance_to(plan.spot("till").origin) < 2.0, "%s: Verkäufer an der Kasse" % plan.store)


func test_tuer_sieht_nur_wer_davorsteht() -> void:
	assert_true(StoreDoor.sees(Vector3(0, 0, 2.0)))
	assert_true(StoreDoor.sees(Vector3(0.6, 0, -2.5)), "auch von innen")
	assert_false(StoreDoor.sees(Vector3(0, 0, 5.0)), "wer auf der Straße vorbeifährt")
	assert_false(StoreDoor.sees(Vector3(4.0, 0, 1.0)), "wer am Fenster steht")


func test_unbezahltes_wird_nicht_gespeichert() -> void:
	var inv := {"hotbar": [{"id": "a", "extra": {"unpaid": &"bliss"}}, {"id": "b", "extra": {}}, {}],
		"backpack": [{"id": "c", "extra": {"unpaid": &"bliss"}}, {"id": "d"}]}
	var kept := StoreSync.paid_only(inv)
	assert_eq(kept.hotbar, [{}, {"id": "b", "extra": {}}, {}])
	assert_eq(kept.backpack, [{"id": "d"}])
	assert_eq((inv.hotbar as Array)[0].id, "a", "das Original bleibt")


## Die Parzelle passt zum Haus: Fassade an der Vorderkante, Tür frei, Ort auf der Karte davor
func test_laeden_stehen_auf_ihrer_parzelle() -> void:
	var layout := ValleyLayout.new()
	var town := TownPlan.new(layout)
	var places := Places.new(layout, town)
	for id: StringName in [StoreShelf.RACKLORD, StoreShelf.BLISS, StoreShelf.FROSTBYTE]:
		var lot := town.store_lot(id)
		assert_false(lot.is_empty(), "%s ohne Parzelle" % id)
		var plan := StorePlan.of(id)
		if lot.is_empty() or plan == null:
			continue
		assert_almost_eq(plan.outer.x * 2.0, float(lot.size.x), 0.01, "%s: Breite" % id)
		assert_almost_eq(plan.outer.z, float(lot.size.y), 0.01, "%s: Tiefe" % id)
		var out := Store.place(lot) * Vector3(0, 0, 3.0)
		var spot := places.get_place(StoreShelf.PLACES[id])
		assert_false(spot.is_empty(), "%s fehlt auf der Karte" % id)
		assert_lt(Vector2(out.x, out.z).distance_to(spot.pos), 0.1, "%s: Ort vor der Tür" % id)
		assert_false(TownPlan.footprint(lot).has_point(spot.pos), "Straßenseite")
	assert_true(town.store_lot(StoreShelf.BLITZBYTE).is_empty(), "Blitzbyte steht auf TownPlan.SHOP")
