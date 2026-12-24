class_name Van
extends RigidBody3D
## Der Van: Raycast-Fahrzeug mit Fahrphysik aus road-trip (car.gd).
## Jedes Rad hat eigene Federung, Raddrehzahl und Reifen (vereinfachtes Pacejka-Modell);
## dazu Motor und Automatik (Gearbox), Motorklang (EngineSound), Sperrdifferenzial, ABS, Handbremse.
## Alle Stellschrauben stehen erklärt in VanTuning, die Lenkung rechnet SteeringModel.
## Hier dazu: Karosserie aus Bauteilen (VanModel), hohler Laderaum (VanBody), zwei Sitze,
## Netzabgleich (der Fahrer simuliert, alle anderen folgen) und Umfahren von Blobs.

signal shifted(up: bool, strength: float)      ## Gangwechsel, bei Fahrer und Mitspielern

enum Surface { ASPHALT, GRASS, SAND }
## Was man am Van öffnen kann; der Host schaltet es für alle (WorldSync.request_panel)
enum Flap { TRUNK, SLIDE, HOOD }

const SURFACE_GRIP := {Surface.ASPHALT: 1.05, Surface.GRASS: 0.72, Surface.SAND: 0.6}
const SURFACE_ROLL := {Surface.ASPHALT: 0.015, Surface.GRASS: 0.06, Surface.SAND: 0.11}
const SURFACE_BUMP := {Surface.ASPHALT: 0.0, Surface.GRASS: 0.004, Surface.SAND: 0.004}   ## Unebenheit (m), nur fürs Rütteln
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
## Bei Mitspielern fährt der Van mit dem gemeldeten Tempo weiter und gleicht nur den Rest weich aus.
## Ein verspätetes Paket ruckt so nicht. Seine Ladung liegt relativ zu ihm (world_sync.gd).
const NET_FOLLOW := 5.0
const NET_TURN := 14.0
const NET_EXTRAPOLATE := 0.25

## Stellschrauben des Fahrgefühls
@export var tune: VanTuning = VanTuning.new()

const SUBSTEPS := 8
## So viel Drehmoment lässt die Traktionskontrolle durchdrehenden Rädern mindestens
const TRACTION_MIN := 0.26
const FIRM := 0.9                ## Grip, ab dem ein Belag Reifenspuren annimmt
const HOLD_TORQUE := 1500.0      ## Nm je Rad: Berganfahrhilfe
const PROP_DAMP := 0.1           ## 1/s: physics/3d/default_linear_damp, gilt für Gegenstände
const HOLE := 0.02               ## m: ab dieser Tiefe schlägt ein Schlagloch hörbar
const BUMP_LIMIT := 3.0          ## m/s: schneller federt kein Rad, auch nicht am Bordstein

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
	var surface: Variant = 0       # Van.Surface oder ein Belag (Resource)
	var grip := 1.05               # Werte des Belags unter dem Rad (_read_ground)
	var roll := 0.015
	var bump := 0.0
	var dip := 0.0                 # so tief steht das Rad gerade in einem Schlagloch
	var soft := 1.0                # 1 auf Asphalt, kleiner auf losem Boden
	var mu := 1.0
	var side_mu := 1.0             # Handbremse: Hinterräder halten seitlich weniger
	var share := 0.0               # Anteil am Antrieb
	var partner: Wheel             # anderes Rad derselben Achse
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
## Boden unter den Rädern, abgefragt an einer Stelle (_read_ground): Belag und, wenn gesetzt, wie viel
## tiefer der Boden dort liegt als das Gelände (Schlagloch). Reine Funktionen des Orts.
var surface_provider: Callable          # func(pos: Vector3) -> int oder Belag
var dip_provider: Callable              # func(pos: Vector3, surface) -> float
var wet_grip: Callable                  # func(looseness) -> Faktor auf den Grip bei Regen (WeatherView)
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

var gearbox := Gearbox.new()            # Motor, Kupplung, Automatik
var gear: int:                          # -1 = Rückwärts, 1..n
	get: return gearbox.gear
	set(value): gearbox.gear = value
var rpm: float:
	get: return gearbox.rpm
	set(value): gearbox.rpm = value
var speed := 0.0                        # m/s vorwärts (vorzeichenbehaftet)
var throttle := 0.0
var brake := 0.0
var handbrake := 0.0
var steering: SteeringModel
var steer_input: float:                 # Lenkrad, −1 links bis 1 rechts
	get: return steering.input
	set(value): steering.input = value
