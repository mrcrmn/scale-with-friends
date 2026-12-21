class_name Van
extends RigidBody3D
## Der Van: Raycast-Fahrzeug mit Fahrphysik aus road-trip (car.gd).
## Jedes Rad hat eigene Federung, Raddrehzahl und Reifen (vereinfachtes Pacejka-Modell);
## dazu Motor mit Drehmomentkurve, Automatik, Sperrdifferenzial, ABS und Handbremse.
## Hier dazu: Karosserie aus Bauteilen (VanModel), hohler Laderaum (VanBody), zwei Sitze,
## Netzabgleich (der Fahrer simuliert, alle anderen folgen) und Umfahren von Blobs.

enum Surface { ASPHALT, GRASS, SAND }
## Was man am Van öffnen kann; der Host schaltet es für alle (WorldSync.request_panel)
enum Flap { TRUNK, SLIDE, HOOD }

const SURFACE_GRIP := {Surface.ASPHALT: 1.05, Surface.GRASS: 0.72, Surface.SAND: 0.6}
const SURFACE_ROLL := {Surface.ASPHALT: 0.015, Surface.GRASS: 0.06, Surface.SAND: 0.11}
const SURFACE_NAMES := {Surface.ASPHALT: "Asphalt", Surface.GRASS: "Gras", Surface.SAND: "Sand"}

const LAYER := 8
const MASK := 1 | 4 | 8 | 16   ## ohne Spieler: Blobs weichen selbst aus oder fallen um
## Sitzpunkte (lokal, Blob-Ursprung = Füße). 0 = Fahrer links, 1 = Beifahrer.
const SEATS: Array[Vector3] = [Vector3(-0.42, 0.63, -0.42), Vector3(0.42, 0.63, -0.42)]
const PANEL_PARTS: Array[StringName] = [&"Tailgate", &"SlideDoor", &"Hood"]
## Zone hinter dem Heck, aus der E die Heckklappe schaltet (lokal, Füße des Blobs)
const BEHIND_FROM := 2.35
const BEHIND_TO := 4.8        # so weit reicht auch der Griff zur geschlossenen Klappe
const BEHIND_X := 1.25
## Fronttür je Sitz: schwingt beim Ein- und Aussteigen kurz auf
const DOOR_PARTS: Array[StringName] = [&"DoorL", &"DoorR"]
## Ab dieser Geschwindigkeit (m/s) schlägt die offene Haube zu
const HOOD_SLAM := 3.0
const NEEDLE_MAX := 160.0        ## km/h am Ende der Tachoskala
## Ab dieser Geschwindigkeit wirft der Van Blobs um (m/s)
const HIT_SPEED := 3.0
const NET_FOLLOW := 12.0
const NET_EXTRAPOLATE := 0.25

@export var car_mass := 1550.0
@export var com_offset := Vector3(0.0, 0.56, -0.2)   # Schwerpunkt (lokal, -Z = vorne)

@export_group("Federung")
@export var spring_k := 21000.0
@export var damp_bump := 2250.0
@export var damp_rebound := 3250.0
@export var travel_up := 0.2
@export var droop := 0.22
@export var arb_front := 9000.0
@export var arb_rear := 6000.0
@export var roll_center := 0.3

@export_group("Reifen")
@export var slip_b_long := 15.0
@export var slip_b_lat := 13.0
@export var slip_c := 1.45
@export var front_grip := 1.0
@export var rear_grip := 1.0
@export var wheel_inertia := 1.2

@export_group("Antrieb")
@export var drive_front := 1.0           # Frontantrieb wie beim braven Lieferwagen
@export var idle_rpm := 850.0
@export var redline := 6000.0
@export var peak_torque := 295.0
@export var gear_ratios: PackedFloat32Array = [3.5, 2.1, 1.4, 1.0, 0.8]
@export var reverse_ratio := 3.3
@export var final_drive := 4.1
@export var shift_time := 0.25
@export var lsd_k := 20.0
@export var brake_front := 2400.0
@export var brake_rear := 1300.0
@export var handbrake_torque := 3600.0
@export var abs_enabled := true
@export var traction_control := true
@export var drag_area := 1.05
@export var downforce := 0.3

@export_group("Lenkung")
@export var max_steer := 0.6
@export var high_speed_steer := 0.2
@export var steer_speed := 3.0
@export var steer_return := 6.0
@export var countersteer := 0.5
@export var stability := 0.7
@export var drift_angle := 0.4

const SUBSTEPS := 8

class Wheel:
	var front := false
	var left := false
	var mount := Vector3.ZERO      # lokal: Federbein-Oberkante
	var center := Vector3.ZERO     # lokal: Radmitte in Ruhelage
	var tag := ""                  # FL, FR, RL, RR: Namensende der Bauteile
	var radius := 0.36
	var omega := 0.0
	var angle := 0.0
	var steer := 0.0
	var length := 0.0              # aktuelle Federlänge (Mount -> Radmitte)
	var compression := 0.0
	var prev_compression := 0.0
	var grounded := false
	var load := 0.0
	var contact := Vector3.ZERO
	var normal := Vector3.UP
	var fwd := Vector3.FORWARD
	var side := Vector3.RIGHT
	var collider: Object
	var surface := 0
	var mu := 1.0
	var v_long := 0.0
	var v_lat := 0.0
	var slip_ratio := 0.0
	var slide := 0.0
	var fx := 0.0
	var fy := 0.0
	var drive_t := 0.0
	var lsd_t := 0.0
	var brake_t := 0.0

