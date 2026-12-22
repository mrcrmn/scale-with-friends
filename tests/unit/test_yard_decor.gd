extends GutTest
## Hof und Garten von Nr. 42: Modelle und Budgets, und der Plan (YardPlan) – nichts steht im Haus,
## in der Einfahrt oder ineinander, der Weg um die Gebäude bleibt frei.

## Tor, Einfahrt mit Van und Paketplatz, Haustür mit Weg (wie in test_homes_decor.gd)
const KEEP_FREE: Array[Rect2] = [Rect2(-2.6, 3.5, 5.2, 13), Rect2(-3.6, 4.4, 10.6, 12), Rect2(-11.4, 6, 8.6, 6.8)]
const LIMIT := 8000                    ## Dreiecke je Modell
const TOTAL := 60000                   ## Dreiecke im ganzen Hof

var spots: DecorSpots
var plan: YardPlan


func before_all() -> void:
	spots = DecorSpots.new(TownPlan.new(ValleyLayout.new()))
	plan = YardPlan.new(spots)


func _tris(file: String, model: StringName) -> int:
	var root := ModelShelf.take(file, model)
	var n := 0
	for mi in ModelLib.meshes(root):
		n += mi.mesh.get_faces().size() / 3
	root.free()
	return n


func _garage() -> Rect2:
	return Rect2(-YardPlan.HALF, YardPlan.HALF * 2.0)


func test_modelle_sind_da_und_im_budget() -> void:
	var total := 0
	for p in plan.pieces:
		assert_true(ModelShelf.has(p.file, p.model), "%s fehlt in %s" % [p.model, p.file])
		total += _tris(p.file, p.model)
	gut.p("Dreiecke im Hof: %d" % total)
	assert_lt(total, TOTAL, "Dreiecke im ganzen Hof")
	for model: StringName in ModelShelf.names(YardPlan.YARD):
		var n := _tris(YardPlan.YARD, model)
		assert_between(n, 40, LIMIT, "%s: %d Dreiecke" % [model, n])
		assert_true(plan.pieces.any(func(p: Dictionary) -> bool: return p.model == model), "%s steht nirgends" % model)


func test_masse_passen_zu_den_modellen() -> void:
	for p in plan.pieces:
		if not YardPlan.FEET.has(p.model):
			continue
		var foot: Rect2 = YardPlan.FEET[p.model]
		var root := ModelShelf.take(p.file, p.model)
		var low := Rect2()
		var first := true
		for mi in ModelLib.meshes(root):                   # nur, was in Knöchel- bis Brusthöhe im Weg steht
			for v in mi.mesh.get_faces():
				if v.y > 1.0:
					continue
				low = Rect2(Vector2(v.x, v.z), Vector2.ZERO) if first else low.expand(Vector2(v.x, v.z))
				first = false
		root.free()
		if p.model != &"ac_bucket":                        # Winkel und Schlauch hängen über dem Eimer
			assert_true(foot.grow(0.25).encloses(low), "%s: %s, geplant %s" % [p.model, low, foot])


func test_nichts_steht_in_haus_einfahrt_oder_auf_wegen() -> void:
	for p in plan.pieces:
		var foot := YardPlan.footprint(p)
		if foot.is_empty():
			continue
		for r in KEEP_FREE:
			assert_false(GardenPlan.overlap(foot, _box(r)), "%s steht in %s" % [p.model, r])
		for r: Rect2 in [_garage(), YardPlan.HOUSE]:
			assert_false(GardenPlan.overlap(foot, _box(r.grow(-0.03))), "%s steckt in %s" % [p.model, r])
		assert_false(spots.is_taken(foot.c, 0.5), "%s auf belegtem Platz" % p.model)
		assert_true(spots.ways.at(foot.c, 0.5).is_empty(), "%s auf einem Weg" % p.model)
		var at: Vector3 = p.xf.origin
		assert_almost_eq(at.y, spots.layout.height(at.x, at.z), 0.05, "%s schwebt oder steckt" % p.model)


