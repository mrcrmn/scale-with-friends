class_name GameSeat
extends Node3D
## Eigener Blob in einem Minispiel mit eigener Kamera: übernimmt Kamera und Eingabe, lässt den Blob von
## selbst laufen und gibt am Ende alles sauber zurück. Basis für „Rolling Release“ und „Full Stack“; was
## die Tasten tun, wohin der Blob geht und was die Kamera zeigt, sagt das Spiel (Funktionen unten).

const FLY_OUT := 0.45
const TURN := 0.14                        ## so schnell dreht der Blob sich zum Spiel (Anteil je Physiktakt)

var sync: Node                            ## hat world und me()
var blob: Blob                            ## null = nicht im Spiel
var bodies: Array[PhysicsBody3D] = []     ## durch die läuft der Mitspieler einfach hindurch (Banden, Stühle)

var _cam: Camera3D
var _snap := 0.0                          ## 0..1 seit dem letzten Wechsel der Ansicht: erst gleiten, dann folgen
var _view := -1
var _time := 0.0
var _entered := 0.0


func _init(s: Node) -> void:
	sync = s
	process_priority = 30                 # nach allem, was sich bewegt


# --- Was das Spiel festlegt -----------------------------------------------------------------------

## Noch dabei? false tritt zurück.
func _stays(_delta: float) -> bool:
	return true

## Jedes Bild: Eingaben auswerten.
func _play(_delta: float) -> void:
	pass

## Taste gedrückt oder losgelassen; true = verbraucht.
func _press(_ev: InputEvent) -> bool:
	return false

## E oder Esc; true = verbraucht (z. B. nur das Laden abgebrochen).
func _back() -> bool:
	return false

## Mausbewegung oder Stick, wie bei der Kamera.
func _turn(_by: Vector2) -> void:
	pass

## [Ziel in der Welt, Blickrichtung]; ohne Ziel bleibt er stehen.
func _walk() -> Array:
	return []

## [Ansicht (int), Lage in der Welt, Bildwinkel, wie schnell sie folgt]
func _camera() -> Array:
	return []

func _on_enter() -> void:
	pass

func _on_leave() -> void:
	pass


# --- Hinein und hinaus ----------------------------------------------------------------------------

func is_on() -> bool:
	return blob != null


## Kamera und Eingabe übernehmen.
func enter(b: Blob) -> void:
	if blob or b == null or not b.input_enabled or b.phone_open or b.vehicle or b.is_ragdoll() or b.carried:
		return
	blob = b
	b.input_enabled = false
	b.capture_mouse(true)
	b.bot = true
	b.bot_wish = Vector3.ZERO
	b.mirror_view = true                  # blendet die Arme der Ich-Ansicht aus
	for body in bodies:
		_pass_through(b, body, true)
	_entered = 0.0
	_view = -1
	if _cam == null:
		_cam = Camera3D.new()
		_cam.top_level = true
		_cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		add_child(_cam)
		_cam.global_transform = b.camera.global_transform
		_cam.fov = b.camera.fov
	_cam.near = 0.05
	_cam.far = b.camera.far
	_cam.cull_mask = b.camera.cull_mask
	_cam.current = true
	if sync.world.hud:
		sync.world.hud.visible = false
	_on_enter()


## Zurücktreten; die Partie läuft weiter, man kommt mit E wieder her.
func leave() -> void:
	if blob == null:
		return
	var b := blob
	blob = null
	_on_leave()
	if not is_instance_valid(b):
		_drop_cam()
		return
	_release(b)
	if b.visual and b.visual.model:
		b.visual.model.set_shadow_only(false)     # Stand wie set_first_person(false); Blob schaltet gleich um
	var from := _cam.global_transform
	var fov := _cam.fov
	var t := create_tween()
	t.tween_method(func(k: float) -> void:
		if _cam and is_instance_valid(b) and blob == null:
			var to := b.camera.global_transform
			var q := from.basis.get_rotation_quaternion().slerp(to.basis.get_rotation_quaternion(), k)
			_cam.global_transform = Transform3D(Basis(q), from.origin.lerp(to.origin, k))
			_cam.fov = lerpf(fov, b.camera.fov, k), 0.0, 1.0, FLY_OUT).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	t.tween_callback(func() -> void:
		if blob:
			return   # schon wieder dabei
		_drop_cam()
		if is_instance_valid(b):
			b.camera.current = true
			b.input_enabled = true
		if sync.world.hud:
			sync.world.hud.visible = true)


