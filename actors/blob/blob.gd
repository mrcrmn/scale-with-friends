class_name Blob
extends CharacterBody3D
## Spielfigur. Der lokale Blob liest Eingaben und steuert die First-Person-Kamera;
## Blobs anderer Spieler werden über Netzwerkzustände bewegt (siehe world.gd).

signal tipped_over                       ## unter zu schwerer Last umgekippt
signal ragdoll_changed(on: bool)         ## umgefallen bzw. wieder aufgestanden
signal interact_requested(target: Node)  ## E auf etwas, das kein Gegenstand ist

const RADIUS := 0.4 * BlobVisual.SIZE
const HEIGHT := 1.3 * BlobVisual.SIZE
const RESCUE_REACH := 8.0       ## m: so nah muss man zu Fuß am Van stehen
const EYE_HEIGHT := 1.08 * BlobVisual.SIZE   ## hoch genug, um von oben auf die Werkbank zu schauen
const ABYSS := -30.0              ## tiefer liegt nur noch, wer durch den Boden gefallen ist
const SEAT_EYE := 0.88 * BlobVisual.SEAT_SIZE ## Augen über dem Sitz im Van
const MASS := 45.0
const PAD_FOCUS := 0.7         ## Stick über einem Ziel ruhiger, damit man es trifft
const REACH := 2.4
const PUSH_FORCE := 320.0      ## N, mit denen ein Blob lose Gegenstände schiebt
const DROP_DISTANCE := 1.7     ## Gegenstand hängt zu weit hinterher: loslassen
const FOV := 78.0
const SPRINT_FOV := 86.0
const GAS_FOV := 7.0           ## mit Lachgas: weiteres Blickfeld …
const GAS_EYE := 0.16          ## … und etwas höhere Augen (m)
const LAYER := 2
const MASK := 1 | 2 | 4 | 8
const TP_DISTANCE := 3.2       ## Abstand der Third-Person-Kamera beim Ragdoll
const DRILL_S := 0.42          ## s: so lang ist ein Stück Akkuschrauber, dann schließt das nächste an
const TP_BLEND := 0.25         ## s für den Wechsel zwischen den Kameras

var peer_id := 1
var local := false
var color := Color.WHITE
var hat: StringName          ## id aus data/hats/, leer = ohne Hut
var display_name := ""

var motor := BlobMotor.new()
var inventory := Inventory.new()
var _scroll := ScrollStepper.new()
var carry: CarryModel
var gas := GasBoost.new()       ## Lachgas: Größe, Tempo und Kraft
var _drill := -1.0             ## s bis zum nächsten Stück, -1 = der Akkuschrauber steht
var _gas_item: ItemInstance    ## Flasche, aus der er gerade inhaliert
var _gas_phase := GasBoost.Phase.OFF
var tipsy := Tipsy.new()       ## Rausch: Schlingern, träge Lenkung, schwankendes Bild
var _drink_item: ItemInstance  ## Glas, aus dem er gerade trinkt
var _net_sip := false          ## Mitspieler hatte das Glas zuletzt am Mund
var carried: Prop
var look_yaw := 0.0
var look_pitch := 0.0
var input_enabled := true
## Hände nach vorn an Handrad oder Pult (ReactorSync setzt es bei allen, die im Kraftwerk an einem Platz stehen)
var at_wheel := false
## Telefon in der Hand: langsam gehen, Maus für den Bildschirm, sonst keine Aktionen
var phone_open := false
## Gehtempo mit Telefon in der Hand
const PHONE_SPEED := 0.45
var focus: Node                ## Ziel unter dem Fadenkreuz
var focus_point := Vector3.INF ## Trefferpunkt des Fadenkreuzes (INF = nichts)
var prompt := ""               ## Hinweistext fürs HUD

var visual: BlobVisual
var board_hand: BoardHand      ## nur beim eigenen Blob: Malen am Whiteboard
var archer: ArcherHand         ## nur beim eigenen Blob: Bogen spannen und zielen
var angler: RodHand            ## nur beim eigenen Blob: angeln und Mitspielern den Kescher halten
var plug: RackCord             ## nur beim eigenen Blob: Stecker in der Hand, sonst null
var darts: DartHand            ## nur beim eigenen Blob: Pfeil in der Hand, solange er wirft
var sleep := BlobSleep.new()    ## im Bett: Haltung, Kamera, Decke und Mütze
var aboard := BlobAboard.new()  ## auf einem Platz im Boot
var swim := BlobSwim.new()      ## im tiefen Wasser
var camera: Camera3D
var viewmodel: Viewmodel

var _cam_bump := Jiggle.new(120.0, 10.0)
var _bob_phase := 0.0
var _was_on_floor := true
var _fall_speed := 0.0
var _sprinting := false
var _jump_held := false

# Ragdoll
var ragdoll_state := RagdollState.new()
var ragdoll_body: BlobRagdoll
var _tp := 0.0                 ## 0 = First-Person, 1 = Third-Person
## Kamera schaut von vorn auf den eigenen Blob (Kleiderschrank am Spiegel)
var mirror_view := false
var _rag_jump := false
var _net_rag := false
var _net_rot := Quaternion.IDENTITY

# Mitspieler: letzter Netzwerkzustand, dem der Blob weich folgt
const NET_FOLLOW := 14.0
const NET_EXTRAPOLATE := 0.2
var remote_load: Prop          ## große Last, die ein Mitspieler trägt

# Fahrzeug
const SEAT_LOOK := 1.9         ## so weit (rad) kann man sich im Sitz umschauen
const LAP := Transform3D(Basis(), Vector3(0, 0.30, -0.46))   ## Karton auf dem Schoß, vom Sitz aus
const BAIL_SPEED := 4.0         ## m/s (≈ 14 km/h): wer schneller aussteigt, purzelt als Ragdoll
var vehicle: Van
var seat := -1
var _seat_yaw := 0.0           ## Blick relativ zur Fahrtrichtung
var _outside_cam := false
var _rear_key := HoldPress.new(HoldPress.TAP_S)   ## R3 im Van: antippen wechselt die Ansicht, halten schaut nach hinten
var _rear := false
var _van_cam := VanCam.new()   ## Cockpit- und Außenkamera (nur eigener Blob)
var rescue_key := HoldPress.new(1.1)    ## R: Van aufrichten oder zurück auf die Straße
var rescue_hint := ""                   ## Hinweis dazu fürs HUD
var nav_zoom := NavZoom.new()  ## Tab im Van: Kamera direkt vor dem Navi (nur eigener Blob)
var pad_turn := PadLook.new()  ## rechter Stick zu Fuß und im Bett
var _pad_view := Vector2.ZERO  ## rechter Stick im Sitz und beim Blick zurück: umschauen, losgelassen wieder nach vorn
var _seat_fov := FOV           ## Blickfeld im Sitz, wächst mit dem Tempo
var _orbit := OrbitLook.new()  ## Außenkamera: schwenken, stehen bleiben, später zurück
## Bot-Steuerung (--autotest): Laufwunsch in Weltkoordinaten statt Eingaben
var bot := false
var bot_wish := Vector3.ZERO
var _net_pos := Vector3.INF
var _net_vel := Vector3.ZERO
var _net_age := 0.0


