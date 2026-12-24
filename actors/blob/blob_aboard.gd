class_name BlobAboard
extends RefCounted
## Ein Blob auf seinem Platz im Boot: hält ihn auf der Sitzfläche, führt beim eigenen Blob Blick, Kamera und
## Tasten und bringt ihn beim Aussteigen auf den Steg oder ins Wasser. Wer wo sitzt, entscheidet BoatSync.
## Die Hotbar geht auch im Boot; mit der Angel in der Hand bleibt der Blick an Bord (RodHand).

const LOOK := 2.2                 ## so weit (rad) kann man sich im Sitz umdrehen
const JUMP_OFF := 4.0             ## m/s: schneller steigt niemand aus, man fällt über Bord
const HELP_REACH := 7.0

var blob: Blob
var boat: Boat
var seat := -1
var yaw := 0.0                    ## Blick relativ zum Sitz
var outside := false
var cam := BoatCam.new()

var _view := Vector2.ZERO
var _orbit := OrbitLook.new()
var _fov := Blob.FOV
var _rear := false
var _rear_key := HoldPress.new(HoldPress.TAP_S)
var _t := 0.0


func active() -> bool:
	return boat != null


func steers() -> bool:
	return boat != null and seat == 0


## Auf diesen Platz setzen (Boot gewechselt, Platz gewechselt oder gerade eingestiegen).
func sit(b: Boat, i: int) -> void:
	if b == boat and i == seat:
		return
	var fresh := boat == null
	_unhook()
	if blob.carried:
		blob.let_go()
	if blob.plug:
		blob.plug.release()
	if blob.is_ragdoll():
		blob._end_ragdoll(blob.global_position)
	boat = b
	seat = i
	blob.collision_layer = 0
	blob.collision_mask = 0
	blob.velocity = Vector3.ZERO
	blob.focus = null
	blob.focus_point = Vector3.INF
	blob.prompt = ""
	blob.swim.stop()
	if blob.local:
		PadRig.can_run = false
		yaw = 0.0
		blob.look_pitch = -0.06
		outside = Args.car_cam or FxSettings.amount(&"van_outside") > 0.5
		cam.attach(b)
		if i == 0:
			b.local_driver = blob
	hold()
	blob.reset_physics_interpolation()
	if fresh:
		Sfx.play("squeak", blob.global_position, -8.0, 0.8)
		Sfx.play("slosh", blob.global_position, -12.0, 1.2)


## Aufstehen: auf den Steg, sonst ins Wasser. In voller Fahrt geht man über Bord.
func leave() -> void:
	if boat == null:
		return
	var b := boat
	var i := seat
	var facing := b.global_rotation.y + _seat_yaw() + yaw
	_unhook()
	boat = null
	seat = -1
	blob.collision_layer = Blob.LAYER
	blob.collision_mask = Blob.MASK
	if not blob.local:
		blob.global_basis = Basis(Vector3.UP, facing)
		blob._net_pos = blob.global_position
		return
	PadRig.can_run = true
	cam.detach()
	var vel := b.velocity()
	var feet := b.exit_point(i)
	blob.look_yaw = facing
	blob.look_pitch = 0.0
	blob.global_transform = Transform3D(Basis(Vector3.UP, facing), feet)
	blob.reset_physics_interpolation()
	blob._was_on_floor = false
	blob._fall_speed = 0.0
	if vel.length() > JUMP_OFF:
		blob._bail_out(vel, feet - b.global_position)
	else:
		blob.velocity = vel * 0.5
		Sfx.play("pop", blob.global_position, -10.0, 0.9)


func _unhook() -> void:
	if boat and is_instance_valid(boat) and boat.local_driver == blob:
		boat.local_driver = null
	_rear = false
	_rear_key.cancel()


func _seat_yaw() -> float:
	return deg_to_rad(boat.tune.seat_yaw[seat]) if boat and seat < boat.tune.seat_yaw.size() else 0.0


## Läuft statt der Bewegung mit.
func hold() -> void:
	blob.velocity = Vector3.ZERO
	blob.global_transform = boat.seat_transform(seat)
	if not blob.local:
		return
	blob.look_yaw = boat.global_rotation.y + _seat_yaw() + yaw
	blob.focus = null
	if seat == 0:
		blob.prompt = blob.tr("E: Get off · V: Camera · H: Horn")
	elif seat < boat.tune.pedals:
		blob.prompt = blob.tr("W/S: Help pedaling · E: Get off · V: Camera")
	else:
		blob.prompt = blob.tr("E: Get off · V: Camera")
	if angling():
		blob.prompt = blob.tr("E: Get off")
	_pedal()


## Mitfahrer im Tretboot treten mit.
func _pedal() -> void:
	if seat <= 0 or seat >= boat.tune.pedals:
		return
	_t -= blob.get_physics_process_delta_time()
	if _t > 0.0:
		return
	_t = 0.1
	var push := 0.0
	if blob.input_enabled and not blob.phone_open:
		push = Input.get_action_strength("car_throttle") - Input.get_action_strength("car_brake")
	var w := blob._world()
	if w:
		w.boats.send_legs(boat, push)


