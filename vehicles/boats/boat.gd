class_name Boat
extends RigidBody3D
## Ein fahrbares Boot. Auftrieb, Gleiten und Kiel rechnet HullModel, Motor, Schraube und Ruder BoatDrive, beides
## in festen Schritten und ohne Nodes; hier kommen Körper, Eingaben, Grundberührung, Netz und alles Sichtbare
## dazu. Alle Stellschrauben stehen erklärt in BoatTuning (data/boats/*.tres).
##
## Netz wie beim Van: Wer steuert, rechnet, alle anderen folgen; ohne Steuermann rechnet der Host. Liegt ein
## leeres Boot still, ruht es (resting): Dann rechnet niemand, und jeder lässt es für sich in den Wellen
## schaukeln. Sitze und Lage verteilt BoatSync (world.boats).

signal bumped(strength: float)                 ## Schlag gegen Steg, Ufer oder Boot, 0–1

const DATA := "res://data/boats/%s.tres"
const LAYER := 8
const MASK := 1 | 4 | 8 | 16                   ## ohne Spieler: Wer schwimmt, wird vom Rumpf nicht gerammt
const NET_FOLLOW := 5.0                        ## 1/s
const NET_TURN := 12.0
const NET_AHEAD := 0.3                         ## s, die ohne neues Paket weitergerechnet wird
const NET_JUMP := 7.0                          ## m
const REST_PACE := 0.28                        ## m/s: langsamer und leer kommt es zur Ruhe
const REST_S := 1.6
const ANCHOR := 0.55                           ## 1/s: so bremst der Anker ein verlassenes Boot
const GRIP := 0.24                             ## Reibung am Grund
const NEAR := 90.0                             ## m: weiter weg schaukelt nichts mehr
const HULL_HIT := 1.4                          ## m/s: ab hier ist eine Berührung zu hören

static var stream: Stream                      ## Strömung, setzt BoatSync
static var ground: Callable                    ## func(x, z) -> Höhe des Grunds, setzt BoatSync

var tune: BoatTuning
var index := 0                                 ## Platz in world.boats.boats
var title := ""                                ## Name am Rumpf
var paint := {}                                ## eigene Farben, Material → Farbe
var hull: HullModel
var drive: BoatDrive
var weight := BoatLoad.new()
var seats: SeatModel
var model: BoatModel
var feel := VanFeel.new()
var trouble := BoatTrouble.new()
var lights: BoatLights
var spray: BoatSpray
var wake: BoatWake
var sound: BoatSound

var local_driver: Blob                         ## eigener Blob am Steuer
var auto_input := {}                           ## Bot und Tests: {gas, helm}
var legs := {}                                 ## Peer → Tritt −1…1 der Mitfahrer (Tretboot)
var cargo: Array = []                          ## [[kg, Ort im Boot], …], setzt BoatSync
var simulating := true
var resting := false
var tug := Vector3.ZERO                        ## N: so ziehen Fische an den Ruten (setzt FishingSync)
var speed := 0.0                               ## m/s voraus über Grund
var depth := 5.0                               ## m Wasser unter dem Boot (Echolot)
var aground := false

var _net_xf := Transform3D()
var _net_vel := Vector3.ZERO
var _net_spin := Vector3.ZERO
var _net_age := -1.0
var _still := 0.0
var _flow := Vector2.ZERO
var _tick := 0
var _weigh := 0.0
var _swing := Transform3D()                    ## Schaukeln im Ruhen, nur für das Auge
var _shown := Transform3D()
var _horn_wait := 0.0
var _hit_wait := 0.0
var _before := Vector3.ZERO
var _seen_at := Vector3.INF
var _seen_vel := Vector3.ZERO
var _show_t := 0.0


static func create(id: StringName) -> Boat:
	var b := Boat.new()
	b.tune = load_tuning(id)
	b.name = "Boat_%s" % id
	return b


static func load_tuning(id: StringName) -> BoatTuning:
	return ResourceLoader.load(DATA % id) as BoatTuning


func _init() -> void:
	pass


