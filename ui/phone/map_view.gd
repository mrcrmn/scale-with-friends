class_name MapView
extends Control
## Karte im Telefon: das gebackene Kartenbild von Valley County mit Orten, Mitspielern, Van,
## dem nächsten Ziel und angekommenen Lieferungen. Folgt dem eigenen Blob, drei Zoomstufen
## (Mausrad, zwei Finger spreizen oder Knöpfe). Mit zwei Fingern oder gedrückter Maus lässt sie sich
## verschieben, danach bleibt sie dort stehen; ein Klick darauf meldet tapped (groß und wieder klein).
## Zeichnet sich selbst und holt die Lage mehrmals pro Sekunde.
##
## Markierung: {kind, pos (Vector2, Welt x/z), label, icon, color, dir (Blickrichtung, nur eigener Blob)}

const ZOOMS := [1.0, 2.5, 6.0]   ## sichtbarer Anteil der Karte = 1 / Zoom
const REFRESH := 0.1
const PINCH := 1.35              ## so weit spreizen für eine Zoomstufe
const FOLLOW := 36.0             ## Pixel je Einheit einer Wischgeste: Die Karte klebt an den Fingern (Mac)
const STILL := 6.0               ## Pixel: weiter gezogen ist es kein Klick mehr
const PLAYER := &"player"
const ME := &"me"
const GOAL := &"goal"
const DELIVERY := &"delivery"
const CAR := &"car"
const FAVOR := &"favor"
const WAYPOINT := &"waypoint"    ## selbst gewählt, z. B. ein Laden aus dem Shop (Game.set_waypoint)

signal zoom_changed(i: int)
signal moved(to: Vector2)        ## von Hand verschoben: neue Mitte in der Welt (x, z)
signal tapped                    ## angeklickt, ohne zu ziehen

var world: Node
var zoom_i := 1
var marks: Array[Dictionary] = []
var look := Vector2.INF          ## von Hand gewählte Mitte (Welt x/z), INF = folgt dem eigenen Blob
var _steps := ScrollStepper.new()
var _spread := 1.0               ## angefangenes Spreizen
var _dragged := INF              ## Weg seit dem Drücken, INF = nicht gedrückt
var _tex: Texture2D
var _t := 0.0
var _center := Vector2.ZERO


func _ready() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_DRAG
	if ResourceLoader.exists(MapPainter.PATH):
		_tex = load(MapPainter.PATH)
	_update()


func _process(delta: float) -> void:
	_t -= delta
	if _t > 0.0:
		return
	_t = REFRESH
	_update()


func _update() -> void:
	marks = collect(world)
	for m in marks:
		if m.kind == ME:
			_center = m.pos
	if look != Vector2.INF:
		_center = look
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	var pinch := event as InputEventMagnifyGesture
	var drag := event as InputEventMouseMotion
	var slide := event as InputEventPanGesture
	var by := slide.delta * FOLLOW if slide and slide.device != InputDevice.OWN else WheelScroll.move_of(event)
	if pinch:
		_spread *= pinch.factor
		if _spread > PINCH or _spread < 1.0 / PINCH:
			set_zoom(zoom_i + (1 if _spread > 1.0 else -1))
			_spread = 1.0
	elif drag:
		if drag.button_mask & MOUSE_BUTTON_MASK_LEFT == 0:
			return
		_dragged += drag.relative.length()
		pan(-drag.relative)
	elif event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		var down := (event as InputEventMouseButton).pressed
		if not down and _dragged < STILL:
			tapped.emit()
		_dragged = 0.0 if down else INF
	elif event is InputEventMouseButton and by.x == 0.0:
		# Am Mausrad zählt eine ganze Raste, sonst spränge ein Trackpad unter Windows durch alle Stufen
		var mb := event as InputEventMouseButton
		if not mb.pressed or mb.button_index not in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			return
		set_zoom(zoom_i + _steps.feed(1 if mb.button_index == MOUSE_BUTTON_WHEEL_UP else -1, mb.factor, Time.get_ticks_msec() / 1000.0))
	elif by != Vector2.ZERO:
		pan(by)
	else:
		return
	accept_event()


