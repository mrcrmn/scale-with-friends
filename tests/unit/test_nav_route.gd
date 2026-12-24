extends GutTest
## Navi im Van: Weg über die Straßen, Abbiegehinweise, neu planen und Ankunft.

const GARAGE := Vector2(1, 19.5)

const ANCHOR := NavView.SIZE * NavView.ANCHOR
var net: RoadNetwork


func before_all() -> void:
	net = ValleyLayout.new().roads


func _route(from: Vector2, to: Vector2) -> NavRoute:
	var r := NavRoute.new(net)
	r.update(0.0, from, INF, to)
	return r


func test_weg_fuehrt_ueber_strassen_zum_ziel() -> void:
	for id: StringName in RoadRoutes.GOALS:
		var to: Vector2 = RoadRoutes.STOPS[id]
		var r := _route(GARAGE, to)
		assert_true(r.active(), "%s hat einen Weg" % id)
		assert_lt(r.line[0].distance_to(GARAGE), 4.0)
		assert_lt(r.line[-1].distance_to(to), 4.0)
		for i in range(0, r.line.size(), 5):
			assert_lt(float(net.nearest(r.line[i].x, r.line[i].y).dist), 1.0, "%s: Punkt %d liegt auf der Straße" % [id, i])
		for i in range(1, r.line.size()):
			assert_lt(r.line[i].distance_to(r.line[i - 1]), 260.0, "%s: keine Lücke" % id)


func test_ziel_abseits_der_strassen_endet_am_naechsten_punkt() -> void:
	var r := _route(GARAGE, Vector2(-900, 900))
	assert_true(r.active())
	assert_gt(r.length, 100.0)


func test_garage_erreicht_man_ueber_die_einfahrt() -> void:
	# Die Werkbank liegt näher an der Birch Road, halten soll man trotzdem vor dem Tor
	var r := _route(RoadRoutes.STOPS[&"shop"], Vector2(4, -3))
	assert_lt(r.line[-1].distance_to(GARAGE), 1.0)
	# Direkt daneben ist man da, auch wenn der Weg außen herum länger wäre
	r.update(0.1, Vector2(4, 12), INF, r.goal)
	assert_true(r.arrived())


func test_abbiegehinweis_zaehlt_herunter_und_zeigt_die_richtung() -> void:
	# Garage → Altstadt: irgendwo muss man abbiegen
	var r := _route(GARAGE, RoadRoutes.STOPS[&"old_town"])
	assert_false(r.turns.is_empty())
	var first := r.next_turn()
	assert_ne(String(first.road), "")
	r.update(0.1, r._point(first.left * 0.5), INF, r.goal)
	assert_almost_eq(float(r.next_turn().left), first.left * 0.5, 1.0)
	# Hinter der Kreuzung kommt der nächste Hinweis oder keiner mehr
	r.update(0.1, r._point(first.left + NavRoute.PASSED + 2.0), INF, r.goal)
	var next := r.next_turn()
	assert_true(next.is_empty() or next.road != first.road or next.left > 0.0)
	assert_almost_eq(r.left(), r.length - first.left - NavRoute.PASSED - 2.0, 1.0)


func test_rechts_ist_positiv() -> void:
	# Nach Norden fahren und nach Osten abbiegen
	var r := NavRoute.new(net)
	r._add_turn(50.0, PackedVector2Array([Vector2(0, 50), Vector2(0, 0)]), PackedVector2Array([Vector2(0, 0), Vector2(50, 0)]), "Test")
	assert_almost_eq(float(r.turns[0].angle), PI * 0.5, 0.01)
	# Fast geradeaus ist kein Abbiegen
	r._add_turn(50.0, PackedVector2Array([Vector2(0, 50), Vector2(0, 0)]), PackedVector2Array([Vector2(0, 0), Vector2(5, -50)]), "Test")
	assert_eq(r.turns.size(), 1)


func test_abseits_wird_neu_geplant_und_ein_neues_ziel_sofort() -> void:
	var r := _route(GARAGE, RoadRoutes.STOPS[&"shop"])
	var old := r.line.duplicate()
	r.update(0.1, GARAGE, INF, RoadRoutes.STOPS[&"harbor"])
	assert_ne(r.line, old, "neues Ziel")
	old = r.line.duplicate()
	r.update(0.1, Vector2(-300, 19.5), INF, r.goal)
	assert_eq(r.line, old, "nicht bei jedem Schritt neu")
	r.update(NavRoute.REPLAN_S, Vector2(-300, 19.5), INF, r.goal)
	assert_lt(r.line[0].distance_to(Vector2(-300, 19.5)), 4.0, "neu geplant")
	r.update(0.1, GARAGE, INF, Vector2.INF)
	assert_false(r.active(), "ohne Ziel kein Weg")


func test_wenden_und_ankunft() -> void:
	var r := _route(GARAGE, RoadRoutes.STOPS[&"shop"])
	var way := (r._point(6.0) - r._point(0.0)).normalized()
	assert_false(r.wrong_way(way))
	assert_true(r.wrong_way(-way))
	assert_false(r.arrived())
	r.update(0.1, r._point(r.length - 10.0), INF, r.goal)
	assert_true(r.arrived())