func input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and InputDevice.grabbed():
		var rel := PadLook.mouse((event as InputEventMouseMotion).relative)
		_orbit.touch()
		yaw = yaw - rel.x
		yaw = wrapf(yaw, -PI, PI) if outside else clampf(yaw, -LOOK, LOOK)
		blob.look_pitch = clampf(blob.look_pitch - rel.y, -1.2, 0.9)
	elif event.is_action_pressed("interact"):
		var w := blob._world()
		if w:
			w.boats.request_seat(-1, -1)
	elif event.is_action_pressed("camera") and not PadMap.pressed(event, "camera"):
		switch_view()
	elif event.is_action_pressed("inspect"):
		if blob.angler:
			blob.angler.net_key()
	elif event.is_action_pressed("slot_next"):
		blob._scroll_slot(event, 1)
	elif event.is_action_pressed("slot_prev"):
		blob._scroll_slot(event, -1)
	else:
		for i in Inventory.HOTBAR_SIZE:
			if event.is_action_pressed("slot_%d" % (i + 1)):
				blob.inventory.select(i)


## Angelt er? Dann zählt die Ansicht an Bord, egal was eingestellt ist.
func angling() -> bool:
	return blob.angler != null and blob.angler.holds()


func switch_view() -> void:
	outside = not outside
	if not outside:
		yaw = clampf(wrapf(yaw, -PI, PI), -LOOK, LOOK)
		if InputDevice.on_pad():
			yaw = OrbitLook.HOME.x
			blob.look_pitch = OrbitLook.HOME.y
	cam.snap()
	FxSettings.shared().put(&"van_outside", 1.0 if outside else 0.0)
	FxSettings.shared().write()


## R3 am Pad: antippen wechselt die Ansicht, halten schaut nach hinten.
func _look_behind(dt: float) -> void:
	var down := blob.input_enabled and not blob.phone_open and InputDevice.on_pad() and Input.is_action_pressed("camera")
	match _rear_key.step(dt, down):
		HoldPress.TAP:
			switch_view()
		HoldPress.HELD:
			_rear = true
	_rear = _rear and down


## Führt die Kamera, solange der eigene Blob an Bord ist.
func camera(dt: float) -> bool:
	if boat == null:
		return false
	blob._tp = 0.0
	_look_behind(dt)
	var out := outside and not angling()
	blob.visual.set_first_person(not out)
	blob.viewmodel.visible = angling()
	var stick := Vector2.ZERO
	if blob.input_enabled and not blob.phone_open:
		stick = InputDevice.shared().right_stick()
	if out and not _rear:
		var look := _orbit.step(Vector2(yaw, blob.look_pitch), stick, dt, FxSettings.amount(&"pad_look"), seat == 0 and absf(boat.speed) > 2.0)
		yaw = look.x
		blob.look_pitch = look.y
		stick = Vector2.ZERO
	stick = PadLook.shape(stick, 1.3) * Vector2(1.0, PadLook.flip())
	_view = _view.lerp(stick * Vector2(-LOOK, -0.6), 1.0 - exp(-9.0 * dt))
	var turn := PI if _rear else yaw + _view.x
	var pitch := _view.y if _rear else blob.look_pitch + _view.y
	if out:
		blob.camera.global_transform = cam.outside(dt, boat.deck_smooth(), turn, pitch)
	else:
		blob.camera.global_transform = cam.aboard(dt, boat.seat_transform(seat, true), boat.tune.seat_eye, turn, pitch, seat == 0)
	blob.camera.rotate_object_local(Vector3.FORWARD, blob._drunk_roll())
	_fov = lerpf(_fov, Blob.FOV + cam.wide(), 1.0 - exp(-dt * 4.0))
	blob.camera.fov = _fov
	return true


## R wie beim Van: tippen richtet auf, halten bringt ins tiefe Wasser. Vom Ufer aus geht es, solange das Boot
## nah ist, festsitzt und niemand steuert. true, wenn sich die Taste um ein Boot kümmert.
func help(dt: float) -> bool:
	var w := blob._world()
	if w == null or w.get("boats") == null:
		return false
	var b := boat if boat else _stranded(w)
	if b == null:
		return false
	blob.rescue_hint = ""
	if not blob.input_enabled or blob.phone_open:
		blob.rescue_key.cancel()
		return true
	var down := Input.is_action_pressed("car_reset") if boat else Input.is_action_pressed("van_rescue")
	match blob.rescue_key.step(dt, down):
		HoldPress.TAP:
			if seat == 0 and b.trouble.over:
				w.boats.request_rescue(b, true)
		HoldPress.HELD:
			w.boats.request_rescue(b)
	if b.trouble.stuck or b.trouble.over or blob.rescue_key.progress() > 0.0:
		blob.rescue_hint = Fmt.t("Hold R: Refloat the boat")
	return true


func _stranded(w: Node) -> Boat:
	if blob.is_ragdoll() or blob.vehicle or blob.carried:
		return null
	for b: Boat in w.boats.boats:
		if b.seats.driver() == 0 and b.global_position.distance_to(blob.global_position) < HELP_REACH and (b.trouble.over or b.high_and_dry()):
			return b
	return null