var cargo := CargoLoad.new()            # was hinten drin liegt
var damage: VanDamage                   # Beulen, Kratzer, lose Teile; Treffer melden mit damage.hit()
var pedals := PedalFeel.new()          # was der Fahrer in L2 und R2 spürt
var feel := VanFeel.new()               # was man im Van spürt (Kamera, Figur, Klappern)
var _marks := SkidMarks.new()
var _figure := DashFigure.new()
var nav := DashNav.new()                # Bildschirm mit Karte und Weg, die Welt startet ihn
var _seen_at := Vector3.INF             # Lage im letzten Schritt (Mitspieler)
var _seen_vel := Vector3.ZERO
var _rattle_wait := 0.0
var _static_load := 3300.0
var _ray := PhysicsRayQueryParameters3D.new()
var _grounded_count := 0
var rest := VanRest.new()            ## geparkt darf die Physik schlafen
var _rest_xf := Transform3D()
var _resting := false
var _stowed: Array[Prop] = []          # Ladung beim letzten Wiegen
var trouble := VanRescue.new()       ## hängt er fest?
var towing: Trailer                  ## Anhänger am Haken
var _tick := 0
var _abs := false                       # das ABS regelt so, dass man es im Pedal spürt
var _pressure := 0.0                    # Bremsdruck 0..1
var _rear := 0.0                        # Anteil der Kraft, der gerade nach hinten geht
var _drift := 0.0                       # 1 bei gezogener Handbremse, klingt danach ab
var _anchor := Vector3.INF              # hier haftet er im Stand
var _weigh_t := 0.0
## Park & Fly (JumpCourse): Für einen Sprung rollt er auch ohne Fahrer ungebremst weiter
var free_roll := false
var _park := 0.0                        # Bremse ohne Fahrer, 0..1

## Netz: simuliert dieser Rechner den Van? Sonst folgt er dem Zustand des Simulierenden.
var simulating := true
## Intro: der Van folgt einem vorgegebenen Weg (script_to) statt der Physik
var scripted := false
var _net_xf := Transform3D()
var _net_vel := Vector3.ZERO
var _net_age := -1.0
var _engine: EngineSound
var _horn_cooldown := 0.0


func _init() -> void:
	steering = SteeringModel.new(tune)


func _ready() -> void:
	add_to_group("vehicles")
	collision_layer = LAYER
	collision_mask = MASK
	steering.tune = tune
	var flags := OS.get_cmdline_user_args()
	if flags.has("--tune"):
		tune.apply(flags[flags.find("--tune") + 1] if flags.find("--tune") + 1 < flags.size() else "")
	mass = tune.car_mass
	center_of_mass_mode = CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = tune.com_offset
	can_sleep = false
	continuous_cd = true
	# Eigener Luft- und Rollwiderstand statt der Dämpfung aus den Projekteinstellungen (bremst wie Sirup)
	linear_damp_mode = DAMP_MODE_REPLACE
	linear_damp = 0.0
	angular_damp_mode = DAMP_MODE_REPLACE
	angular_damp = 0.5
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
	_static_load = tune.car_mass * 9.81 / 4.0
	_ray.exclude = [get_rid()]
	_ray.collision_mask = 1 | 4
	_ray.hit_back_faces = true
	ensure_input_actions()
	VanBody.build(self)
	for p: int in Flap.values():
		set_panel(p, panels[p], true)
	for i in wheels.size():
		wheels[i].partner = wheels[i ^ 1]        # Reihenfolge VL, VR, HL, HR
	if not wheels.is_empty():
		gearbox.wheel_radius = wheels[0].radius
	gearbox.mass = tune.car_mass
	gearbox.peak_torque = tune.peak_torque
	_engine = EngineSound.new()
	_engine.position = Vector3(0, 0.8, -1.7)
	add_child(_engine)
	_engine.mix.shifted.connect(func(up: bool, strength: float) -> void: shifted.emit(up, strength))
	add_child(_marks)
	add_child(VanLights.new(self))
	_mount(_figure, Transform3D(Basis(), DashFigure.SPOT))
	_mount(nav, Transform3D(Basis.from_euler(DashNav.TILT), DashNav.SPOT))
	damage = VanDamage.new(self)
	add_child(damage)
	_figure.listen(feel)
	feel.bumped.connect(_rattle)
	feel.landed.connect(func(strength: float) -> void: _rattle(strength + 0.3))
	seats.changed.connect(refresh_authority)
	seats.changed.connect(_swing_doors)


