class_name PadTargets
extends RefCounted
## Sammelt, was man mit dem Steuerkreuz auf dem Bildschirm auswählen kann: Knöpfe, Regler, Textfelder,
## Karten und alles mit Handzeiger. Verdecktes und Gesperrtes fehlt; was in einem Rollbereich gerade nicht zu
## sehen ist, bleibt dabei (seen = false), damit das Steuerkreuz dorthin rollen kann.

## Kleiner als das zählt ein angeschnittener Rest nicht als sichtbar (Pixel)
const MIN_SEEN := 10.0


## Ist das etwas zum Anklicken?
static func clickable(c: Control) -> bool:
	if c == null or c.mouse_filter == Control.MOUSE_FILTER_IGNORE:
		return false
	if c is BaseButton:
		return not (c as BaseButton).disabled
	if c is Slider:
		return (c as Slider).editable
	return c is LineEdit or c.mouse_default_cursor_shape == Control.CURSOR_POINTING_HAND or c.has_method(&"pan")


## Alle Ziele eines Viewports: [{control, rect, spot, seen, layer}], spot = Stelle für den Klick. to_screen rechnet dessen Koordinaten in
## die des Bildschirms um (leer = ist schon der Bildschirm).
static func collect(view: Viewport, to_screen := Callable()) -> Array[Dictionary]:
	var solid: Array[Dictionary] = []      # alles, was Klicks abfängt, in Zeichenreihenfolge
	for n: Node in view.find_children("*", "Control", true, false):
		var c := n as Control
		if c.mouse_filter == Control.MOUSE_FILTER_IGNORE or c.get_viewport() != view or not c.is_visible_in_tree():
			continue
		var layer := c.get_canvas_layer_node()
		var full := c.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, c.size)
		solid.append({"control": c, "full": full, "rect": _clipped(c, full, view), "layer": layer.layer if layer else 0})
	var out: Array[Dictionary] = []
	for i in solid.size():
		var it := solid[i]
		if not clickable(it.control):
			continue
		var r: Rect2 = it.rect
		it.seen = minf(r.size.x, r.size.y) >= minf(MIN_SEEN, minf(it.full.size.x, it.full.size.y))
		if it.seen and _covered(solid, i, r.get_center()):
			continue
		if not it.seen:
			if _scroll_of(it.control) == null:
				continue
			r = it.full
		var spot := spot_in(it.control, r)
		if it.seen and _covered(solid, i, spot, true):
			spot = r.get_center()
		it.spot = to_screen.call(spot) if to_screen.is_valid() else spot
		it.rect = _screen(r, to_screen)
		out.append(it)
	return out


## Lage eines einzelnen Ziels, {rect, spot, seen} wie bei collect(). Billig genug für jedes Bild.
static func locate(c: Control, view: Viewport, to_screen := Callable()) -> Dictionary:
	var full := c.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, c.size)
	var r := _clipped(c, full, view)
	var spot := spot_in(c, r)
	return {"rect": _screen(r, to_screen), "spot": to_screen.call(spot) if to_screen.is_valid() else spot,
		"seen": c.is_visible_in_tree() and minf(r.size.x, r.size.y) >= minf(MIN_SEEN, minf(full.size.x, full.size.y))}


## Was sich rollen oder verschieben lässt (Rollbereiche und Karten), das größte zuerst. dir: nur, was in
## diese Richtung noch Platz hat.
static func scrollers(view: Viewport, dir := Vector2i.ZERO) -> Array[Control]:
	var out: Array[Control] = []
	for n: Node in view.find_children("*", "Control", true, false):
		if (n is ScrollContainer or n.has_method(&"pan")) and n.get_viewport() == view and (n as Control).is_visible_in_tree() \
				and can_scroll(n as Control, dir):
			out.append(n)
	out.sort_custom(func(a: Control, b: Control) -> bool: return a.size.x * a.size.y > b.size.x * b.size.y)
	return out