func setup(id: int, is_local: bool, c: Color, nick: String, hat_id := &"") -> void:
	peer_id = id
	local = is_local
	color = c
	hat = hat_id
	display_name = nick
	name = "Blob_%d" % id


func _ready() -> void:
	collision_layer = LAYER
	collision_mask = MASK
	floor_snap_length = 0.3
	floor_max_angle = deg_to_rad(50.0)
	floor_constant_speed = true
	var col := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = RADIUS
	shape.height = HEIGHT
	col.shape = shape
	col.position.y = HEIGHT * 0.5
	add_child(col)
	look_yaw = rotation.y
	visual = BlobVisual.new(color, self)
	visual.hat = hat
	visual.gas = gas
	visual.sleep = sleep
	sleep.blob = self
	aboard.blob = self
	swim.blob = self
	visual.swim = swim
	visual.aboard = aboard
	visual.tipsy = tipsy
	add_child(visual)
	add_to_group("blobs")
	if local:
		PadRig.can_run = true
		_make_camera()
		visual.set_first_person(true)
		inventory.changed.connect(_on_inventory_changed)
		capture_mouse(true)
	else:
		visual.set_name_tag(display_name)


func _make_camera() -> void:
	camera = Camera3D.new()
	camera.name = "Kamera"
	camera.top_level = true
	camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	camera.fov = FOV
	camera.near = 0.04
	camera.far = 2400.0   # Randgebirge von Valley County noch sichtbar
	add_child(camera)
	camera.global_position = global_position + Vector3.UP * EYE_HEIGHT
	camera.current = true
	viewmodel = Viewmodel.new(color)
	viewmodel.gas = gas
	viewmodel.tipsy = tipsy
	viewmodel.dig = visual.dig
	viewmodel.rod = visual.rod
	viewmodel.body = self
	camera.add_child(viewmodel)


## Farbe und Hut wechseln (Kleiderschrank, Sync vom Host).
func set_look(c: Color, hat_id: StringName) -> void:
	color = c
	hat = hat_id
	if visual:
		visual.restyle(c, hat_id)
	if viewmodel:
		viewmodel.recolor(c)


func capture_mouse(on: bool) -> void:
	InputDevice.grab(on)


func is_controllable() -> bool:
	return local and input_enabled


# ---------------------------------------------------------------------------
# Eingabe
# ---------------------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if not local:
		return
	if event.is_action_pressed("pause"):
		_escape()
		get_viewport().set_input_as_handled()
		return
	if not input_enabled or phone_open:
		return
	if event is InputEventMouseButton and event.pressed and not InputDevice.grabbed():
		capture_mouse(true)
		get_viewport().set_input_as_handled()
		return
	if vehicle:
		_seated_input(event)
		return
	if sleep.active():
		sleep.input(event)
		return
	if aboard.active():
		aboard.input(event)
		return
	if event is InputEventMouseMotion and InputDevice.grabbed():
		var rel := PadLook.mouse((event as InputEventMouseMotion).relative)
		var turn := carry.turn_factor() if carry else 1.0
		var slow := board_hand.look_factor() if board_hand else 1.0   # ruhige Hand beim Malen
		slow *= darts.look_factor() if darts else 1.0
		slow *= archer.look_factor() if archer else 1.0
		slow *= angler.look_factor() if angler else 1.0
		var dx := -rel.x * turn * slow
		var dy := -rel.y * slow
		_look(dx, dy)
		return
	if is_ragdoll():
		if event.is_action_pressed("jump"):
			_rag_jump = true
		elif event.is_action_pressed("slot_next"):
			_scroll_slot(event, 1)
		elif event.is_action_pressed("slot_prev"):
			_scroll_slot(event, -1)
		return
	if event.is_action_pressed("ragdoll"):
		flop()
	elif event.is_action_pressed("jump"):
		motor.press_jump()
	elif event.is_action_pressed("interact"):
		interact()
	elif event.is_action_pressed("inspect"):
		if angler and angler.net_key():
			return
		if focus and focus.has_method("inspect"):
			focus.inspect(self)
	elif event.is_action_pressed("drop"):
		drop()
	elif event.is_action_pressed("use"):
		use()
	elif event.is_action_pressed("slot_next"):
		_scroll_slot(event, 1)
	elif event.is_action_pressed("slot_prev"):
		_scroll_slot(event, -1)
	else:
		for i in Inventory.HOTBAR_SIZE:
			if event.is_action_pressed("slot_%d" % (i + 1)):
				inventory.select(i)


## Mausrad geht durch den ScrollStepper, Schultertasten schalten direkt.
func _scroll_slot(event: InputEvent, dir: int) -> void:
	if event is InputEventMouseButton:
		dir = _scroll.feed(dir, (event as InputEventMouseButton).factor, Time.get_ticks_msec() / 1000.0)
		if dir == 0:
			return
	inventory.select_next(dir)


func _look(dx: float, dy: float) -> void:
	look_yaw = wrapf(look_yaw + dx, -PI, PI)
	look_pitch = clampf(look_pitch + dy, -1.45, 1.45)
	if viewmodel:
		viewmodel.look_kick(dx, dy)


func pad_look(delta: float) -> void:
	var v := pad_turn.turn(InputDevice.shared().right_stick(), delta, FxSettings.amount(&"pad_look"))
	if v == Vector2.ZERO:
		return
	if focus and InputDevice.shared().right_stick().length() < PadLook.BOOST_AT:
		v *= PAD_FOCUS
	if board_hand:
		v *= board_hand.look_factor()
	if darts:
		v *= darts.look_factor()
	if archer:
		v *= archer.look_factor()
	if angler:
		v *= angler.look_factor()
	var turn := carry.turn_factor() if carry else 1.0
	_look(-v.x * turn, -v.y)


