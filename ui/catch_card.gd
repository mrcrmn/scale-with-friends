class_name CatchCard
extends CanvasLayer
## Karte zum Fang: Der Fisch dreht sich vor Strahlen in der Farbe seiner Stufe, darunter Name, Gewicht, Preis
## und Spruch. Ploppt rechts auf, sobald er aus dem Wasser ist, und geht von selbst; sie hält niemanden auf.
## Neue Fänge ersetzen eine Karte, die schon eine Weile steht.

const WIDTH := 332.0
const PICTURE := Vector2(300, 168)
const EDGE := 26.0
const IN_S := 0.38
const OUT_S := 0.28
const LEAST_S := 1.4             ## so lange steht jede Karte mindestens

var blocked := func() -> bool: return false
var _queue: Array[Dictionary] = []
var _root: Control
var _card: Control
var _rays: Control
var _view: SubViewport
var _turn: Node3D
var _fish: FishData
var _age := 0.0


func _init() -> void:
	name = "CatchCard"
	layer = 5


func add(f: FishData, kg: float, news: StringName) -> void:
	_queue.append({"fish": f, "kg": kg, "news": news, "wait": FishShow.fly_s(f.rarity) * (0.35 if f.rarity >= FishRarity.Tier.EPIC else 0.55)})


func is_showing() -> bool:
	return _card != null


func _process(dt: float) -> void:
	var hidden: bool = blocked.call()
	visible = not hidden
	if not _queue.is_empty():
		_queue[0].wait -= dt
	if hidden:
		return
	if _card:
		_step(dt)
	elif not _queue.is_empty() and _queue[0].wait <= 0.0:
		_open(_queue.pop_front())


func _step(dt: float) -> void:
	_age += dt
	var stay: float = FishRarity.SHOW_S[_fish.rarity]
	if not _queue.is_empty() and _queue[0].wait <= 0.0:
		stay = minf(stay, maxf(_age, LEAST_S))
	var into := clampf(_age / IN_S, 0.0, 1.0)
	var out := clampf((_age - stay) / OUT_S, 0.0, 1.0)
	if _age < IN_S:
		_card.reset_size()
	var full := _root.size
	_card.pivot_offset = _card.size * 0.5
	var pop := 1.0 + 0.16 * sin(into * PI) + (0.02 * sin(_age * 3.0) if _fish.rarity >= FishRarity.Tier.EPIC else 0.0)
	_card.scale = Vector2.ONE * maxf(ease(into, 0.3) * pop * (1.0 - ease(out, 2.0)), 0.001)
	_card.rotation = 0.05 * (1.0 - into) - 0.02 * sin(_age * 2.0) * (1.0 - into)
	_card.position = Vector2(full.x - _card.size.x - EDGE, clampf((full.y - _card.size.y) * 0.46, 120.0, 400.0))
	_card.modulate.a = 1.0 - out
	_turn.rotation = Vector3(0.12 * sin(_age * 1.3), PI * 0.5 + 0.35 + _age * 1.1, 0.0)
	_rays.queue_redraw()
	if out >= 1.0:
		_root.queue_free()
		_root = null
		_card = null
		_view = null


func _open(e: Dictionary) -> void:
	_age = 0.0
	_fish = e.fish
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.theme = UiKit.theme()
	add_child(_root)
	_card = _build(e)
	_root.add_child(_card)
	_card.reset_size()
	_card.scale = Vector2.ONE * 0.001
	_quiet(_root)


## Die Karte darf keine Klicks schlucken.
func _quiet(c: Control) -> void:
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for child in c.get_children():
		if child is Control:
			_quiet(child)


