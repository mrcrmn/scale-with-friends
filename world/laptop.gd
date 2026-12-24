class_name Laptop
extends Node3D
## Laptop: einer auf der Werkbank, einer am Schreibtisch der Halle, einer im Leitstand des Rechenzentrums.
## Alle zeigen dasselbe GaragOS; nur das Lieferziel im Shop richtet sich nach dem Standort (site).
## Am Terminal vor dem Händler (ShipTo.SHOP) gibt es nur Shop und Lieferungen.
## Der Bildschirm zeigt GaragOS live über einen SubViewport.
## Mit E fährt eine eigene Kamera so dicht vor das Display, dass es das ganze Bild füllt;
## es gibt kein 2D-Overlay. Mausklicks werden per Strahl auf den 3D-Bildschirm umgerechnet
## und wie Tastatur per push_input in den SubViewport geschickt. Esc oder E fährt zurück.
## Solange jemand davor sitzt, rendert er in echter Bildschirmauflösung (ScreenFit), sonst in
## GaragOS.SIZE; angeordnet wird die Oberfläche immer in GaragOS.SIZE.

signal opened
signal closed

## Gehäuse aus tools/blender/build_interior.py; das Bild liegt als eigenes Rechteck im Deckel
const FILE := "laptop.glb"
const SCREEN := Vector2(0.36, 0.225)
const LID_ANGLE := deg_to_rad(-104.0)
## Wie oft der Bildschirm in der Welt neu gezeichnet wird, solange niemand davor sitzt
const IDLE_REDRAW_S := 0.5
const IDLE_PACE_S := 4.0         ## so oft frischt der Inhalt auf, wenn jemand nur davorsteht
const READ_RANGE := 3.0          ## weiter weg liest niemand mit, dann ruht er
const SIGHT := 14.0              ## und ab hier wird auch das stehende Bild nicht mehr neu gezeichnet
const GROUP := &"laptops"
## Kamerafahrt zum Bildschirm: Dauer hin/zurück
const CAM_IN_S := 0.55
const CAM_OUT_S := 0.4
## Enger Blickwinkel vor dem Display, damit es kaum perspektivisch verzerrt
const CAM_FOV := 30.0
## Anteil der Bildhöhe bzw. -breite, den das Display am Ende einnimmt (1 = randlos). Etwas
## Rand, damit Rundung, Fensterrahmen oder die Notch im Vollbild nichts abschneiden.
const FILL := 0.96

var site := &"garage"            ## Standort, an dem er steht (vor dem Einhängen setzen)
var shown := true                ## steht gerade da (in der Halle erst mit dem Schreibtisch)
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
	viewport.size_2d_override = GaragOS.SIZE
	viewport.size_2d_override_stretch = true
	viewport.disable_3d = true
	viewport.transparent_bg = false
	viewport.gui_embed_subwindows = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(viewport)
	os = GaragOS.new()
	os.site = site
	viewport.add_child(os)
	os.close_requested.connect(close)
	add_to_group(GROUP)
	add_to_group(PadRig.AREA)
	add_to_group(PadRig.TABS)
	_build_body()
	# Fenstergröße oder Vollbild ändert sich, während jemand vor dem Display sitzt
	get_viewport().size_changed.connect(_refit)


func _build_body() -> void:
	var model := ModelLib.scene(FILE)
	add_child(model)
	# Deckel, hinten angeschlagen und leicht nach hinten geneigt
	var lid := model.find_child("Lid", true, false) as Node3D
	lid.position = Vector3(0, 0.022, -0.125)
	lid.rotation.x = LID_ANGLE + PI * 0.5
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
		var eye := get_viewport().get_camera_3d()
		var far := eye.global_position.distance_to(global_position) if eye else INF
		os.pace = IDLE_PACE_S if far < READ_RANGE else INF
		if far < SIGHT:
			viewport.render_target_update_mode = SubViewport.UPDATE_ONCE


## Hinstellen oder wegräumen. Weggeräumt ruht er samt GaragOS und steht niemandem im Weg.
func set_shown(on: bool) -> void:
	if not on:
		close()
	shown = on
	visible = on
	process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED


static func at_site(tree: SceneTree, id: StringName) -> Laptop:
	for l: Laptop in tree.get_nodes_in_group(GROUP):
		if l.site == id:
			return l
	return null