func test_stuecke_stehen_nicht_ineinander() -> void:
	for i in plan.pieces.size():
		for j in i:
			var a := YardPlan.footprint(plan.pieces[i])
			var b := YardPlan.footprint(plan.pieces[j])
			if not a.is_empty() and not b.is_empty():
				assert_false(GardenPlan.overlap(a, b), "%s in %s" % [plan.pieces[i].model, plan.pieces[j].model])


## Zwischen den Stücken an der Wand und denen im Garten kommt man überall durch.
func test_weg_um_haus_und_garage_bleibt_frei() -> void:
	var near := [&"workshop", &"greenhouse", &"porch", &"roses"]
	for a in plan.pieces:
		for b in plan.pieces:
			if a.corner in near and not b.corner in near:
				var fa := YardPlan.footprint(a)
				var fb := YardPlan.footprint(b)
				if not fa.is_empty() and not fb.is_empty():
					assert_false(GardenPlan.overlap(fa, fb, YardPlan.PATH), "%s und %s lassen keinen Weg" % [a.model, b.model])
		if not a.corner in near and not YardPlan.footprint(a).is_empty():
			for r: Rect2 in [_garage(), YardPlan.HOUSE]:
				assert_false(GardenPlan.overlap(YardPlan.footprint(a), _box(r), YardPlan.PATH), "%s zu nah am Haus" % a.model)


func test_fenster_der_garage_bleibt_frei() -> void:
	for p in plan.pieces:
		if p.corner == &"greenhouse":
			var foot := YardPlan.footprint(p)
			if not foot.is_empty():
				assert_false(GardenPlan.overlap(foot, _box(Rect2(-0.3, -6.0, 1.85, 1.8))), "%s vor dem Fenster" % p.model)


## Das Verlängerungskabel endet dort, wo das Kabel des Schuppens anfängt.
func test_kabel_trifft_den_schuppen() -> void:
	var ends := []
	for model: StringName in [&"power_cord", &"server_shed"]:
		for p in plan.pieces:
			if p.model != model:
				continue
			var root := ModelShelf.take(p.file, model)
			var best := Vector3.ZERO
			for mi in ModelLib.meshes(root):
				for v in mi.mesh.get_faces():
					if v.y < 0.1 and v.z < best.z and (model == &"power_cord" or v.x < -0.8):
						best = v
			root.free()
			ends.append(p.xf * best)
	assert_eq(ends.size(), 2)
	assert_lt((ends[0] as Vector3).distance_to(ends[1]), 0.08, "Lücke im Kabel: %s" % [ends])


func test_schilder_und_lampen() -> void:
	assert_eq(plan.signs().size(), YardPlan.SIGNS.size())
	for s in plan.signs():
		assert_almost_eq((s.xf as Transform3D).basis.determinant(), 1.0, 0.01, s.text)
	assert_eq(plan.lamps().size(), 2, "höchstens zwei Lichter")
	for lamp in plan.lamps():
		assert_between((lamp[0] as Vector3).y, 1.6, 2.6)


func test_gleiche_karte_gleicher_hof() -> void:
	assert_eq(YardPlan.new(spots).pieces, plan.pieces)


func test_deko_baut_ohne_licht_im_test() -> void:
	var set_ := YardDecor.new(DecorSpots.new(TownPlan.new(ValleyLayout.new())))
	add_child_autofree(set_)
	assert_eq(set_.find_children("*", "Light3D", true, false).size(), 0)
	assert_eq(set_.find_children("*", "Label3D", true, false).size(), YardPlan.SIGNS.size())
	assert_gt(set_.find_children("*", "CollisionShape3D", true, false).size(), 12)


static func _box(r: Rect2) -> Dictionary:
	return {"c": r.get_center(), "h": r.size * 0.5, "u": Vector2.RIGHT}
