class_name Trailer
extends RigidBody3D
## Tandem-Anhänger am Kugelkopf des Vans. Lokal: −Z ist vorn, Y = 0 der Boden in Ruhelage, der Ursprung
## liegt zwischen den beiden Achsen.
##
## Geparkt steht er fest wie ein Möbel. Am Haken rechnet ihn derselbe Rechner wie den Van (Fahrer, sonst
## Host): eigener Körper mit vier gefederten Rädern, vorn ein Kugelgelenk. Alle anderen Rechner hängen ihn
## an ihren Van und drehen ihn nur um den Haken, damit sich die Kupplung nie öffnet.
## Wer ankuppeln darf und wer es weitersagt, entscheidet TurbineSync.

signal hitched
signal unhitched

## Kugelkopf am Van und Maul am Anhänger, jeweils lokal
const BALL := Vector3(0.0, 0.46, 2.68)
const HITCH := Vector3(0.0, 0.46, -2.85)
const WHEEL_RADIUS := 0.32
const WHEELS: Array[Vector3] = [Vector3(-0.82, 0.32, -0.39), Vector3(0.82, 0.32, -0.39), Vector3(-0.82, 0.32, 0.39), Vector3(0.82, 0.32, 0.39)]
## Umriss des Aufbaus (Mitte, Größe) für Kollision und die Suche nach freiem Platz
const BOX := AABB(Vector3(-0.97, 0.42, -1.62), Vector3(1.94, 1.78, 3.72))
const LENGTH := 4.95                   ## m vom Haken bis zur Rückwand

const LAYER := 8
const MASK := 1 | 4 | 8 | 16
const MASS := 1250.0                   ## gefühltes Gewicht: Der Van merkt es deutlich, schafft aber jeden Berg
const COM := Vector3(0.0, 0.78, -0.22) ## etwas vor den Achsen: Stützlast, damit er nicht pendelt
const TRAVEL := 0.10                   ## m Federweg nach oben ab Ruhelage
const DROOP := 0.18
const SPRING := 36000.0                ## N/m je Rad
const DAMP := 2600.0
const GRIP := 0.95
const SIDE_STIFF := 90000.0            ## N/m: Reifen gibt seitlich nach, ehe er rutscht
const RELAX := 0.35                    ## m Weg, nach dem der Reifen neue Seitenkraft aufgebaut hat
const SIDE_DAMP := 3500.0
const ROLL := 0.02
const BRAKE := 0.62                    ## Auflaufbremse: Anteil des Grips bei voller Bremse des Vans
const TOW_TORQUE := 1.2                 ## so viel mehr Drehmoment gibt der Motor mit Anhänger

const FOLD := deg_to_rad(68.0)         ## ab diesem Knick bremsen Anschläge an der Deichsel
const FOLD_K := 60000.0
const FOLD_DAMP := 5200.0
const SWAY := 260.0                    ## Schlingerdämpfer: Nm je (rad/s) und (m/s)
const BACK_PACE := 2.6                 ## m/s: schneller schiebt man ihn nicht, sonst knickt er sofort ein
const BACK_DRAG := 5200.0              ## N je (m/s) darüber
const JAM := 90000.0                   ## N je rad: So klemmt die Deichsel jenseits von FOLD beim Schieben
const CENTER := deg_to_rad(9.0)        ## bei kleinem Knick und losgelassener Lenkung richtet er sich aus
const CENTER_K := 5200.0

const HITCH_TIME := 0.55               ## s, bis er vom Standplatz am Haken sitzt
const REACH := 1.5                     ## m: so weit darf der Kugelkopf danebenstehen
const TURN := 12.0                     ## 1/s: so schnell folgen Mitspieler dem gemeldeten Winkel
const STRAY := 1.2                     ## m: weiter auseinander heißt, der Van wurde versetzt

class Wheel:
	var at := Vector3.ZERO             ## Radmitte in Ruhelage
	var length := 0.0                  ## Weg der Radnabe unter dem oberen Anschlag
	var was := 0.0
	var grounded := false
	var load := 0.0
	var stick := 0.0                   ## seitliche Verformung des Reifens (m)
	var spin := 0.0
	var omega := 0.0
	var contact := Vector3.ZERO

var wheels: Array[Wheel] = []
var van: Van                           ## hängt an diesem Van, null = geparkt
var surface_provider: Callable         ## wie Van.surface_provider

var _joint: PinJoint3D
var _join := 1.0                       ## 0…1: Weg vom Standplatz an den Haken
var _from := Transform3D()
var _turn := Quaternion.IDENTITY       ## Lage gegenüber dem Van, wie sie der Simulierende meldet
var _ray := PhysicsRayQueryParameters3D.new()
var _braking := 0.0


