extends GutTest
## Stadt-Deko: Der CityPlan findet auf der Karte passende Orte, hält Fahrbahn, Gehweg, Zufahrten,
## Türen und Gebäude frei, kommt mit Steigungen zurecht und ergibt überall dieselbe Stadt.

var town: TownPlan
var plan: CityPlan


## Tal mit einer einzigen Straße, die in der Mitte steigt: vorn und hinten eben, dazwischen 7 %.
class Hill:
	extends ValleyLayout

	const RAMP := 0.07
	const FROM := -60.0
	const TO := 60.0

	func _init() -> void:
		super()
		roads = RoadNetwork.new(base_height, Callable(), [
			{"id": &"steil", "name": "Steep Street", "kind": RoadNetwork.TOWN, "width": 7.0, "points": [Vector2(-260, 400), Vector2(260, 400)]},
			{"id": &"quer", "name": "Side Street", "kind": RoadNetwork.TOWN, "width": 6.0, "points": [Vector2(-160, 400), Vector2(-160, 300)]},
		])

	func base_height(x: float, _z: float) -> float:
		return (clampf(x, FROM, TO) - FROM) * RAMP

	func height(x: float, z: float) -> float:
		return base_height(x, z)

	func water_weight(_x: float, _z: float) -> float:
		return 0.0


func before_all() -> void:
	town = TownPlan.new(ValleyLayout.new())
	plan = CityPlan.new(DecorSpots.new(town, NaturePlan.new(town.layout, town)))


func test_die_stadt_hat_alle_szenen() -> void:
	for kind: StringName in [&"haltestelle", &"wolkenplatz", &"gruenderplatz", &"spielplatz", &"baustelle",
			&"litfass", &"parkuhren", &"lastenrad", &"wahlplakate", &"verteiler"]:
		assert_gt(plan.of_kind(kind).size(), 0, "%s fehlt" % kind)
	assert_eq(plan.of_kind(&"ampel").size(), 0, "die Ampeln stellt SignalPlan auf")


func test_gleiche_karte_gleiche_stadt() -> void:
	var again := CityPlan.new(DecorSpots.new(town, NaturePlan.new(town.layout, town)))
	assert_eq(again.items.size(), plan.items.size())
	for i in plan.items.size():
		if again.items[i].model != plan.items[i].model or not (again.items[i].xf as Transform3D).is_equal_approx(plan.items[i].xf):
			fail_test("Teil %d (%s) steht woanders" % [i, plan.items[i].model])
			return
	pass_test("gleich")


func test_fahrbahn_und_gehweg_bleiben_frei() -> void:
	_check_roads(plan)


func test_gebaeude_zufahrten_und_tueren_bleiben_frei() -> void:
	for g in plan.groups:
		for p in CityPlan.samples(g.pos, g.yaw, g.size):
			for lot in town.lots:
				assert_false(TownPlan.footprint(lot).has_point(p), "%s auf %s" % [g.kind, lot.id])
			for r in TownPlan.RESERVED:
				assert_false(r.has_point(p), "%s auf festem Ort" % g.kind)
			if plan.in_the_way(p):
				fail_test("%s versperrt einen Weg bei %s" % [g.kind, p])


func test_gruppen_ueberschneiden_sich_nicht() -> void:
	for i in plan.groups.size():
		var a := plan.groups[i]
		for k in range(i + 1, plan.groups.size()):
			var b := plan.groups[k]
			if Vector2(a.pos).distance_to(b.pos) > (Vector2(a.size).length() + Vector2(b.size).length()) * 0.5:
				continue
			for p in CityPlan.samples(a.pos, a.yaw, a.size):
				var local := (p - Vector2(b.pos)).rotated(b.yaw)
				if absf(local.x) < float(b.size.x) * 0.5 and absf(local.y) < float(b.size.y) * 0.5:
					fail_test("%s steht in %s" % [a.kind, b.kind])
					return
	pass_test("jede Gruppe für sich")


