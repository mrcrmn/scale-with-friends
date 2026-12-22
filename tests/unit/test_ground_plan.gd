extends GutTest
## Boden: Beläge laden, Auffahrten verbinden Straße und Haus, Schlaglöcher nur an erlaubten Stellen,
## und alles ist bei jedem Spieler gleich.

var layout: ValleyLayout
var town: TownPlan
var plan: GroundPlan


func before_all() -> void:
	layout = ValleyLayout.new()
	town = TownPlan.new(layout)
	var t := Time.get_ticks_msec()
	plan = GroundPlan.new(town)
	gut.p("GroundPlan: %d Wege, %d Spuren, %d Schlaglöcher, %d Pfade in %d ms" % [plan.ways.ways.size(), plan.wear.marks.size(),
		plan.wear.holes.size(), plan.trails.size(), Time.get_ticks_msec() - t])


func test_belaege_sind_vollstaendig() -> void:
	assert_eq(Surfaces.all().size(), Surfaces.IDS.size())
	for i in Surfaces.IDS.size():
		var s := Surfaces.all()[i]
		assert_eq(s.id, Surfaces.IDS[i], "Datei und Nummer passen zusammen")
		assert_between(s.grip, 0.4, 1.2, "%s: Haftung" % s.id)
		assert_ne(s.roll_sound, &"", "%s: Rollgeräusch" % s.id)
	for w in plan.ways.ways:
		assert_gt(Surfaces.index(w.surface), -1, "Belag %s" % w.surface)


func test_feste_orte_und_haustueren_sind_angebunden() -> void:
	for site: Dictionary in WayPlan.SITES:
		var found := plan.ways.ways.filter(func(w: Dictionary) -> bool: return w.id == site.id)
		assert_eq(found.size(), 1, "%s hat eine Zufahrt" % site.id)
	for lot in town.of_kind(&"house"):
		assert_false(plan.ways.of_lot(lot.id, WayPlan.Kind.PATH).is_empty(), "Weg zur Tür von %s" % lot.id)
	var drives := 0
	var roomy := 0                 # in den Gassen der Altstadt ist vor dem Haus kein Platz
	for lot in town.of_kind(&"house"):
		var road := plan.ways.reach(StreetPlan._before(lot, 0.0, 0.5), TownPlan.front(lot), 24.0)
		roomy += int(not road.is_empty() and road.dist >= 3.4)
		drives += 0 if plan.ways.of_lot(lot.id, WayPlan.Kind.DRIVE).is_empty() else 1
	assert_gt(drives, roomy / 3, "viele Häuser haben eine Auffahrt")


## Weg zur Haustür von Nr. 42 und Einfahrt liegen gleich hoch: Jede Überlappung flimmert, jede Lücke zeigt Gras.
func test_trittsteine_schliessen_buendig_an_die_einfahrt_an() -> void:
	var walk := plan.ways.of_id(&"garage_walk")
	var drive := plan.ways.of_id(&"garage")
	assert_false(walk.is_empty() or drive.is_empty(), "Weg und Einfahrt gibt es")
	if walk.is_empty() or drive.is_empty():
		return
	var edge := -float(drive.half)
	for u: float in [-1.0, 0.0, 1.0]:
		var p := plan.ways.point(walk, 0.0, u * float(walk.half))
		assert_almost_eq(p.x, edge, 0.01, "beginnt genau am Betonrand")
	var t := 0.1
	while t < float(walk.length):
		for u: float in [-1.0, 1.0]:
			assert_lt(plan.ways.point(walk, t, u * float(walk.half)).x, edge, "läuft nicht auf den Beton")
		t += 0.1


func test_freitreppen_haben_unten_und_oben_einen_weg() -> void:
	for f: Vector2 in RoadStructures.STEPS:
		for z: float in [f.x, f.y]:
			var w := plan.ways.of_id(StringName("steps_%d" % z))
			assert_false(w.is_empty(), "Weg an der Treppe bei z = %d" % z)
			if not w.is_empty():
				assert_eq((w.line as PackedVector2Array)[-1], Vector2(RoadStructures.STEPS_X, z))


## Von der Fahrbahn bis ans Haus: Anfang am Straßenrand, Ende am Gebäude, dazwischen kein Sprung.
func test_auffahrten_verbinden_strasse_und_haus_lueckenlos() -> void:
	var net := layout.roads
	for w in plan.ways.ways:
		if int(w.road) < 0:
			continue
		var line: PackedVector2Array = w.line
		var mid := net.nearest_on(w.road, line[0])
		assert_almost_eq(float(mid.dist), net.half_at(w.road, mid.s), 0.03, "%s beginnt am Fahrbahnrand" % w.id)
		if w.lot != &"":
			for lot in town.lots:
				if lot.id == String(w.lot):
					var foot := TownPlan.footprint(lot).grow(0.05 if w.kind == WayPlan.Kind.DRIVE else 0.5)
					var beside := foot.grow(WayPlan.GABLE + 2.2)
					assert_true(beside.has_point(line[-1]), "%s endet am Haus" % w.id)
		var last: Array = []
		var t := WayPlan.start(w)
		while t <= float(w.length):
			var row: Array = []
			for u: float in [-1.0, 0.0, 1.0]:
				var p := plan.ways.point(w, t, u * WayPlan.half_at(w, t))
				row.append(Vector3(p.x, plan.ways.height(w, t, p, layout.height), p.y))
			for i in 3:
				var p: Vector3 = row[i]
				assert_gt(p.y, layout.height(p.x, p.z) + 0.005, "%s taucht bei %.1f m ab" % [w.id, t])
				if not last.is_empty():
					var step := p - (last[i] as Vector3)
					if absf(step.y) > 0.06 or Vector2(step.x, step.z).length() > 0.8:
						fail_test("%s springt bei %.1f m um %s" % [w.id, t, step])
						return
			last = row
			t += 0.25