func _ready() -> void:
	add_to_group("boats")
	hull = HullModel.new(tune)
	drive = BoatDrive.new(tune)
	seats = SeatModel.new(tune.seats.size())
	collision_layer = LAYER
	collision_mask = MASK
	can_sleep = false
	center_of_mass_mode = CENTER_OF_MASS_MODE_CUSTOM
	linear_damp_mode = DAMP_MODE_REPLACE
	linear_damp = 0.0
	angular_damp_mode = DAMP_MODE_REPLACE
	angular_damp = 0.0
	contact_monitor = true
	max_contacts_reported = 4
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
	var pm := PhysicsMaterial.new()
	pm.friction = 0.25                          # Gummi auf nassem Holz: Es gleitet am Steg entlang
	pm.bounce = 0.18 if tune.id == &"dinghy" else 0.05
	physics_material_override = pm
	BoatBody.build(self, tune.id)
	model = BoatModel.new(tune.model)
	model.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(model)
	if not paint.is_empty():
		model.repaint(paint)
	BoatDress.on(self)
	lights = BoatLights.new(self)
	add_child(lights)
	spray = BoatSpray.new(self)
	add_child(spray)
	wake = BoatWake.new()
	add_child(wake)
	sound = BoatSound.new(tune.kind)
	add_child(sound)
	hull.wake = WakeField.here.bind(wake.get_instance_id())
	seats.changed.connect(_on_seats)
	body_entered.connect(_on_touch)
	feel.bumped.connect(_on_slap)
	feel.landed.connect(_on_splash)
	_refresh_weight()
	_net_xf = global_transform


# --- Rechnen ------------------------------------------------------------------------------------

func _physics_process(dt: float) -> void:
	_horn_wait = maxf(_horn_wait - dt, 0.0)
	_hit_wait = maxf(_hit_wait - dt, 0.0)
	_tick += 1
	if resting:
		speed = 0.0
		return
	_weigh -= dt
	if _weigh <= 0.0:
		_weigh = 0.25
		_refresh_weight()
		depth = ValleyLayout.WATER_LEVEL - _floor(global_position.x, global_position.z)
	if simulating:
		_simulate(dt)
	else:
		_follow_net(dt)
	_feel(dt)


func _simulate(dt: float) -> void:
	var xf := global_transform
	var com := xf * center_of_mass
	_before = linear_velocity
	if _tick % 8 == 0 and stream:
		_flow = stream.at(xf.origin.x, xf.origin.z)
	var input := _wish()
	drive.running = tune.kind == BoatTuning.Kind.PEDAL or seats.driver() != 0 or not auto_input.is_empty()
	hull.level = ValleyLayout.WATER_LEVEL
	hull.step(xf, com, linear_velocity, angular_velocity, weight.mass, _flow, Waves.air)
	var prop := xf * tune.prop
	var at_prop := linear_velocity + angular_velocity.cross(prop - com) - Vector3(_flow.x, 0, _flow.y)
	var deep := ValleyLayout.WATER_LEVEL + Waves.height(prop.x, prop.z) - prop.y
	drive.step(dt, input.x, input.y, at_prop.dot(-xf.basis.z), at_prop.dot(xf.basis.x), deep, _legs(input.x), InputDevice.on_pad())
	# Steht das Boot am Kai auf dem Heck, geht jeder vom Gas, sonst klettert es die Mauer hoch und kippt um
	var push := xf.basis * drive.force * (1.0 - smoothstep(0.34, 0.58, -xf.basis.z.y))
	var force := hull.force + push
	var torque := hull.torque + (xf * drive.at - com).cross(push)
	speed = linear_velocity.dot(-xf.basis.z)
	var touch := _touch_ground(xf, com)
	force += touch[0]
	torque += touch[1]
	if seats.is_empty() and auto_input.is_empty():
		force -= Vector3(linear_velocity.x, 0, linear_velocity.z) * weight.mass * ANCHOR     # Anker
		torque -= Vector3.UP * angular_velocity.y * weight.mass * tune.length * 0.4
	apply_central_force(force + tug)
	apply_torque(torque)
	trouble.step(dt, linear_velocity.length(), xf.basis.y.y, aground, input.x)
	_settle(dt)


## Gas (−1 bis 1) und Ruder (1 = links).
func _wish() -> Vector2:
	if not auto_input.is_empty():
		return Vector2(auto_input.get("gas", 0.0), auto_input.get("helm", 0.0))
	var b := local_driver
	if b == null or not is_instance_valid(b) or not b.input_enabled or b.phone_open or b.aboard.boat != self:
		return Vector2.ZERO
	if b.angler and b.angler.rooted():
		return Vector2.ZERO                      # A/D hält jetzt die Rute gegen den Fisch
	var gas := Input.get_action_strength("car_throttle") - Input.get_action_strength("car_brake")
	if InputDevice.on_pad() and b.angler and b.angler.holds():
		gas = 0.0                                # R2 gehört der Rute
	if Input.is_action_pressed("car_handbrake"):
		gas = 0.0                                # Leertaste: auskuppeln
	if Input.is_action_just_pressed("car_horn"):
		honk()
	var helm := Input.get_action_strength("car_left") - Input.get_action_strength("car_right")
	var dt := get_physics_process_delta_time()
	return Vector2(gas, -b.tipsy.steer(dt, -drive.steady(dt, helm, angular_velocity.y, speed)))