## Etwas am Armaturenbrett befestigen, xf in Van-Koordinaten.
func _mount(thing: Node3D, xf: Transform3D) -> void:
	var dash := model.part(&"Dashboard")
	thing.transform = model.rest(&"Dashboard").affine_inverse() * xf if dash else xf
	(dash if dash else self).add_child(thing)


static func ensure_input_actions() -> void:
	Controls.ensure_van()


# ---------------------------------------------------------------------------
# Simulation
# ---------------------------------------------------------------------------

func _physics_process(dt: float) -> void:
	_horn_cooldown = maxf(_horn_cooldown - dt, 0.0)
	if exploded and (absf(speed) > 0.8 or not seats.is_empty()):
		set_exploded(false)
	_weigh_cargo(dt)
	if not simulating:
		_follow_net(dt)
		trouble.step(dt, _net_vel.length(), global_basis.y.y, _grounded_count, 0.0, 0.0)
		_update_feel(dt)
		_update_sound(dt)
		return
	if _at_rest(dt):
		_update_feel(dt)
		_update_sound(dt)
		return
	_read_input(dt)
	var up := global_basis.y
	var com := global_transform * center_of_mass
	speed = linear_velocity.dot(-global_basis.z)
	_update_steering()
	_touch_ground(dt, up, com)
	_distribute_torque(_drivetrain(dt))
	_push(up, com, _roll_tires(dt))
	_assist(dt, up)
	_slam_hood(dt)
	_feel_pedals(dt)
	trouble.step(dt, linear_velocity.length(), up.y, _grounded_count, throttle, brake)
	_update_visuals(dt)
	_update_feel(dt)
	_update_sound(dt)


## Geparkt schläft der Körper: Sonst zittert der Van unsichtbar weiter und lässt Schatten neu malen. Die Ladung legt
## sich im selben Schritt mit hin, sie weckte ihn sonst gleich wieder. Ein Stoß weckt ihn von selbst, dann federt er
## sofort normal weiter; für alles andere (Einsteigen, Klappen, Versetzen) gibt es wake().
func _at_rest(dt: float) -> bool:
	var busy := not seats.is_empty() or not auto_input.is_empty() or towing != null or free_roll \
			or wheels_down() < 4 or _anchor == Vector3.INF
	if _resting:
		if sleeping and not busy and global_transform.is_equal_approx(_rest_xf):
			return true
		wake()
	for p: Variant in _stowed:             # nicht als Prop: Eins davon kann seit dem Wiegen verschwunden sein
		busy = busy or not is_instance_valid(p) or p.is_carried() or (not p.sleeping and not rest.still(p.linear_velocity.length(), p.angular_velocity.length()))
	if not rest.step(dt, busy, linear_velocity.length(), angular_velocity.length()):
		return false
	speed = 0.0
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	_rest_xf = global_transform
	_resting = true
	can_sleep = true
	sleeping = true
	for p: Prop in _stowed:
		p.sleeping = true
	return true


func wake() -> void:
	_resting = false
	rest.reset()
	can_sleep = false
	sleeping = false
	for p: Variant in _stowed:
		if is_instance_valid(p):
			(p as Prop).sleeping = false