func test_auffahrten_bleiben_frei() -> void:
	for w in plan.ways.ways:
		var t := StreetPlan.WALK
		while t < float(w.length) - 0.6:
			for u: float in [-1.0, 1.0]:
				var p := plan.ways.point(w, t, u * float(w.half))
				assert_false(layout.roads.on_road(p.x, p.y, -0.1) and t > 3.0, "%s kreuzt eine Straße" % w.id)
				for lot in town.lots:
					assert_false(TownPlan.footprint(lot).grow(-0.1).has_point(p), "%s läuft durch %s" % [w.id, lot.id])
			t += 1.0


func test_schlagloecher_nur_wo_sie_duerfen() -> void:
	assert_gt(plan.wear.holes.size(), 3, "es gibt welche")
	for h in plan.wear.holes:
		assert_true(plan.wear.may_break(h.road, h.s))
		var p: Vector2 = h.p
		assert_gt(p.distance_to(Vector2.ZERO), 80.0, "Startbereich bleibt heil")
		for j in layout.roads.junctions:
			assert_gt(p.distance_to(j.pos), 12.0, "nicht auf Kreuzungen")
		for w in plan.ways.ways:
			assert_true(int(w.road) < 0 or p.distance_to(w.line[0]) > 5.0 or w.kind == WayPlan.Kind.PATH, "nicht vor %s" % w.id)
		assert_lt(h.depth, 0.08, "spürbar, aber fair")
		assert_almost_eq(plan.wear.dip(Vector3(p.x, h.y, p.y)), h.depth, 0.001, "in der Mitte am tiefsten")
		assert_eq(plan.wear.dip(Vector3(p.x, h.y + 5.0, p.y)), 0.0, "nur auf dieser Ebene")
		assert_lt(float(h.size.x) * 2.0, float(layout.roads.roads[h.road].half) - 1.0, "man kann ausweichen")


func test_gleicher_boden_bei_allen_spielern() -> void:
	var again := GroundPlan.new(TownPlan.new(ValleyLayout.new()))
	assert_eq(again.ways.ways, plan.ways.ways)
	assert_eq(again.wear.marks, plan.wear.marks)
	assert_eq(again.wear.sections, plan.wear.sections)
	assert_eq(again.trails, plan.trails)


func test_belag_unter_den_raedern() -> void:
	assert_true(String(plan.surface_at(Vector3(20, 0, 19.5)).id).begins_with("asphalt"), "Main Street")
	assert_eq(plan.surface_at(Vector3(0, 0, 9)).id, &"concrete", "Einfahrt der Garage")
	assert_eq(plan.surface_at(Vector3(0, 0, 0)).id, &"concrete", "Garage")
	assert_eq(plan.surface_at(Vector3(TownPlan.HALL.x, 0, 12)).id, &"asphalt_patched", "Hof der Halle")
	assert_eq(plan.surface_at(Vector3(20, 0, -40)).id, &"grass", "Wiese")


func test_belaege_wechseln_auf_der_strasse() -> void:
	for ri in layout.roads.roads.size():
		var last := {}
		var at := 0.0
		for sec: Dictionary in plan.wear.sections[ri]:
			assert_eq(float(sec.from), at, "Abschnitte schließen an")
			assert_true(sec.surface != last.get("surface") or sec.age != last.age or sec.surface == &"gravel", "nach einer Naht kommt ein anderer Belag")
			last = sec
			at = sec.to
		assert_eq(at, float(layout.roads.roads[ri].length), "bis zum Ende")


func test_kreuzungen_sind_in_einem_zug_asphaltiert() -> void:
	var net := layout.roads
	for j in net.junctions:
		var host := plan.wear.section_at(j.host, net.nearest_on(j.host, j.pos).s)
		for ri: int in j.roads:
			var s: float = net.nearest_on(ri, j.pos).s
			var sec := plan.wear.section_at(ri, clampf(s, 0.5, float(net.roads[ri].length) - 0.5))
			if host.surface != &"gravel" and sec.surface != &"gravel":
				assert_eq([sec.surface, sec.age, sec.walk], [host.surface, host.age, host.walk], "%s an der Kreuzung bei %s" % [net.roads[ri].id, j.pos])


func test_bodenabfrage_fuer_reifen() -> void:
	var hole: Dictionary = plan.wear.holes[0]
	var p := Vector3(hole.p.x, hole.y, hole.p.y)
	assert_between(plan.surface_at(p).grip, 0.7, 1.1, "Belag am Schlagloch")
	assert_almost_eq(plan.dip(p), float(hole.depth), 0.01, "Schlagloch")
	assert_almost_eq(plan.dip(Vector3(0, 0, 9)), 0.0, 0.01, "Einfahrt ist eben")