## Wie viele treten (Tretboot): der am Steuer und wer daneben mitmacht.
func _legs(gas: float) -> float:
	if tune.pedals <= 0:
		return 1.0
	var sum := 1.0
	for i in range(1, mini(tune.pedals, seats.size())):
		var peer := seats.seats[i]
		if peer != 0:
			sum += clampf(float(legs.get(peer, 0.0)) * signf(gas), -0.5, 1.0)
	return maxf(sum, 0.2)


## Der Grund ist weich: Kiel und Kimm drücken sich ein und bremsen. So läuft das Boot am Ufer auf, statt
## an einer Kante hängen zu bleiben. Rückgabe: [Kraft, Moment um den Schwerpunkt].
func _touch_ground(xf: Transform3D, com: Vector3) -> Array:
	var force := Vector3.ZERO
	var torque := Vector3.ZERO
	aground = false
	if depth > 3.0 and _tick % 30 != 0:
		return [force, torque]
	var half := tune.length * 0.5
	var stiff := weight.mass * 9.81 / 0.09
	for lp: Vector3 in [Vector3(0, tune.keel_y, half * 0.9), Vector3(0, tune.keel_y, 0), Vector3(0, lerpf(tune.keel_y, tune.bow_y, 0.5), -half * 0.8),
			Vector3(-tune.beam * 0.42, tune.chine_y, half * 0.3), Vector3(tune.beam * 0.42, tune.chine_y, half * 0.3)]:
		var p := xf * lp
		var sunk := _floor(p.x, p.z) - p.y
		if sunk <= 0.0:
			continue
		aground = true
		var arm := p - com
		var v := linear_velocity + angular_velocity.cross(arm)
		var up := clampf(stiff * minf(sunk, 0.35) - v.y * weight.mass * 3.0, 0.0, weight.mass * 30.0)
		var slide := Vector3(v.x, 0, v.z)
		var f := Vector3(0, up, 0) - slide.limit_length(0.5) * 2.0 * up * GRIP
		force += f
		torque += arm.cross(f)
	return [force, torque]


static func _floor(x: float, z: float) -> float:
	return ground.call(x, z) if ground.is_valid() else -6.0


## Leer und still: ruhen. Der Host entscheidet das, damit alle dieselbe Lage haben.
func _settle(dt: float) -> void:
	if not seats.is_empty() or not auto_input.is_empty():
		_still = 0.0
		return
	if trouble.over and trouble._over_t > 4.0:
		right()                                  # leer und kieloben: richtet sich von selbst auf
	_still = _still + dt if linear_velocity.length() < REST_PACE + Waves.hs * 0.8 and global_basis.y.y > 0.8 else 0.0
	if _still > REST_S:
		var w := _world()
		if w and w.get("boats"):
			w.boats.host_rest(self)
		else:
			rest(resting_place())


## Lage im Ruhen: waagerecht auf dem Wasserspiegel (oder so, wie es am Ufer liegt).
func resting_place() -> Transform3D:
	var p := global_position
	if aground:
		return global_transform.orthonormalized()
	return Transform3D(Basis(Vector3.UP, global_basis.get_euler().y), Vector3(p.x, ValleyLayout.WATER_LEVEL + 0.05, p.z))


func rest(xf: Transform3D) -> void:
	freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	freeze = true
	resting = true
	global_transform = xf
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	_net_xf = xf
	_net_vel = Vector3.ZERO
	_net_spin = Vector3.ZERO
	_still = 0.0
	drive.lever = 0.0
	drive.spin = 0.0
	drive.running = false
	trouble.reset()
	reset_physics_interpolation()


func wake_up() -> void:
	if not resting:
		return
	resting = false
	_still = 0.0
	refresh_authority()


## Wieder aufrecht aufs Wasser setzen, Blickrichtung wie bisher.
func right() -> void:
	place(upright())
	Sfx.play("splash", global_position, -2.0)