func _release(b: Blob) -> void:
	b.bot = false
	b.bot_wish = Vector3.ZERO
	b.mirror_view = false
	b.look_pitch = -0.2
	for body in bodies:
		_pass_through(b, body, false)


static func _pass_through(b: Blob, body: Variant, on: bool) -> void:
	if not is_instance_valid(body):
		return
	if on:
		b.add_collision_exception_with(body)
	else:
		b.remove_collision_exception_with(body)


## Neuer Körper, der dem Mitspieler nicht im Weg stehen soll.
func let_through(body: PhysicsBody3D) -> void:
	bodies.append(body)
	if blob:
		_pass_through(blob, body, true)


func forget_body(body: PhysicsBody3D) -> void:
	bodies.erase(body)
	if blob:
		_pass_through(blob, body, false)


func _drop_cam() -> void:
	if _cam:
		_cam.queue_free()
		_cam = null


func _exit_tree() -> void:
	if blob and is_instance_valid(blob):
		_release(blob)
		blob.input_enabled = true
		if blob.camera:
			blob.camera.current = true
	blob = null


# --- Ablauf ---------------------------------------------------------------------------------------

func _input(ev: InputEvent) -> void:
	# Ohne gefangene Maus (Einstellungen offen, Fenster gewechselt) gehört die Eingabe den anderen
	if blob == null or not InputDevice.grabbed():
		return
	if ev is InputEventMouseMotion:
		_turn(PadLook.mouse((ev as InputEventMouseMotion).relative))
	elif ev.is_action_pressed("interact") or ev.is_action_pressed("pause"):
		if not _back():
			leave()
	elif not _press(ev) and not (ev is InputEventMouse or ev is InputEventKey or ev is InputEventJoypadButton):
		return
	get_viewport().set_input_as_handled()


## Klick ins Fenster fängt die Maus wieder ein.
func _unhandled_input(ev: InputEvent) -> void:
	if blob and ev is InputEventMouseButton and ev.is_pressed() and not InputDevice.grabbed():
		blob.capture_mouse(true)
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if blob == null:
		return
	_time += delta
	_entered += delta
	if not is_instance_valid(blob) or blob.is_ragdoll() or blob.vehicle or not _stays(delta):
		leave()
		return
	_play(delta)
	if blob == null:
		return
	var shot := _camera()
	if not shot.is_empty():
		_move_camera(shot, delta)
	# In den ersten Momenten blendet der Blob selbst noch zwischen seinen Ansichten um
	if blob.visual.model and _entered < 0.8:
		blob.visual.model.set_shadow_only(false)


func _physics_process(_delta: float) -> void:
	if blob == null or not is_instance_valid(blob):
		return
	var plan := _walk()
	blob.bot_wish = Vector3.ZERO
	if plan.is_empty():
		return
	var way: Vector3 = plan[0] - blob.global_position
	way.y = 0.0
	if way.length() > 0.07:
		blob.bot_wish = way.limit_length(0.45) / 0.45
	var face: Vector3 = way if way.length() > 1.4 else plan[1]
	if Vector2(face.x, face.z).length() > 0.01:
		blob.look_yaw = lerp_angle(blob.look_yaw, atan2(-face.x, -face.z), TURN)
	blob.look_pitch = lerpf(blob.look_pitch, -0.25, 0.1)


func _move_camera(shot: Array, delta: float) -> void:
	if int(shot[0]) != _view:
		_view = int(shot[0])
		_snap = 0.0
	_snap = minf(_snap + delta / 0.8, 1.0)
	var to: Transform3D = shot[1]
	var k := 1.0 - exp(-delta * lerpf(4.0, float(shot[3]), _snap * _snap))
	var q := _cam.global_basis.get_rotation_quaternion().slerp(to.basis.orthonormalized().get_rotation_quaternion(), k)
	_cam.global_transform = Transform3D(Basis(q), _cam.global_position.lerp(to.origin, k))
	_cam.fov = lerpf(_cam.fov, float(shot[2]), k)