# ---------------------------------------------------------------------------
# Physik
# ---------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	_update_gas(delta)
	_update_tipsy(delta)
	if local and not aboard.help(delta):
		_help_van(delta)
	swim.feel(delta)
	if vehicle:
		_physics_seated()
		return
	if sleep.active():
		sleep.hold()
		return
	if aboard.active():
		aboard.hold()
		return
	if not local:
		_follow_net(delta)
		return
	if is_ragdoll():
		_physics_ragdoll(delta)
		return
	_hold_drill(delta)
	var wish := Vector3.ZERO
	_sprinting = false
	_jump_held = false
	if bot:
		wish = bot_wish.limit_length(1.0)
	elif input_enabled and not (phone_open and InputDevice.on_pad()):   # der Stick führt dann den Zeiger
		var iv := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
		wish = Basis(Vector3.UP, look_yaw) * Vector3(iv.x, 0.0, iv.y)
		_sprinting = Input.is_action_pressed("sprint") and iv.y < 0.2 and not phone_open
		_jump_held = Input.is_action_pressed("jump")
	if angler and angler.rooted() and not bot:
		wish = Vector3.ZERO                    # A/D hält die Rute gegen den Fisch
	motor.speed_factor = carry.speed_factor() if carry else 1.0
	if phone_open:
		motor.speed_factor *= PHONE_SPEED
	motor.speed_factor *= gas.speed() * tipsy.pace()
	if not bot:
		wish = tipsy.walk(wish)
	if swim.step(delta, wish, _sprinting, _jump_held):
		return
	motor.jump_factor = carry.jump_factor() if carry else 1.0
	motor.velocity = velocity
	var jumped := motor.step(delta, wish, is_on_floor(), _sprinting, _jump_held)
	velocity = motor.velocity
	if plug:
		velocity = plug.brake(velocity)
	rotation.y = look_yaw
	if not is_on_floor():
		_fall_speed = maxf(_fall_speed, -velocity.y)
	move_and_slide()
	if global_position.y < ABYSS:
		_back_to_ground()
	_push_bodies(delta)
	if jumped:
		Sfx.play("boing", global_position, -8.0, randf_range(0.95, 1.1) * (1.0 + carry.load_ratio() * -0.15 if carry else 1.0))
	if is_on_floor() and not _was_on_floor:
		_land(_fall_speed)
	if is_on_floor():
		_fall_speed = 0.0
	_was_on_floor = is_on_floor()
	_update_carry(delta, jumped)
	_update_focus()
	_update_cutting(delta)
	_check_vehicles()


## Zustand eines Mitspielers aus dem Netz.
func apply_net_state(pos: Vector3, vel: Vector3, yaw: float, pitch: float, load_prop: Prop,
		rag := false, rot := Quaternion.IDENTITY, gas_phase := 0, drunk := 0) -> void:
	gas.follow(gas_phase)
	_follow_tipsy(drunk)
	_net_rag = rag
	_net_rot = rot
	if rag and not is_ragdoll():
		_begin_ragdoll(Transform3D(Basis(rot), pos + Vector3.UP * BlobVisual.CENTER_Y), vel, Vector3.ZERO)
	elif not rag and is_ragdoll():
		_end_ragdoll(pos)
	if _net_pos == Vector3.INF:
		global_position = pos
		visible = true
		if visual:
			visual.visible = true
	_net_pos = pos
	_net_vel = vel
	_net_age = 0.0
	look_yaw = yaw
	look_pitch = pitch
	remote_load = load_prop


func _follow_net(delta: float) -> void:
	if has_meta("dummy") or _net_pos == Vector3.INF:
		return
	_net_age += delta
	if _net_age < NET_EXTRAPOLATE:
		_net_pos += _net_vel * delta
	if is_ragdoll() and ragdoll_body:
		ragdoll_body.set_target(Transform3D(Basis(_net_rot), _net_pos + Vector3.UP * BlobVisual.CENTER_Y))
	var pos := global_position
	if pos.distance_to(_net_pos) > 4.0:
		pos = _net_pos   # Sprung, z. B. nach Respawn
	else:
		pos = pos.lerp(_net_pos, 1.0 - exp(-delta * NET_FOLLOW))
	velocity = (pos - global_position) / delta
	global_position = pos
	rotation.y = lerp_angle(rotation.y, look_yaw, 1.0 - exp(-delta * NET_FOLLOW))


func _land(speed: float) -> void:
	if speed < 2.5:
		return
	if RagdollState.fall_knocks_over(speed) and not bot:
		var flat := Vector3(velocity.x, 0, velocity.z)
		flop(flat * 0.5 + Vector3.UP * minf(speed * 0.3, 5.0))
		Sfx.play("thud", global_position, -2.0, 0.8)
		return
	_cam_bump.kick(Vector3(0, -minf(speed, 14.0) * 0.12, 0))
	Sfx.play("land", global_position, clampf(speed * 1.5 - 18.0, -20.0, 0.0), randf_range(0.9, 1.1))


## Lose Gegenstände wegschieben, nie schneller als der Blob selbst läuft.
func _push_bodies(delta: float) -> void:
	for i in get_slide_collision_count():
		var c := get_slide_collision(i)
		var body := c.get_collider() as RigidBody3D
		if body == null or body == carried:
			continue
		var n := c.get_normal()
		n.y = 0.0
		if n.length_squared() < 0.01:
			continue
		var dir := -n.normalized()
		var my_speed := maxf(Vector3(velocity.x, 0, velocity.z).dot(dir), motor.move_amount() * BlobMotor.WALK_SPEED * 0.6)
		var gap := my_speed - body.linear_velocity.dot(dir)
		if gap <= 0.0:
			continue
		var impulse := minf(PUSH_FORCE * gas.strength() * delta, body.mass * gap)
		var offset := c.get_position() - body.global_position + Vector3.UP * 0.05
		var w := _world()
		if body is Prop and w and not w.sync.owns(body):
			w.sync.remote_push(body, dir * impulse, offset)   # simuliert jemand anderes
		else:
			body.apply_impulse(dir * impulse, offset)


# ---------------------------------------------------------------------------
# Tragen
# ---------------------------------------------------------------------------

## Haltepunkt vor der Brust, folgt dem Blick ein Stück nach oben und unten.
func hold_point() -> Vector3:
	var depth := 0.55 + gas.level * 0.2   # aufgeblasen: der Bauch braucht Platz
	if carried:
		depth += carried.data.size.z * 0.5
	var pitch := clampf(look_pitch, -0.6, 0.5)
	var fwd := Basis(Vector3.UP, look_yaw) * Basis(Vector3.RIGHT, pitch) * Vector3.FORWARD
	var sag := 0.0
	if carry:
		sag = clampf(carry.load_ratio() - 0.6, 0.0, 0.8) * 0.25
	return global_position + Vector3.UP * (EYE_HEIGHT - 0.4 - sag) + fwd * depth


func pick_up(p: Prop) -> bool:
	if p == null or carried != null or not p.is_large():
		return false
	if plug:
		plug.release()
	if not inventory.hold(p.item):
		return false
	carried = p
	p.grab(peer_id, hold_point(), look_yaw)
	add_collision_exception_with(p)
	p.carriers_changed.connect(_on_carriers_changed)
	_on_carriers_changed()
	var w := _world()
	if w:
		w.sync.local_grab(p)
	Sfx.play("pop", p.global_position, -6.0, 0.8 if p.mass > 10.0 else 1.1)
	if viewmodel:
		viewmodel.poke(0.6)
	return true


## Loslassen. Mit throw_speed > 0 wird der Gegenstand in Blickrichtung geworfen.
func let_go(throw_speed := 0.0) -> Prop:
	if plug:
		plug.release()
	var p := carried
	if p == null:
		return null
	p.carriers_changed.disconnect(_on_carriers_changed)
	p.release(peer_id)
	remove_collision_exception_with(p)
	inventory.release()
	carried = null
	carry = null
	if throw_speed > 0.0 and is_instance_valid(p):
		var dir := (camera.global_basis * Vector3.FORWARD) if camera else -global_basis.z
		p.apply_central_impulse((dir + Vector3.UP * 0.25).normalized() * throw_speed * p.mass)
		Sfx.play("whoosh", p.global_position, -6.0)
	var w := _world()
	if w and is_instance_valid(p):
		w.sync.local_release(p)
	return p