## Ausschnitt um so viele Pixel verschieben (x nach rechts, y nach unten).
func pan(by: Vector2) -> void:
	var at := MapPainter.to_uv(_center)
	var to := panned(at, by, ZOOMS[zoom_i], size)
	if to.is_equal_approx(panned(at, Vector2.ZERO, ZOOMS[zoom_i], size)):
		return                             # am Kartenrand, oder die ganze Karte ist zu sehen
	look = MapPainter.from_uv(to)
	_center = look
	moved.emit(look)
	queue_redraw()


func set_zoom(i: int) -> void:
	i = clampi(i, 0, ZOOMS.size() - 1)
	if i == zoom_i:
		return
	zoom_i = i
	zoom_changed.emit(i)
	queue_redraw()


# --- Rechnen (statisch, getestet) ------------------------------------------------------------

## Sichtbarer Kartenausschnitt in Bildkoordinaten 0..1, um center_uv, am Kartenrand gestoppt. px ist die
## Größe des Fensters: Der Zoom gilt für seine kurze Seite, auf der langen ist mehr zu sehen.
static func view_rect(center_uv: Vector2, zoom: float, px := Vector2.ONE) -> Rect2:
	var form := px / minf(px.x, px.y) if minf(px.x, px.y) > 0.0 else Vector2.ONE
	var span := form * minf(1.0 / maxf(zoom, 1.0), 1.0 / maxf(form.x, form.y))
	return Rect2((center_uv - span * 0.5).clamp(Vector2.ZERO, Vector2.ONE - span), span)


## Neue Mitte in Bildkoordinaten, wenn man den Ausschnitt um by Pixel verschiebt; am Rand ist Schluss.
static func panned(center_uv: Vector2, by: Vector2, zoom: float, px: Vector2) -> Vector2:
	var view := view_rect(center_uv, zoom, px)
	return view_rect(view.get_center() + by / px * view.size, zoom, px).get_center()


## Weltpunkt (x, z) → Pixel im Kartenfenster der Größe px.
static func to_screen(p: Vector2, view: Rect2, px: Vector2) -> Vector2:
	return (MapPainter.to_uv(p) - view.position) / view.size * px


## Länge der Maßstabsleiste in Metern: runde Zahl, die etwa max_px Pixel lang ist.
static func scale_meters(meters_per_px: float, max_px: float) -> float:
	var want := meters_per_px * max_px
	var best := 10.0
	for m: float in [10.0, 20.0, 50.0, 100.0, 200.0, 250.0, 500.0, 1000.0]:
		if m <= want:
			best = m
	return best


# --- Lage aus der Welt -------------------------------------------------------------------------

static func collect(w: Node) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if w == null or not is_instance_valid(w):
		return out
	var pl: Places = w.get("places")
	if pl:
		for p in pl.list:
			var look: Dictionary = pl.look.get(p.id, {})
			out.append({"kind": p.kind, "pos": p.pos, "label": look.get("name", p.name), "icon": p.icon, "note": look.get("note", ""),
				"color": UiKit.PAPER if look.get("tone", &"neutral") == &"neutral" else UiKit.tone_of(look.tone)[1]})
	var k: Node3D = w.get("van")
	if k and is_instance_valid(k):
		out.append({"kind": CAR, "pos": _xz(k.global_position), "label": "", "icon": "car", "color": UiKit.CORAL_BG})
	if w.get("turbines"):
		out.append_array((w.get("turbines") as TurbineSync).map_marks())
	out.append_array(FavorViews.marks(w))
	out.append_array(GigViews.marks(w))
	if pl and not Game.waypoint.is_empty():
		var stop := pl.get_place(StringName(Game.waypoint.place))
		if not stop.is_empty():
			out.append({"kind": WAYPOINT, "pos": stop.pos, "label": Game.waypoint.label, "icon": stop.icon, "color": UiKit.MINT})
	var g: GoalTracker = w.get("goals")
	if g:
		for d: Dictionary in g.deliveries:
			var label := "%d× %s" % [int(d.count), d.title] if int(d.count) > 1 else String(d.title)
			out.append({"kind": DELIVERY, "pos": _xz(d.pos), "label": label,
				"icon": "car" if bool(d.pickup) else "package", "color": UiKit.SKY})
		if g.point != Vector3.INF:
			var goal := String(g.goal.get("title", ""))
			out.append({"kind": GOAL, "pos": _xz(g.point), "label": goal if goal != "" else String(g.step.get("title", "")),
				"icon": "goal", "color": UiKit.ALARM if bool(g.goal.get("urgent", false)) else UiKit.BUTTER})
	var blobs: Dictionary = w.get("blobs") if w.get("blobs") != null else {}
	for id: int in blobs:
		var b: Blob = blobs[id]
		if b == null or not is_instance_valid(b):
			continue
		var m := {"kind": ME if b.local else PLAYER, "pos": _xz(b.global_position), "label": b.display_name,
			"icon": "", "color": b.color}
		if b.local:
			var fwd := -b.global_transform.basis.z
			if b.camera:
				fwd = -b.camera.global_transform.basis.z
			m.dir = Vector2(fwd.x, fwd.z).normalized()
		out.append(m)
	return out