var wheels: Array[Wheel] = []
var surface_provider: Callable          # func(pos: Vector3, collider: Object) -> int
var seats := SeatModel.new(SEATS.size())
## Lokaler Blob auf dem Fahrersitz (nur dann liest der Van Tastatur und Pad)
var local_driver: Blob
var auto_input := {}                    # für Tests und Bots: {throttle, brake, steer, handbrake}
## Alle sichtbaren Bauteile (Fahrwerk, Federung, Karosserie, Türen …)
var model: VanModel
## Offen (true) je Flap. Die Heckklappe steht beim Start offen, darin liegt die erste Kiste.
var panels: Array[bool] = [true, false, false]
var panel_cols := {}                    # Flap → CollisionShape3D, die nur geschlossen wirkt
var _panel_t := PackedFloat32Array([1.0, 0.0, 0.0])
var _panel_tweens: Array[Tween] = [null, null, null]
var _door_tweens: Array[Tween] = [null, null]
var _last_seats := PackedInt32Array([0, 0])
var _hood_wait := 0.0
## Explosionsansicht: nur auf diesem Rechner, X vor der Motorhaube
var exploded := false
var _needle := 0.0                      # Stand der Tachonadel, 0..1
var _explode_tween: Tween

var gear := 1                           # -1 = Rückwärts, 1..n
var rpm := 850.0
var speed := 0.0                        # m/s vorwärts (vorzeichenbehaftet)
var throttle := 0.0
var brake := 0.0
var handbrake := 0.0
var steer_input := 0.0
var _shift_timer := 0.0
var _static_load := 3300.0
var _ray := PhysicsRayQueryParameters3D.new()
var _grounded_count := 0

## Netz: simuliert dieser Rechner den Van? Sonst folgt er dem Zustand des Simulierenden.
var simulating := true
## Intro: der Van folgt einem vorgegebenen Weg (script_to) statt der Physik
var scripted := false
var _net_xf := Transform3D()
var _net_vel := Vector3.ZERO
var _net_age := -1.0
var _engine: AudioStreamPlayer3D
var _horn_cooldown := 0.0


func _ready() -> void:
	add_to_group("vehicles")
	collision_layer = LAYER
	collision_mask = MASK
	mass = car_mass
	center_of_mass_mode = CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = com_offset
	can_sleep = false
	continuous_cd = true
	angular_damp = 0.4
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
	_static_load = car_mass * 9.81 / 4.0
	_ray.exclude = [get_rid()]
	_ray.collision_mask = 1 | 4
	_ray.hit_back_faces = true
	ensure_input_actions()
	VanBody.build(self)
	for p: int in Flap.values():
		set_panel(p, panels[p], true)
	_engine = AudioStreamPlayer3D.new()
	_engine.stream = Sfx.streams.get("engine")
	_engine.unit_size = 5.0
	_engine.volume_db = -14.0
	_engine.position = Vector3(0, 0.8, -1.7)
	add_child(_engine)
	seats.changed.connect(refresh_authority)
	seats.changed.connect(_swing_doors)


