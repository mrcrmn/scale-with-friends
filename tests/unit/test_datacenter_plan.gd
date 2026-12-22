extends GutTest
## Grundstück des Rechenzentrums: Anlagen, Anhängerplätze und Fahrwege kommen sich nicht in die Quere.

const VAN := Vector2(2.1, 5.0)            ## Breite, Länge mit etwas Luft
const HITCH := 2.5                        ## Kupplung hinter der Mitte des Vans
const AXLE := 4.6                         ## Achse des Anhängers hinter der Kupplung
const STEP := 0.25


func _house() -> Rect2:
	var out := Vector2(DatacenterPlan.INNER.x, DatacenterPlan.INNER.z) * 0.5 + Vector2.ONE * DatacenterPlan.WALL
	return Rect2(-out, out * 2.0)


## Alles, was im Hof fest steht (von oben); Zaunseiten als dünne Streifen.
func _blocks() -> Array[Rect2]:
	var out: Array[Rect2] = [_house(), DatacenterPlan.TRAFO]
	for c in DatacenterPlan.CHILLERS:
		out.append(Rect2(c - Vector2(DatacenterPlan.CHILLER.x, DatacenterPlan.CHILLER.z) * 0.5, Vector2(DatacenterPlan.CHILLER.x, DatacenterPlan.CHILLER.z)))
	out.append(Rect2(Vector2(DatacenterPlan.FEED_POINT.x - 0.6, -0.8), Vector2(0.6, 1.6)))
	var lot := DatacenterPlan.LOT
	var wide := lot.size.x * 0.5 - DatacenterPlan.GATE_HALF
	out.append(Rect2(lot.position, Vector2(lot.size.x, 0.1)))
	out.append(Rect2(lot.position, Vector2(0.1, lot.size.y)))
	out.append(Rect2(Vector2(lot.end.x, lot.position.y), Vector2(0.1, lot.size.y)))
	out.append(Rect2(Vector2(lot.position.x, lot.end.y), Vector2(wide, 0.1)))
	out.append(Rect2(Vector2(DatacenterPlan.GATE_HALF, lot.end.y), Vector2(wide, 0.1)))
	return out


func _pose(at: Vector2, dir: Vector2) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, atan2(-dir.x, -dir.y)), Vector3(at.x, 0, at.y))


func _hits(xf: Transform3D, size: Vector2, r: Rect2) -> bool:
	var c := r.get_center()
	return TurnkeyPlan.overlap(xf, size * 0.5, Transform3D(Basis(), Vector3(c.x, 0, c.y)), r.size * 0.5)


## Punkte entlang der Ecken mit ausgerundeten Kurven.
func _smooth(corners: PackedVector2Array, radius: float) -> PackedVector2Array:
	var line := PackedVector2Array([corners[0]])
	for i in range(1, corners.size() - 1):
		var u := (corners[i - 1] - corners[i]).normalized()
		var v := (corners[i + 1] - corners[i]).normalized()
		var mid := corners[i] + (u + v) * radius
		for k in 13:
			var t := k / 12.0 * PI * 0.5
			line.append(mid - v * radius * cos(t) - u * radius * sin(t))
	line.append(corners[-1])
	var out := PackedVector2Array()
	for i in line.size() - 1:
		var n := maxi(1, ceili(line[i].distance_to(line[i + 1]) / STEP))
		for k in n:
			out.append(line[i].lerp(line[i + 1], float(k) / n))
	return out


func test_anhaengerplaetze_liegen_frei_auf_dem_grundstueck() -> void:
	assert_eq(DatacenterPlan.TRAILER_PADS.size(), 4)
	for i in DatacenterPlan.TRAILER_PADS.size():
		var pad := DatacenterPlan.TRAILER_PADS[i]
		assert_true(DatacenterPlan.LOT.has_point(Vector2(pad.origin.x, pad.origin.z)))
		for r in _blocks():
			assert_false(_hits(pad, DatacenterPlan.TRAILER + Vector2(1.0, 1.0), r), "Platz %d stößt an %s" % [i, r])
		for k in range(i + 1, DatacenterPlan.TRAILER_PADS.size()):
			assert_gte(absf(pad.origin.x - DatacenterPlan.TRAILER_PADS[k].origin.x) - DatacenterPlan.TRAILER.x, 1.6, "dazwischen kommt ein Blob durch")