func upright() -> Transform3D:
	var fwd := -global_basis.z
	fwd.y = 0.0
	if fwd.length() < 0.1:
		fwd = Vector3.FORWARD
	var p := global_position
	return Transform3D(Basis.looking_at(fwd.normalized(), Vector3.UP), Vector3(p.x, maxf(ValleyLayout.WATER_LEVEL, _floor(p.x, p.z) - tune.keel_y) + 0.35, p.z))


func place(xf: Transform3D) -> void:
	global_transform = xf
	_net_xf = xf
	_net_vel = Vector3.ZERO
	_net_spin = Vector3.ZERO
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	trouble.reset()
	wake.clear()
	reset_physics_interpolation()


## Zurück ins tiefe Wasser (R halten).
func rescue_spot() -> Transform3D:
	var shape := BoxShape3D.new()
	shape.size = Vector3(tune.beam + 1.0, 1.4, tune.length + 1.4)
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape
	q.collision_mask = 1 | 8
	q.exclude = [get_rid()]
	var space := get_world_3d().direct_space_state
	return BoatTrouble.spot(global_transform, -tune.keel_y, tune.length,
		func(x: float, z: float) -> float: return ValleyLayout.WATER_LEVEL - _floor(x, z),
		func(xf: Transform3D) -> bool:
			q.transform = xf * Transform3D(Basis(), Vector3(0, 0.75, 0))
			return space.intersect_shape(q, 1).is_empty())


func _refresh_weight() -> void:
	var taken := []
	for i in seats.size():
		if seats.seats[i] != 0:
			taken.append(i)
	weight.weigh(tune, taken, cargo)
	if not is_equal_approx(mass, weight.mass) or not center_of_mass.is_equal_approx(weight.com):
		mass = weight.mass
		center_of_mass = weight.com
		inertia = hull.inertia(weight.mass)


# --- Netz ---------------------------------------------------------------------------------------

func refresh_authority() -> void:
	set_simulating(not Net.is_online() or seats.authority() == Net.my_id())


func set_simulating(on: bool) -> void:
	if resting:
		return
	var had := simulating
	simulating = on
	if on:
		freeze = false
		if not had or _net_age >= 0.0:
			linear_velocity = _net_vel
			angular_velocity = _net_spin
		_net_age = -1.0
	else:
		if had:
			_net_xf = global_transform
			_net_vel = linear_velocity
			_net_spin = angular_velocity
			_net_age = 0.0
		freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
		freeze = true


func net_state() -> Array:
	return [global_position, global_basis.get_rotation_quaternion(), linear_velocity, angular_velocity,
		Vector4(drive.steer, drive.lever, drive.spin, drive.push / maxf(tune.thrust, 1.0))]


func apply_net_state(pos: Vector3, rot: Quaternion, vel: Vector3, spin: Vector3, engine: Vector4) -> void:
	if simulating or resting:
		return
	_net_xf = Transform3D(Basis(rot), pos)
	_net_vel = vel
	_net_spin = spin
	_net_age = 0.0
	drive.steer = engine.x
	drive.lever = engine.y
	drive.spin = engine.z
	drive.push = engine.w * tune.thrust


func _follow_net(dt: float) -> void:
	if _net_age < 0.0:
		return
	_net_age += dt
	if _net_age < NET_AHEAD:
		_net_xf.origin += _net_vel * dt
		global_position += _net_vel * dt
		if _net_spin.length() > 0.001:
			_net_xf.basis = Basis(_net_spin.normalized(), _net_spin.length() * dt) * _net_xf.basis
	var a := 1.0 - exp(-NET_FOLLOW * dt)
	if global_position.distance_to(_net_xf.origin) > NET_JUMP:
		a = 1.0
	var q := global_basis.get_rotation_quaternion().slerp(_net_xf.basis.get_rotation_quaternion(), maxf(a, 1.0 - exp(-NET_TURN * dt)))
	global_transform = Transform3D(Basis(q), global_position.lerp(_net_xf.origin, a))
	speed = _net_vel.dot(-global_basis.z)
	var quick := smoothstep(0.25, 1.0, absf(speed) / tune.top())
	drive.angle = drive.steer * lerpf(tune.steer_max, tune.steer_quick, quick)
	drive.running = tune.kind == BoatTuning.Kind.PEDAL or seats.driver() != 0
	drive.rpm = tune.idle_rpm + (tune.max_rpm - tune.idle_rpm) * drive.spin if drive.running else 0.0
	if tune.kind == BoatTuning.Kind.PEDAL:
		drive.crank = fposmod(drive.crank + dt * TAU * 1.05 * drive.spin * signf(drive.lever), TAU)
	hull.wet = 1.0 if global_position.y < ValleyLayout.WATER_LEVEL + Waves.height(global_position.x, global_position.z) + 0.32 else 0.0
	trouble.step(dt, _net_vel.length(), global_basis.y.y, false, 0.0)