func test_haltestellen_halten_abstand_und_schauen_zur_strasse() -> void:
	var stops := plan.of_kind(&"haltestelle")
	for i in stops.size():
		for k in range(i + 1, stops.size()):
			assert_gt(Vector2(stops[i].pos).distance_to(stops[k].pos), CityPlan.STOP_GAP - 0.1)
		var front := CityPlan.to_world(stops[i].pos, stops[i].yaw, Vector2(0, -1))
		var net := town.layout.roads
		assert_lt(float(net.nearest(front.x, front.y).dist), float(net.nearest(stops[i].pos.x, stops[i].pos.y).dist), "Vorderseite zur Straße")


func test_teile_stehen_in_ihrer_gruppe() -> void:
	for it in plan.items:
		var g := plan.groups[it.group]
		var at := (it.xf as Transform3D).origin
		var local := (Vector2(at.x, at.z) - Vector2(g.pos)).rotated(g.yaw)
		assert_between(local.x, -float(g.size.x) * 0.5 - 0.05, float(g.size.x) * 0.5 + 0.05, "%s in %s" % [it.model, g.kind])
		assert_between(local.y, -float(g.size.y) * 0.5 - 0.05, float(g.size.y) * 0.5 + 0.05, "%s in %s" % [it.model, g.kind])


func test_strasse_mit_steigung() -> void:
	var hill := Hill.new()
	var hilly := TownPlan.new(ValleyLayout.new())
	hilly.layout = hill
	hilly.lots = [{"id": "office_0", "zone": &"", "kind": &"office", "pos": Vector2(-200, 384), "size": Vector2(15, 12), "yaw": 0.0,
		"floors": 2, "height": 0.0, "color": Color.WHITE, "roof": Color.WHITE, "seed": 1}] as Array[Dictionary]
	var steep := CityPlan.new(DecorSpots.new(hilly))
	assert_gt(steep.groups.size(), 4, "auch hier steht etwas")
	_check_roads(steep)
	# Flaches gehört aufs Flache: Auf der Steigung stehen nur schmale Dinge mit Fundament
	for g in steep.groups:
		var low := INF
		var high := -INF
		for p in CityPlan.samples(g.pos, g.yaw, g.size):
			low = minf(low, hill.height(p.x, p.y))
			high = maxf(high, hill.height(p.x, p.y))
		assert_lt(high - low, 0.91 if g.kind == &"parkuhren" else 0.23, "%s steht schief" % g.kind)
	for it in steep.items:
		var at := (it.xf as Transform3D).origin
		assert_almost_eq(at.y, hill.height(at.x, at.z), 0.06 if it.model not in [&"fahne", &"taube", &"schaukel_sitz", &"wippe_balken", &"schachcomputer"] else 7.0, "%s auf dem Boden" % it.model)


func test_karte_ohne_orte_bleibt_leer_statt_zu_scheitern() -> void:
	var hill := Hill.new()
	hill.roads = RoadNetwork.new(hill.base_height, Callable(), [])
	var empty := TownPlan.new(ValleyLayout.new())
	empty.layout = hill
	empty.lots = [] as Array[Dictionary]
	# Nur die festen Flächen der Karte (TownPlan.OPEN und PARK) bleiben übrig
	for g in CityPlan.new(DecorSpots.new(empty)).groups:
		assert_true(TownPlan.OPEN.any(func(r: Rect2) -> bool: return r.has_point(g.pos)) or TownPlan.PARK.has_point(g.pos),
			"%s steht auf einem Platz oder im Park" % g.kind)
	pass_test("nicht gescheitert")


## Kein Teil auf der Fahrbahn; nur Ampeln und Parkuhren stehen am Bordstein, alles andere hinter dem Gehweg
## (Haltestellen dürfen ein Stück auf ihn ragen).
func _check_roads(city: CityPlan) -> void:
	var net := city.net
	for g in city.groups:
		var gap := 0.25 if g.kind == &"parkuhren" else 1.2
		for p in CityPlan.samples(g.pos, g.yaw, g.size):
			if net.on_road(p.x, p.y, gap):
				fail_test("%s zu nah an der Fahrbahn bei %s" % [g.kind, p])
				return
	for it in city.items:
		var at := (it.xf as Transform3D).origin
		assert_false(net.on_road(at.x, at.z, 0.2), "%s auf der Fahrbahn" % it.model)
