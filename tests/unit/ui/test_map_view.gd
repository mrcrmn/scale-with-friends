extends GutTest
## Karten-App: Ausschnitt, Umrechnung und Maßstab.


func test_ausschnitt_folgt_und_stoppt_am_rand() -> void:
	var v := MapView.view_rect(Vector2(0.5, 0.5), 2.0)
	assert_almost_eq(v.position, Vector2(0.25, 0.25), Vector2(0.001, 0.001))
	assert_almost_eq(v.size.x, 0.5, 0.001)
	# Am Rand nicht über die Karte hinaus
	v = MapView.view_rect(Vector2(0.02, 0.98), 4.0)
	assert_almost_eq(v.position.x, 0.0, 0.001)
	assert_almost_eq(v.end.y, 1.0, 0.001)
	# Zoom 1 zeigt immer alles
	v = MapView.view_rect(Vector2(0.9, 0.1), 1.0)
	assert_eq(v, Rect2(0, 0, 1, 1))


## Große Karte im Telefon: höher als breit, aber nichts verzerrt.
func test_hohes_fenster_zeigt_mehr_statt_zu_verzerren() -> void:
	var px := Vector2(350, 610)
	for zoom: float in MapView.ZOOMS:
		var v := MapView.view_rect(Vector2(0.9, 0.5), zoom, px)
		assert_almost_eq(v.size.x / px.x, v.size.y / px.y, 0.0001, "Zoom %s" % zoom)
		assert_true(Rect2(0, 0, 1, 1).grow(0.0001).encloses(v))
	assert_almost_eq(MapView.view_rect(Vector2(0.5, 0.5), 2.5, px).size.x, 0.4, 0.001, "quer wie die kleine")


func test_weltpunkt_auf_dem_bildschirm() -> void:
	var view := MapView.view_rect(MapPainter.to_uv(Vector2(100, -50)), 4.0)
	var px := Vector2(350, 350)
	assert_almost_eq(MapView.to_screen(Vector2(100, -50), view, px), px * 0.5, Vector2(0.01, 0.01))
	# Osten ist rechts, Norden (−Z) oben
	assert_gt(MapView.to_screen(Vector2(150, -50), view, px).x, 175.0)
	assert_lt(MapView.to_screen(Vector2(100, -100), view, px).y, 175.0)


func test_massstab_ist_rund() -> void:
	assert_eq(MapView.scale_meters(2.0, 100.0), 200.0)
	assert_eq(MapView.scale_meters(0.5, 100.0), 50.0)
	assert_eq(MapView.scale_meters(20.0, 100.0), 1000.0)


func test_ohne_welt_keine_markierungen() -> void:
	assert_true(MapView.collect(null).is_empty())


func test_entfernung_auf_schildern() -> void:
	assert_eq(RoadBuilder.distance_text(86.0), "90 m")
	assert_eq(RoadBuilder.distance_text(940.0), "940 m")
	assert_eq(RoadBuilder.distance_text(1319.0), "1.3 km")


func _mark(kind: StringName, pos: Vector2, label := "") -> Dictionary:
	return {"kind": kind, "pos": pos, "label": label, "icon": "goal", "color": Color.WHITE}


func test_legende_ziel_zuerst_dann_orte_nach_entfernung() -> void:
	var all: Array[Dictionary] = [_mark(Places.PIN, Vector2(0, 900), "Fern"), _mark(Places.AREA, Vector2.ZERO, "Gebiet"),
		_mark(Places.PIN, Vector2(0, 86), "Nah"), _mark(MapView.DELIVERY, Vector2(0, 500), "GPU"),
		_mark(MapView.GOAL, Vector2(0, 700), "Ziel"), _mark(MapView.ME, Vector2.ZERO)]
	var rows := MapView.legend(all)
	assert_eq(rows.map(func(r: Dictionary) -> String: return r.title), ["Next: Ziel", "Delivery: GPU", "Nah", "Fern"])
	assert_eq(rows[2].dist_text, "90 m")
	assert_eq(MapView.nearest_place(all), "Nah · 90 m")


func test_legende_ohne_eigenen_blob() -> void:
	var all: Array[Dictionary] = [_mark(Places.PIN, Vector2(0, 86), "Nah")]
	assert_true(MapView.legend(all).is_empty())
	assert_eq(MapView.nearest_place(all), "Valley County")