func _on_carriers_changed() -> void:
	if carried:
		carry = CarryModel.new(carried.data.weight_kg, carried.carrier_count())
		carry.strength = gas.strength()


func _update_carry(delta: float, jumped: bool) -> void:
	if carried == null:
		return
	if not is_instance_valid(carried):
		carried = null
		carry = null
		inventory.release()
		return
	var hp := hold_point()
	carried.set_hold(peer_id, hp, velocity, look_yaw, gas.strength())
	carry.strength = gas.strength()
	# Klemmt der Gegenstand fest (oder zieht der andere Träger weg), lässt der Blob los
	if carried.global_position.distance_to(hp) > DROP_DISTANCE:
		let_go()
		return
	if carry.update(delta, motor.move_amount(), _sprinting, jumped):
		# Unter der Last vornüber kippen: Bauchklatscher
		tipped_over.emit()
		flop(-global_basis.z * 2.5 + Vector3.UP * 1.5, -global_basis.x * 6.0)


# ---------------------------------------------------------------------------
# Ragdoll
# ---------------------------------------------------------------------------

func is_ragdoll() -> bool:
	return ragdoll_body != null


## Umfallen. impulse ist eine Geschwindigkeitsänderung in m/s, spin eine Drehung in rad/s.
## Ohne Angaben: lustiger Plumps nach vorn (Taste G).
func flop(impulse := Vector3.INF, spin := Vector3.INF) -> void:
	if not local or sleep.active() or aboard.active():
		return
	if impulse == Vector3.INF:
		impulse = -global_basis.z * 1.8 + Vector3.UP * 3.2
	if spin == Vector3.INF:
		spin = -global_basis.x * randf_range(5.0, 8.0) + Vector3.UP * randf_range(-3.0, 3.0)
	if is_ragdoll():
		ragdoll_body.torso.linear_velocity += impulse
		ragdoll_body.torso.angular_velocity += spin
		ragdoll_state.start()
		return
	let_go()
	ragdoll_state.start()
	var xf := Transform3D(Basis(Vector3.UP, look_yaw), global_position + Vector3.UP * BlobVisual.CENTER_Y)
	_begin_ragdoll(xf, velocity + impulse, spin)
	Sfx.play("squeak", global_position, -3.0, randf_range(0.9, 1.2))


func _begin_ragdoll(xf: Transform3D, vel: Vector3, spin: Vector3) -> void:
	ragdoll_body = BlobRagdoll.new(not local)
	add_child(ragdoll_body)
	ragdoll_body.build(xf, vel, spin)
	collision_layer = 0
	collision_mask = 0
	velocity = Vector3.ZERO
	visual.set_ragdoll(ragdoll_body)
	focus = null
	focus_point = Vector3.INF
	prompt = ""
	ragdoll_changed.emit(true)


## Aufstehen. Lokal: Füße auf den Boden unter dem Rumpf; beim Mitspieler: an die Netzposition.
func _end_ragdoll(at := Vector3.INF) -> void:
	if ragdoll_body == null:
		return
	var torso := ragdoll_body.torso_transform()
	var pos := at
	if pos == Vector3.INF:
		pos = torso.origin - Vector3.UP * BlobVisual.CENTER_Y
		var q := PhysicsRayQueryParameters3D.create(torso.origin + Vector3.UP * 0.2, torso.origin + Vector3.DOWN * 1.6, 1 | 4 | 8)
		var hit := get_world_3d().direct_space_state.intersect_ray(q)
		if not hit.is_empty():
			pos = hit.position + Vector3.UP * 0.02
	var flat := ragdoll_body.torso.linear_velocity * Vector3(1, 0, 1)
	global_position = pos
	reset_physics_interpolation()
	velocity = flat * 0.3
	ragdoll_body.queue_free()
	ragdoll_body = null
	ragdoll_state.phase = RagdollState.Phase.OFF
	collision_layer = LAYER
	collision_mask = MASK
	_was_on_floor = true
	_fall_speed = 0.0
	visual.set_ragdoll(null)
	Sfx.play("boing", global_position, -6.0, randf_range(1.1, 1.25))
	_cam_bump.kick(Vector3(0, 1.5, 0))
	ragdoll_changed.emit(false)


## Eigener Blob liegt: zappeln, rollen, aufstehen.
func _physics_ragdoll(delta: float) -> void:
	var torso := ragdoll_body.torso
	var wish := Vector3.ZERO
	if input_enabled and not bot:
		var iv := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
		wish = Basis(Vector3.UP, look_yaw) * Vector3(iv.x, 0.0, iv.y)
	var jump := _rag_jump
	_rag_jump = false
	swim.float_ragdoll(delta)
	if jump and ragdoll_state.can_wiggle():
		# Zappeln: kleiner Hüpfer mit Drall, in die gewünschte Richtung
		ragdoll_state.wiggled()
		torso.linear_velocity += Vector3.UP * 3.0 + wish * 1.5
		torso.angular_velocity += Vector3(randf_range(-4, 4), randf_range(-3, 3), randf_range(-4, 4))
		for limb in ragdoll_body.arms + ragdoll_body.feet:
			limb.linear_velocity += Vector3(randf_range(-3, 3), randf_range(2, 5), randf_range(-3, 3))
		Sfx.play("squeak", torso.global_position, -8.0, randf_range(1.2, 1.5))
	if wish != Vector3.ZERO and ragdoll_state.phase == RagdollState.Phase.FLOPPY:
		# Am Boden rollen wie ein Gummiball
		torso.apply_torque(Vector3.UP.cross(wish) * 60.0)
		torso.apply_central_force(wish * 140.0)
	if ragdoll_state.phase == RagdollState.Phase.GETTING_UP:
		ragdoll_body.upright(1.0, look_yaw, delta)
	var stood := ragdoll_state.step(delta, ragdoll_body.speed(), jump)
	global_position = torso.global_position - Vector3.UP * BlobVisual.CENTER_Y
	var fell := torso.global_position.y < ABYSS
	if stood or fell:
		_end_ragdoll()
	if fell:
		_back_to_ground()


## Aus der Welt gefallen: an derselben Stelle wieder auf den Boden setzen.
func _back_to_ground() -> void:
	var world := get_tree().get_first_node_in_group("world")
	var p := global_position
	global_position = Vector3(p.x, (world.valley.height(p.x, p.z) if world else 0.0) + 0.3, p.z)
	velocity = Vector3.ZERO
	motor.velocity = Vector3.ZERO
	_fall_speed = 0.0
	reset_physics_interpolation()


# ---------------------------------------------------------------------------
# Interaktion
# ---------------------------------------------------------------------------