## Wo der eigene Blob steht (Vector2.INF: nicht in der Welt)
static func here(all: Array[Dictionary]) -> Vector2:
	for m in all:
		if m.kind == ME:
			return m.pos
	return Vector2.INF


## Liste unter der Karte: Ziel und Lieferungen zuerst, dann Orte nach Luftlinie.
static func legend(all: Array[Dictionary]) -> Array:
	var at := here(all)
	if at == Vector2.INF:
		return []
	var out: Array = []
	var pins: Array = []
	for m in all:
		var row := {"icon": m.icon, "title": m.label, "dist_text": _distance(at, m.pos)}
		match m.kind:
			GOAL:
				row.bg = UiKit.BUTTER_BG
				row.title = Fmt.t("Next: %s") % m.label
				out.push_front(row)
			WAYPOINT:
				row.bg = UiKit.MINT_BG
				row.title = Fmt.t("Navi: %s") % m.label
				out.append(row)
			DELIVERY:
				row.bg = UiKit.SKY_BG
				row.title = Fmt.t("Delivery: %s") % m.label
				out.append(row)
			FAVOR:
				row.bg = UiKit.CORAL_BG
				out.append(row)
			Places.PIN:
				row.bg = UiKit.CREAM
				if String(m.get("note", "")) != "":
					row.title = "%s · %s" % [m.label, m.note]
				pins.append([at.distance_to(m.pos), row])
	pins.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	return out + pins.map(func(p: Array) -> Dictionary: return p[1])


## Nächster Ort mit Entfernung, für die Karten-Kachel des Telefons
static func nearest_place(all: Array[Dictionary]) -> String:
	var at := here(all)
	var best := {}
	for m in all:
		if m.kind == Places.PIN and (best.is_empty() or at.distance_to(m.pos) < at.distance_to(best.pos)):
			best = m
	if at == Vector2.INF or best.is_empty():
		return "Valley County"
	return "%s · %s" % [best.label, _distance(at, best.pos)]


## Luftlinie als Text, auf 10 m gerundet
static func _distance(a: Vector2, b: Vector2) -> String:
	return RoadBuilder.distance_text(roundf(a.distance_to(b) / 10.0) * 10.0)


static func _xz(v: Vector3) -> Vector2:
	return Vector2(v.x, v.z)


# --- Zeichnen ----------------------------------------------------------------------------------

