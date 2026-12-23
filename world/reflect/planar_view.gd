class_name PlanarView
extends SubViewport
## Spiegelbild mit einer zweiten Kamera: rendert die Welt noch einmal aus dem Spiegelbild des Auges
## (MirrorView). Läuft mit jedem Treiber. Das Bild bleibt linear und unbelichtet; die Belichtung
## bekommt es erst zusammen mit dem Glas im Hauptbild.

const FAR := 220.0             ## so weit sieht der Spiegel; auch die Schatten der Sonne reichen im Bild nur bis hierhin
const SMALL := 360             ## unter dieser Bildhöhe sieht man die Kontaktschatten (SSAO) im Spiegel nicht mehr
## Diese Werte des Himmels ändern sich im Spiel und müssen im Spiegel mitlaufen (DayNight, Wetter)
const FOLLOW: Array[StringName] = [&"sky", &"background_energy_multiplier", &"ambient_light_color", &"ambient_light_energy",
	&"ambient_light_sky_contribution", &"fog_light_color", &"fog_light_energy", &"fog_density", &"fog_depth_begin",
	&"fog_depth_end", &"fog_depth_curve", &"fog_aerial_perspective", &"fog_enabled", &"ssao_enabled"]

var camera := Camera3D.new()
var env: Environment
var _from: Environment
var suns: Array[MirrorSun] = []
var lamps := MirrorLamps.new()
var room: MirrorRoom           ## Raum der gerade gemalten Fläche, null im Freien
var pace := MirrorPace.new()
static var whole := false       ## alles mitzeichnen, ohne MirrorRoom und MirrorLamps (nur zum Vergleich, ReflectLab)


func _init() -> void:
	name = "Spiegelkamera"
	use_hdr_2d = true
	msaa_3d = Viewport.MSAA_2X
	positional_shadow_atlas_size = 1024
	mesh_lod_threshold = 2.0
	gui_disable_input = true
	render_target_update_mode = SubViewport.UPDATE_DISABLED
	camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	camera.cull_mask = camera.cull_mask & ~(BlobModel.LAYER_HANDS | MirrorSun.LAYER_REAL | MirrorLamps.LAYER_REAL) | MirrorLamps.CASTER
	add_child(camera)


func _ready() -> void:
	camera.make_current()
	add_child(lamps)
	if Args.reflect_lab != "":
		RenderingServer.viewport_set_measure_render_time(get_viewport_rid(), true)


## Sonne und Mond der Welt, in ihrer Reihenfolge.
func light_by(real: Array[DirectionalLight3D]) -> void:
	for l in real:
		if l:
			suns.append(MirrorSun.new(l))
			add_child(suns.back())


## Bild für diese Fläche und dieses Auge im nächsten Bild malen.
func paint(plane: Transform3D, extent: Vector2, eye: Vector3, pixels: Vector2i, sky: Environment) -> void:
	var fresh := size != pixels
	if fresh:
		size = pixels
	_follow(sky)
	for s in suns:
		s.follow()
	camera.global_transform = MirrorView.camera(plane, eye)
	var f := MirrorView.frustum(plane, extent, eye, 0.002)
	camera.set_frustum(f[0], f[1], f[2], f[2] + (room.sight(plane, extent, eye, FAR) if room and not whole else FAR))
	if whole:
		lamps.rest()
	else:
		lamps.follow(plane, room, camera)
		if maxi(pixels.x, pixels.y) < SMALL:
			env.ssao_enabled = false
	var skip := pace.skips(eye, plane.origin, _blob_spots(), get_process_delta_time()) and not whole and not fresh
	render_target_update_mode = SubViewport.UPDATE_DISABLED if skip else SubViewport.UPDATE_ALWAYS


func _blob_spots() -> PackedVector3Array:
	var out := PackedVector3Array()
	for b in get_tree().get_nodes_in_group(&"blobs"):
		if b is Node3D:
			out.append((b as Node3D).global_position)
	return out


func rest() -> void:
	render_target_update_mode = SubViewport.UPDATE_DISABLED
	lamps.rest()
	for s in suns:
		s.visible = false


func busy() -> bool:
	return render_target_update_mode != SubViewport.UPDATE_DISABLED


## Himmel und Licht der Welt, aber ohne Tonwerte: Die kommen im Hauptbild, sonst lägen sie doppelt an.
func _follow(sky: Environment) -> void:
	if sky == null:
		return
	if _from != sky:
		_from = sky
		env = sky.duplicate() as Environment
		env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
		env.tonemap_exposure = 1.0
		env.adjustment_enabled = false
		env.glow_enabled = false
		camera.environment = env
	for key in FOLLOW:
		var v: Variant = sky.get(key)
		if env.get(key) != v:
			env.set(key, v)