## Der Van zieht den Anhänger durchs Tor auf den Platz, auch wenn alle anderen belegt sind.
func test_van_kommt_mit_anhaenger_hinein() -> void:
	for n in DatacenterPlan.TRAILER_PADS.size():
		var stop := DatacenterPlan.TRAILER_PADS[n].origin.z - DatacenterPlan.TRAILER.y * 0.5 - HITCH
		var route := DatacenterPlan.trailer_route(n)
		var path := _smooth(PackedVector2Array([route[0], route[1], route[2], Vector2(route[2].x, stop)]), 8.0)
		var axle := path[0] + Vector2(0, HITCH + AXLE)
		var clear := true
		var pose := Transform3D()
		for i in path.size() - 1:
			var dir := (path[i + 1] - path[i]).normalized()
			var hitch := path[i] - dir * HITCH
			axle = hitch + (axle - hitch).normalized() * AXLE
			var ahead := (hitch - axle).normalized()
			pose = _pose(hitch - ahead * DatacenterPlan.TRAILER.y * 0.5, ahead)
			for r in _blocks():
				clear = clear and not _hits(_pose(path[i], dir), VAN, r) and not _hits(pose, DatacenterPlan.TRAILER, r)
			for k in DatacenterPlan.TRAILER_PADS.size():
				if k != n:
					clear = clear and not _hits(pose, DatacenterPlan.TRAILER, _pad_rect(k))
		assert_true(clear, "Platz %d: nirgends angestoßen" % n)
		assert_almost_eq(pose.origin.x, DatacenterPlan.TRAILER_PADS[n].origin.x, 0.3, "Platz %d: Anhänger steht gerade" % n)
		assert_almost_eq(pose.origin.z, DatacenterPlan.TRAILER_PADS[n].origin.z, 0.5)


## Ohne Anhänger geht es hinter dem Haus herum hinaus, während alle vier Plätze belegt sind.
func test_van_kommt_ohne_anhaenger_wieder_hinaus() -> void:
	for n in DatacenterPlan.TRAILER_PADS.size():
		var route := DatacenterPlan.trailer_route(n)
		var stop := DatacenterPlan.TRAILER_PADS[n].origin.z - DatacenterPlan.TRAILER.y * 0.5 - HITCH - 0.3
		var path := _smooth(PackedVector2Array([Vector2(route[2].x, stop)]) + route.slice(3), 6.0)
		var clear := true
		for i in path.size() - 1:
			var van := _pose(path[i], (path[i + 1] - path[i]).normalized())
			for r in _blocks():
				clear = clear and not _hits(van, VAN, r)
			for k in DatacenterPlan.TRAILER_PADS.size():
				clear = clear and not _hits(van, VAN, _pad_rect(k))
		assert_true(clear, "Platz %d: Weg hinaus ist frei" % n)


func _pad_rect(k: int) -> Rect2:
	var o := DatacenterPlan.TRAILER_PADS[k].origin
	return Rect2(Vector2(o.x, o.z) - DatacenterPlan.TRAILER * 0.5, DatacenterPlan.TRAILER)


func test_anschluss_liegt_an_der_ostwand() -> void:
	var wall := _house().end.x
	assert_between(DatacenterPlan.FEED_POINT.x - wall, 0.3, 1.0)
	assert_lt(absf(DatacenterPlan.FEED_POINT.z), DatacenterPlan.INNER.z * 0.5)


## Gegenprobe: Die Prüfung oben meldet einen Van, der zu weit innen fährt oder am Zaun hängt.
func test_pruefung_erkennt_hindernisse() -> void:
	for at: Vector2 in [Vector2(17.6, 13.0), Vector2(-43.5, 0.0), Vector2(-25.0, 0.0), Vector2(7.0, 33.4)]:
		assert_true(_blocks().any(func(r: Rect2) -> bool: return _hits(_pose(at, Vector2(0, -1)), VAN, r)), "Van bei %s stößt an" % at)
