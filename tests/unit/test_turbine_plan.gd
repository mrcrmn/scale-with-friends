extends GutTest
## Gasturbinen in der Welt, ohne Szene: Plätze beim Verleih und am Rechenzentrum, Wege der Kabel, Texte
## der Karte im Laptop.


func _flat(_x: float, _z: float) -> float:
	return 3.0


func test_plaetze_beim_verleih_liegen_im_hof_und_lassen_luft() -> void:
	for n in TurbineFleet.MAX:
		var bay := TurbinePlan.bay(n, _flat)
		assert_eq(bay.origin.y, 3.0)
		for at: Vector3 in [Trailer.HITCH, Vector3(1.0, 0, 2.1), Vector3(-1.0, 0, 2.1)]:
			var p := bay * at
			assert_true(TurbinePlan.YARD.has_point(Vector2(p.x, p.z)), "Platz %d ragt hinaus: %s" % [n, p])
		if n > 0:
			assert_gt(bay.origin.distance_to(TurbinePlan.bay(n - 1, _flat).origin) - Trailer.BOX.size.x, 2.0, "dazwischen kommt man an Tafel und Stutzen")


func test_vor_der_deichsel_ist_platz_fuer_den_van() -> void:
	var valley := ValleyLayout.new()
	var town := TownPlan.new(valley)
	for n in TurbineFleet.MAX:
		var bay := TurbinePlan.bay(n, valley.height)
		var van := bay * Vector3(0, 0, Trailer.HITCH.z - Trailer.BALL.z)
		assert_almost_eq(valley.height(van.x, van.z), bay.origin.y, 0.05, "eben bis unter den Van")
		var room := Rect2(van.x - 3.0, van.z - 1.4, 6.0, 2.8)
		for lot in town.lots:
			assert_false(TownPlan.footprint(lot).intersects(room), "%s steht im Weg" % lot.kind)


func test_verleih_ist_reserviert_und_hat_eine_zufahrt() -> void:
	assert_true(TownPlan.RESERVED.has(TurbinePlan.YARD), "TownPlan hält den Hof frei")
	var site: Array = WayPlan.SITES.filter(func(s: Dictionary) -> bool: return s.id == &"turbines")
	assert_eq(site.size(), 1)
	assert_almost_eq(float(site[0].at.x), TurbinePlan.YARD.position.x, 0.01, "beginnt an der Hofkante")


func test_stellplatz_wird_erkannt() -> void:
	for n in TurbineFleet.MAX:
		assert_eq(TurbinePlan.pad_at(TurbinePlan.pad(n).origin + Vector3(0.4, 0.1, -0.8)), n)
		assert_true(TurbinePlan.in_reach(TurbinePlan.pad(n).origin), "Kabel reicht von Platz %d" % n)
	assert_eq(TurbinePlan.pad_at(TurbinePlan.bay(0, _flat).origin), -1)
	assert_false(TurbinePlan.in_reach(TurbinePlan.bay(0, _flat).origin))


func test_dose_im_blick_oder_die_naechste_freie() -> void:
	var none: Array[int] = []
	for k in TurbineFleet.MAX:
		var at := TurbinePlan.socket(k)
		assert_eq(TurbinePlan.pick_socket(at.origin, none), k)
		assert_almost_eq((at.basis * Vector3.FORWARD).x, -1.0, 0.001, "Kontakte zeigen in den Kasten")
	var taken: Array[int] = [1, 2]
	assert_eq(TurbinePlan.pick_socket(TurbinePlan.socket(1).origin, taken), 0)
	var all: Array[int] = [0, 1, 2, 3]
	assert_eq(TurbinePlan.pick_socket(TurbinePlan.socket(1).origin, all), -1)