func velocity() -> Vector3:
	return linear_velocity if simulating else _net_vel


# --- Fahrgefühl ---------------------------------------------------------------------------------

func _feel(dt: float) -> void:
	var vel := linear_velocity
	if not simulating:
		if _seen_at == Vector3.INF or _seen_at.distance_to(global_position) > 4.0:
			_seen_at = global_position
			_seen_vel = _net_vel
		_seen_vel = _seen_vel.lerp((global_position - _seen_at) / dt, 1.0 - exp(-10.0 * dt))
		vel = _seen_vel
	_seen_at = global_position
	feel.step(dt, global_basis, vel, 4 if hull.wet > 0.03 else 0, 0.0)


func _on_slap(strength: float) -> void:
	if resting or absf(speed) < 1.5:
		return
	Sfx.play("slosh", global_position + global_basis * Vector3(0, 0, -tune.length * 0.4), lerpf(-20.0, -5.0, strength), 1.15 if tune.id == &"dinghy" else 0.85)
	spray.burst(strength * 0.6)
	if is_mine():
		Rumble.hit(strength * 0.45)


func _on_splash(strength: float) -> void:
	Sfx.play("splash", global_position, lerpf(-14.0, 0.0, strength))
	Sfx.play("slosh", global_position, lerpf(-10.0, 0.0, strength), 0.9)
	spray.burst(0.4 + strength)
	if is_mine():
		Rumble.hit(0.25 + strength * 0.6)


## Sitzt der eigene Blob in diesem Boot?
func is_mine() -> bool:
	return seats.seat_of(Net.my_id()) >= 0


func _on_touch(body: Node) -> void:
	if body is Prop or resting:
		return
	if body is Boat and body.resting and simulating:
		var others := _world()
		if others and others.get("boats"):
			# Liegt still und war eben noch unverrückbar: anstoßen weckt es und gibt ihm den Schwung mit
			var at := global_position.move_toward(body.global_position, tune.length * 0.45)
			others.boats.nudge(body, (_before - linear_velocity) * mass, at)
	var v := maxf(_before.length(), linear_velocity.length())
	var lost := (_before - linear_velocity).length()
	if _hit_wait > 0.0 or v < HULL_HIT * 0.5 or lost < 0.35:
		return
	_hit_wait = 0.35
	var hard := clampf(lost / 7.0, 0.05, 1.0)
	bumped.emit(hard)
	var w := _world()
	if w:
		w.sync.fx_any(&"sound", global_position + global_basis * Vector3(0, 0.2, -tune.length * 0.4), ["thud" if tune.id == &"dinghy" else "bump", lerpf(-14.0, 2.0, hard), 0.75])
	if is_mine():
		Rumble.hit(hard)


func honk() -> void:
	if _horn_wait > 0.0:
		return
	_horn_wait = 0.9
	var how: Array = {&"dinghy": ["honk", 0.0, 1.5], &"workboat": ["boat_horn", 5.0, 0.8], &"pedalo": ["squeak", 3.0, 0.6]}.get(tune.id, ["honk", 0.0, 1.0])
	var w := _world()
	if w:
		w.sync.fx_any(&"sound", global_position + global_basis * Vector3(0, 1.4, -0.8), how)
	else:
		Sfx.play(how[0], global_position, how[1], how[2])


## Liegt es am Ufer, zu flach zum Losfahren?
func high_and_dry() -> bool:
	return aground or depth < -tune.keel_y + 0.1


func km_h() -> float:
	return absf(speed) * 3.6


func _world() -> Node:
	return get_tree().get_first_node_in_group("world") if is_inside_tree() else null


# --- Bild ---------------------------------------------------------------------------------------

func _process(dt: float) -> void:
	var cam := get_viewport().get_camera_3d()
	var far := cam.global_position.distance_to(global_position) if cam else 0.0
	if resting:
		if far < NEAR:
			_swing = sway(global_transform, tune.length, tune.beam)
	else:
		_swing = Transform3D()
	_shown = _shown.interpolate_with(_swing, 1.0 - exp(-7.0 * dt))
	model.transform = _shown
	_show_t += dt
	if far < NEAR or _show_t > 0.5:
		_show_t = 0.0
		BoatDress.animate(self, dt)
	sound.update(dt, self, far)
	spray.update(dt, self, far)
	if not resting:
		wake.trail(self, dt)


