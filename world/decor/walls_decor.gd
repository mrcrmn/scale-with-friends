class_name WallsDecor
extends DecorSet
## Stützmauern an den Terrassen und die Staumauer. Was wo hängt, rechnet WallsPlan aus; hier wird es
## gezeichnet (je Mauerfeld ein Netz), beschriftet und beleuchtet.

const FONT := preload("res://assets/fonts/Fredoka.ttf")
const WEIGHT := 700               ## Schriftstärke: die dünne verschwindet auf Entfernung
const SIGHT := 140.0
const DAM_SIGHT := 420.0          ## die Staumauer sieht man durch das halbe Tal
const LAMP_GAP := 0.5             ## Glas der Wandlampe vor der Mauer

var spots: DecorSpots
var plan: WallsPlan
var _font := FontVariation.new()


func _init(free_spots: DecorSpots) -> void:
	name = "WallsDecor"
	spots = free_spots


func _ready() -> void:
	plan = WallsPlan.new(spots)
	var groups := {}
	for it in plan.items:
		if not groups.has(it.bay):
			groups[it.bay] = []
		groups[it.bay].append(it)
	for bay: int in groups:
		_draw(groups[bay], DAM_SIGHT if bay == plan.bays.size() else SIGHT)
	MergedMesh.forget()
	for s in plan.solids:
		block(s.xf, s.size)
	_font.base_font = FONT
	_font.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): WEIGHT}
	for t in plan.texts:
		_letter(t)
	_leak()
	if DisplayServer.get_name() != "headless":
		var lights := PorchLights.new()
		add_child(lights)
		for l in plan.lamps:
			lights.add(l.at, l.out, LAMP_GAP, PorchLights.ON, PorchLights.OFF)


## Ein Mauerfeld als ein Netz; Lampenglas leuchtet nur nachts.
func _draw(list: Array, far: float) -> void:
	var center := Vector3.ZERO
	for it: Dictionary in list:
		center += it.xf.origin / list.size()
	var mi := MeshInstance3D.new()
	var mesh := MergedMesh.build(list, center)
	for i in mesh.get_surface_count():
		if mesh.surface_get_material(i) == ModelLib.material("light"):
			mesh.surface_set_material(i, PorchLights.glass())
	mi.mesh = mesh
	mi.position = center
	_fade(mi, far)
	add_child(mi)


func _fade(mi: MeshInstance3D, far: float) -> void:
	mi.visibility_range_end = far
	mi.visibility_range_end_margin = FADE
	mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF


## Aufgemalte Schrift, so groß wie der Platz erlaubt.
func _letter(t: Dictionary) -> void:
	var m := TextMesh.new()
	m.font = _font
	m.text = tr(t.text)
	m.font_size = 64
	m.pixel_size = 0.01
	m.depth = 0.0
	m.curve_step = 2.0
	var box := m.get_aabb()
	var k := minf(float(t.size.x) / box.size.x, float(t.size.y) / box.size.y)
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = Palette.mat(t.color)
	mi.transform = t.xf * Transform3D(Basis.from_scale(Vector3(k, k, 1.0)), Vector3(-box.get_center().x * k, -box.get_center().y * k, 0.0))
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if float(t.sight) > 0.0:
		mi.visibility_range_end = t.sight
	else:
		_fade(mi, DAM_SIGHT if t.dam else SIGHT)
	add_child(mi)


## Dünner Wasserstrahl aus dem Riss in den Eimer.
func _leak() -> void:
	const SIDES := 6
	const STEPS := 10
	var from: Vector3 = plan.leak.from
	var way: Vector3 = plan.leak.to - from
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in STEPS + 1:
		var t := float(k) / STEPS
		for i in SIDES + 1:
			var a := TAU * i / SIDES
			var around := Vector3(cos(a), 0, sin(a))
			st.set_uv(Vector2(float(i) / SIDES * 0.3, t))
			st.set_normal(around)
			st.add_vertex(Vector3(way.x * t, way.y * t * t, way.z * t) + around * lerpf(0.045, 0.075, t))
	for k in STEPS:
		for i in SIDES:
			var a := k * (SIDES + 1) + i
			for v in [a, a + 1, a + SIDES + 2, a, a + SIDES + 2, a + SIDES + 1]:
				st.add_index(v)
	var mi := MeshInstance3D.new()
	mi.name = "Leck"
	mi.mesh = st.commit()
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://world/waterfall.gdshader")
	mi.material_override = mat
	mi.position = from
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = SIGHT
	add_child(mi)