## Der nächste Laptop, der gerade dasteht. shopping: Zum Einkaufen genügt auch das Terminal beim Händler.
static func nearest(tree: SceneTree, from: Vector3, shopping := false) -> Laptop:
	var best: Laptop = null
	for l: Laptop in tree.get_nodes_in_group(GROUP):
		if l.shown and (shopping or l.site != ShipTo.SHOP) and (best == null or l.global_position.distance_squared_to(from) < best.global_position.distance_squared_to(from)):
			best = l
	return best


static func any_open(tree: SceneTree) -> bool:
	return tree.get_nodes_in_group(GROUP).any(func(l: Laptop) -> bool: return l.is_open())


func interaction_prompt(blob: Node) -> String:
	if user or blob.get("carried"):
		return ""
	return Fmt.t("E: Buy here and take it with you") if site == ShipTo.SHOP else Fmt.t("E: Use laptop")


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
	os.pace = GaragOS.REFRESH_S
	blob.input_enabled = false
	blob.capture_mouse(false)
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_sharpen()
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
	os.state.erase(ShipTo.STATE)   # beim nächsten Mal gilt wieder der eigene Standort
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
		if user == null:
			viewport.size = GaragOS.SIZE
			viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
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
	_sharpen()
	_cam_to = _docked_transform()
	if _docked:
		_cam.global_transform = _cam_to


## Rendert GaragOS in genau so vielen Pixeln, wie das Display vor der Kamera einnimmt.
func _sharpen() -> void:
	viewport.size = ScreenFit.pixels(get_window().size, GaragOS.SIZE, FILL)


## Kameralage, in der das Display das Bild füllt und jeder Bildpunkt auf einem Pixel liegt:
## Abstand aus Blickwinkel und Auflösung, Blick entlang der Bildschirmnormalen.
func _docked_transform() -> Transform3D:
	var frame := get_window().size
	var dist := ScreenFit.distance(frame, viewport.size, SCREEN.y, CAM_FOV)
	var normal := _screen.global_basis.z.normalized()
	var up := _screen.global_basis.y.normalized()
	var look := Basis.looking_at(-normal, up)
	var shift := ScreenFit.nudge(frame, viewport.size) * SCREEN.y / viewport.size.y
	return Transform3D(look, _screen.global_position + normal * dist + look.x * shift.x + look.y * shift.y)


## Angedockt sieht man fast nur das Display: Ohne ACES-Tonemapping und Belichtung der
## Welt erscheinen die GaragOS-Farben so, wie sie gestaltet sind.
func _screen_look(on: bool) -> void:
	if _cam == null:
		return
	if not on:
		_cam.environment = null
		_cam.attributes = null
		return
	ScreenFit.look(_cam)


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


## Umkehrung von _to_os: Punkt in GaragOS → Punkt auf dem Bildschirm
func _to_screen(at: Vector2) -> Vector2:
	var vis := get_viewport().get_visible_rect().size
	var uv := at / Vector2(GaragOS.SIZE)
	var p := _cam.to_local(_screen.to_global(Vector3((uv.x - 0.5) * SCREEN.x, (0.5 - uv.y) * SCREEN.y, 0.0)))
	var half := tan(deg_to_rad(_cam.fov) * 0.5) * -p.z
	return (Vector2(p.x * vis.y / vis.x, -p.y) / half + Vector2.ONE) * 0.5 * vis


## Für die Auswahl mit dem Gamepad (PadRig): GaragOS, solange die Kamera davorsteht.
func pad_area() -> Dictionary:
	return {"view": viewport, "to_screen": _to_screen} if _docked and _cam else {}


func pad_tab(dir: int) -> bool:
	if pad_area().is_empty():
		return false
	os.step_app(dir)
	return true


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


## Zwei Finger auf dem Trackpad (Mac): wie die Maus an die Stelle unter dem Zeiger schicken.
func _push_gesture(ev: InputEventGesture) -> void:
	var p: Variant = _to_os(ev.position)
	if p == null:
		return
	var e := ev.duplicate() as InputEventGesture
	e.position = p
	viewport.push_input(e, true)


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
	elif ev is InputEventGesture:
		if _docked:
			_push_gesture(ev)
		get_viewport().set_input_as_handled()
	elif ev is InputEventKey:
		viewport.push_input(ev)
		get_viewport().set_input_as_handled()
