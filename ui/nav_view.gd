class_name NavView
extends Control
## Bild des Navis im Van: Karte in Fahrtrichtung, der Weg zum nächsten Ziel, oben der nächste
## Abbiegehinweis und unten die Entfernung. Straßen und Häuser zeichnet es als Flächen aus den
## Kartendaten, damit sie auch nah dran scharf bleiben; das gebackene Kartenbild liefert nur Wiese
## und Wasser darunter. Gerechnet wird in SIZE, die echte Auflösung legt DashNav fest. Sitzt man
## mit der Kamera direkt davor (near), ist die Fläche doppelt so groß: mehr Karte, dazu Ortsnamen.

const SIZE := Vector2(320, 200)
const BAR := 56.0                          ## Höhe des Hinweises oben
const ANCHOR := Vector2(0.5, 0.75)         ## hier steht der eigene Van (Anteil des Bildes)
const NEAR := 2                            ## so viel größer ist die Fläche ganz nah
const DETAIL := 1200.0                     ## m quer: darüber keine einzelnen Häuser mehr
const SPAN := Vector2(170, 360)            ## m quer über das Bild: im Stand und bei FAST
const FAST := 22.0                         ## m/s
const MARKS_S := 0.25                      ## so oft Ziel, Lieferungen und Mitspieler holen
const OWN := 5.0                           ## m: Wer so nah ist, sitzt im Van
const WAY := Color("2f7fd6")
const WAY_EDGE := Color("1d4f8c")
const DIM := Color(0.5, 0.52, 0.7)         ## Karte bei Nacht

var world: Node
var route: NavRoute
var at := Vector2.ZERO                     ## Van (Welt x/z)
var heading := Vector2(0, -1)
var night := 0.0                           ## 0 Tag … 1 Nacht
var marks: Array[Dictionary] = []
var near := false                          ## Kamera direkt davor
var wide := 0.0                            ## m quer in der nahen Ansicht (0 = nach Tempo)
var speed := 0.0                           ## m/s
var _span := SPAN.x
var _marks_t := 0.0
var _left_w := 0.0                         ## Breite der Anzeige unten links
var _tex: Texture2D
var _houses: Array[Rect2] = []


func _ready() -> void:
	size = SIZE
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if ResourceLoader.exists(MapPainter.PATH):
		_tex = load(MapPainter.PATH)
	var town: TownPlan = world.get("town") if world else null
	if town:
		_houses = MapPainter.house_rects(town)


## Zeichenfläche in Einheiten
func frame() -> Vector2:
	return SIZE * NEAR if near else SIZE


## Neue Lage: xf ist der Van, pace sein Tempo in m/s.
func step(dt: float, xf: Transform3D, pace: float) -> void:
	speed = pace
	size = frame()
	at = Vector2(xf.origin.x, xf.origin.z)
	var fwd := Vector2(-xf.basis.z.x, -xf.basis.z.z)
	if fwd.length() > 0.1:                 # überschlagen: die letzte Richtung bleibt
		heading = fwd.normalized()
	if near and wide > 0.0:
		_span = _span * pow(wide / _span, 1.0 - exp(-10.0 * dt))     # im Verhältnis, wirkt gleichmäßig
	else:
		_span = lerpf(_span, lerpf(SPAN.x, SPAN.y, clampf(absf(pace) / FAST, 0.0, 1.0)), 1.0 - exp(-(6.0 if _span > SPAN.y else 1.5) * dt))
	_marks_t -= dt
	if _marks_t <= 0.0:
		_marks_t = MARKS_S
		marks = MapView.collect(world)
	if route:
		route.update(dt, at, xf.origin.y, target(marks))
	queue_redraw()


# --- Rechnen (statisch, getestet) -------------------------------------------------------------

## Wohin es geht: selbst gewählt vor nächstem Ziel vor erster Lieferung (leer = nirgendwohin).
static func destination(all: Array[Dictionary]) -> Dictionary:
	for kind: StringName in [MapView.WAYPOINT, MapView.GOAL, MapView.DELIVERY]:
		for m in all:
			if m.kind == kind:
				return m
	return {}


## Ort dazu (Vector2.INF = nirgendwohin)
static func target(all: Array[Dictionary]) -> Vector2:
	return destination(all).get("pos", Vector2.INF)


## Welt (x, z) → Bild: Der Van steht bei ANCHOR und fährt nach oben, span Meter passen quer hinein.
static func view_of(van: Vector2, dir: Vector2, span: float, area := SIZE) -> Transform2D:
	var ppm := area.x / span
	return Transform2D(-dir.angle() - PI * 0.5, Vector2(ppm, ppm), 0.0, area * ANCHOR) * Transform2D(0.0, -van)


## Marke am Rand: bleibt im Bild und weicht den Anzeigen in den unteren Ecken aus.
static func keep_inside(p: Vector2, area: Vector2, corners: float) -> Vector2:
	var box := Rect2(0, BAR, area.x, area.y - BAR).grow(-15.0)
	var q := p.clamp(box.position, box.end)
	if q.y > area.y - 48.0 and (q.x < corners or q.x > area.x - 48.0):
		q.y = area.y - 48.0
	return q