## Federung und Kontakt je Rad: Strahl nach unten, Federlänge, Geschwindigkeit am Aufstandspunkt.
func _touch_ground(dt: float, up: Vector3, com: Vector3) -> void:
	var space := get_world_3d().direct_space_state
	var max_len := tune.travel_up + tune.droop
	_grounded_count = 0
	_tick += 1
	for i in wheels.size():
		var w := wheels[i]
		var from := global_transform * w.mount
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
		_grounded_count += 1
		w.contact = hit.position
		w.normal = hit.normal
		w.collider = hit.collider
		# Den Belag fragt jedes Rad nur jeden vierten Schritt ab (bei 90 km/h alle 80 cm)
		if not w.grounded or (_tick + i) % 4 == 0:
			_read_ground(w)
		w.grounded = true
		var dip: float = dip_provider.call(w.contact, w.surface) if dip_provider.is_valid() else 0.0
		w.length = clampf(from.distance_to(w.contact) - w.radius + dip, 0.0, max_len)
		# Rad fällt in ein Schlagloch: Die Dämpfer schlucken das meiste, klappern soll es trotzdem
		if dip > HOLE and w.dip <= HOLE and absf(speed) > 3.0:
			feel.bumped.emit(0.3)
		w.dip = dip
		w.compression = max_len - w.length
		var f := -(global_basis * Basis(Vector3.UP, w.steer)).z
		w.fwd = (f - w.normal * f.dot(w.normal)).normalized()
		w.side = w.fwd.cross(w.normal).normalized()
		var v := linear_velocity + angular_velocity.cross(w.contact - com)
		w.v_long = v.dot(w.fwd)
		w.v_lat = v.dot(w.side)
	# Erst wenn alle Federwege bekannt sind: Federkräfte samt Stabilisator
	var stop_zone := max_len - 0.05
	for w in wheels:
		if not w.grounded:
			continue
		var x := w.compression
		var vel := clampf((x - w.prev_compression) / dt, -BUMP_LIMIT, BUMP_LIMIT)
		var force := tune.spring_k * x + (tune.damp_bump if vel > 0.0 else tune.damp_rebound) * vel
		# Anschlag-Gummi im letzten Rest des Federwegs
		if x > stop_zone:
			force += (x - stop_zone) * tune.spring_k * 12.0 + maxf(vel, 0.0) * 6000.0
		if w.partner.grounded:
			force += (x - w.partner.compression) * (tune.arb_front if w.front else tune.arb_rear)
		w.load = clampf(force, 0.0, _static_load * 4.0)
		var strain := 1.0 - tune.load_sensitivity * clampf(w.load / _static_load - 1.0, -1.0, 2.0)
		w.mu = w.grip * strain * (tune.front_grip if w.front else tune.rear_grip)
		w.side_mu = 1.0 if w.front else lerpf(1.0, tune.drift_rear_grip, _drift)


## Die einzige Stelle, an der ein Rad erfährt, worauf es steht. surface_provider liefert eine Nummer
## aus Van.Surface oder einen Belag mit grip, roll und bump (GroundSurface); beides geht.
func _read_ground(w: Wheel) -> void:
	var s: Variant = surface_provider.call(w.contact) if surface_provider.is_valid() else Surface.ASPHALT
	w.surface = s
	if s is int:
		w.grip = SURFACE_GRIP[s]
		w.roll = SURFACE_ROLL[s]
		w.bump = SURFACE_BUMP[s]
	else:
		w.grip = s.grip
		w.roll = s.roll
		w.bump = s.bump
	var loose := looseness(w.grip)
	w.soft = lerpf(1.0, 1.0 - tune.loose_softness, loose)
	if wet_grip.is_valid():
		w.grip *= wet_grip.call(loose)


## Wie lose ein Belag ist: 0 Asphalt, 1 Sand. Darauf baut der Reifen seinen Grip weicher auf.
static func looseness(grip: float) -> float:
	return smoothstep(0.0, 1.0, clampf((1.0 - grip) / 0.35, 0.0, 1.0))


## Reifen: Raddrehzahl in Unterschritten, Kräfte gemittelt. Rückgabe: Summe der Radkräfte (N).
func _roll_tires(dt: float) -> float:
	var h := dt / SUBSTEPS
	for w in wheels:
		w.fx = 0.0
		w.fy = 0.0
	for _i in SUBSTEPS:
		for w in wheels:
			# Sperrdifferenzial: koppelt die Räder einer angetriebenen Achse
			w.lsd_t = (w.partner.omega - w.omega) * tune.lsd_k if w.share > 0.0 else 0.0
		for w in wheels:
			_step_wheel(w, h)
	var sum := 0.0
	for w in wheels:
		w.fx /= SUBSTEPS
		w.fy *= w.side_mu / SUBSTEPS
		w.slip_ratio = (w.omega * w.radius - w.v_long) / maxf(absf(w.v_long), 4.0)
		w.slide = Vector2(w.omega * w.radius - w.v_long, w.v_lat).length() if w.grounded else 0.0
		sum += w.load
	return sum


## Alle Kräfte auf einmal an den Körper geben: Federn, Reifen, Luft. Längs- und Seitenkräfte greifen
## in eigener Höhe an (pitch_center, roll_center) und bestimmen so Nicken und Wanken.
func _push(up: Vector3, com: Vector3, pressed: float) -> void:
	var force := Vector3.ZERO
	var torque := Vector3.ZERO
	for w in wheels:
		if not w.grounded:
			continue
		var arm := w.contact - com
		var spring := up * w.load
		var along := w.fwd * w.fx
		var across := w.side * w.fy
		force += spring + along + across
		torque += arm.cross(spring) + (arm + up * tune.pitch_center).cross(along) + (arm + up * tune.roll_center).cross(across)
	var v2 := linear_velocity.length_squared()
	if v2 > 0.01:
		force -= linear_velocity.normalized() * v2 * 0.6 * tune.drag_area
	if _grounded_count > 0:
		force -= up * tune.downforce * v2
	# Die Kisten bremst die Dämpfung aus den Projekteinstellungen; im Van fahren sie ohne Fahrtwind mit
	force += linear_velocity * cargo.kg * PROP_DAMP
	force += _stand_still(up, pressed)
	apply_central_force(force)
	apply_torque(torque)