func _init() -> void:
	collision_layer = LAYER
	collision_mask = MASK
	mass = MASS
	center_of_mass_mode = CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = COM
	can_sleep = false
	linear_damp_mode = DAMP_MODE_REPLACE
	linear_damp = 0.0
	angular_damp_mode = DAMP_MODE_REPLACE
	angular_damp = 0.4
	freeze_mode = FREEZE_MODE_KINEMATIC
	freeze = true
	process_physics_priority = 1       # nach dem Van: Er bestimmt, wo der Haken ist
	physics_interpolation_mode = PHYSICS_INTERPOLATION_MODE_ON
	for at in WHEELS:
		var w := Wheel.new()
		w.at = at
		w.length = TRAVEL
		w.was = TRAVEL
		wheels.append(w)
	_solid(BOX.size, BOX.get_center())
	_solid(Vector3(0.5, 0.16, 1.1), Vector3(0, 0.46, -2.1))


func _solid(size: Vector3, at: Vector3) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	var col := CollisionShape3D.new()
	col.shape = shape
	col.position = at
	add_child(col)


func _ready() -> void:
	_ray.collision_mask = 1 | 4
	_ray.hit_back_faces = true
	_ray.exclude = [get_rid()]


# --- Kupplung ------------------------------------------------------------------------------------

func is_towed() -> bool:
	return van != null


func is_seated() -> bool:
	return van != null and _join >= 1.0


func hitch_point() -> Vector3:
	return global_transform * HITCH


static func ball_of(v: Van) -> Vector3:
	return v.global_transform * BALL


## Wie weit der Kugelkopf vom Maul entfernt ist (m)
func gap(v: Van) -> float:
	return ball_of(v).distance_to(hitch_point())


## Passt der Van davor? Nah genug, nicht zu schräg und fast im Stand.
func can_hitch(v: Van) -> bool:
	return van == null and gap(v) < REACH and absf(v.speed) < 0.8 and absf(fold_to(v)) < deg_to_rad(75.0)


## Knick zwischen Van und Anhänger (rad), 0 = gerade dahinter, positiv = Heck des Anhängers nach links
func fold_to(v: Van) -> float:
	var a := v.global_basis.z
	var b := global_basis.z
	return Vector2(a.x, a.z).angle_to(Vector2(b.x, b.z)) if a.length() > 0.0 else 0.0


## at_once: ohne Weg an den Haken (Spielstand, Nachzügler, Startargumente)
func hitch(v: Van, at_once := false) -> void:
	if van:
		unhitch()
	van = v
	v.towing = self
	add_collision_exception_with(v)
	v.gearbox.peak_torque = v.tune.peak_torque * TOW_TORQUE
	_from = global_transform
	_join = 1.0 if at_once else 0.0
	_turn = _bearing(global_basis)
	if at_once:
		snap(_turn)
	hitched.emit()


## Gerade hinter den Van oder in der gemeldeten Lage an den Haken setzen, ohne Schwung.
func snap(turn := Quaternion.IDENTITY) -> void:
	_break_joint()
	_turn = turn
	freeze = true
	global_transform = _seat(turn)
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	for w in wheels:
		w.stick = 0.0
	reset_physics_interpolation()


## Bleibt stehen, wo er ist: Stützrad runter, Keile vor die Räder.
func unhitch() -> void:
	if van == null:
		return
	_break_joint()
	if is_instance_valid(van):
		van.towing = null
		remove_collision_exception_with(van)
		van.gearbox.peak_torque = van.tune.peak_torque
	van = null
	_join = 1.0
	freeze = true
	for w in wheels:
		w.omega = 0.0
	unhitched.emit()


## Fester Platz (Stellplatz, Spielstand)
func park(xf: Transform3D) -> void:
	if van:
		unhitch()
	freeze = true
	global_transform = xf
	reset_physics_interpolation()


func _break_joint() -> void:
	if _joint:
		_joint.queue_free()
		_joint.node_a = NodePath()
		_joint.node_b = NodePath()
		_joint = null


## Lage gegenüber dem Van
func _bearing(b: Basis) -> Quaternion:
	return (van.global_basis.orthonormalized().inverse() * b.orthonormalized()).get_rotation_quaternion()


func bearing() -> Quaternion:
	return _bearing(global_basis) if van else Quaternion.IDENTITY


## Lage am Haken bei dieser Drehung gegenüber dem Van
func _seat(turn: Quaternion) -> Transform3D:
	var b := van.global_basis.orthonormalized() * Basis(turn)
	return Transform3D(b, ball_of(van) - b * HITCH)


## Mitspieler: gemeldete Drehung
func follow(turn: Quaternion) -> void:
	_turn = turn.normalized()