## Hinweis oben: {big, small, angle (rad, NAN = kein Pfeil), icon}
static func hint(r: NavRoute, dir: Vector2, title: String, street: String) -> Dictionary:
	if r == null or not r.active():
		return {"big": street if street != "" else "Valley County", "small": Fmt.t("No destination"), "angle": NAN, "icon": "app-map"}
	if r.arrived():
		return {"big": Fmt.t("You have arrived"), "small": title, "angle": NAN, "icon": "goal"}
	if r.wrong_way(dir):
		return {"big": Fmt.t("Turn around"), "small": title, "angle": PI, "icon": ""}
	var t := r.next_turn()
	if t.is_empty():
		return {"big": RoadBuilder.distance_text(r.left()), "small": title, "angle": 0.0, "icon": ""}
	return {"big": RoadBuilder.distance_text(t.left), "small": t.road, "angle": t.angle, "icon": ""}


# --- Zeichnen ---------------------------------------------------------------------------------

func _draw() -> void:
	var area := frame()
	var xf := view_of(at, heading, _span, area)
	var tint := Color.WHITE.lerp(DIM, night)
	draw_rect(Rect2(Vector2.ZERO, area), Color("a9d6a3") * tint)
	draw_set_transform_matrix(xf)
	if _tex:
		var half := Vector2.ONE * ValleyLayout.HALF
		draw_texture_rect(_tex, Rect2(-half, half * 2.0), false, tint)
	_draw_streets(tint)
	if route and route.active():
		var way := route.ahead()
		if way.size() > 1:
			var unit := _span / area.x       # m je Zeicheneinheit: herausgezoomt bleibt der Weg sichtbar
			draw_polyline(way, WAY_EDGE, maxf(6.4, 6.5 * unit))
			draw_polyline(way, WAY, maxf(4.6, 4.5 * unit))
	draw_set_transform_matrix(Transform2D())
	_draw_marks(xf)
	_draw_van()
	_draw_bar()
	_draw_footer(xf)


func _draw_streets(tint: Color) -> void:
	var around := Rect2(at, Vector2.ZERO).grow(_span)
	var unit := _span / frame().x
	if _span < DETAIL:
		for h in _houses:
			if around.intersects(h):
				draw_rect(h, MapPainter.BUILDING_EDGE * tint)
				draw_rect(h.grow(-0.6), MapPainter.BUILDING * tint)
	if route == null:
		return
	var shown: Array[Dictionary] = []
	for r in route.routes.net.roads:
		if around.intersects(r.box):
			shown.append(r)
	for r in shown:
		draw_polyline(r.line, MapPainter.ROAD_EDGE * tint, maxf(r.width + (5.0 if near else 2.2), 4.0 * unit))
	for r in shown:
		draw_polyline(r.line, (MapPainter.GRAVEL if r.surface == RoadNetwork.GRAVEL else MapPainter.ROAD) * tint, maxf(r.width, 2.4 * unit))


func _draw_marks(xf: Transform2D) -> void:
	var area := frame()
	var box := Rect2(0, BAR, area.x, area.y - BAR)
	var names: Array[Dictionary] = []
	var goal := destination(marks)
	for kind: StringName in [Places.PIN, MapView.DELIVERY, MapView.PLAYER, MapView.GOAL, MapView.WAYPOINT]:
		for m in marks:
			if m.kind != kind:
				continue
			var p: Vector2 = xf * Vector2(m.pos)
			var big := kind in [MapView.GOAL, MapView.WAYPOINT]
			if big:
				# Letztes Stück abseits der Straße gepunktet, das Ziel bleibt immer im Bild
				if route and route.active() and m == goal:
					_dots(xf * route.line[-1], p)
				p = keep_inside(p, area, _left_w + 24.0)
			elif not box.has_point(p) or (kind == MapView.PLAYER and at.distance_to(m.pos) < OWN):
				continue
			var r := 7.0 if kind == MapView.PLAYER else (12.0 if big else 9.0)
			draw_circle(p, r + 1.8, UiKit.INK)
			draw_circle(p, r, m.color)
			if String(m.icon) != "":
				var icon := UiKit.icon_tex(m.icon, 16)
				var half := Vector2.ONE * r * 0.68
				if icon:
					draw_texture_rect(icon, Rect2(p - half, half * 2.0), false)
			if near and String(m.label) != "":
				names.push_front({"text": m.label, "at": p, "r": r})
	_draw_names(names, box)