static func ensure_input_actions() -> void:
	var defs := {
		"car_throttle": [KEY_W, KEY_UP],
		"car_brake": [KEY_S, KEY_DOWN],
		"car_left": [KEY_A, KEY_LEFT],
		"car_right": [KEY_D, KEY_RIGHT],
		"car_handbrake": [KEY_SPACE],
		"car_reset": [KEY_R],
		"car_horn": [KEY_H],
	}
	for action: String in defs:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action, 0.1)
		for k: int in defs[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = k
			InputMap.action_add_event(action, ev)
		match action:
			"car_throttle", "car_brake", "car_left", "car_right":
				var axes := {
					"car_throttle": [JOY_AXIS_TRIGGER_RIGHT, 1.0],
					"car_brake": [JOY_AXIS_TRIGGER_LEFT, 1.0],
					"car_left": [JOY_AXIS_LEFT_X, -1.0],
					"car_right": [JOY_AXIS_LEFT_X, 1.0],
				}
				var ev := InputEventJoypadMotion.new()
				ev.axis = axes[action][0]
				ev.axis_value = axes[action][1]
				InputMap.action_add_event(action, ev)
			"car_handbrake", "car_reset", "car_horn":
				var btn := {"car_handbrake": JOY_BUTTON_A, "car_reset": JOY_BUTTON_Y, "car_horn": JOY_BUTTON_LEFT_STICK}
				var ev := InputEventJoypadButton.new()
				ev.button_index = btn[action]
				InputMap.action_add_event(action, ev)


# ---------------------------------------------------------------------------
# Simulation
# ---------------------------------------------------------------------------

func _physics_process(dt: float) -> void:
	_horn_cooldown = maxf(_horn_cooldown - dt, 0.0)
	if exploded and (absf(speed) > 0.8 or not seats.is_empty()):
		set_exploded(false)
	if not simulating:
		_follow_net(dt)
		_update_sound()
		return
	_read_input(dt)
	var basis := global_basis
	var up := basis.y
	var com := global_transform * center_of_mass
	speed = linear_velocity.dot(-basis.z)
	var space := get_world_3d().direct_space_state

	_update_steering(dt)

	# 1) Federung + Kontaktgeometrie je Rad
	_grounded_count = 0
	for w in wheels:
		var from := global_transform * w.mount
		var max_len := travel_up + droop
		_ray.from = from
		_ray.to = from - up * (max_len + w.radius)
		var hit := space.intersect_ray(_ray)
		w.prev_compression = w.compression
		if hit.is_empty():
			w.grounded = false
			w.length = move_toward(w.length, max_len, dt * 4.0)
			w.compression = max_len - w.length
			w.load = 0.0
			continue
		w.grounded = true
		_grounded_count += 1
		w.length = clampf(from.distance_to(hit.position) - w.radius, 0.0, max_len)
		w.compression = max_len - w.length
		w.contact = hit.position
		w.normal = hit.normal
		w.collider = hit.collider
		w.surface = surface_provider.call(w.contact, w.collider) if surface_provider.is_valid() else Surface.ASPHALT
		var steer_b := basis * Basis(Vector3.UP, w.steer)
		var f := -steer_b.z
		w.fwd = (f - w.normal * f.dot(w.normal)).normalized()
		w.side = w.fwd.cross(w.normal).normalized()
		var v := linear_velocity + angular_velocity.cross(w.contact - com)
		w.v_long = v.dot(w.fwd)
		w.v_lat = v.dot(w.side)
		w.mu = SURFACE_GRIP[w.surface] * (front_grip if w.front else rear_grip)

	# Federkräfte inkl. Stabilisator
	for w in wheels:
		if not w.grounded:
			continue
		var x := w.compression
		var vel := (x - w.prev_compression) / dt
		var force := spring_k * x + (damp_bump if vel > 0.0 else damp_rebound) * vel
		# Anschlag-Gummi im letzten Rest des Federwegs
		var stop_zone := travel_up + droop - 0.05
		if x > stop_zone:
			force += (x - stop_zone) * spring_k * 12.0 + maxf(vel, 0.0) * 6000.0
		var partner := _partner(w)
		if partner and partner.grounded:
			force += (x - partner.compression) * (arb_front if w.front else arb_rear)
		w.load = clampf(force, 0.0, _static_load * 4.0)
		apply_force(up * w.load, w.contact - global_position)

	# 2) Antrieb
	var wheel_torque := _drivetrain(dt)

	# 3) Reifen: Raddrehzahl in Substeps, Kräfte gemittelt
	_distribute_torque(wheel_torque)
	var h := dt / SUBSTEPS
	for w in wheels:
		w.fx = 0.0
		w.fy = 0.0
	for _i in SUBSTEPS:
		_apply_lsd()
		for w in wheels:
			_step_wheel(w, h)
	for w in wheels:
		w.fx /= SUBSTEPS
		w.fy /= SUBSTEPS
		if not w.grounded:
			continue
		var force := w.fwd * w.fx + w.side * w.fy
		apply_force(force, w.contact + up * roll_center - global_position)
		w.slip_ratio = (w.omega * w.radius - w.v_long) / maxf(absf(w.v_long), 4.0)
		w.slide = Vector2(w.omega * w.radius - w.v_long, w.v_lat).length()

	# 4) Luftwiderstand, Abtrieb, Luftsteuerung
	var v2 := linear_velocity.length_squared()
	if v2 > 0.01:
		apply_central_force(-linear_velocity.normalized() * v2 * 0.5 * 1.2 * drag_area)
	if _grounded_count > 0:
		apply_central_force(-up * downforce * v2)
	else:
		var air := Vector3(brake - throttle, 0.0, -steer_input) * 2400.0
		apply_torque(basis * air)

	# Gier-Stabilisierung: dämpft Dreher jenseits des Driftwinkels
	if _grounded_count >= 3 and stability > 0.0 and absf(speed) > 5.0:
		var fwd := -basis.z
		var right := basis.x
		var beta := atan2(linear_velocity.dot(right), absf(linear_velocity.dot(fwd)))
		var yaw := angular_velocity.dot(up)
		var excess := maxf(absf(beta) - drift_angle * (1.0 + handbrake), 0.0)
		if excess > 0.0 and signf(yaw) == -signf(beta):
			apply_torque(-up * yaw * stability * (1.0 - handbrake * 0.8) * mass * 2.2 * minf(excess * 4.0, 1.0))

	# Stillstand: nicht kriechen
	linear_damp = 3.0 if (absf(speed) < 0.3 and throttle < 0.05 and _grounded_count >= 3) else 0.0

	_slam_hood(dt)
	_update_visuals(dt)
	_update_sound()


func _partner(w: Wheel) -> Wheel:
	for o in wheels:
		if o != w and o.front == w.front:
			return o
	return null


func _read_input(dt: float) -> void:
	var t := 0.0
	var b := 0.0
	var s := 0.0
	var hb := 0.0
	if not auto_input.is_empty():
		t = auto_input.get("throttle", 0.0)
		b = auto_input.get("brake", 0.0)
		s = auto_input.get("steer", 0.0)
		hb = auto_input.get("handbrake", 0.0)
	elif _driver_controls():
		t = Input.get_action_strength("car_throttle")
		b = Input.get_action_strength("car_brake")
		s = Input.get_action_strength("car_right") - Input.get_action_strength("car_left")
		hb = Input.get_action_strength("car_handbrake")
		if Input.is_action_just_pressed("car_reset"):
			reset_upright()
		if Input.is_action_just_pressed("car_horn"):
			honk()
	# Lenkung glätten (schnelleres Zurückstellen)
	var outward := s != 0.0 and (steer_input == 0.0 or signf(s) == signf(steer_input)) and absf(s) >= absf(steer_input)
	var rate := steer_speed if outward else steer_return
	steer_input = move_toward(steer_input, s, rate * dt)
	handbrake = hb

	# Gas + Bremse gleichzeitig im Stand = Burnout, immer im Vorwärtsgang
	if t > 0.5 and b > 0.5 and absf(speed) < 6.0:
		if gear < 1:
			gear = 1
		throttle = t
		brake = b
		return
	# GTA-artig: Bremse wird im Stand zum Rückwärtsgang und umgekehrt
	if gear >= 1:
		throttle = t
		brake = b
		if b > 0.1 and t < 0.1 and speed < 0.8:
			gear = -1
	else:
		throttle = b
		brake = t
		if t > 0.1 and b < 0.1 and speed > -0.8:
			gear = 1


func _update_steering(_dt: float) -> void:
	var v := absf(speed)
	var limit := lerpf(max_steer, high_speed_steer, clampf(v / 45.0, 0.0, 1.0))
	var angle := -steer_input * limit
	# Gegenlenk-Hilfe: Räder in Rutschrichtung drehen
	if v > 4.0 and gear >= 1:
		var right := global_basis.x
		var fwd := -global_basis.z
		var beta := atan2(linear_velocity.dot(right), maxf(linear_velocity.dot(fwd), 0.5))
		angle -= clampf(beta, -0.6, 0.6) * countersteer * (1.0 - handbrake * 0.7)
	angle = clampf(angle, -max_steer, max_steer)
	for w in wheels:
		if not w.front:
			w.steer = 0.0
			continue
		# Ackermann: kurveninneres Rad lenkt stärker ein
		var inner := (angle > 0.0) == w.left
		w.steer = angle * (1.12 if inner else 0.9)


func _torque_curve(r: float) -> float:
	var t := clampf((r - 1000.0) / (redline - 1000.0), 0.0, 1.0)
	return peak_torque * (0.68 + 0.32 * sin(t * PI * 0.95))


func _drivetrain(dt: float) -> float:
	var driven_omega := 0.0
	var n := 0
	for w in wheels:
		if _drive_share(w) > 0.0:
			driven_omega += w.omega
			n += 1
	driven_omega = driven_omega / maxf(n, 1)
	var ratio := (-reverse_ratio if gear < 0 else gear_ratios[gear - 1]) * final_drive
	var wheel_rpm := absf(driven_omega * ratio) * 60.0 / TAU

	# Kupplung schleift beim Anfahren
	var engine_rpm := maxf(wheel_rpm, idle_rpm)
	if absf(gear) == 1 and wheel_rpm < 2800.0:
		engine_rpm = maxf(engine_rpm, lerpf(idle_rpm, 3200.0, throttle))
	rpm = lerpf(rpm, engine_rpm, minf(dt * 12.0, 1.0))

	# Schalten nach Fahrgeschwindigkeit, nicht nach durchdrehenden Rädern
	var r0: float = wheels[0].radius if not wheels.is_empty() else 0.48
	var ground_rpm := absf(speed) / r0 * absf(ratio) * 60.0 / TAU
	_shift_timer = maxf(_shift_timer - dt, 0.0)
	if gear >= 1 and _shift_timer <= 0.0:
		if ground_rpm > redline - 400.0 and wheel_rpm > redline - 600.0 and gear < gear_ratios.size():
			gear += 1
			_shift_timer = shift_time
		elif gear > 1:
			var lower := absf(speed) / r0 * gear_ratios[gear - 2] * final_drive * 60.0 / TAU
			if lower < redline - 1600.0 and (ground_rpm < 2300.0 or (throttle > 0.9 and lower < redline - 2200.0 and ground_rpm < 3200.0)):
				gear -= 1
				_shift_timer = shift_time * 0.6

	var torque := 0.0
	if _shift_timer > 0.0:
		torque = 0.0
	elif throttle > 0.01:
		torque = _torque_curve(engine_rpm) * throttle
		if wheel_rpm > redline:
			torque = 0.0
		if traction_control and handbrake < 0.1 and not is_burnout():
			var spin := 0.0
			for w in wheels:
				if _drive_share(w) > 0.0 and w.grounded:
					spin = maxf(spin, w.omega * w.radius * signf(ratio) - w.v_long * signf(ratio))
			var allowed := 0.8 + 0.05 * absf(speed)
			torque *= clampf(1.0 - (spin - allowed) * 0.5, 0.35, 1.0)
	elif wheel_rpm > idle_rpm:
		# Motorbremse
		torque = -45.0 * (wheel_rpm / redline) * signf(driven_omega * ratio)
	return torque * ratio * 0.9


## Gas + Bremse im Stand: Vorderräder halten, Hinterräder drehen frei durch (Line-Lock)
func is_burnout() -> bool:
	return gear >= 1 and throttle > 0.5 and brake > 0.5 and absf(speed) < 6.0


func _drive_share(w: Wheel) -> float:
	return (drive_front if w.front else 1.0 - drive_front) * 0.5


func _distribute_torque(total: float) -> void:
	for w in wheels:
		w.drive_t = total * _drive_share(w)
		var bt := 0.0
		if brake > 0.0:
			bt = (brake_front if w.front else brake_rear) * brake
			if is_burnout():
				bt = brake_front * 2.5 * brake if w.front else 0.0
			if abs_enabled and w.grounded and absf(w.v_long) > 3.0 and w.slip_ratio < -0.15:
				bt *= 0.25
		if handbrake > 0.0 and not w.front:
			bt += handbrake_torque * handbrake
			w.drive_t *= 0.0   # Handbremse kuppelt hinten aus
		w.brake_t = bt


func _apply_lsd() -> void:
	# Sperrdifferenzial: koppelt die Räder einer angetriebenen Achse
	for front in [true, false]:
		var a: Wheel = null
		var b: Wheel = null
		for w in wheels:
			if w.front == front:
				if a == null:
					a = w
				else:
					b = w
		if a == null or b == null or _drive_share(a) <= 0.0:
			continue
		var d := (a.omega - b.omega) * lsd_k
		a.lsd_t = -d
		b.lsd_t = d


func _step_wheel(w: Wheel, h: float) -> void:
	var fx := 0.0
	var fy := 0.0
	var k := 0.0
	if w.grounded and w.load > 0.0:
		var den := maxf(absf(w.v_long), 4.0)
		var sx := (w.omega * w.radius - w.v_long) / den * slip_b_long
		var sy := w.v_lat / den * slip_b_lat
		var s := sqrt(sx * sx + sy * sy)
		if s > 1e-5:
			var f := w.mu * w.load * sin(slip_c * atan(s))
			fx = f * sx / s
			fy = -f * sy / s
		# maximale Steigung dFx/dω für semi-implizite Integration
		k = w.mu * w.load * slip_c * slip_b_long * w.radius / den * w.radius / wheel_inertia
	var torque := w.drive_t + w.lsd_t - fx * w.radius
	w.omega += h * torque / wheel_inertia / (1.0 + h * k)
	# Bremse + Rollwiderstand: wirken gegen die Drehung, kehren sie aber nie um
	var resist: float = w.brake_t + (SURFACE_ROLL[w.surface] * w.load * w.radius if w.grounded else 2.0)
	var dw: float = resist / wheel_inertia * h / (1.0 + h * k)
	if absf(w.omega) <= dw:
		w.omega = 0.0
	else:
		w.omega -= signf(w.omega) * dw
	w.fx += fx
	w.fy += fy


func _update_visuals(dt: float) -> void:
	var lifts := PackedFloat32Array()
	for w in wheels:
		w.angle = wrapf(w.angle - w.omega * dt, -TAU, TAU)
		var hub := Transform3D(Basis(Vector3.UP, w.steer), w.mount - Vector3.UP * w.length)
		var spin := hub * Transform3D(Basis(Vector3.RIGHT, w.angle), Vector3.ZERO)
		lifts.append(hub.origin.y - w.center.y)
		model.place_part(StringName("Wheel" + w.tag), spin)
		model.place_part(StringName("Disc" + w.tag), spin)
		if w.front:
			model.place_part(&"KnuckleL" if w.left else &"KnuckleR", hub)
	# Lenker, Federn, Dämpfer und Hinterachse folgen den Rädern
	var poses := SuspensionModel.poses(lifts)
	for part: StringName in poses:
		model.move(part, poses[part])
	model.turn(&"SteeringWheel", Basis(Vector3.UP, -steer_input * 2.2))
	# Tachonadel: 270° für 0 bis NEEDLE_MAX km/h, im Uhrzeigersinn
	_needle = lerpf(_needle, clampf(linear_velocity.length() * 3.6 / NEEDLE_MAX, 0.0, 1.0), 1.0 - exp(-10.0 * dt))
	model.turn(&"SpeedNeedle", Basis(Vector3.BACK, -_needle * TAU * 0.75))


func reset_upright() -> void:
	var fwd := -global_basis.z
	fwd.y = 0.0
	if fwd.length() < 0.1:
		fwd = Vector3.FORWARD
	var p := global_position + Vector3.UP * 1.5
	global_transform = Transform3D(Basis.looking_at(fwd.normalized(), Vector3.UP), p)
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	for w in wheels:
		w.omega = 0.0
	reset_physics_interpolation()


func surface_name() -> String:
	for w in wheels:
		if w.grounded:
			return SURFACE_NAMES[w.surface]
	return "Luft"


func _driver_controls() -> bool:
	return local_driver != null and is_instance_valid(local_driver) and local_driver.input_enabled \
		and local_driver.vehicle == self and local_driver.seat == 0


func honk() -> void:
	if _horn_cooldown > 0.0:
		return
	_horn_cooldown = 0.45
	var w := _world()
	if w:
		w.sync.fx_any(&"sound", global_position + global_basis * Vector3(0, 0.8, -2.3), ["honk", 2.0, 1.0])
	else:
		Sfx.play("honk", global_position, 2.0)


func km_h() -> float:
	return absf(speed) * 3.6


# ---------------------------------------------------------------------------
# Sitze
# ---------------------------------------------------------------------------

func _world() -> Node:
	return get_tree().get_first_node_in_group("world") if is_inside_tree() else null


## Sitzpunkt in Weltkoordinaten (interpolated: geglättet für die Kamera).
func seat_transform(i: int, interpolated := false) -> Transform3D:
	var xf := get_global_transform_interpolated() if interpolated else global_transform
	return xf * Transform3D(Basis(), SEATS[i])


## Fahrersitz bevorzugt, außer man steht auf der Beifahrerseite und der Platz ist frei.
func preferred_seat(blob: Node3D) -> int:
	var lp := global_transform.affine_inverse() * blob.global_position
	return seats.pick(1 if lp.x > 0.3 and seats.is_free(1) else 0)


func interaction_prompt(blob: Blob) -> String:
	if blob.vehicle:
		return ""
	match panel_at(blob.focus_point, blob.global_position):
		Flap.TRUNK:
			return tr("E: Close trunk") if panels[Flap.TRUNK] else tr("E: Open trunk")
		Flap.SLIDE:
			return tr("E: Close sliding door") if panels[Flap.SLIDE] else tr("E: Open sliding door")
		Flap.HOOD:
			var hood := tr("E: Close hood") if panels[Flap.HOOD] else tr("E: Open hood")
			return "%s   %s" % [hood, tr("X: Put back together") if exploded else tr("X: Exploded view")]
	if blob.carried:
		return ""
	var s := preferred_seat(blob)
	if s < 0:
		return tr("Car is full")
	return tr("E: Drive") if s == 0 else tr("E: Get in (passenger)")


func interact(blob: Blob) -> void:
	var w := _world()
	var p := panel_at(blob.focus_point, blob.global_position)
	if p >= 0:
		if w and blob.local:
			w.sync.request_panel(p, not panels[p])
		return
	var s := preferred_seat(blob)
	if s >= 0 and w and blob.local:
		w.sync.request_seat(s)


## Was liegt im Blick: Heckklappe, Schiebetür oder Motorhaube? -1 = nichts davon (Sitze).
## from: Standort des Blobs. Hinter dem Van ist es immer die Heckklappe, egal was der Blick
## trifft; durch die offene Schiebetür trifft er erst weiter hinten.
func panel_at(point: Vector3, from := Vector3.INF) -> int:
	if from != Vector3.INF and is_behind(from):
		return Flap.TRUNK
	if point == Vector3.INF:
		return -1
	var lp := to_local(point)
	var right := lp.x > 0.8
	if from != Vector3.INF:
		right = to_local(from).x > 0.9
	if right and lp.y > 0.35 and lp.z > 0.0:
		var open := panels[Flap.SLIDE]
		if lp.z < (1.95 if open else 1.02):
			return Flap.SLIDE
	if lp.z > 1.5 and lp.y > 0.3:
		return Flap.TRUNK
	if lp.z < -1.5 and lp.y > 0.6:
		return Flap.HOOD
	return -1


## Steht jemand (Fußpunkt) in Griffweite hinter dem Heck?
func is_behind(feet: Vector3) -> bool:
	var lp := to_local(feet)
	return lp.z > BEHIND_FROM and lp.z < BEHIND_TO and absf(lp.x) < BEHIND_X and absf(lp.y) < 1.2


## Heckklappe in Reichweite: hinter dem Van und Blick nach vorn. Die offene Klappe hat keine
## Kollision, deshalb zählen Standort und Blickrichtung statt eines Treffers.
func trunk_in_reach(feet: Vector3, dir: Vector3) -> bool:
	if not is_behind(feet):
		return false
	var flat := global_basis.inverse() * dir
	flat.y = 0.0
	return flat.length() > 0.05 and flat.normalized().z < -0.6


## Klappe, Schiebetür oder Haube öffnen und schließen. Geschlossen halten sie die Ladung drin.
func set_panel(panel: int, open: bool, instant := false) -> void:
	var changed := open != panels[panel]
	panels[panel] = open
	var col: CollisionShape3D = panel_cols.get(panel)
	if col:
		col.disabled = open
	if model == null:
		return
	var tw := _panel_tweens[panel]
	if tw:
		tw.kill()
	var goal := 1.0 if open else 0.0
	if instant or not is_inside_tree():
		_panel_step(goal, panel)
		return
	var slide := panel == Flap.SLIDE
	tw = create_tween().set_trans(Tween.TRANS_CUBIC if open or slide else Tween.TRANS_BACK)
	tw.set_ease(Tween.EASE_IN_OUT if slide else Tween.EASE_OUT)
	tw.tween_method(_panel_step.bind(panel), _panel_t[panel], goal, 0.6 if slide else (0.45 if open else 0.35))
	_panel_tweens[panel] = tw
	if not changed:
		return
	var at := global_transform * (model.rest(PANEL_PARTS[panel]).origin)
	if open:
		Sfx.play("squeak", at, -10.0, 1.2 if panel == Flap.TRUNK else 1.4)
	else:
		tw.tween_callback(func() -> void: Sfx.play("thud", at, -4.0, 1.1))


func _panel_step(t: float, panel: int) -> void:
	_panel_t[panel] = t
	model.open_part(PANEL_PARTS[panel], t)


## Stand aller Klappen setzen (Spielstand, Snapshot für Nachzügler).
func apply_panels(list: Array) -> void:
	for p: int in Flap.values():
		if p < list.size():
			set_panel(p, bool(list[p]), true)


## Beim Ein- und Aussteigen schwingt die Tür des Platzes auf und fällt wieder zu.
func _swing_doors() -> void:
	for i in DOOR_PARTS.size():
		if seats.seats[i] == _last_seats[i]:
			continue
		if _door_tweens[i]:
			_door_tweens[i].kill()
		if not is_inside_tree():
			continue
		var tw := create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
		tw.tween_method(_door_step.bind(i), 0.0, 1.0, 0.22)
		tw.tween_interval(0.25)
		tw.tween_method(_door_step.bind(i), 1.0, 0.0, 0.28).set_ease(Tween.EASE_IN)
		var at := global_transform * model.rest(DOOR_PARTS[i]).origin
		tw.tween_callback(func() -> void: Sfx.play("thud", at, -8.0, 1.35))
		_door_tweens[i] = tw
	_last_seats = seats.seats.duplicate()


func _door_step(t: float, i: int) -> void:
	model.open_part(DOOR_PARTS[i], t)


## Losfahren mit offener Haube: der Fahrtwind schlägt sie zu.
func _slam_hood(dt: float) -> void:
	_hood_wait = maxf(_hood_wait - dt, 0.0)
	if not panels[Flap.HOOD] or absf(speed) < HOOD_SLAM or _hood_wait > 0.0:
		return
	_hood_wait = 1.0
	var w := _world()
	if w:
		w.sync.request_panel(Flap.HOOD, false)
	else:
		set_panel(Flap.HOOD, false)


## X an der Motorhaube: Explosionsansicht. Reine Ansicht auf diesem Rechner, die Physik bleibt.
func inspect(blob: Blob) -> void:
	if panel_at(blob.focus_point, blob.global_position) == Flap.HOOD:
		set_exploded(not exploded)


func set_exploded(on: bool) -> void:
	if on == exploded:
		return
	exploded = on
	if _explode_tween:
		_explode_tween.kill()
	_explode_tween = create_tween()
	_explode_tween.tween_property(model, "explosion", 1.0 if on else 0.0, ExplodedView.TIME)
	Sfx.play("pop" if on else "clack", global_position + global_basis.y, -4.0, 0.8)


## Ausstiegspunkt (Füße) neben der Tür des Platzes; ist dort kein Platz, andere Seite, Heck oder Dach.
func exit_point(i: int) -> Vector3:
	var side := -1.0 if SEATS[i].x < 0.0 else 1.0
	var tries: Array[Vector3] = [Vector3(side * 1.6, 0.2, -0.4), Vector3(-side * 1.6, 0.2, -0.4),
		Vector3(side * 1.6, 0.2, -1.6), Vector3(0, 0.2, 3.35), Vector3(0, 0.2, -3.4)]
	var space := get_world_3d().direct_space_state
	var shape := CapsuleShape3D.new()
	shape.radius = Blob.RADIUS
	shape.height = Blob.HEIGHT
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape
	q.collision_mask = 1 | 4 | 8
	for t in tries:
		var feet := global_transform * t
		feet.y = maxf(feet.y, global_position.y + 0.15)
		q.transform = Transform3D(Basis(), feet + Vector3.UP * (Blob.HEIGHT * 0.5 + 0.05))
		if space.intersect_shape(q, 1).is_empty():
			return feet
	return global_transform * Vector3(0, 2.3, 0)   # notfalls aufs Dach


func refresh_authority() -> void:
	var w := _world()
	var online: bool = w != null and w.sync.online()
	set_simulating(not scripted and (not online or seats.authority() == w.sync.me()))


# ---------------------------------------------------------------------------
# Netz: der Fahrer (ohne Fahrer der Host) simuliert, alle anderen folgen
# ---------------------------------------------------------------------------

func set_simulating(on: bool) -> void:
	if on == simulating:
		return
	simulating = on
	if on:
		freeze = false
		linear_velocity = _net_vel
		angular_velocity = Vector3.ZERO
		for w in wheels:
			w.omega = speed / w.radius
	else:
		freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
		freeze = true
		_net_xf = global_transform
		_net_vel = linear_velocity
		_net_age = 0.0


func net_state() -> Array:
	var v := linear_velocity if simulating else _net_vel
	return [global_position, global_basis.get_rotation_quaternion(), v, steer_input, rpm, throttle]


func apply_net_state(pos: Vector3, rot: Quaternion, vel: Vector3, steer: float, r: float, thr: float) -> void:
	if simulating:
		return
	_net_xf = Transform3D(Basis(rot), pos)
	_net_vel = vel
	_net_age = 0.0
	steer_input = steer
	rpm = r
	throttle = thr


## Intro: Physik aus, der Van folgt script_to. Aus: wieder normal (Fahrer bzw. Host simuliert).
func set_scripted(on: bool) -> void:
	scripted = on
	if on:
		set_simulating(false)
	else:
		_net_vel = Vector3.ZERO
		refresh_authority()


## Intro: nächste Lage auf dem Weg. Räder drehen und Motor brummt passend zur Geschwindigkeit.
func script_to(xf: Transform3D, vel: Vector3, steer := 0.0, thr := 0.3) -> void:
	_net_xf = xf
	_net_vel = vel
	_net_age = 0.0
	steer_input = steer
	throttle = thr
	rpm = lerpf(rpm, 900.0 + vel.length() * 160.0, 0.2)


## Snapshot für Nachzügler: Lage hart setzen.
func place(xf: Transform3D) -> void:
	global_transform = xf
	_net_xf = xf
	_net_vel = Vector3.ZERO
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	reset_physics_interpolation()


func _follow_net(dt: float) -> void:
	if _net_age < 0.0:
		return
	_net_age += dt
	var target := _net_xf.origin + _net_vel * minf(_net_age, NET_EXTRAPOLATE)
	var a := 1.0 - exp(-NET_FOLLOW * dt)
	if scripted or global_position.distance_to(target) > 6.0:
		a = 1.0
	var q := global_basis.get_rotation_quaternion().slerp(_net_xf.basis.get_rotation_quaternion(), a)
	global_transform = Transform3D(Basis(q), global_position.lerp(target, a))
	speed = _net_vel.dot(-global_basis.z)
	# Räder nur für die Optik: Federweg per Raycast, Drehung aus der Geschwindigkeit
	_update_steering(dt)
	var space := get_world_3d().direct_space_state
	var up := global_basis.y
	for w in wheels:
		var from := global_transform * w.mount
		var max_len := travel_up + droop
		_ray.from = from
		_ray.to = from - up * (max_len + w.radius)
		var hit := space.intersect_ray(_ray)
		var target_len := max_len if hit.is_empty() else clampf(from.distance_to(hit.position) - w.radius, 0.0, max_len)
		w.length = lerpf(w.length, target_len, minf(dt * 20.0, 1.0))
		w.omega = speed / w.radius
	_update_visuals(dt)


func _update_sound() -> void:
	if _engine.stream == null:
		return
	var running := seats.driver() != 0
	if running and not _engine.playing:
		_engine.play()
	elif not running and _engine.playing:
		_engine.stop()
	if running:
		_engine.pitch_scale = 0.55 + rpm / redline * 1.5
		_engine.volume_db = -16.0 + throttle * 6.0


# ---------------------------------------------------------------------------
# Umfahren und Ladung
# ---------------------------------------------------------------------------

## Geschwindigkeitsänderung für einen Blob, den der Van gerade erwischt (ZERO = verfehlt).
func hit_impulse(blob: Node3D) -> Vector3:
	var v := linear_velocity if simulating else _net_vel
	var spd := v.length()
	if spd < HIT_SPEED:
		return Vector3.ZERO
	var lp := global_transform.affine_inverse() * blob.global_position
	var ahead := spd * 0.06
	var half_l := VanBody.LENGTH * 0.5 + Blob.RADIUS + ahead
	if absf(lp.x) > VanBody.WIDTH * 0.5 + Blob.RADIUS or absf(lp.z) > half_l or lp.y < -1.2 or lp.y > 1.9:
		return Vector3.ZERO
	# nur, wenn der Blob vor dem fahrenden Van steht (nicht, wenn man ihn hinten einholt)
	if (blob.global_position - global_position).dot(v) <= 0.0:
		return Vector3.ZERO
	return v * 1.1 + Vector3.UP * (3.0 + spd * 0.15)


## Liegt ein Punkt (Welt) im Laderaum?
func in_cargo(pos: Vector3, margin := 0.15) -> bool:
	var lp := global_transform.affine_inverse() * pos
	var lo := VanBody.CARGO_MIN - Vector3.ONE * margin
	var hi := VanBody.CARGO_MAX + Vector3.ONE * margin
	return lp.x > lo.x and lp.x < hi.x and lp.y > lo.y and lp.y < hi.y and lp.z > lo.z and lp.z < hi.z


## Punkt im Laderaum (lokal) als Weltlage, z. B. für die Startladung.
func cargo_transform(local_pos: Vector3) -> Transform3D:
	return global_transform * Transform3D(Basis(), local_pos)
