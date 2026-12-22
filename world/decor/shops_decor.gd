class_name ShopsDecor
extends DecorSet
## Läden und Gastronomie: Händler, Café, Diner, Marktstände, Automaten, Werbung. Plätze nur über DecorSpots und die Daten der Karte, keine festen Weltkoordinaten.
## Wo was steht, legt ShopsPlan fest; Blobs, Abendlicht und Steppenläufer bewegt ShopsLife.
## Modelle aus tools/blender/build_shops_decor.py.

const FILE := "shops_decor.glb"
const SHADOW_SIGHT := 100.0        ## weiter weg werfen die Orte keinen Schatten
const FLAT: Array[StringName] = [&"patio", &"ad_omen", &"ad_ode", &"ad_thrift", &"ad_grokk", &"ad_verdia", &"ad_here"]
const LABEL_PX := 48               ## Schriftgröße, mit der Label3D rastert; die Höhe macht pixel_size
const SHADERS := {
	&"flag_cloth": preload("res://world/decor/flag.gdshader"),
	&"tube_man": preload("res://world/decor/tube_man.gdshader"),
}

var spots: DecorSpots
var plan: ShopsPlan
var life: ShopsLife


func _init(free_spots: DecorSpots) -> void:
	spots = free_spots


func _ready() -> void:
	file = FILE
	plan = ShopsPlan.new(spots)
	_draw_sites()
	life = ShopsLife.new(plan)
	for l in plan.labels:
		var node := _label(l)
		add_child(node)
		life.watch(l.id, node)
	for i in plan.cloths.size():
		_cloth(plan.cloths[i], i * 2.7)
	for l in plan.lamps:
		life.add_lamp(l)
	sight = ShopsPlan.MID
	for w in plan.weeds:
		life.add_weed(w, single(&"tumbleweed", Transform3D(Basis(), (w.path as PackedVector3Array)[0])))
	add_child(life)


## Je Ort und Sichtweite ein Netz, dazu eines für den Schatten.
func _draw_sites() -> void:
	var batches := {}
	for it in plan.items:
		var key := [it.site, it.sight]
		if not batches.has(key):
			batches[key] = ShopsBatch.new()
			batches[key].home = Transform3D(Basis(), plan.sites[it.site].origin)
		var origin: Vector3 = plan.sites[it.site].origin
		var xf: Transform3D = it.xf
		xf.origin -= origin
		batches[key].add(_model_parts(file, it.model), xf, Palette.natural(it.color) if it.color != Color.WHITE else Color.WHITE, not it.model in FLAT, BreakMark.piece(file, it.model, it.xf))
		if it.solid != Vector3.ZERO:
			block(it.xf * Transform3D(Basis(), Vector3.UP * it.solid.y * 0.5), it.solid)
	for key: Array in batches:
		var batch: ShopsBatch = batches[key]
		_site_mesh(batch.mesh(), plan.sites[key[0]].origin, key[1], GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
		var shadow := batch.shadow_mesh()
		if shadow:
			_site_mesh(shadow, plan.sites[key[0]].origin, minf(key[1], SHADOW_SIGHT), GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY)


func _site_mesh(mesh: Mesh, at: Vector3, reach: float, shadow: GeometryInstance3D.ShadowCastingSetting) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = at
	mi.cast_shadow = shadow
	mi.visibility_range_end = reach
	if shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
		mi.visibility_range_end_margin = FADE * 0.5
		mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	add_child(mi)


static func _label(l: Dictionary) -> Label3D:
	var n := Label3D.new()
	n.text = l.text
	n.font = UiKit.font(&"title")
	n.font_size = LABEL_PX
	n.pixel_size = float(l.height) / LABEL_PX
	n.modulate = l.color
	n.outline_size = 0
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.double_sided = false
	n.shaded = true
	n.line_spacing = -6.0
	n.alpha_cut = Label3D.ALPHA_CUT_OPAQUE_PREPASS
	if float(l.width) > 0.0:
		n.width = float(l.width) / n.pixel_size
		n.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	n.visibility_range_end = clampf(float(l.height) * 420.0, 14.0, 80.0)
	n.transform = l.xf
	return n


## Stoff, den ein Shader bewegt: jede Farbfläche bekommt dasselbe Material in ihrer Farbe.
func _cloth(c: Dictionary, phase: float) -> void:
	var mi := single(c.model, c.xf)
	for i in mi.mesh.get_surface_count():
		var src := mi.mesh.surface_get_material(i)
		var key := src.resource_name.trim_prefix("swf_") if src else ""
		var m := ShaderMaterial.new()
		m.shader = SHADERS[c.model]
		m.set_shader_parameter("color", Palette.natural(c.color) if key == "tint" else ModelLib.material(key).albedo_color)
		m.set_shader_parameter("phase", phase)
		mi.set_surface_override_material(i, m)
	mi.lod_bias = 100.0                                                    # vereinfachte Stufen passen nicht zur Verformung
	mi.extra_cull_margin = 3.0
	mi.visibility_range_end = 160.0
