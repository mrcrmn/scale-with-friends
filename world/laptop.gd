class_name Laptop
extends Node3D
## Laptop auf der Werkbank. Der Bildschirm zeigt GaragOS live über einen SubViewport.
## Mit E fährt eine eigene Kamera so dicht vor das Display, dass es das ganze Bild füllt;
## es gibt kein 2D-Overlay. Mausklicks werden per Strahl auf den 3D-Bildschirm umgerechnet
## und wie Tastatur per push_input in den SubViewport geschickt. Esc oder E fährt zurück.

signal opened
signal closed

const SCREEN := Vector2(0.36, 0.225)
const LID_ANGLE := deg_to_rad(-104.0)
## Wie oft der Bildschirm in der Welt neu gezeichnet wird, solange niemand davor sitzt
const IDLE_REDRAW_S := 0.5
## Kamerafahrt zum Bildschirm: Dauer hin/zurück
const CAM_IN_S := 0.55
const CAM_OUT_S := 0.4
## Enger Blickwinkel vor dem Display, damit es kaum perspektivisch verzerrt
const CAM_FOV := 30.0
## Anteil der Bildhöhe bzw. -breite, den das Display am Ende einnimmt (1 = randlos). Etwas
## Rand, damit Rundung, Fensterrahmen oder die Notch im Vollbild nichts abschneiden.
const FILL := 0.96

var viewport: SubViewport
var os: GaragOS
var user: Blob = null

var _redraw := 0.0
var _screen: MeshInstance3D
## Eigene Kamera für die Fahrt; die Blob-Kamera bleibt unangetastet
var _cam: Camera3D
var _cam_from: Transform3D
var _cam_to: Transform3D
var _fov_from := 70.0
var _fov_to := 70.0
var _cam_tween: Tween
## Erst wenn die Kamera vor dem Display steht, gehen Mausereignisse hinein
var _docked := false


func _ready() -> void:
	name = "Laptop"
	viewport = SubViewport.new()
	viewport.size = GaragOS.SIZE
	viewport.disable_3d = true
	viewport.transparent_bg = false
	viewport.gui_embed_subwindows = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(viewport)
	os = GaragOS.new()
	viewport.add_child(os)
	os.close_requested.connect(close)
	_build_body()
	# Fenstergröße oder Vollbild ändert sich, während jemand vor dem Display sitzt
	get_viewport().size_changed.connect(_refit)


func _build_body() -> void:
	var dark := Color("3a3550")
	# Unterteil mit Tastatur und Touchpad
	add_child(Shapes.at(Shapes.box(Vector3(0.38, 0.022, 0.26), Color("d9dbe6"), 0.01), Vector3(0, 0.011, 0)))
	add_child(Shapes.at(Shapes.box(Vector3(0.32, 0.004, 0.12), dark, 0.002), Vector3(0, 0.023, -0.035)))
	add_child(Shapes.at(Shapes.box(Vector3(0.11, 0.003, 0.065), Color("c3c6d4"), 0.004), Vector3(0, 0.023, 0.075)))
	# Deckel, hinten angeschlagen und leicht nach hinten geneigt
	var lid := Node3D.new()
	lid.position = Vector3(0, 0.022, -0.125)
	lid.rotation.x = LID_ANGLE + PI * 0.5
	add_child(lid)
	lid.add_child(Shapes.at(Shapes.box(Vector3(0.38, 0.25, 0.012), Color("d9dbe6"), 0.01), Vector3(0, 0.125, -0.006)))
	var screen := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = SCREEN
	screen.mesh = quad
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_texture = viewport.get_texture()
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	screen.material_override = mat
	screen.position = Vector3(0, 0.13, 0.0005)
	lid.add_child(screen)
	_screen = screen
	# Kleiner Aufkleber hinten auf dem Deckel
	lid.add_child(Shapes.at(Shapes.cylinder(0.03, 0.002, Color("ff9f8a")), Vector3(0, 0.13, -0.0125), Vector3(PI * 0.5, 0, 0)))
	# Kollision für den Blick-Strahl (Ebene 1)
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.4, 0.26, 0.28)
	shape.shape = box
	shape.position = Vector3(0, 0.13, -0.02)
	body.add_child(shape)
	add_child(body)