func _update_focus() -> void:
	var from := camera.global_position if camera else global_position + Vector3.UP * EYE_HEIGHT
	var dir := (camera.global_basis * Vector3.FORWARD) if camera else -global_basis.z
	var q := PhysicsRayQueryParameters3D.create(from, from + dir * REACH, 1 | 4 | 8)
	q.exclude = [get_rid()]
	if carried:
		q.exclude.append(carried.get_rid())
	q.collide_with_areas = true
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	focus = null
	focus_point = hit.get("position", Vector3.INF)
	prompt = ""
	var n: Node = hit.get("collider")
	while n and not n.has_method("interaction_prompt"):
		n = n.get_parent()
	# Hände voll: weitere Kisten kann man nicht greifen, sie verdecken sonst die Heckklappe
	if n is Prop and carried and (n as Prop).is_large():
		n = null
	if n == null or n.interaction_prompt(self) == "":
		n = _van_from_behind(dir)
	if n:
		focus = n
		prompt = n.interaction_prompt(self)


## Van, hinter dem man steht und auf den man schaut (Heckklappe), auch ohne Treffer im Blick.
func _van_from_behind(dir: Vector3) -> Van:
	for v: Node in get_tree().get_nodes_in_group("vehicles"):
		if v is Van and vehicle == null and (v as Van).trunk_in_reach(global_position, dir):
			return v
	return null


func interact() -> void:
	if focus is Prop:
		var p := focus as Prop
		if p.opens_by_hand():
			if carried == null and _world():
				_world().open_crate(p)
				Sfx.play("cut", p.global_position, -10.0, 1.3)
		elif p.is_large():
			pick_up(p)
		elif inventory.add(p.item):
			Sfx.play("pop", p.global_position, -4.0, 1.3)
			if viewmodel:
				viewmodel.poke(0.8)
			var w := _world()
			if w:
				w.take_prop(p)
			else:
				p.queue_free()
	elif focus:
		if plug and focus is Rack:
			return   # erst einstecken oder weglegen; sonst landet die gewählte GPU im Rack
		interact_requested.emit(focus)
		if focus.has_method("interact"):
			focus.interact(self)


## Linksklick halten mit Cuttermesser auf eine Kiste: Klebeband aufschneiden.
func _update_cutting(delta: float) -> void:
	var crate := focus as Prop
	if not input_enabled or phone_open or crate == null or not (crate.data is CrateData) or crate.opens_by_hand() or crate.is_unpaid() or carried:
		return
	if not Input.is_action_pressed("use"):
		return
	var cutter := inventory.best_tool(&"cutter", true)
	if cutter == null:
		return
	var before := crate.cut_progress
	crate.cut_progress += delta * cutter.speed_factor / maxf((crate.data as CrateData).open_time, 0.1)
	# Alle 0,3 s ein Schnittgeräusch und ein kleiner Ruck in der Hand
	if floori(crate.cut_progress * 5.0) != floori(before * 5.0):
		Sfx.play("cut", crate.global_position, -8.0, randf_range(0.9, 1.15))
		if viewmodel:
			viewmodel.poke(0.6)
	if crate.cut_progress >= 1.0:
		var w := _world()
		if w and w.has_method("open_crate"):
			w.open_crate(crate)


## F: Getragenes absetzen, am Billardtisch die Spielart wechseln, sonst das gewählte Werkzeug vor sich
## fallen lassen.
func drop() -> void:
	if archer and archer.put_down():
		return
	if plug:
		plug.release()
		return
	if carried:
		let_go()
		Sfx.play("drop", global_position, -8.0, 0.8)
		return
	if focus and focus.has_method("swap") and focus.swap(self):
		return
	var it := inventory.selected_item()
	if it == null:
		return
	var w := _world()
	if w == null:
		return
	inventory.remove_uid(it.uid)
	var pos := global_position + Vector3.UP * 0.9 + Basis(Vector3.UP, look_yaw) * Vector3(0, 0, -0.6)
	w.drop_item(it, Transform3D(Basis(Vector3.UP, look_yaw), pos), velocity + Basis(Vector3.UP, look_yaw) * Vector3(0, 1.0, -2.0))
	Sfx.play("drop", pos, -8.0)


## Linke Maustaste: Getragenes werfen, sonst mit dem Werkzeug zustoßen.
func use() -> void:
	if archer and archer.takes_use():
		return   # LMB spannt den Bogen
	if carried:
		var m := carried.mass
		let_go(9.0 * clampf(1.0 - m / (40.0 * gas.strength()), 0.12, 1.0))
		if viewmodel:
			viewmodel.poke(1.5)
		return
	if plug:
		if viewmodel:
			viewmodel.poke(1.0)
		return
	if darts and darts.takes_use():
		return   # LMB wirft
	var it := inventory.selected_item()
	if it and it.data is BoostData:
		inhale(it)
		return
	if it and it.data is DrinkData:
		sip(it)
		return
	if board_hand and board_hand.takes_use():
		return   # LMB malt
	if DigSwing.holds(it) or RodHold.holds(it):
		return   # gräbt bzw. angelt, siehe FindSync und RodHand
	if viewmodel:
		viewmodel.poke(1.0)
	if it and it.data is ToolData:
		match (it.data as ToolData).tool_kind:
			&"screwdriver":
				_spin_drill()
			&"cutter":
				Sfx.play("cut", global_position, -10.0)
			_:
				Sfx.play("click", global_position, -8.0)


## Der Akkuschrauber dreht, solange man drückt: Klang Stück an Stück, das Pad surrt mit.
func _spin_drill() -> void:
	_drill = DRILL_S
	Sfx.play("drill", global_position, -10.0, randf_range(0.98, 1.02))
	Rumble.drill(DRILL_S + 0.05)


func _hold_drill(delta: float) -> void:
	if _drill < 0.0:
		return
	_drill -= delta
	if _drill > 0.0:
		return
	_drill = -1.0
	var it := inventory.selected_item()
	if input_enabled and carried == null and Input.is_action_pressed("use") and it and it.data is ToolData \
			and (it.data as ToolData).tool_kind == &"screwdriver":
		_spin_drill()


## Lachgasflasche in der Hand: Maske aufsetzen und einatmen. Der Zug zählt, wenn er voll ist.
func inhale(it: ItemInstance) -> bool:
	var d := it.data as BoostData
	if d == null or carried or vehicle or is_ragdoll():
		return false
	if d.puffs_left(it) <= 0 or not gas.start(d.duration_s, d.speed_factor, d.strength_factor):
		Sfx.play("ui_deny", null, -8.0)
		return false
	_gas_item = it
	return true


## Wirkung weiterrechnen, Klänge zur Phase; beim eigenen Blob den Zug aus der Flasche nehmen.
func _update_gas(delta: float) -> void:
	if _gas_item and gas.inhaling() and (inventory.selected_item() != _gas_item or carried or vehicle or is_ragdoll()):
		gas.cancel()
		_gas_item = null
	if gas.step(delta) and _gas_item:
		if (_gas_item.data as BoostData).use_puff(_gas_item) <= 0:
			inventory.remove_uid(_gas_item.uid)   # leer: weg damit
			Sfx.play("clack", global_position, -6.0, 1.2)
		else:
			inventory.changed.emit()   # Füllstand anzeigen und speichern
		_gas_item = null
	if gas.phase == _gas_phase:
		return
	_gas_phase = gas.phase
	match gas.phase:
		GasBoost.Phase.INHALE:
			Sfx.play("gas_hiss", global_position, -6.0)
		GasBoost.Phase.ACTIVE:
			Sfx.play("giggle", global_position, -3.0, 0.85)
		GasBoost.Phase.DEFLATE:
			Sfx.play("deflate", global_position, -2.0)