## Namen unter den Marken (nur ganz nah); wer keinen Platz hat, bleibt ohne. Wichtige kommen zuerst.
func _draw_names(names: Array[Dictionary], box: Rect2) -> void:
	var bold := UiKit.font(&"bold")
	var taken: Array[Rect2] = [Rect2(frame() * ANCHOR - Vector2(18, 24), Vector2(36, 42))]
	for n in names:
		var w := bold.get_string_size(n.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
		var tag := Rect2(n.at + Vector2(-w * 0.5 - 6.0, n.r + 5.0), Vector2(w + 12.0, 19.0))
		if not box.encloses(tag) or taken.any(func(o: Rect2) -> bool: return o.intersects(tag)):
			continue
		taken.append(tag)
		draw_rect(tag, Color(UiKit.PAPER, 0.92))
		draw_string(bold, tag.position + Vector2(6, 14.5), n.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, UiKit.INK)


func _dots(a: Vector2, b: Vector2) -> void:
	var n := mini(int(a.distance_to(b) / 7.0), 40)
	for i in range(1, n):
		draw_circle(a.lerp(b, float(i) / n), 1.8, WAY)


func _draw_van() -> void:
	var tip := PackedVector2Array([Vector2(0, -15), Vector2(11, 11), Vector2(0, 5), Vector2(-11, 11)])
	var edge := PackedVector2Array([Vector2(0, -20), Vector2(15, 15), Vector2(0, 8), Vector2(-15, 15)])
	draw_set_transform(frame() * ANCHOR)
	draw_colored_polygon(edge, UiKit.PAPER)
	draw_colored_polygon(tip, UiKit.CORAL)
	draw_set_transform(Vector2.ZERO)


func _draw_bar() -> void:
	draw_rect(Rect2(0, 0, frame().x, BAR), UiKit.NIGHT)
	var title := String(destination(marks).get("label", ""))
	var h := hint(route, heading, title, _street())
	if is_nan(h.angle):
		draw_texture_rect(UiKit.icon_tex(h.icon, 28), Rect2(12, 13, 32, 32), false)
	else:
		_arrow(Vector2(28, 28), h.angle)
	var bold := UiKit.font(&"bold")
	draw_string(bold, Vector2(56, 28), h.big, HORIZONTAL_ALIGNMENT_LEFT, frame().x - 64, 26, UiKit.PAPER)
	draw_string(bold, Vector2(56, 48), h.small, HORIZONTAL_ALIGNMENT_LEFT, frame().x - 64, 17, UiKit.MUTE)


## Abbiegepfeil: kommt von unten und knickt um angle ab.
func _arrow(c: Vector2, angle: float) -> void:
	var a := clampf(angle, -2.7, 2.7)
	var knee := c + Vector2(-signf(a) * 5.0 if absf(a) > 0.3 else 0.0, 0.0)
	var way := Vector2.UP.rotated(a)
	var end := knee + way * 11.0
	if absf(a) > 2.2:                      # wenden: erst zur Seite, dann zurück
		knee.y -= 8.0
		end = knee + Vector2(signf(a) * 11.0, 10.0)
		way = Vector2.DOWN
		draw_polyline(PackedVector2Array([Vector2(knee.x, c.y + 16.0), knee, Vector2(end.x, knee.y), end]), UiKit.BUTTER, 5.0)
	else:
		draw_polyline(PackedVector2Array([Vector2(knee.x, c.y + 16.0), knee, end]), UiKit.BUTTER, 5.0)
	var side := way.orthogonal() * 8.5
	draw_colored_polygon(PackedVector2Array([end + way * 9.0, end + side - way, end - side - way]), UiKit.BUTTER)


func _draw_footer(xf: Transform2D) -> void:
	var bold := UiKit.font(&"bold")
	var area := frame()
	var text := ""
	if route and route.active() and not route.arrived():
		text = RoadBuilder.distance_text(route.left())
	if near:                               # der Tacho ist hier nicht mehr zu sehen
		text = ("%d km/h   %s" % [roundi(absf(speed) * 3.6), text]).strip_edges()
	_left_w = 0.0
	if text != "":
		_left_w = bold.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x + 16.0
		draw_rect(Rect2(8, area.y - 33, _left_w, 26), UiKit.NIGHT)
		draw_string(bold, Vector2(16, area.y - 14), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, UiKit.PAPER)
	# Kompass: Die Nadel zeigt nach Norden (−Z)
	var c := area - Vector2(20, 20)
	var north := xf.basis_xform(Vector2(0, -1)).normalized()
	var side := north.orthogonal() * 4.2
	draw_circle(c, 13.0, UiKit.NIGHT)
	draw_colored_polygon(PackedVector2Array([c + north * 10.0, c + side, c - side]), UiKit.CORAL)
	draw_colored_polygon(PackedVector2Array([c - north * 10.0, c + side, c - side]), UiKit.MUTE)


## Straße, auf der der Van gerade steht (leer abseits)
func _street() -> String:
	if route == null:
		return ""
	var net := route.routes.net
	var hit := net.nearest(at.x, at.y)
	return net.roads[hit.road].name if hit.road >= 0 and hit.dist < net.roads[hit.road].half + 3.0 else ""