func _build(e: Dictionary) -> Control:
	var tier := _fish.rarity as int
	var color := FishRarity.color(tier)
	var v := UiKit.vbox(7, [_picture(tier, color)])
	var stars := Control.new()
	stars.custom_minimum_size = Vector2(5 * 17.0, 16.0)
	stars.draw.connect(func() -> void:
		for i in FishRarity.NAMES.size():
			_star(stars, Vector2(9.0 + i * 17.0, 8.0), 7.5, color if i <= tier else Color(UiKit.INK, 0.15)))
	v.add_child(UiKit.spread([UiKit.caps(Fmt.t(FishRarity.title(tier)), UiKit.INK, 14)], [stars]))
	v.add_child(UiKit.title(Fmt.t(_fish.display_name), 25))
	v.add_child(UiKit.spread([UiKit.mono(FishText.kg(e.kg), 17)], [UiKit.mono(Fmt.t("about %s") % Fmt.money(_fish.worth(e.kg)), 17)]))
	if e.news != &"":
		var book: FishBook = Game.sim.fishing if Game.sim else null
		var text := Fmt.t("New in the catch book: %d of %d") % [book.species() if book else 1, FishBook.fish().size()] if e.news == &"first" else Fmt.t("New record!")
		v.add_child(UiKit.pill(text, &"ok", "fish", 14))
	v.add_child(UiKit.para(Fmt.t(_fish.line), 14, UiKit.SOFT))
	var card := UiKit.framed(UiKit.box(FishRarity.PALE[tier], 22, 4, color.darkened(0.25) if tier > 0 else UiKit.INK, 8, 16))
	card.custom_minimum_size.x = WIDTH
	card.add_child(v)
	return card


## Fisch vor Strahlen
func _picture(tier: int, color: Color) -> Control:
	var hold := Control.new()
	hold.custom_minimum_size = PICTURE
	hold.clip_contents = true
	_rays = Control.new()
	_rays.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rays.draw.connect(_draw_rays.bind(_rays, tier, color))
	hold.add_child(_rays)
	_view = SubViewport.new()
	_view.size = Vector2i(PICTURE * 2.0)
	_view.transparent_bg = true
	_view.own_world_3d = true
	_view.msaa_3d = Viewport.MSAA_4X
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	hold.add_child(_view)
	_turn = Node3D.new()
	_view.add_child(_turn)
	_turn.add_child(ItemVisual.build(_fish))
	var cam := Camera3D.new()
	cam.fov = 28.0
	var wide := _fish.size.length() * 0.5
	cam.position = Vector3(0, wide * 0.45, wide * 3.15)
	_view.add_child(cam)
	cam.look_at_from_position(cam.position, Vector3.ZERO)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color.TRANSPARENT
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color.WHITE
	env.ambient_light_energy = 0.6
	cam.environment = env
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48.0, 32.0, 0.0)
	sun.light_energy = 1.0
	_view.add_child(sun)
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-20.0, 200.0, 0.0)
	rim.light_color = color
	rim.light_energy = 0.3 + 0.2 * tier
	_view.add_child(rim)
	var pic := TextureRect.new()
	pic.set_anchors_preset(Control.PRESET_FULL_RECT)
	pic.texture = _view.get_texture()
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	hold.add_child(pic)
	return hold


func _draw_rays(c: Control, tier: int, color: Color) -> void:
	var r := Rect2(Vector2.ZERO, c.size)
	c.draw_style_box(UiKit.box(FishRarity.PALE[tier].lerp(color, 0.28), 16, 2, UiKit.INK, 0, 0), r)
	if tier == FishRarity.Tier.COMMON:
		return
	var mid := r.get_center()
	var n := 8 + tier * 2
	var far := r.size.length() * 0.5
	for i in n:
		var a := TAU * i / n + _age * (0.15 + 0.12 * tier)
		var half := PI / n * 0.5
		var pts := PackedVector2Array([mid, mid + Vector2.from_angle(a - half) * far, mid + Vector2.from_angle(a + half) * far])
		for cut in Geometry2D.intersect_polygons(pts, PackedVector2Array([Vector2(4, 4), Vector2(r.size.x - 4, 4), r.size - Vector2(4, 4), Vector2(4, r.size.y - 4)])):
			c.draw_colored_polygon(cut, Color(color.lightened(0.35), 0.55))
	if tier < FishRarity.Tier.EPIC:
		return
	for i in 10:                                   # Funkeln
		var t := fmod(_age * 0.7 + i * 0.37, 1.0)
		var at := Vector2(fmod(i * 97.0 + 31.0, r.size.x - 24.0) + 12.0, fmod(i * 53.0 + 17.0, r.size.y - 24.0) + 12.0)
		_star(c, at, 7.0 * sin(t * PI), Color(Color.WHITE, 0.95))


static func _star(c: Control, at: Vector2, r: float, color: Color) -> void:
	if r < 0.5:
		return
	var pts := PackedVector2Array()
	for i in 10:
		pts.append(at + Vector2.from_angle(-PI * 0.5 + TAU * i / 10.0) * (r if i % 2 == 0 else r * 0.46))
	c.draw_colored_polygon(pts, color)
