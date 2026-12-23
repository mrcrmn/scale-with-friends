class_name PuddleView
extends SubViewport
## Spiegelbild für Pfützen und nasse Straßen: rendert die Welt noch einmal aus dem Spiegelbild der Kamera
## unter der Straße (PuddlePlane), klein, ohne Schatten und nur bis SIGHT. Hängt in einem zweiten, noch
## kleineren Viewport (soft), der es senkrecht verwischt: So sieht nasser Asphalt neben den Pfützen aus.

const SHARE := 0.5               ## Bildhöhe gegenüber dem Hauptbild …
const MAX_HEIGHT := 540          ## … und nie mehr als so viele Zeilen
const SOFT := 2                  ## das verwischte Bild ist noch einmal so viel kleiner
const SIGHT := 200.0             ## so weit reicht die Spiegelung (m) …
const HAZE := 90.0               ## … ab hier geht sie im Dunst auf, damit am Ende nichts aufspringt
const LAYER_SUN := 32            ## Ebene 6: Zwillinge von Sonne und Mond ohne Schatten, nur für diese Kamera

var camera := Camera3D.new()
var soft := SubViewport.new()
var suns: Array[MirrorSun] = []
var _env: Environment
var _from: Environment


func _init() -> void:
	name = "Pfuetzenbild"
	use_hdr_2d = true
	msaa_3d = Viewport.MSAA_2X
	positional_shadow_atlas_size = 0
	mesh_lod_threshold = 4.0
	gui_disable_input = true
	render_target_update_mode = SubViewport.UPDATE_DISABLED
	camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	camera.near = 0.1
	camera.far = SIGHT
	camera.cull_mask &= ~(BlobModel.LAYER_HANDS | MirrorSun.LAYER | MirrorSun.LAYER_REAL | PuddlePlane.LAYER_SKIP)
	add_child(camera)
	soft.name = "Naesse"
	soft.use_hdr_2d = true
	soft.disable_3d = true
	soft.gui_disable_input = true
	soft.render_target_update_mode = SubViewport.UPDATE_DISABLED
	var smear := ColorRect.new()
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://world/reflect/puddle_smear.gdshader")
	mat.set_shader_parameter(&"sharp", get_texture())
	smear.material = mat
	smear.set_anchors_preset(Control.PRESET_FULL_RECT)
	soft.add_child(smear)
	soft.add_child(self)             # als Kind wird es vorher gezeichnet


func _ready() -> void:
	camera.make_current()


## Sonne und Mond der Welt, in ihrer Reihenfolge (wie PlanarView.light_by, aber ohne Schatten).
func light_by(real: Array[DirectionalLight3D]) -> void:
	for l in real:
		if l:
			var twin := MirrorSun.new(l)
			twin.layers = LAYER_SUN
			suns.append(twin)
			add_child(twin)


## Bild für diese Kamera und eine Ebene auf Höhe y malen. screen: Größe des Hauptbilds.
func paint(eye: Camera3D, y: float, screen: Vector2, sky: Environment) -> void:
	var px := pixels(screen)
	if size != px:
		size = px
		soft.size = px / SOFT
	_follow(sky)
	for s in suns:
		s.follow()
		s.shadow_enabled = false
	camera.fov = eye.fov
	camera.keep_aspect = eye.keep_aspect
	camera.global_transform = PuddlePlane.camera(eye.global_transform, y)
	render_target_update_mode = SubViewport.UPDATE_ALWAYS
	soft.render_target_update_mode = SubViewport.UPDATE_ALWAYS


func busy() -> bool:
	return render_target_update_mode != SubViewport.UPDATE_DISABLED


func rest() -> void:
	render_target_update_mode = SubViewport.UPDATE_DISABLED
	soft.render_target_update_mode = SubViewport.UPDATE_DISABLED
	for s in suns:
		s.visible = false


static func pixels(screen: Vector2) -> Vector2i:
	var h := clampi(roundi(screen.y * SHARE / 4.0) * 4, 64, MAX_HEIGHT)
	return Vector2i(maxi(roundi(h * screen.x / maxf(screen.y, 1.0) / 4.0) * 4, 64), h)


## Himmel und Licht der Welt, linear wie in PlanarView; der Dunst verschluckt alles vor SIGHT.
func _follow(sky: Environment) -> void:
	if sky == null:
		return
	if _from != sky:
		_from = sky
		_env = sky.duplicate() as Environment
		_env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
		_env.tonemap_exposure = 1.0
		_env.adjustment_enabled = false
		_env.glow_enabled = false
		_env.ssao_enabled = false
		camera.environment = _env
	for key in PlanarView.FOLLOW:
		if key == &"ssao_enabled":
			continue
		var v: Variant = sky.get(key)
		if key == &"fog_depth_begin":
			v = minf(v, HAZE)
		elif key == &"fog_depth_end":
			v = minf(v, SIGHT)
		if _env.get(key) != v:
			_env.set(key, v)