## Glas in der Hand: ansetzen. Der Schluck zählt, sobald er unten ist.
func sip(it: ItemInstance) -> bool:
	var d := it.data as DrinkData
	if d == null or carried or vehicle or is_ragdoll() or tipsy.sipping():
		return false
	if d.sips_left(it) <= 0 or not tipsy.start_sip():
		Sfx.play("ui_deny", null, -8.0)
		return false
	_drink_item = it
	return true


## Rausch weiterrechnen und zeigen, was dabei passiert. Bei Mitspielern laufen nur Schluck und Wirkung.
func _update_tipsy(delta: float) -> void:
	if _drink_item and tipsy.sipping() and (inventory.selected_item() != _drink_item or carried or vehicle or is_ragdoll()):
		tipsy.cancel_sip()
	var walking := local and vehicle == null and not is_ragdoll() and Vector2(velocity.x, velocity.z).length() > 1.0
	for what in tipsy.step(delta, walking):
		match what:
			&"sip":
				Sfx.play("gulp", global_position, -4.0)
				if _drink_item:
					(_drink_item.data as DrinkData).take_sip(_drink_item, tipsy)
					inventory.changed.emit()   # Füllstand anzeigen und speichern
			&"hiccup":
				hiccup()
				var w := _world()
				if local and w and w.get("sync"):
					w.sync.tell_hiccup()
			&"stumble", &"blackout":
				if vehicle == null and not is_ragdoll():
					flop()
	if _drink_item and not tipsy.sipping():
		if (_drink_item.data as DrinkData).sips_left(_drink_item) <= 0:
			inventory.remove_uid(_drink_item.uid)   # ausgetrunken: Glas weg
			Sfx.play("glass", global_position, -8.0)
		_drink_item = null


## Schluckauf: hörbar für alle, der Körper hüpft und das eigene Bild ruckt mit.
func hiccup() -> void:
	Sfx.play("hiccup", global_position, -5.0)
	if visual:
		visual.hiccup()
	if local:
		_cam_bump.kick(Vector3(0, 1.1, 0))


## Rausch für das Netz in einer Zahl: Stufe in den unteren zwei Bits, 4 = Glas am Mund.
func tipsy_state() -> int:
	return int(tipsy.stage) | (4 if tipsy.sipping() else 0)


func _follow_tipsy(state: int) -> void:
	tipsy.follow(state & 3)
	var sips := state & 4 != 0
	if sips and not _net_sip:
		tipsy.start_sip()
	_net_sip = sips


func _world() -> Node:
	return get_tree().get_first_node_in_group("world")


func _on_inventory_changed() -> void:
	if viewmodel:
		viewmodel.show_item(held_item())
	if visual:
		visual.hold_item(held_item())


## Was in der rechten Hand zu sehen ist: der Stecker eines Rack-Kabels geht vor.
func held_item() -> ItemInstance:
	if not local:
		return visual.held() if visual else null
	if darts and darts.holds():
		return darts.item()
	return plug.item() if plug else inventory.selected_item()


## Rechte Hand neu zeigen, wenn sich etwas ändert, das nicht im Inventar liegt.
func show_held() -> void:
	_on_inventory_changed()


## Stecker in die Hand nehmen (null = loslassen). Entschieden hat das schon RackCords.
func hold_plug(cord: RackCord) -> void:
	if plug == cord:
		return
	plug = cord
	_on_inventory_changed()
	if viewmodel:
		viewmodel.poke(0.6)


# ---------------------------------------------------------------------------
# Kamera
# ---------------------------------------------------------------------------

func _process(delta: float) -> void:
	if visual:
		var heavy := carried if carried else remote_load
		if not is_instance_valid(heavy):
			heavy = null
		if heavy and heavy != visual.held_load():
			visual.hold_load(heavy, LoadGrip.of(heavy.data))
			if viewmodel:
				viewmodel.hold_load(heavy, LoadGrip.of(heavy.data))
		visual.carry_pose = move_toward(visual.carry_pose, 1.0 if heavy else 0.0, delta * 5.0)
		visual.carry_strain = clampf(carry.load_ratio() - 0.8, 0.0, 1.0) if carry else 0.0
		visual.look_pitch = look_pitch
		visual.seated = vehicle != null or aboard.active()
		visual.driving = vehicle != null and seat == 0 or at_wheel or aboard.steers()
	if camera == null:
		return
	if vehicle:
		_seated_camera(delta)
		return
	if sleep.camera(delta) or aboard.camera(delta):
		return
	if input_enabled and InputDevice.grabbed():
		pad_look(delta)
	_tp = move_toward(_tp, 1.0 if is_ragdoll() or mirror_view else 0.0, delta / TP_BLEND)
	if _tp > 0.0:
		var t := smoothstep(0.0, 1.0, _tp)
		visual.set_first_person(t < 0.35)
		viewmodel.visible = t < 0.35
		var far := _mirror_transform() if mirror_view and not is_ragdoll() else _third_person_transform()
		camera.global_transform = _first_person_transform(delta).interpolate_with(far, t)
		camera.fov = lerpf(camera.fov, FOV + 4.0, 1.0 - exp(-delta * 6.0))
		return
	if not viewmodel.visible:
		visual.set_first_person(true)
		viewmodel.visible = true
	camera.global_transform = _first_person_transform(delta)
	var flat := Vector2(velocity.x, velocity.z).length()
	var want_fov := (SPRINT_FOV if _sprinting and flat > BlobMotor.WALK_SPEED * 0.9 else FOV) + gas.level * GAS_FOV
	if archer:
		want_fov = archer.fov(want_fov)
	camera.fov = lerpf(camera.fov, want_fov, 1.0 - exp(-delta * 6.0))
	viewmodel.bob_amount = clampf(flat / BlobMotor.WALK_SPEED, 0.0, 1.5)
	viewmodel.grounded = is_on_floor()
	viewmodel.carry_pose = visual.carry_pose
	viewmodel.carry_strain = visual.carry_strain


