extends Node
## Messfahrt (gestartet von tools/drive_test.gd): Ein echter Van (Fahrphysik, Gelände, Brücken, Tunnel, Gebäude) fährt Wege durch das
## Straßennetz ab, ohne Fenster und schneller als Echtzeit. Meldet Fahrzeit, Tempo und Ladung.
##
##   $GODOT --headless --fixed-fps 60 --path . -s tools/drive_test.gd -- [auswahl …] [--cargo]
##
## Auswahl: "garage>harbor" (schnellster Weg), "garage>harbor!" (zweiter Weg),
## "garage>campus@rattle" (über eine bestimmte Straße), "climb" (Anfahren an
## der steilsten Stelle jeder Straße, beide Richtungen), ohne Auswahl alles ab der Garage. --cargo: acht
## Serverkisten im Laderaum. --trailer: mit Turbinen-Anhänger am Haken. Endet mit Exit-Code 1, wenn eine Fahrt scheitert.

const TIMEOUT := 400.0
const STUCK := 8.0              ## so lange unter Schritttempo gilt als liegen geblieben
const CRATES := 8

var layout: ValleyLayout
var routes: RoadRoutes
var van: Van
var stage: Node3D
var crates: Array[Prop] = []
var loaded := false
var trailer: Trailer
var failed := 0


func _ready() -> void:
	var picks := Array(OS.get_cmdline_user_args())
	loaded = "--cargo" in picks
	picks.erase("--cargo")
	if "--trailer" in picks:
		picks.erase("--trailer")
		trailer = Trailer.new()
	stage = Node3D.new()
	add_child(stage)
	var cam := Camera3D.new()
	stage.add_child(cam)
	var terrain := ValleyTerrain.make()
	stage.add_child(terrain)
	terrain.set_camera(cam)
	layout = ValleyLayout.new()
	routes = RoadRoutes.new(layout.roads)
	var town := TownPlan.new(layout)
	stage.add_child(RoadStructures.new(layout))
	stage.add_child(RoadSigns.new(layout, town))
	stage.add_child(Signals.new(layout, town))
	stage.add_child(Scenery.new(town))
	stage.add_child(Landmarks.new(layout, town))
	var ground := GroundPlan.new(town)
	van = Van.new()
	van.surface_provider = ground.surface_at
	van.dip_provider = ground.dip
	stage.add_child(van)
	van.apply_panels([false, false, false])
	if trailer:
		trailer.surface_provider = ground.surface_at
		stage.add_child(trailer)
		trailer.hitch(van, true)
	for i in 5:
		await get_tree().physics_frame
	if picks.is_empty():
		for id: StringName in RoadRoutes.GOALS:
			picks.append("garage>%s" % id)
			picks.append("garage>%s!" % id)
	for pick: String in picks:
		if pick == "climb":
			await _climbs()
			continue
		var over := pick.get_slice("@", 1) if "@" in pick else ""
		var ends := pick.get_slice("@", 0).trim_suffix("!").split(">")
		var a: Vector2 = RoadRoutes.STOPS[StringName(ends[0])]
		var b: Vector2 = RoadRoutes.STOPS[StringName(ends[1])]
		var legs := routes.via(a, b, over) if over != "" else (routes.alternative(a, b) if pick.ends_with("!") else routes.find(a, b))
		var r := await _drive(routes.drive(legs))
		_report(pick, legs, r)
	print("MESSFAHRT %s" % ("OK" if failed == 0 else "%d FEHLER" % failed))
	get_tree().quit(0 if failed == 0 else 1)


func _report(label: String, legs: Array[Dictionary], r: Dictionary) -> void:
	var names: PackedStringArray = []
	for leg in legs:
		names.append(layout.roads.roads[leg.road].id)
	if r.error != "":
		failed += 1
	print("%-22s %5.0f m  %5.1f s (geschätzt %3.0f)  max %3.0f km/h  Abstand %.1f m bei %s  Luft %.1f s  Kisten %d/%d  %s  %s" % [
		label, routes.length(legs), r.time, routes.time(legs), r.top, r.off, r.where.round(), r.air, r.crates, crates.size(), ">".join(names), r.error])
	if trailer:
		print("%-22s Anhänger: Knick bis %.0f°  Neigung %.2f  Räder in der Luft %.1f s  Haken %.3f m" % ["", r.fold, r.lean, r.hop, r.gap])


## Van auf die Straße stellen, Ladung hineinlegen, ausfedern lassen.
func _set_up(pos: Vector3, dir: Vector3) -> void:
	for c in crates:
		c.queue_free()
	crates.clear()
	van.auto_input = {"handbrake": 1.0}
	var z := -dir.normalized()
	var x := Vector3.UP.cross(z).normalized()
	van.place(Transform3D(Basis(x, z.cross(x), z), pos + Vector3.UP * 0.35))
	if trailer:
		trailer.snap()
	await get_tree().physics_frame
	if loaded:
		var data := ItemDB.get_item(&"kiste_server")
		for i in CRATES:
			var at := Vector3(-0.34 if i % 2 == 0 else 0.34, VanBody.CARGO_FLOOR + 0.17 + 0.31 * (i / 4), 0.72 if (i / 2) % 2 == 0 else 1.62)
			var p := Prop.create(ItemInstance.new(data, 9000 + i))
			stage.add_child(p)
			p.global_transform = van.cargo_transform(at)
			crates.append(p)
	for i in 150:
		await get_tree().physics_frame