## Reifen haften im Stand: Ohne Gas hält eine Feder den Van an seinem Fleck, auch am Berg und mit
## Ladung. Mehr als der Grip hergibt, hält sie nicht (dann rutscht der Fleck mit).
func _stand_still(up: Vector3, pressed: float) -> Vector3:
	var slow := linear_velocity.length() < (0.3 if _anchor == Vector3.INF else 1.2)
	if not tune.hill_hold or not slow or throttle > 0.02 or _grounded_count < 3:
		_anchor = Vector3.INF
		return Vector3.ZERO
	if _anchor == Vector3.INF:
		_anchor = global_position
	var off := global_position - _anchor
	off -= up * off.dot(up)
	if off.length() > 0.12:
		_anchor = global_position
	var v := linear_velocity - up * linear_velocity.dot(up)
	apply_torque(-up * angular_velocity.dot(up) * mass * 6.0)
	return ((-off * 60.0 - v * 13.0) * mass).limit_length(pressed * 0.7)


## Stille Hilfen: Dreher abfangen, in der Luft gerade bleiben, Drift nach der Handbremse ausklingen.
func _assist(dt: float, up: Vector3) -> void:
	if handbrake > 0.1 and absf(speed) > 3.0:
		_drift = 1.0
	else:
		_drift = move_toward(_drift, 0.0, dt / maxf(tune.drift_time, 0.01))
	if _grounded_count == 0:
		var lean := Vector3(brake - throttle, 0.0, -steer_input) * 1.2
		var level := up.cross(Vector3.UP) * 6.0 - angular_velocity * 2.0
		apply_torque((global_basis * lean + level) * mass * tune.air_control)
		return
	if _grounded_count < 3 or absf(speed) < 4.0:
		return
	var beta := slide_angle()
	var yaw := angular_velocity.dot(up)
	var excess := maxf(absf(beta) - tune.drift_angle * (1.0 + _drift), 0.0)
	if excess > 0.0 and signf(yaw) == signf(beta):
		apply_torque(-up * yaw * tune.stability * mass * 6.0 * minf(excess * 4.0, 1.0))


## Räder am Boden (0–4), auch bei dem Van, den ein Mitspieler rechnet.
func wheels_down() -> int:
	return _grounded_count


## Schwimmwinkel (rad): wie weit die Fahrtrichtung von der Nase abweicht, positiv = nach rechts.
func slide_angle() -> float:
	var v := linear_velocity if simulating else _net_vel
	return atan2(v.dot(global_basis.x), maxf(absf(v.dot(global_basis.z)), 0.5))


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
		if Input.is_action_just_pressed("car_horn"):
			honk()
		# Wer getrunken hat, dessen Einschlag kommt spät an, und der Van zieht zur Seite
		s = local_driver.tipsy.steer(dt, s)
	steering.step(dt, s, speed)
	handbrake = hb
	# Der Fahrer ist weg (auch wenn noch jemand daneben sitzt): Er bremst von selbst, siehe _park_torque
	var left := auto_input.is_empty() and seats.driver() == 0 and not free_roll
	_park = move_toward(_park, 1.0, dt / tune.park_soft) if left else 0.0

	# Gas + Bremse gleichzeitig im Stand = Burnout, immer im Vorwärtsgang
	var gas := t
	brake = b
	if t > 0.5 and b > 0.5 and absf(speed) < 6.0:
		if gear < 1:
			gear = 1
	# GTA-artig: Bremse wird im Stand zum Rückwärtsgang und umgekehrt
	elif gear >= 1:
		if b > 0.1 and t < 0.1 and speed < 0.8:
			gear = -1
	else:
		gas = b
		brake = t
		if t > 0.1 and b < 0.1 and speed > -0.8:
			gear = 1
	throttle = Gearbox.pedal(throttle, gas, brake > 0.1, dt)
	# Der Druck in der Leitung folgt dem Pedal: kein Ruck beim Antippen, sofort weg beim Loslassen
	_pressure = minf(brake, _pressure + tune.brake_rise * dt)