func test_hinweise_auf_dem_bildschirm() -> void:
	assert_eq(NavView.hint(null, Vector2.UP, "", "Main Street").big, "Main Street")
	var r := _route(GARAGE, RoadRoutes.STOPS[&"old_town"])
	var way := (r._point(6.0) - r._point(0.0)).normalized()
	assert_eq(NavView.hint(r, way, "Ziel", "").small, r.next_turn().road)
	assert_eq(float(NavView.hint(r, -way, "Ziel", "").angle), PI)
	r.done = r.length
	assert_eq(NavView.hint(r, way, "Ziel", "").small, "Ziel")


func test_karte_dreht_sich_mit_dem_van() -> void:
	var van := Vector2(100, -50)
	for dir: Vector2 in [Vector2.UP, Vector2.RIGHT, Vector2(0.6, 0.8)]:
		var xf := NavView.view_of(van, dir, 160.0)
		assert_almost_eq(xf * van, ANCHOR, Vector2(0.01, 0.01))
		# 10 m voraus liegt bei 160 m Bildbreite 20 Punkte weiter oben
		assert_almost_eq(xf * (van + dir * 10.0), ANCHOR + Vector2(0, -20), Vector2(0.01, 0.01))
	# Wer nach Norden fährt, hat Osten rechts
	assert_gt((NavView.view_of(van, Vector2.UP, 160.0) * (van + Vector2(10, 0))).x, ANCHOR.x)


func test_ziel_geht_vor_lieferung() -> void:
	var parcel := {"kind": MapView.DELIVERY, "pos": Vector2(5, 5)}
	var goal := {"kind": MapView.GOAL, "pos": Vector2(9, 9)}
	assert_eq(NavView.target([] as Array[Dictionary]), Vector2.INF)
	assert_eq(NavView.target([parcel] as Array[Dictionary]), Vector2(5, 5))
	assert_eq(NavView.target([parcel, goal] as Array[Dictionary]), Vector2(9, 9))
	var own := {"kind": MapView.WAYPOINT, "pos": Vector2(3, 3)}
	assert_eq(NavView.target([parcel, goal, own] as Array[Dictionary]), Vector2(3, 3), "selbst gewählt geht vor")


func test_aufloesung_passt_zur_groesse_im_fenster() -> void:
	var near := DashNav.pixels(0.8, 78.0, 2160)
	assert_almost_eq(float(near.x) / near.y, 1.6, 0.001)
	assert_gt(near.x, DashNav.pixels(1.6, 78.0, 2160).x)
	assert_lte(DashNav.pixels(0.1, 78.0, 4000).x, DashNav.MAX_PX)


# --- Tab: Kamera ans Navi -------------------------------------------------------------------

func test_zoom_flies_in_and_back() -> void:
	var z := NavZoom.new()
	assert_false(z.active())
	z.toggle()
	assert_true(z.active(), "schon beim Losfliegen gehört die Kamera dem Navi")
	assert_almost_eq(z.step(NavZoom.IN_S * 0.5), 0.5, 0.01)
	assert_false(z.docked())
	assert_eq(z.step(NavZoom.IN_S), 1.0)
	assert_true(z.docked())
	z.toggle()
	assert_false(z.docked(), "auf dem Rückweg zählt das Bild nicht mehr als angedockt")
	assert_true(z.active())
	assert_eq(z.step(NavZoom.OUT_S + 0.01), 0.0)
	assert_false(z.active())


func test_zoom_wheel_stops_at_both_ends() -> void:
	var z := NavZoom.new()
	z.toggle()
	var before := z.span()
	assert_true(z.wheel(1))
	assert_lt(z.span(), before, "nach vorn drehen holt die Karte heran")
	for i in 10:
		z.wheel(-1)
	assert_eq(z.span(), float(NavZoom.SPANS[-1]))
	assert_false(z.wheel(-1))
	z.reset()
	z.toggle()
	assert_eq(z.span(), before, "beim nächsten Öffnen wieder der normale Maßstab")


func test_zoom_blend_hits_both_poses() -> void:
	var a := Transform3D(Basis(Vector3.UP, 0.4), Vector3(1, 2, 3))
	var b := Transform3D(Basis(Vector3.RIGHT, -0.3), Vector3(4, 5, 6))
	assert_true(NavZoom.blend(a, b, 0.0).is_equal_approx(a))
	assert_true(NavZoom.blend(a, b, 1.0).is_equal_approx(b))


func test_goal_mark_avoids_the_corners() -> void:
	var area := NavView.SIZE
	var compass := area - Vector2(20, 20)
	var right := NavView.keep_inside(Vector2(900, 900), area, 90.0)
	assert_gt(right.distance_to(compass), 13.0 + 13.8, "nicht unter dem Kompass")
	var left := NavView.keep_inside(Vector2(-900, 900), area, 90.0)
	assert_lt(left.y, area.y - 33.0 - 13.8, "nicht über der Entfernung")
	var free := Vector2(150, 100)
	assert_eq(NavView.keep_inside(free, area, 90.0), free, "im Bild bleibt sie, wo sie ist")
