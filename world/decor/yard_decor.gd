class_name YardDecor
extends DecorSet
## Außenwände der Garage und Garten hinter Nr. 42 (Plan: YardPlan). Jede Ecke ist ein Netz, dazu
## Kollision, Schilder, zwei Lampen für die Nacht und Glut in der Feuerschale.

const SIGHT := 110.0
const SIGN_SIGHT := 45.0
const EMBER_SIGHT := 40.0

var spots: DecorSpots
var plan: YardPlan
var _embers: MeshInstance3D
var _game: Node
var _wait := 0.0


func _init(free_spots: DecorSpots) -> void:
	name = "YardDecor"
	spots = free_spots


func _ready() -> void:
	_game = get_node_or_null(^"/root/Game")
	plan = YardPlan.new(spots)
	var corners := {}
	for p in plan.pieces:
		if not corners.has(p.corner):
			corners[p.corner] = []
		corners[p.corner].append(p)
		for s: Array in YardPlan.SOLIDS.get(p.model, []):
			block((p.xf as Transform3D).translated_local(s[0]), s[1])
		if YardPlan.FEET.has(p.model) and not YardPlan.SOLIDS.has(p.model):
			spots.mark_low(p.xf, YardPlan.FEET[p.model])
		var foot := YardPlan.footprint(p)
		if not foot.is_empty():
			spots.claim(foot.c, (foot.h as Vector2).length())
			spots.cover(foot.c, foot.h, foot.u)
	for corner: StringName in corners:
		_draw(corners[corner])
	MergedMesh.forget()
	for s in plan.signs():
		_sign(s)
	_light()


func _draw(list: Array) -> void:
	var box := AABB(list[0].xf.origin, Vector3.ZERO)
	for p: Dictionary in list:
		box = box.expand(p.xf.origin)
	var mi := MeshInstance3D.new()
	mi.position = box.get_center()
	mi.mesh = MergedMesh.build(list, mi.position)
	# Lampenglas leuchtet nur nachts
	for i in mi.mesh.get_surface_count():
		if mi.mesh.surface_get_material(i) == ModelLib.material("light"):
			mi.set_surface_override_material(i, PorchLights.glass())
	mi.visibility_range_end = SIGHT
	mi.visibility_range_end_margin = FADE
	mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	add_child(mi)


func _sign(s: Dictionary) -> void:
	var l := Shapes.label(tr(s.text), s.size, s.color)
	l.outline_size = 0
	l.double_sided = false
	l.shaded = true
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.visibility_range_end = SIGN_SIGHT
	l.transform = s.xf
	var font := l.font if l.font else ThemeDB.fallback_font
	var wide := font.get_multiline_string_size(l.text, HORIZONTAL_ALIGNMENT_CENTER, -1, l.font_size).x * l.pixel_size
	l.pixel_size *= (s.width as float) / wide
	add_child(l)


func _light() -> void:
	set_process(false)
	if DisplayServer.get_name() == "headless":
		return
	var lights := PorchLights.new()
	add_child(lights)
	for lamp in plan.lamps():
		lights.add(lamp[0], lamp[1], 0.25, PorchLights.ON, PorchLights.OFF)
	file = "outdoor_decor.glb"
	sight = EMBER_SIGHT
	_embers = single(&"embers", plan.embers)
	_embers.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	set_process(true)


## Die Glut glimmt nur im Dunkeln.
func _process(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = PorchLights.STEP
	_embers.visible = PorchLights.glow(_game.sim.clock.hours if _game and _game.sim else 12.0, PorchLights.ON, PorchLights.OFF) > 0.0