func _process(delta: float) -> void:
	if user:
		return
	_redraw -= delta
	if _redraw <= 0.0:
		_redraw = IDLE_REDRAW_S
		viewport.render_target_update_mode = SubViewport.UPDATE_ONCE


func interaction_prompt(blob: Node) -> String:
	if user or blob.get("carried"):
		return ""
	return Fmt.t("E: Use laptop")


func interact(blob: Node) -> void:
	if blob is Blob and (blob as Blob).local:
		open(blob)


func is_open() -> bool:
	return user != null


## Öffnet GaragOS für den lokalen Blob; app wählt optional die Start-App.
func open(blob: Blob, app := &"") -> void:
	if user:
		return
	user = blob
	blob.input_enabled = false
	blob.capture_mouse(false)
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	if app != &"":
		os.open(app)
	Sfx.play("ui_open", null, -6.0)
	opened.emit()
	_fly_in(blob)


func close() -> void:
	if user == null:
		return
	Sfx.play("ui_close", null, -6.0)
	var b := user
	user = null
	_docked = false
	Input.set_default_cursor_shape(Input.CURSOR_ARROW)
	# Hover-Zustände im Betriebssystem lösen, damit nichts hervorgehoben bleibt
	var away := InputEventMouseMotion.new()
	away.position = Vector2(-10, -10)
	away.global_position = away.position
	viewport.push_input(away, true)
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	closed.emit()
	# Erst nach der Rückfahrt darf der Blob wieder laufen
	_fly_out(b, func() -> void:
		if is_instance_valid(b) and user == null:
			b.input_enabled = true
			b.capture_mouse(true))


# --- Kamerafahrt ---------------------------------------------------------------------

func _fly_in(blob: Blob) -> void:
	if blob.camera == null or not is_inside_tree():
		return
	if _cam == null:
		_cam = Camera3D.new()
		_cam.top_level = true
		_cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		add_child(_cam)
		_cam.global_transform = blob.camera.global_transform
		_cam.fov = blob.camera.fov
	_cam.near = 0.02
	_cam.far = blob.camera.far
	_cam.cull_mask = blob.camera.cull_mask
	_cam.current = true
	_cam_from = _cam.global_transform
	_cam_to = _docked_transform()
	_fov_from = _cam.fov
	_fov_to = CAM_FOV
	_run_cam(CAM_IN_S, func() -> void:
		_docked = user != null
		_screen_look(_docked))


func _fly_out(blob: Blob, done: Callable) -> void:
	if _cam == null or not is_instance_valid(blob) or blob.camera == null:
		_drop_cam(blob)
		done.call()
		return
	_screen_look(false)
	_cam_from = _cam.global_transform
	# Ziel ist die Blob-Kamera, die sich währenddessen nicht bewegt (Eingabe gesperrt)
	_cam_to = blob.camera.global_transform
	_fov_from = _cam.fov
	_fov_to = blob.camera.fov
	_run_cam(CAM_OUT_S, func() -> void:
		_drop_cam(blob)
		done.call())


func _refit() -> void:
	if _cam == null or user == null:
		return
	_cam_to = _docked_transform()
	if _docked:
		_cam.global_transform = _cam_to


## Kameralage, in der das Display genau das Bild füllt: Abstand aus Blickwinkel und
## Seitenverhältnis, Blick entlang der Bildschirmnormalen.
func _docked_transform() -> Transform3D:
	var vis := get_viewport().get_visible_rect().size
	var aspect := vis.x / maxf(vis.y, 1.0)
	var height := maxf(SCREEN.y, SCREEN.x / aspect) / FILL
	var dist := height * 0.5 / tan(deg_to_rad(CAM_FOV) * 0.5)
	var center := _screen.global_position
	var normal := _screen.global_basis.z.normalized()
	var up := _screen.global_basis.y.normalized()
	var eye := center + normal * dist
	return Transform3D(Basis.looking_at(center - eye, up), eye)