func _aboard() -> int:
	var n := 0
	for c in crates:
		var lp := van.global_transform.affine_inverse() * c.global_position
		if absf(lp.x) < 1.0 and lp.y > 0.3 and lp.y < 2.2 and lp.z > -0.8 and lp.z < 2.5:
			n += 1
	return n


## Fährt die Punkte ab: lenkt auf einen Punkt voraus, hält das Tempo des Wegs.
func _drive(pts: Array[Dictionary]) -> Dictionary:
	var out := {"time": 0.0, "top": 0.0, "off": 0.0, "where": Vector3.ZERO, "air": 0.0, "crates": 0, "error": "",
		"fold": 0.0, "lean": 1.0, "hop": 0.0, "gap": 0.0}
	if pts.size() < 3:
		out.error = "kein Weg"
		return out
	await _set_up(pts[0].pos, pts[1].pos - pts[0].pos)
	var i := 0
	var slow := 0.0
	var dt := 1.0 / Engine.physics_ticks_per_second
	while true:
		await get_tree().physics_frame
		out.time += dt
		var pos := van.global_position
		while i < pts.size() - 1 and _flat(pts[i + 1].pos - pos).length() < _flat(pts[i].pos - pos).length():
			i += 1
		var v := absf(van.speed)
		var ahead := i
		var reach := clampf(4.5 + v * 0.42, 6.0, 13.0)
		while ahead < pts.size() - 1 and _flat(pts[ahead].pos - pos).length() < reach:
			ahead += 1
		var want: float = maxf(pts[mini(i + 1, pts.size() - 1)].v, 2.5)
		if i >= pts.size() - 3:
			break
		var fwd := _flat(-van.global_basis.z).normalized()
		var to := (layout.roads.past_rings(_flat(pos), _flat(pts[ahead].pos)) - _flat(pos)).normalized()
		want = minf(want, layout.roads.ring_pace(_flat(pos)))
		var steer := clampf(fwd.angle_to(to) * 2.6, -1.0, 1.0)
		var err := want - van.speed
		van.auto_input = {"steer": steer, "throttle": clampf(err * 0.6 + 0.25, 0.0, 1.0) if err > -0.6 else 0.0, "brake": clampf(-err * 0.25, 0.0, 1.0) if err < -1.2 else 0.0}
		out.top = maxf(out.top, van.km_h())
		var side := _segment_distance(pos, pts[i].pos, pts[mini(i + 1, pts.size() - 1)].pos)
		if side > out.off:
			out.off = side
			out.where = pos
		if van._grounded_count == 0:
			out.air += dt
		if trailer:
			out.fold = maxf(out.fold, absf(rad_to_deg(trailer.fold_to(van))))
			out.lean = minf(out.lean, trailer.global_basis.y.y)
			out.gap = maxf(out.gap, trailer.gap(van))
			out.hop += dt if trailer.wheels_down() == 0 else 0.0
			if trailer.global_basis.y.y < 0.4:
				out.error = "Anhänger umgekippt bei %s" % trailer.global_position.round()
		slow = slow + dt if v < 0.8 else 0.0
		if slow > STUCK:
			out.error = "liegen geblieben bei %s" % pos.round()
		elif side > 12.0 or pos.y < pts[i].pos.y - 6.0:
			out.error = "abgekommen bei %s" % pos.round()
		elif van.global_basis.y.y < 0.3:
			out.error = "umgekippt bei %s" % pos.round()
		elif out.time > TIMEOUT:
			out.error = "zu langsam"
		if out.error != "":
			if trailer:
				for b: Node in trailer.touching():
					print("Anhänger berührt: ", b.get_parent().name, "/", b.name, " ", (b as Node3D).global_position.round())
			break
	out.crates = _aboard()
	return out


## Anfahren aus dem Stand an der steilsten Stelle jeder Straße, bergauf.
func _climbs() -> void:
	var net := layout.roads
	for ri in net.roads.size():
		var r: Dictionary = net.roads[ri]
		var best := 0.0
		var at := 0.0
		var s := 6.0
		while s < r.length - 12.0:
			var g := (net.height_on(ri, s + 6.0) - net.height_on(ri, s)) / 6.0
			if absf(g) > absf(best):
				best = g
				at = s
			s += 2.0
		if absf(best) < 0.03:
			continue
		var up := signf(best)
		var from := at if up > 0.0 else at + 6.0
		var p := net.point_at(ri, from)
		var q := net.point_at(ri, from + up * 4.0)
		var a := Vector3(p.x, net.height_on(ri, from), p.y)
		var b := Vector3(q.x, net.height_on(ri, from + up * 4.0), q.y)
		await _set_up(a, b - a)
		var start := van.global_position
		van.auto_input = {"throttle": 1.0}
		for k in 4 * Engine.physics_ticks_per_second:
			await get_tree().physics_frame
		var way := (van.global_position - start).dot((b - a).normalized())
		if way < 6.0:
			failed += 1
		print("Anfahren %-10s %4.1f %%  nach 4 s %5.1f m, %3.0f km/h  %s" % [r.id, absf(best) * 100.0, way, van.km_h(), "" if way >= 6.0 else "SCHAFFT ES NICHT"])


static func _flat(v: Vector3) -> Vector2:
	return Vector2(v.x, v.z)


static func _segment_distance(p: Vector3, a: Vector3, b: Vector3) -> float:
	return Geometry2D.get_closest_point_to_segment(_flat(p), _flat(a), _flat(b)).distance_to(_flat(p))