func _update_steering() -> void:
	var grip := 0.0
	for w in wheels:
		if w.front:
			grip += w.grip * 0.5
	var slide := slide_angle() if gear >= 1 else 0.0
	var angle := steering.angle(absf(speed), slide, minf(grip, 1.0), 1.0 - handbrake)
	for w in wheels:
		if not w.front:
			w.steer = 0.0
			continue
		# Ackermann: kurveninneres Rad lenkt stärker ein
		var inner := (angle > 0.0) == w.left
		w.steer = angle * (1.12 if inner else 0.9)


## Drehmoment an den Antriebsrädern. Motor, Kupplung und Gangwahl rechnet Gearbox.
func _drivetrain(dt: float) -> float:
	var omega := 0.0
	var spin := 0.0
	var way := signf(gearbox.ratio())
	for w in wheels:
		omega += w.omega * w.share
		if w.share > 0.0 and w.grounded and w.front:
			spin = maxf(spin, (w.omega * w.radius - w.v_long) * way)
	# Drehen die Vorderräder durch, wandert ein Teil der Kraft nach hinten (Schotter, Gras, Berg)
	var help := tune.rear_help * smoothstep(0.35, 1.1, spin) * (1.0 - smoothstep(13.0, 20.0, absf(speed))) * float(handbrake < 0.1)
	_rear = move_toward(_rear, help, dt * (4.0 if help > _rear else 0.6))
	for w in wheels:
		w.share = 0.5 * lerpf(tune.drive_front if w.front else 1.0 - tune.drive_front, 1.0 if not w.front else 0.0, _rear)
	var torque := gearbox.step(dt, throttle, brake, speed, omega, is_burnout())
	var ratio := gearbox.ratio()
	if torque < 0.0:
		torque *= signf(omega * ratio)
	elif tune.traction_control and handbrake < 0.1 and not is_burnout():
		var allowed := 0.8 + 0.05 * absf(speed)
		torque *= clampf(1.0 - (spin - allowed) * 0.5, TRACTION_MIN, 1.0)
	return torque * ratio * Gearbox.EFFICIENCY


## Gas + Bremse im Stand: Vorderräder halten, Hinterräder drehen frei durch (Line-Lock)
func is_burnout() -> bool:
	return gear >= 1 and throttle > 0.5 and brake > 0.5 and absf(speed) < 6.0


func _distribute_torque(total: float) -> void:
	var burnout := is_burnout()
	# Berganfahrhilfe: Räder drehen beim Anfahren nicht gegen den eingelegten Gang
	var hold := tune.hill_hold and throttle > 0.01 and absf(speed) < 2.0 and not burnout
	var park := _park_torque()
	_abs = false
	for w in wheels:
		w.drive_t = total * w.share
		var bt := 0.0
		if _pressure > 0.0:
			bt = (tune.brake_front if w.front else tune.brake_rear) * _pressure
			if burnout:
				bt = tune.brake_front * 2.5 if w.front else 0.0
			elif tune.abs_enabled and w.grounded and absf(w.v_long) > 3.0 and w.slip_ratio < -0.15:
				bt *= 0.25
				_abs = _abs or PedalFeel.felt(brake, w.grip)
		if handbrake > 0.0 and not w.front:
			bt += tune.handbrake_torque * handbrake
			w.drive_t = 0.0      # Handbremse kuppelt hinten aus
		if hold and w.omega * signf(gearbox.ratio()) < 0.0:
			bt += HOLD_TORQUE
		if w.grounded:
			bt += park
		w.brake_t = bt


## Bremsmoment je Rad ohne Fahrer: gleichmäßig verzögern, das Gefälle kommt obendrauf. So steht er
## bergab genauso schnell; im Stand hält ihn _stand_still.
func _park_torque() -> float:
	if _park <= 0.0:
		return 0.0
	var fall := 9.81 * global_basis.z.y
	fall = absf(fall) if absf(speed) < 1.0 else fall * signf(speed)
	return mass * maxf(tune.park_brake + fall, 0.0) * wheels[0].radius * 0.25 * _park