func _draw() -> void:
	var px := size
	draw_rect(Rect2(Vector2.ZERO, px), UiKit.CREAM)
	var view := view_rect(MapPainter.to_uv(_center), ZOOMS[zoom_i], px)
	if _tex:
		var ts := _tex.get_size()
		draw_texture_rect_region(_tex, Rect2(Vector2.ZERO, px), Rect2(view.position * ts, view.size * ts))
	var font := UiKit.font(&"bold")
	var zoom: float = ZOOMS[zoom_i]
	# Gebiete als Schriftzug, dann Orte, Van, Lieferungen, Ziel, Mitspieler, eigener Blob
	for m in marks:
		if m.kind == Places.AREA:
			var at := to_screen(m.pos, view, px)
			if Rect2(Vector2.ZERO, px).has_point(at):
				_text(font, at, String(m.label).to_upper(), 11 if zoom < 2.0 else 13, Color(UiKit.INK, 0.6), true)
	for kind: StringName in [Places.PIN, CAR, DELIVERY, FAVOR, GOAL, WAYPOINT]:
		for m in marks:
			if m.kind != kind:
				continue
			var at := to_screen(m.pos, view, px)
			var pinned := kind in [DELIVERY, FAVOR, GOAL, WAYPOINT]
			if pinned:
				at = at.clamp(Vector2(14, 14), px - Vector2(14, 14))
			elif not Rect2(Vector2.ZERO, px).grow(12.0).has_point(at):
				continue
			var r := 11.0 if kind == Places.PIN else 12.0
			draw_circle(at, r + 2.0, UiKit.INK)
			draw_circle(at, r, m.color)
			var icon := UiKit.icon_tex(m.icon, 16) if String(m.icon) != "" else null
			if icon:
				draw_texture_rect(icon, Rect2(at - Vector2(8, 8), Vector2(16, 16)), false)
			if kind == Places.PIN and zoom >= 5.0:   # weiter draußen liegen die Namen übereinander
				_text(font, at + Vector2(0, r + 12.0), m.label, 12, UiKit.INK, true)
	for m in marks:
		if m.kind != PLAYER:
			continue
		var at := to_screen(m.pos, view, px).clamp(Vector2(8, 8), px - Vector2(8, 8))
		draw_circle(at, 8.0, UiKit.INK)
		draw_circle(at, 6.0, m.color)
		if String(m.label) != "":
			_text(font, at + Vector2(0, -15.0), m.label, 12, UiKit.INK, true)
	for m in marks:
		if m.kind != ME:
			continue
		var at := to_screen(m.pos, view, px)
		var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() / 260.0)
		draw_arc(at, 14.0 + pulse * 4.0, 0.0, TAU, 32, Color(UiKit.INK, 0.35 * (1.0 - pulse)), 2.0, true)
		var dir: Vector2 = m.get("dir", Vector2(0, -1))
		var side := dir.orthogonal()
		var tri := PackedVector2Array([at + dir * 13.0, at - dir * 8.0 + side * 9.0, at - dir * 4.0, at - dir * 8.0 - side * 9.0])
		var outline := PackedVector2Array([at + dir * 16.5, at - dir * 10.5 + side * 11.5, at - dir * 5.5, at - dir * 10.5 - side * 11.5])
		draw_colored_polygon(outline, UiKit.INK)
		draw_colored_polygon(tri, m.color)
	_scale_bar(font, view, px)
	# Norden oben rechts
	var n := Vector2(px.x - 20.0, 20.0)
	draw_circle(n, 13.0, UiKit.INK)
	draw_circle(n, 11.0, UiKit.PAPER)
	_text(font, n + Vector2(0, 5), "N", 13, UiKit.INK, false)


func _scale_bar(font: Font, view: Rect2, px: Vector2) -> void:
	var mpp := view.size.x * ValleyLayout.HALF * 2.0 / px.x
	var meters := scale_meters(mpp, px.x * 0.3)
	var len := meters / mpp
	var at := Vector2(14.0, px.y - 16.0)
	draw_rect(Rect2(at + Vector2(-2, -6), Vector2(len + 4, 10)), Color(UiKit.PAPER, 0.85))
	draw_line(at, at + Vector2(len, 0), UiKit.INK, 3.0)
	for x: float in [0.0, len]:
		draw_line(at + Vector2(x, -5), at + Vector2(x, 3), UiKit.INK, 2.0)
	_text(font, at + Vector2(len * 0.5, -10.0), RoadBuilder.distance_text(meters), 12, UiKit.INK, true)


## Zentrierter Text, optional mit hellem Rand (lesbar über der Karte).
func _text(font: Font, at: Vector2, text: String, fs: int, col: Color, outlined: bool) -> void:
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var p := at - Vector2(w * 0.5, 0)
	if outlined:
		draw_string_outline(font, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 4, Color(UiKit.PAPER, 0.9))
	draw_string(font, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