## Angedockt sieht man fast nur das Display: Ohne ACES-Tonemapping und Belichtung der
## Welt erscheinen die GaragOS-Farben so, wie sie gestaltet sind.
func _screen_look(on: bool) -> void:
	if _cam == null:
		return
	if not on:
		_cam.environment = null
		_cam.attributes = null
		return
	var world_env := get_viewport().world_3d.environment if get_viewport().world_3d else null
	var env: Environment = world_env.duplicate() if world_env else Environment.new()
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.tonemap_exposure = 1.0
	env.glow_enabled = false
	env.adjustment_enabled = false
	_cam.environment = env
	_cam.attributes = CameraAttributesPractical.new()


func _run_cam(duration: float, done: Callable) -> void:
	if _cam_tween:
		_cam_tween.kill()
	_cam_tween = create_tween()
	_cam_tween.tween_method(_cam_step, 0.0, 1.0, duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_cam_tween.tween_callback(done)


## Position linear, Drehung per Slerp, damit die Basis nicht verzerrt
func _cam_step(t: float) -> void:
	if _cam == null:
		return
	var q := _cam_from.basis.get_rotation_quaternion().slerp(_cam_to.basis.get_rotation_quaternion(), t)
	_cam.global_transform = Transform3D(Basis(q), _cam_from.origin.lerp(_cam_to.origin, t))
	_cam.fov = lerpf(_fov_from, _fov_to, t)


func _drop_cam(blob: Blob) -> void:
	if is_instance_valid(blob) and blob.camera:
		blob.camera.current = true
	if _cam:
		_cam.queue_free()
		_cam = null


# --- Eingabe -------------------------------------------------------------------------

## Bildschirmpunkt (Koordinaten des Haupt-Viewports) → Pixel in GaragOS, oder null wenn
## der Strahl das Display verfehlt. Rechnet selbst mit Blickwinkel und sichtbarem Rechteck,
## damit der Stretch-Modus keine Rolle spielt.
func _to_os(pos: Vector2) -> Variant:
	if _cam == null:
		return null
	var vis := get_viewport().get_visible_rect().size
	var ndc := pos / vis * 2.0 - Vector2.ONE
	var half := tan(deg_to_rad(_cam.fov) * 0.5)
	var dir := _cam.global_basis * Vector3(ndc.x * half * vis.x / vis.y, -ndc.y * half, -1.0)
	var plane := Plane(_screen.global_basis.z.normalized(), _screen.global_position)
	var hit: Variant = plane.intersects_ray(_cam.global_position, dir)
	if hit == null:
		return null
	var local := _screen.to_local(hit)
	var uv := Vector2(local.x / SCREEN.x + 0.5, 0.5 - local.y / SCREEN.y)
	# Kleine Toleranz, damit der äußerste Pixelrand nicht an Rundungsfehlern scheitert
	if uv.x < -0.005 or uv.y < -0.005 or uv.x > 1.005 or uv.y > 1.005:
		return null
	return uv.clamp(Vector2.ZERO, Vector2.ONE) * Vector2(GaragOS.SIZE)


func _push_mouse(ev: InputEventMouse) -> void:
	var p: Variant = _to_os(ev.position)
	if p == null:
		return
	var e := ev.duplicate() as InputEventMouse
	e.position = p
	e.global_position = p
	if e is InputEventMouseMotion:
		var m := e as InputEventMouseMotion
		var before: Variant = _to_os(ev.position - m.relative)
		m.relative = (p as Vector2) - (before as Vector2) if before != null else Vector2.ZERO
	viewport.push_input(e, true)
	var hovered := viewport.gui_get_hovered_control()
	Input.set_default_cursor_shape(hovered.mouse_default_cursor_shape if hovered else Input.CURSOR_ARROW)


func _input(ev: InputEvent) -> void:
	if user == null:
		return
	if ev is InputEventKey and viewport.gui_get_focus_owner() is LineEdit:
		# Beim Tippen gehören alle Tasten dem Feld (auch E); Esc verlässt nur das Feld
		if ev.is_action_pressed("pause"):
			viewport.gui_release_focus()
		else:
			viewport.push_input(ev)
		get_viewport().set_input_as_handled()
	elif ev.is_action_pressed("pause") or ev.is_action_pressed("interact"):
		get_viewport().set_input_as_handled()
		close()
	elif ev is InputEventMouse:
		if _docked:
			_push_mouse(ev)
		get_viewport().set_input_as_handled()
	elif ev is InputEventKey:
		viewport.push_input(ev)
		get_viewport().set_input_as_handled()