func _first_person_transform(delta: float) -> Transform3D:
	var origin := get_global_transform_interpolated().origin
	var flat := Vector2(velocity.x, velocity.z).length()
	var amount := clampf(flat / BlobMotor.WALK_SPEED, 0.0, 1.5)
	if is_on_floor():
		# Mit Lachgas doppelt so schnell: längere Schritte statt einer zitternden Kamera
		_bob_phase += delta * (4.0 + minf(flat, BlobMotor.SPRINT_SPEED * 1.2) * 2.0)
	var bob := Vector3(sin(_bob_phase) * 0.025, absf(sin(_bob_phase)) * 0.045, 0) * minf(amount, 1.2)
	var bump := _cam_bump.step(delta)
	var sway := carry.sway() if carry else 0.0
	var strafe := (Basis(Vector3.UP, look_yaw).inverse() * velocity).x
	var roll := -strafe * 0.006 + sin(Time.get_ticks_msec() * 0.0021) * 0.035 * sway + _drunk_roll()
	var yaw_basis := Basis(Vector3.UP, look_yaw)
	var basis := yaw_basis * Basis(Vector3.RIGHT, look_pitch + bump.y * 0.08) * Basis(Vector3.FORWARD, roll)
	return Transform3D(basis, origin + Vector3.UP * (EYE_HEIGHT + gas.level * GAS_EYE + bump.y * 0.25 - sway * 0.05) + yaw_basis * Vector3(bob.x, bob.y, 0))


## Kamerarollen im Rausch (rad), regelbar über „Drunk camera“.
func _drunk_roll() -> float:
	return tipsy.roll() * FxSettings.amount(&"sway") if not tipsy.sober() else 0.0


## Spiegelansicht: Kamera schräg vor dem Blob, Blick auf Gesicht und Hut.
func _mirror_transform() -> Transform3D:
	var focus_pos := global_position + Vector3.UP * 0.95
	var dir := Basis(Vector3.UP, look_yaw + 0.35) * Vector3(0.0, 0.12, -1.0).normalized()
	var pos := focus_pos + dir * 1.9
	var q := PhysicsRayQueryParameters3D.create(focus_pos, pos, 1)
	q.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty():
		pos = focus_pos + dir * maxf(focus_pos.distance_to(hit.position) - 0.2, 0.7)
	# Etwas über die Mitte schauen, damit der Hut ganz im Bild ist
	return Transform3D.IDENTITY.translated(pos).looking_at(focus_pos + Vector3.UP * 0.1, Vector3.UP)


## Kamera hinter dem umgefallenen Blob, Maus dreht um ihn herum, Wände schieben sie heran.
func _third_person_transform() -> Transform3D:
	var focus_pos := global_position + Vector3.UP * 0.9
	if ragdoll_body and is_instance_valid(ragdoll_body) and ragdoll_body.torso:
		focus_pos = ragdoll_body.torso.get_global_transform_interpolated().origin + Vector3.UP * 0.4
	var orbit := Basis(Vector3.UP, look_yaw) * Basis(Vector3.RIGHT, clampf(look_pitch - 0.35, -1.0, 0.25))
	var back := orbit * Vector3.BACK
	var pos := focus_pos + back * TP_DISTANCE
	var q := PhysicsRayQueryParameters3D.create(focus_pos, pos, 1 | 8)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty():
		pos = focus_pos + back * maxf(focus_pos.distance_to(hit.position) - 0.25, 0.4)
	return Transform3D(orbit, pos)


# ---------------------------------------------------------------------------
# Fahrzeug: Sitzen, Kameras, Aussteigen, Umgefahrenwerden
# ---------------------------------------------------------------------------

## Ein- (k gesetzt) oder aussteigen (k = null). Kommt von der Sitzbelegung, die der Host verteilt.
func set_vehicle(k: Van, s: int) -> void:
	if k == vehicle and s == seat:
		return
	var old := vehicle
	var old_seat := seat
	if old and old.local_driver == self:
		old.local_driver = null
	if local:
		PadRig.can_run = k == null
		_rear = false
		_rear_key.cancel()
		nav_zoom.reset()
		ScreenFit.unlook(camera)
		if old and old.nav:
			old.nav.zoom = null
		if k and k.nav:
			k.nav.zoom = nav_zoom
	if k:
		if carried and not (s > 0 and carried.data.lap):
			let_go()
		if plug:
			plug.release()
		if is_ragdoll():
			_end_ragdoll(global_position)
		if old != k:
			_seat_yaw = 0.0
			look_pitch = -0.08
			_outside_cam = local and (Args.car_cam or FxSettings.amount(&"van_outside") > 0.5)   # wie zuletzt gewählt
			if local:
				_van_cam.attach(k)
		vehicle = k
		seat = s
		collision_layer = 0
		collision_mask = 0
		velocity = Vector3.ZERO
		if local and s == 0:
			k.local_driver = self
		focus = null
		prompt = ""
		_physics_seated()
		reset_physics_interpolation()
		Sfx.play("squeak", global_position, -8.0, 0.8)
		return
	vehicle = null
	seat = -1
	_van_cam.detach()
	collision_layer = LAYER
	collision_mask = MASK
	if old == null:
		return
	var yaw := old.global_rotation.y + _seat_yaw
	if local:
		look_yaw = yaw
		look_pitch = 0.0
		var feet := old.exit_point(old_seat)
		global_transform = Transform3D(Basis(Vector3.UP, yaw), feet)
		var car_vel := old.linear_velocity
		if carried:
			carried.leave_lap(Transform3D(Basis(Vector3.UP, yaw), hold_point()), car_vel)
		_was_on_floor = false
		_fall_speed = 0.0
		if car_vel.length() > BAIL_SPEED:
			_bail_out(car_vel, feet - old.global_position)
			return
		velocity = car_vel * 0.6
	else:
		global_basis = Basis(Vector3.UP, yaw)
		_net_pos = global_position
	reset_physics_interpolation()
	Sfx.play("pop", global_position, -10.0, 0.9)


## Aus dem fahrenden Van gesprungen: mit fast voller Fahrt weg von der Tür, kräftig überschlagen.
func _bail_out(car_vel: Vector3, away: Vector3) -> void:
	away.y = 0.0
	away = away.normalized() if away.length() > 0.01 else global_basis.x
	var speed := car_vel.length()
	velocity = car_vel * 0.85
	var tumble := clampf(speed * 0.6, 4.0, 14.0)
	var roll_axis := car_vel.normalized().cross(Vector3.UP)
	flop(away * 2.0 + Vector3.UP * 1.5,
		roll_axis * tumble + Vector3.UP * randf_range(-3.0, 3.0))
	Sfx.play("pop", global_position, -6.0, 0.8)


func _physics_seated() -> void:
	var xf := vehicle.seat_transform(seat)
	global_transform = xf
	var held := carried if carried else remote_load
	if is_instance_valid(held) and held.data.lap and seat > 0:
		held.ride_lap(xf * LAP)
	if local:
		look_yaw = vehicle.global_rotation.y + _seat_yaw
		if nav_zoom.open:
			prompt = tr("Tab: Back · Wheel: Zoom")
		else:
			prompt = tr("E: Exit · Tab: Map · V: Camera · H: Horn") if seat == 0 else tr("E: Exit · Tab: Map · V: Camera")