func _step_wheel(w: Wheel, h: float) -> void:
	var fx := 0.0
	var fy := 0.0
	var k := 0.0
	if w.grounded and w.load > 0.0:
		var den := maxf(absf(w.v_long), 4.0)
		var bite := tune.slip_b_long * w.soft
		var sx := (w.omega * w.radius - w.v_long) / den * bite
		var sy := w.v_lat / den * tune.slip_b_lat * w.soft
		var s := sqrt(sx * sx + sy * sy)
		var top := w.mu * w.load
		if s > 1e-5:
			var f := top * sin(tune.slip_c * atan(s)) / s
			fx = f * sx
			fy = -f * sy
		# maximale Steigung dFx/dω für semi-implizite Integration
		k = top * tune.slip_c * bite * w.radius / den * w.radius / tune.wheel_inertia
	var torque := w.drive_t + w.lsd_t - fx * w.radius
	w.omega += h * torque / tune.wheel_inertia / (1.0 + h * k)
	# Bremse + Rollwiderstand: wirken gegen die Drehung, kehren sie aber nie um
	var resist := w.brake_t + (w.roll * w.load * w.radius if w.grounded else 2.0)
	var dw := resist / tune.wheel_inertia * h / (1.0 + h * k)
	if absf(w.omega) <= dw:
		w.omega = 0.0
	else:
		w.omega -= signf(w.omega) * dw
	w.fx += fx
	w.fy += fy


## Adaptive Trigger und Schaltruck für den, der hier am Steuer sitzt. Rückwärts tauschen Gas und Bremse.
func _feel_pedals(dt: float) -> void:
	if not _driver_controls() or not InputDevice.on_pad():
		return
	var bump := pedals.step(dt, gear, throttle, gearbox.limited or is_burnout(), _abs)
	if not bump.is_empty():
		Rumble.play(bump[0], bump[1], bump[2])
	TriggerFeel.want("car_throttle", pedals.gas if gear > 0 else pedals.brake)
	TriggerFeel.want("car_brake", pedals.brake if gear > 0 else pedals.gas)


## Fahrgefühl, Reifenspuren und Figur: auf jedem Rechner aus der Bewegung, die man dort sieht.
func _update_feel(dt: float) -> void:
	_rattle_wait = maxf(_rattle_wait - dt, 0.0)
	var vel := linear_velocity
	if not simulating:
		# Netzpakete kommen stoßweise: Tempo aus der geglätteten Lage, nicht aus dem Paket
		if _seen_at == Vector3.INF or _seen_at.distance_to(global_position) > 4.0:
			_seen_at = global_position
			_seen_vel = _net_vel
		_seen_vel = _seen_vel.lerp((global_position - _seen_at) / dt, 1.0 - exp(-10.0 * dt))
		vel = _seen_vel
	_seen_at = global_position
	var rough := 0.0
	for w in wheels:
		rough += w.bump * 0.25 if w.grounded else 0.0
	feel.step(dt, global_basis, vel, _grounded_count, rough)
	for i in wheels.size():
		var w := wheels[i]
		_marks.update(i, w.contact, w.normal, w.slide if w.grounded else 0.0, w.grip > FIRM)
	_figure.update(dt, feel)
	nav.update(dt, global_transform, vel.dot(-global_basis.z))


## Ladung klappert bei Stößen.
func _rattle(strength: float) -> void:
	if _rattle_wait > 0.0 or cargo.count == 0 or strength < 0.12:
		return
	_rattle_wait = randf_range(0.14, 0.24)
	var at := global_transform * (cargo.center + Vector3(randf_range(-0.4, 0.4), 0, randf_range(-0.4, 0.4)))
	Sfx.play("clack", at, lerpf(-20.0, -9.0, clampf(strength, 0.0, 1.0)), randf_range(0.55, 0.8))


## Kisten im Laderaum zählen und den gefühlten Zuschlag auf Masse und Schwerpunkt geben.
func _weigh_cargo(dt: float) -> void:
	_weigh_t -= dt
	if _weigh_t > 0.0 or not is_inside_tree():
		return
	_weigh_t = 0.4
	var items := []
	_stowed.clear()
	for n: Node in get_tree().get_nodes_in_group("props"):
		var p := n as Prop
		if p and not p.is_carried() and in_cargo(p.global_position):
			items.append([p.mass, to_local(p.global_position)])
			_stowed.append(p)
	if cargo.weigh(items, tune.load_feel):
		mass = tune.car_mass + cargo.extra
		center_of_mass = cargo.balance(tune.car_mass, tune.com_offset)
		gearbox.mass = mass
		wake()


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
	# Das Lenkrad zeigt den echten Einschlag: bei Tempo wenig, beim Gegenlenken von selbst
	if not wheels.is_empty():
		model.turn(&"SteeringWheel", Basis(Vector3.UP, (wheels[0].steer + wheels[1].steer) * 0.5 / tune.max_steer * 2.4))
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
	_anchor = Vector3.INF
	for w in wheels:
		w.omega = 0.0
	trouble.reset()
	reset_physics_interpolation()