# --- Schritt -------------------------------------------------------------------------------------

func _physics_process(dt: float) -> void:
	if van == null:
		return
	if not is_instance_valid(van):
		van = null
		return
	if _join < 1.0:
		_come_closer(dt)
	elif van.simulating and not van.freeze:
		_tow(dt)
	else:
		_hang_on(dt)


## Vom Standplatz an den Haken gezogen, in einem weichen Schwung.
func _come_closer(dt: float) -> void:
	_join = minf(_join + dt / HITCH_TIME, 1.0)
	var t := smoothstep(0.0, 1.0, _join)
	var goal := _seat(_turn)
	global_transform = Transform3D(goal.basis, _from.origin.lerp(goal.origin, t))
	_roll_along(dt, 0.0)


## Mitspieler: hängt am eigenen Bild des Vans und dreht sich auf die gemeldete Lage.
func _hang_on(dt: float) -> void:
	_break_joint()
	freeze = true
	var before := global_position
	var now := _bearing(global_basis).slerp(_turn, 1.0 - exp(-TURN * dt))
	global_transform = _seat(now)
	var way := (global_position - before).dot(-global_basis.z) / maxf(dt, 0.0001)
	_roll_along(dt, way if absf(way) < 60.0 else 0.0)


## Der Simulierende: Kugelgelenk, Federn, Reifen, Bremse und die stillen Helfer.
func _tow(dt: float) -> void:
	if ball_of(van).distance_to(hitch_point()) > STRAY:
		snap(Quaternion(Vector3.UP, clampf(_yaw_of(_turn), -0.6, 0.6)))   # der Van wurde versetzt
	if freeze:
		freeze = false
		linear_velocity = van.linear_velocity
		angular_velocity = van.angular_velocity
	if _joint == null:
		_make_joint()
	_turn = _bearing(global_basis)
	_wheels_push(dt)
	_steady(dt)


func _make_joint() -> void:
	# Genau aufeinander, sonst reißt das Gelenk im ersten Schritt daran
	global_position += ball_of(van) - hitch_point()
	_joint = PinJoint3D.new()
	_joint.exclude_nodes_from_collision = true
	add_child(_joint)
	_joint.global_position = ball_of(van)
	_joint.node_a = _joint.get_path_to(van)
	_joint.node_b = _joint.get_path_to(self)


static func _yaw_of(q: Quaternion) -> float:
	return Basis(q).get_euler().y


func _wheels_push(dt: float) -> void:
	var space := get_world_3d().direct_space_state
	var up := global_basis.y
	var com := global_transform * center_of_mass
	var force := Vector3.ZERO
	var torque := Vector3.ZERO
	var rolling := linear_velocity.dot(-global_basis.z)
	_braking = maxf(van.brake if van.gear >= 1 or rolling > 0.5 else 0.0, van.handbrake)
	if van.gear < 0 and van.brake > 0.1:
		_braking = van.brake
	for w in wheels:
		_feel_ground(space, w, up)
		if not w.grounded:
			w.load = 0.0
			w.stick = 0.0
			w.was = w.length
			w.omega = move_toward(w.omega, 0.0, dt * 6.0)
			w.spin += w.omega * dt
			continue
		# Ruhelage: Feder trägt genau das halbe Gewicht der Seite
		var squeeze := TRAVEL - w.length
		var pace := clampf((w.was - w.length) / dt, -2.5, 2.5)
		w.was = w.length
		var rest := MASS * 9.81 / 4.0
		var n := rest + squeeze * SPRING + pace * DAMP
		if squeeze > TRAVEL * 0.8:
			n += (squeeze - TRAVEL * 0.8) * SPRING * 10.0
		w.load = clampf(n, 0.0, rest * 4.0)
		var fwd := -global_basis.z
		var side := global_basis.x
		var v := linear_velocity + angular_velocity.cross(w.contact - com)
		var along := v.dot(fwd)
		var across := v.dot(side)
		var grip := GRIP * w.load * _grip_at(w.contact)
		# Der Reifen verformt sich seitlich und lässt beim Rollen wieder los; im Stand hält er so auch am Hang
		w.stick += (across - absf(along) / RELAX * w.stick) * dt
		w.stick = clampf(w.stick, -grip / SIDE_STIFF, grip / SIDE_STIFF)
		var fy := clampf(-w.stick * SIDE_STIFF - across * SIDE_DAMP, -grip, grip)
		var most := absf(along) * MASS / 4.0 / dt * 0.5
		var fx := -signf(along) * minf(ROLL * w.load + _braking * BRAKE * grip, most)
		force += up * w.load + fwd * fx + side * fy
		var arm := w.contact - com
		# Seitenkräfte greifen etwas höher an als am Boden: legt sich in die Kurve, kippt aber nicht
		torque += arm.cross(up * w.load + fwd * fx) + (arm + up * 0.34).cross(side * fy)
		w.omega = along / WHEEL_RADIUS
		w.spin = wrapf(w.spin - w.omega * dt, -TAU, TAU)
	apply_central_force(force)
	apply_torque(torque)