func _seated_input(event: InputEvent) -> void:
	if event.is_action_pressed("phone") or event.is_action_pressed("map"):
		_toggle_nav()
	elif nav_zoom.open and event is InputEventMouseMotion:
		pass                               # der Blick bleibt auf der Karte
	elif nav_zoom.open and event.is_action_pressed("slot_prev"):
		if nav_zoom.wheel(1):
			Sfx.play("ui_click", null, -14.0)
	elif nav_zoom.open and event.is_action_pressed("slot_next"):
		if nav_zoom.wheel(-1):
			Sfx.play("ui_click", null, -14.0)
	elif nav_zoom.open and event.is_action_pressed("camera"):
		_rear_key.cancel()
		_toggle_nav()
	elif event is InputEventMouseMotion and InputDevice.grabbed():
		var rel := PadLook.mouse((event as InputEventMouseMotion).relative)
		_orbit.touch()
		_seat_yaw -= rel.x
		_seat_yaw = wrapf(_seat_yaw, -PI, PI) if _outside_cam else clampf(_seat_yaw, -SEAT_LOOK, SEAT_LOOK)
		look_pitch = clampf(look_pitch - rel.y, -1.2, 0.9)
	elif event.is_action_pressed("interact"):
		var w := _world()
		if w:
			w.sync.request_seat(-1)
	elif event.is_action_pressed("camera") and not PadMap.pressed(event, "camera"):   # das Pad: _look_behind()
		_switch_view()


## R3 am Pad: antippen wechselt die Ansicht, halten zeigt, was hinter dem Van ist.
func _look_behind(delta: float) -> void:
	if not input_enabled or phone_open or nav_zoom.open:
		_rear = false
		_rear_key.cancel()
		return
	var down := InputDevice.on_pad() and Input.is_action_pressed("camera")
	match _rear_key.step(delta, down):
		HoldPress.TAP:
			_switch_view()
		HoldPress.HELD:
			_rear = true
			if not _outside_cam:
				_van_cam.snap()
	_rear = _rear and down


## Vom Sitz nach außen oder zurück. Die Wahl gilt auch beim nächsten Einsteigen.
func _switch_view() -> void:
	_outside_cam = not _outside_cam
	if not _outside_cam:
		_seat_yaw = clampf(wrapf(_seat_yaw, -PI, PI), -SEAT_LOOK, SEAT_LOOK)
		if InputDevice.on_pad():   # im Sitz schaut der Stick nur kurz zur Seite, die Mitte ist vorn
			_seat_yaw = OrbitLook.HOME.x
			look_pitch = OrbitLook.HOME.y
	FxSettings.shared().put(&"van_outside", 1.0 if _outside_cam else 0.0)
	FxSettings.shared().write()


## Esc: erst die Navi-Karte zurück, sonst das Pausenmenü. Hält gerade etwas anderes die Eingabe
## (Kamerafahrt zum Laptop), gibt es nur die Maus frei.
func _escape() -> void:
	var w := _world()
	if nav_zoom.open:
		_toggle_nav()
	elif w == null or not input_enabled or phone_open or not w.open_pause():
		capture_mouse(not InputDevice.grabbed())


## R: im Van antippen = aufrichten, halten = zurück auf die Straße. Zu Fuß geht Halten, solange der
## Van nah ist und niemand fährt.
func _help_van(delta: float) -> void:
	rescue_hint = ""
	var w := _world()
	var k: Van = vehicle if vehicle else (w.van if w else null)
	var near_by := vehicle != null or k != null and k.seats.driver() == 0 and not is_ragdoll() and carried == null \
		and k.global_position.distance_to(global_position) < RESCUE_REACH
	if k == null or k.scripted or not near_by or not input_enabled or phone_open:
		rescue_key.cancel()
		return
	var down := Input.is_action_pressed("car_reset") if vehicle else Input.is_action_pressed("van_rescue")
	match rescue_key.step(delta, down):
		HoldPress.TAP:
			if vehicle and seat == 0:
				k.reset_upright()
		HoldPress.HELD:
			w.sync.request_van_rescue()
	if k.trouble.stuck or rescue_key.progress() > 0.0:
		rescue_hint = Fmt.t("Hold R: Put the van back on the road")


## Karte heranholen oder zurück in den Sitz. Lenken und Gas geben geht dabei weiter.
func _toggle_nav() -> void:
	if vehicle.nav == null or vehicle.nav.view == null:
		return
	nav_zoom.toggle()
	Sfx.play("ui_open" if nav_zoom.open else "ui_close", null, -8.0)


## Cockpit: Kopf im Sitz, schaut mit dem Van mit. Außen: Kamera läuft hinter dem Van her (VanCam).
func _seated_camera(delta: float) -> void:
	_tp = 0.0
	var near := nav_zoom.step(delta)
	_look_behind(delta)
	var outside := (_outside_cam or _rear) and not nav_zoom.active()   # ans Navi geht es immer vom Sitz aus
	visual.set_first_person(not outside)
	viewmodel.visible = false
	var stick := Vector2.ZERO
	if input_enabled and not phone_open:
		stick = InputDevice.shared().right_stick()
	if outside and not _rear:
		var view := _orbit.step(Vector2(_seat_yaw, look_pitch), stick, delta, FxSettings.amount(&"pad_look"),
			seat == 0 and vehicle.km_h() > 12.0)
		_seat_yaw = view.x
		look_pitch = view.y
		stick = Vector2.ZERO
	stick = PadLook.shape(stick, 1.3) * Vector2(1.0, PadLook.flip())
	_pad_view = _pad_view.lerp(stick * Vector2(-SEAT_LOOK, -0.6), 1.0 - exp(-9.0 * delta))
	var sx := vehicle.seat_transform(seat, true)
	var yaw := _seat_yaw + _pad_view.x
	var pitch := look_pitch + _pad_view.y
	if _rear:
		yaw = PI + _pad_view.x * 0.5
		pitch = _pad_view.y
	if outside:
		camera.global_transform = _van_cam.outside(delta, sx, vehicle.SEATS[seat].x, yaw, pitch)
	else:
		camera.global_transform = _van_cam.cockpit(delta, sx, SEAT_EYE, yaw, pitch)
	camera.rotate_object_local(Vector3.FORWARD, _drunk_roll())
	_seat_fov = lerpf(_seat_fov, FOV + _van_cam.wide(), 1.0 - exp(-delta * 4.0))
	camera.fov = _seat_fov
	if near > 0.0:
		camera.global_transform = NavZoom.blend(camera.global_transform, vehicle.nav.docked(), near)
		camera.fov = lerpf(_seat_fov, NavZoom.FOV, near)
	if (near >= 1.0) != (camera.environment != null):
		if near >= 1.0:
			ScreenFit.look(camera)
		else:
			ScreenFit.unlook(camera)


## Ein Van kommt angerauscht: umfallen statt im Weg stehen.
func _check_vehicles() -> void:
	for n in get_tree().get_nodes_in_group("vehicles"):
		var k := n as Van
		if k == null:
			continue
		var hit := k.hit_impulse(self)
		if hit != Vector3.ZERO:
			var spin := (k.global_basis.x * randf_range(-1.0, 1.0) + Vector3.UP * randf_range(-1.0, 1.0)) * hit.length() * 0.8
			flop(hit, spin)
			Sfx.play("thud", global_position, 0.0, 0.8)
			return