func test_liegende_kabel_reichen_und_kreuzen_keinen_anhaenger() -> void:
	for n in TurbineFleet.MAX:
		var pad := TurbinePlan.pad(n)
		var way := TurbinePlan.cable_way(pad * TrailerModel.CABLE_EXIT, TurbinePlan.socket(n) * Vector3(0, 0.036, 0.1), n, pad.origin.y)
		assert_lt(CableRope.length_of(way), TurbineLine.LENGTH, "Platz %d" % n)
		assert_lt(CableRope.length_of(TurbinePlan.hose_way(TurbinePlan.tank() * FuelStation.DRUM, pad * TrailerModel.FILLER, pad.origin.y)), TurbineLine.LENGTH)
		for other in TurbineFleet.MAX:
			for p in CableRope.spread(way, 60):
				var lp := TurbinePlan.pad(other).affine_inverse() * p
				assert_false(absf(lp.x) < 0.9 and lp.z > -1.5 and lp.z < 2.0, "Kabel %d läuft durch Anhänger %d bei %s" % [n, other, lp])


func test_aufrollen_kuerzt_von_hinten() -> void:
	var way := PackedVector3Array([Vector3.ZERO, Vector3(2, 0, 0), Vector3(2, 0, 3)])
	assert_eq(TurbineLine.cut(way, 3.0), PackedVector3Array([Vector3.ZERO, Vector3(2, 0, 0), Vector3(2, 0, 1)]))
	assert_eq(TurbineLine.cut(way, 0.5), PackedVector3Array([Vector3.ZERO, Vector3(0.5, 0, 0)]))
	assert_eq(TurbineLine.cut(way, 9.0), way)


func test_lage_uebersteht_spielstand() -> void:
	var pose := Transform3D(Basis.from_euler(Vector3(0.05, 1.2, -0.03)), Vector3(-400.5, 12.25, 88.0))
	var back := TurbineSource.unpack_pose(TurbineSource.pack_pose(pose))
	assert_true(back.is_equal_approx(pose))


# --- Karte im Laptop --------------------------------------------------------------------------------

func _snap(sources: Array, rented := true) -> Dictionary:
	return {"sources": sources, "stats": {"available": 100000.0}, "sites": [{"id": TurbineFleet.SITE, "rented": rented, "building": false}]}


func _public(changes := {}) -> Dictionary:
	var t := SourceRoster.make(TurbineFleet.KIND) as TurbineSource
	t.id = &"turbine_1"
	t.title = "Gas turbine 1"
	var d := t.public()
	d.merge(changes, true)
	return d


func test_karte_erscheint_erst_mit_dem_rechenzentrum() -> void:
	assert_false(TurbineView.build(_snap([], false)).show)
	var d := TurbineView.build(_snap([]))
	assert_true(d.show)
	assert_true(d.can_rent, "100.000 € reichen für einen Miettag")
	assert_false(d.can_buy)
	assert_eq(d.count_text, "0 / 4")
	assert_ne(TurbineView.build(_snap([_public(), _public(), _public(), _public()])).problem, "", "die fünfte gibt es nicht")


func test_karte_sagt_was_zu_tun_ist() -> void:
	var seen := {}
	for c: Dictionary in [{}, {"at": [0.0, 0.0, 0.0, 0.0, 0.0, 0.0]}, {"towed": true, "at": [0.0, 0.0, 0.0, 0.0, 0.0, 0.0]},
			{"at": [0.0, 0.0, 0.0, 0.0, 0.0, 0.0], "socket": 0, "state": TurbineSource.RUNNING}, {"at": [0.0, 0.0, 0.0, 0.0, 0.0, 0.0], "socket": 0, "state": TurbineSource.DRY, "fuel": 0.0},
			{"at": [0.0, 0.0, 0.0, 0.0, 0.0, 0.0], "socket": 0, "state": TurbineSource.OFF}]:
		var r: Dictionary = TurbineView.build(_snap([_public(c)])).rows[0]
		seen[r.state_text] = true
		assert_ne(String(r.hint), "")
		assert_eq(r.can_return, not c.has("socket") and not c.has("towed"), r.state_text)
	assert_eq(seen.size(), 6, "sechs Lagen, sechs Texte: %s" % [seen.keys()])