## Freier Platz auf der Straße, die from am nächsten liegt; Ladung und Van selbst zählen nicht als Hindernis.
func rescue_spot(net: RoadNetwork, from: Transform3D, cargo: Array[RID]) -> Transform3D:
	var shape := BoxShape3D.new()
	shape.size = Vector3(2.2, 1.6, 5.2)
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape
	q.collision_mask = 1 | 2 | 4 | 8
	var own: Array[RID] = cargo + ([get_rid()] as Array[RID])
	if towing:
		own.append(towing.get_rid())
	q.exclude = own
	var space := get_world_3d().direct_space_state
	return VanRescue.spot(net, from, func(xf: Transform3D) -> bool:
		q.transform = xf * Transform3D(Basis(), Vector3(0, 1.25, 0))
		return space.intersect_shape(q, 1).is_empty() and (towing == null or towing.fits_behind(xf)))


func surface_name() -> String:
	for w in wheels:
		if w.grounded:
			return SURFACE_NAMES[w.surface] if w.surface is int else w.surface.display_name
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
	if blob is Blob and (blob as Blob).carried:          # mit etwas auf dem Schoß kann man nicht fahren
		return 1 if (blob as Blob).carried.data.lap and seats.is_free(1) else -1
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
	if blob.carried and not blob.carried.data.lap:
		return ""
	var s := preferred_seat(blob)
	if s < 0:
		return tr("The passenger seat is taken") if blob.carried else tr("Car is full")
	if blob.carried:
		return tr("E: Get in (%s on your lap)") % tr(blob.carried.data.display_name)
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
	if changed:
		wake()                      # auch die Ladung: Vielleicht lehnte sie an der Klappe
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
	if slide:
		Sfx.play("van_slide", at, -2.0)
	elif open:
		Sfx.play("car_open", at, 0.0)
	if not open:
		tw.tween_callback(func() -> void: Sfx.play("car_door", at, 0.0, 0.92 if panel == Flap.TRUNK else 1.0))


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
		Sfx.play("car_open", at, -3.0)
		tw.tween_callback(func() -> void: Sfx.play("car_door", at, -2.0, 1.06))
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
		wake()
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
	_anchor = Vector3.INF
	for w in wheels:
		w.omega = 0.0
	trouble.reset()
	reset_physics_interpolation()


func _follow_net(dt: float) -> void:
	if _net_age < 0.0:
		return
	_net_age += dt
	if _net_age < NET_EXTRAPOLATE and not scripted:
		_net_xf.origin += _net_vel * dt
		global_position += _net_vel * dt
	var target := _net_xf.origin
	var a := 1.0 - exp(-NET_FOLLOW * dt)
	if scripted or global_position.distance_to(target) > 6.0:
		a = 1.0
	var q := global_basis.get_rotation_quaternion().slerp(_net_xf.basis.get_rotation_quaternion(), maxf(a, 1.0 - exp(-NET_TURN * dt)))
	global_transform = Transform3D(Basis(q), global_position.lerp(target, a))
	speed = _net_vel.dot(-global_basis.z)
	# Räder nur für die Optik: Federweg per Raycast, Drehung aus der Geschwindigkeit
	_update_steering()
	var space := get_world_3d().direct_space_state
	var up := global_basis.y
	var slip := absf(_net_vel.dot(global_basis.x))
	_grounded_count = 0
	_tick += 1
	for i in wheels.size():
		var w := wheels[i]
		var from := global_transform * w.mount
		var max_len := tune.travel_up + tune.droop
		_ray.from = from
		_ray.to = from - up * (max_len + w.radius)
		var hit := space.intersect_ray(_ray)
		w.grounded = not hit.is_empty()
		if w.grounded:
			_grounded_count += 1
			w.contact = hit.position
			w.normal = hit.normal
			if (_tick + i) % 6 == 0:
				_read_ground(w)
		w.slide = slip if w.grounded else 0.0
		var target_len := clampf(from.distance_to(hit.position) - w.radius, 0.0, max_len) if w.grounded else max_len
		w.length = lerpf(w.length, target_len, minf(dt * 20.0, 1.0))
		w.omega = speed / w.radius
	_update_visuals(dt)


## Motorklang aus Drehzahl, Gas und Geschwindigkeit: beim Fahrer wie bei Mitspielern derselbe Weg.
func _update_sound(dt: float) -> void:
	if not simulating:
		gearbox.follow(dt, speed)
	_engine.update(dt, seats.driver() != 0, rpm, throttle, speed, gearbox)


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