static func can_scroll(c: Control, dir := Vector2i.ZERO) -> bool:
	var s := c as ScrollContainer
	if s == null:
		return true
	var bar := s.get_v_scroll_bar()
	var room := bar.max_value - bar.page
	if dir.y != 0:
		return bar.value < room - 1.0 if dir.y > 0 else bar.value > 1.0
	var across := s.get_h_scroll_bar()
	return dir == Vector2i.ZERO and room > 1.0 or across.max_value - across.page > 1.0


## Karte oder Seite, die in dieser Achse rollt? Leisten ohne sichtbaren Balken (Apps im Laptop) zählen nicht.
static func is_page(c: Control, across := false) -> bool:
	var s := c as ScrollContainer
	if s == null:
		return c.has_method(&"pan")
	var bar: ScrollBar = s.get_h_scroll_bar() if across else s.get_v_scroll_bar()
	var mode := s.horizontal_scroll_mode if across else s.vertical_scroll_mode
	return bar.max_value - bar.page > 1.0 and mode not in [ScrollContainer.SCROLL_MODE_SHOW_NEVER, ScrollContainer.SCROLL_MODE_DISABLED]


static func page_of(c: Control, across := false) -> Control:
	var p: Node = c
	while p:
		if p is Control and is_page(p as Control, across):
			return p
		p = p.get_parent()
	return null


## Rollbereich oder Karte um dieses Ziel herum
static func scroller_of(c: Control) -> Control:
	var p: Node = c
	while p:
		if p is Control and (p is ScrollContainer and can_scroll(p as Control) or p.has_method(&"pan")):
			return p
		p = p.get_parent()
	return null


## Stelle für den Klick: bei Reglern der Griff, sonst rechts am unteren Rand, damit er die Schrift
## nicht verdeckt.
static func spot_in(c: Control, r: Rect2) -> Vector2:
	if c is Slider:
		var k := (c as Slider).ratio
		return r.position + r.size * (Vector2(0.5, clampf(1.0 - k, 0.03, 0.97)) if c is VSlider else Vector2(clampf(k, 0.03, 0.97), 0.5))
	return Vector2(r.end.x - minf(r.size.x * 0.25, 30.0), r.end.y - minf(r.size.y * 0.3, 6.0))


## Rollt so weit, dass das Ziel ganz zu sehen ist.
static func reveal(c: Control) -> void:
	var s := _scroll_of(c)
	while s:
		s.ensure_control_visible(c)
		s = _scroll_of(s)


static func _scroll_of(c: Control) -> ScrollContainer:
	var p := c.get_parent()
	while p:
		if p is ScrollContainer:
			return p
		p = p.get_parent()
	return null


static func _clipped(c: Control, full: Rect2, view: Viewport) -> Rect2:
	var r := full.intersection(view.get_visible_rect())
	var p := c.get_parent()
	while p is Control:
		if (p as Control).clip_contents or p is ScrollContainer:
			r = r.intersection((p as Control).get_global_transform_with_canvas() * Rect2(Vector2.ZERO, (p as Control).size))
		p = p.get_parent()
	return r


## Liegt an dieser Stelle etwas anderes über dem Ziel? Mit own zählen auch Knöpfe im Ziel selbst.
static func _covered(solid: Array[Dictionary], i: int, at: Vector2, own := false) -> bool:
	var me: Control = solid[i].control
	for k in solid.size():
		var o := solid[k]
		if k == i or o.layer < solid[i].layer or o.layer == solid[i].layer and k < i:
			continue
		if (o.rect as Rect2).has_point(at) and (not me.is_ancestor_of(o.control) or own and clickable(o.control)):
			return true
	return false


static func _screen(r: Rect2, to_screen: Callable) -> Rect2:
	if not to_screen.is_valid():
		return r
	var a: Vector2 = to_screen.call(r.position)
	return Rect2(a, (to_screen.call(r.end) as Vector2) - a).abs()