func _feel_ground(space: PhysicsDirectSpaceState3D, w: Wheel, up: Vector3) -> void:
	var from := global_transform * (w.at + Vector3.UP * TRAVEL)
	_ray.from = from
	_ray.to = from - up * (TRAVEL + DROOP + WHEEL_RADIUS)
	var hit := space.intersect_ray(_ray)
	w.grounded = not hit.is_empty()
	if w.grounded:
		w.contact = hit.position
		w.length = clampf(from.distance_to(w.contact) - WHEEL_RADIUS, 0.0, TRAVEL + DROOP)
	else:
		w.length = TRAVEL + DROOP


func _grip_at(p: Vector3) -> float:
	if not surface_provider.is_valid():
		return 1.0
	var s: Variant = surface_provider.call(p)
	return minf((Van.SURFACE_GRIP[s] if s is int else float(s.grip)) / 1.05, 1.0)


## Stille Helfer: gegen Schlingern, gegen das Einklappen, langsam rückwärts, und in der Luft gerade bleiben.
func _steady(_dt: float) -> void:
	var up := global_basis.y
	var fold := _yaw_of(_turn)
	var swing := (angular_velocity - van.angular_velocity).dot(up)
	var pace := van.speed
	var turn := -swing * SWAY * clampf(absf(pace), 0.0, 24.0)
	# Anschlag: drückt Van und Anhänger auseinander, ehe sie sich berühren
	if absf(fold) > FOLD:
		var stop := -signf(fold) * (absf(fold) - FOLD) * FOLD_K - swing * FOLD_DAMP
		turn += stop
		van.apply_torque(-up * stop * 0.6)
	if pace < -0.2:
		if absf(fold) < CENTER and absf(van.steer_input) < 0.08:
			turn += -fold * CENTER_K - swing * CENTER_K * 0.4
		# Voll eingeknickt klemmt die Deichsel: Weiter zurück geht es erst, wenn man vorzieht
		var jam := maxf(absf(fold) - FOLD, 0.0) * JAM
		van.apply_central_force(-van.global_basis.z * minf(maxf(-pace - BACK_PACE, 0.0) * BACK_DRAG + jam * minf(-pace, 1.0), 14000.0))
	apply_torque(up * turn)
	if wheels_down() < 2:
		# Weder kippen noch trudeln, wenn eine Seite den Boden verliert
		var level := up.cross(van.global_basis.y) * 9000.0 - angular_velocity * 900.0
		apply_torque(level)


## Woran er gerade anstößt (für die Messfahrt)
func touching() -> Array[Node]:
	return _in_the_way(global_transform)


func _in_the_way(xf: Transform3D) -> Array[Node]:
	var shape := BoxShape3D.new()
	shape.size = BOX.size + Vector3.ONE * 0.1
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape
	q.transform = xf * Transform3D(Basis(), BOX.get_center())
	q.collision_mask = 1 | LAYER
	q.exclude = [get_rid()] + ([van.get_rid()] if van else [])
	var out: Array[Node] = []
	for hit in get_world_3d().direct_space_state.intersect_shape(q, 8):
		out.append(hit.collider)
	return out


## Hätte er gerade hinter dem Van Platz, wenn der dort stünde? Etwas angehoben: Die Straße kann hinten ansteigen.
func fits_behind(van_xf: Transform3D) -> bool:
	return _in_the_way(Transform3D(van_xf.basis, van_xf * (BALL - HITCH) + Vector3.UP * 0.3)).is_empty()


func wheels_down() -> int:
	var n := 0
	for w in wheels:
		n += int(w.grounded)
	return n


## Räder nur für die Optik (Mitspieler, Weg an den Haken)
func _roll_along(dt: float, pace: float) -> void:
	var space := get_world_3d().direct_space_state
	for w in wheels:
		var before := w.length
		_feel_ground(space, w, global_basis.y)
		w.length = lerpf(before, w.length, minf(dt * 20.0, 1.0))
		w.omega = pace / WHEEL_RADIUS
		w.spin = wrapf(w.spin - w.omega * dt, -TAU, TAU)


## Nabe eines Rades für das Modell (lokal)
func hub(i: int) -> Transform3D:
	var w := wheels[i]
	return Transform3D(Basis(Vector3.RIGHT, w.spin), w.at + Vector3.UP * (TRAVEL - w.length))