## Schaukeln eines ruhenden Boots aus denselben Wellen, auf denen die anderen fahren.
static func sway(xf: Transform3D, length: float, beam: float) -> Transform3D:
	var p := xf.origin
	var f := -xf.basis.z * length * 0.36
	var s := xf.basis.x * beam * 0.45
	var a := Waves.height(p.x + f.x, p.z + f.z) + WakeField.here(p.x + f.x, p.z + f.z)
	var b := Waves.height(p.x - f.x, p.z - f.z) + WakeField.here(p.x - f.x, p.z - f.z)
	var l := Waves.height(p.x - s.x, p.z - s.z)
	var r := Waves.height(p.x + s.x, p.z + s.z) + WakeField.here(p.x + s.x, p.z + s.z) * 0.5
	return Transform3D(Basis.from_euler(Vector3(atan2(a - b, length * 0.72) * 0.8, 0, atan2(r - l, beam * 0.9) * 0.55)), Vector3(0, (a + b) * 0.5, 0))


## Lage dessen, was an Deck liegt, samt Schaukeln.
func deck() -> Transform3D:
	return global_transform * _shown


func deck_smooth() -> Transform3D:
	return get_global_transform_interpolated() * _shown


# --- Sitze --------------------------------------------------------------------------------------

func seat_transform(i: int, smooth := false) -> Transform3D:
	var yaw := deg_to_rad(tune.seat_yaw[i]) if i < tune.seat_yaw.size() else 0.0
	return (deck_smooth() if smooth else deck()) * Transform3D(Basis(Vector3.UP, yaw), tune.seats[i])


## Ans Steuer, wenn es frei ist, sonst der nächste freie Platz.
func preferred_seat(blob: Node3D) -> int:
	if seats.is_free(0):
		return 0
	var best := -1
	var near := INF
	for i in seats.size():
		if seats.is_free(i):
			var d := blob.global_position.distance_to(seat_transform(i).origin)
			if d < near:
				near = d
				best = i
	return best


func interaction_prompt(blob: Blob) -> String:
	if blob.vehicle or blob.aboard.active() or blob.carried:
		return ""
	if trouble.over:
		return tr("E: Turn it over")
	var s := preferred_seat(blob)
	if s < 0:
		return tr("Boat is full")
	return Fmt.t("E: Take the helm (%s)" if s == 0 else "E: Get aboard (%s)") % tr(tune.boat_name)


func interact(blob: Blob) -> void:
	var w := _world()
	if w == null or not blob.local or blob.aboard.active():
		return
	if trouble.over:
		w.boats.request_rescue(self)
		return
	var s := preferred_seat(blob)
	if s >= 0:
		w.boats.request_seat(index, s)


func _on_seats() -> void:
	if not seats.is_empty():
		wake_up()
	refresh_authority()
	_refresh_weight()


## Wo man aussteigt: am nächsten Steg oder Ufer, sonst im Wasser neben dem Boot.
func exit_point(i: int) -> Vector3:
	var seat := seat_transform(i).origin
	var space := get_world_3d().direct_space_state
	var best := Vector3.INF
	var least := INF
	for ring: float in [0.75, 1.35]:
		for k in 14:
			var a := TAU * k / 14.0
			var lp := Vector3(cos(a) * (tune.beam * 0.5 + ring), 0, sin(a) * (tune.length * 0.5 + ring))
			var p := global_transform * lp
			var q := PhysicsRayQueryParameters3D.create(Vector3(p.x, seat.y + 1.7, p.z), Vector3(p.x, seat.y - 1.2, p.z), 1 | 8)
			q.exclude = [get_rid()]
			var hit := space.intersect_ray(q)
			if hit.is_empty() or hit.normal.y < 0.75 or hit.position.y < ValleyLayout.WATER_LEVEL - 0.25:
				continue
			var d := seat.distance_to(hit.position)
			if d < least:
				least = d
				best = hit.position + Vector3.UP * 0.05
	if best != Vector3.INF:
		return best
	var side := signf(tune.seats[i].x) if absf(tune.seats[i].x) > 0.05 else 1.0
	var out := global_transform * Vector3(side * (tune.beam * 0.5 + 0.75), 0, tune.seats[i].z)
	return Vector3(out.x, ValleyLayout.WATER_LEVEL - 0.7, out.z)
