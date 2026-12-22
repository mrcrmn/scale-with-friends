class_name CountryLife
extends Node3D
## Was sich auf dem Land bewegt: Herden, Windpumpe, Lüfter, Lieferroboter, Blinklichter, Blitzer. Tiere und
## Roboter folgen der Uhr der Welt, stehen also bei allen gleich, ohne dass etwas übertragen wird. Gerechnet
## wird nur, was in Sichtweite ist.

const DAY := 1200.0              ## Sekunden je Spieltag; alle Perioden gehen darin auf, Mitternacht springt nichts
const NEAR := 75.0               ## bis hier bewegt sich etwas
const FAR := 170.0               ## Windrad: sieht man weiter
const TOUCH := 22.0              ## bis hier haben Tiere eine Kollision, die mitläuft
const LOOK := 6.5                ## Tiere schauen auf, wenn jemand so nah kommt
const EVENING := 20.0
const MORNING := 6.0
const TRAP_SPEED := 19.5         ## m/s, ab hier blitzt es (70 km/h)
const TRAP_REACH := 13.0

## Gelenke der Tiere, Schrittlänge (m), Winkel des Kopfs beim Grasen
const BEASTS := {
	&"cow": {"hips": [Vector3(-0.20, 0.78, -0.52), Vector3(0.20, 0.78, -0.52), Vector3(-0.20, 0.78, 0.60), Vector3(0.20, 0.78, 0.60)],
		"neck": Vector3(0, 1.03, -0.72), "tail": Vector3(0, 1.2, 0.98), "stride": 1.15, "graze": -1.18, "box": Vector3(0.75, 1.4, 1.9)},
	&"sheep": {"hips": [Vector3(-0.17, 0.39, -0.28), Vector3(0.17, 0.39, -0.28), Vector3(-0.17, 0.39, 0.28), Vector3(0.17, 0.39, 0.28)],
		"neck": Vector3(0, 0.80, -0.48), "stride": 0.62, "graze": -1.05, "box": Vector3(0.7, 1.05, 1.2)},
}
const BEAT := [0.0, PI, PI * 1.35, PI * 0.35]   ## Takt der vier Beine
const WALK := 0.38               ## Anteil eines Abschnitts, in dem gelaufen wird; danach wird gegrast
const COATS := {&"cow": Color("e6d8c6"), &"sheep": Color("cfc4b4")}

var plan: CountryPlan
var _herds: Array[Dictionary] = []
var _movers: Array[Dictionary] = []
var _lamps: Array[OmniLight3D] = []
var _flash: OmniLight3D
var _beacon := ModelLib.material(&"land_beacon")
var _led := ModelLib.material(&"land_led")
var _glow := Vector2.ZERO        ## Leuchtkraft der beiden Materialien im Original
var _time := 0.0
var _tick := 0.0
var _seen := {}                  ## Fahrzeug → letzte Position
var _caught := {}                ## Fahrzeug → Zeitpunkt des letzten Fotos
var _world: Node


func _init(country: CountryPlan) -> void:
	name = "Leben"
	physics_interpolation_mode = PHYSICS_INTERPOLATION_MODE_OFF   # bewegt wird je Bild, nicht je Physikschritt
	plan = country


func _ready() -> void:
	_world = get_tree().get_first_node_in_group("world")
	_glow = Vector2(_beacon.emission_energy_multiplier, _led.emission_energy_multiplier)
	for h in plan.herds:
		_add_herd(h)
	for m in plan.movers:
		_add_mover(m)
	for l in plan.lights:
		_lamps.append(_lamp(l.pos, l.color, l.range, l.energy))
	if plan.cameras:
		_flash = _lamp(Vector3.ZERO, Color("eaf2ff"), 16.0, 0.0)
	_step(0.0)


func _exit_tree() -> void:
	_beacon.emission_energy_multiplier = _glow.x
	_led.emission_energy_multiplier = _glow.y


func _lamp(at: Vector3, color: Color, reach: float, energy: float) -> OmniLight3D:
	var lamp := OmniLight3D.new()
	lamp.position = at
	lamp.light_color = color
	lamp.omni_range = reach
	lamp.light_energy = energy
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 55.0
	lamp.distance_fade_length = 20.0
	lamp.visible = false
	add_child(lamp)
	return lamp


# --- Aufstellen -----------------------------------------------------------------------------------

func _mesh(model: StringName, tint := Color.WHITE) -> ArrayMesh:
	return MergedMesh.build([{"file": CountryPlan.DECOR, "model": model, "xf": Transform3D(), "tint": tint, "mark": null}], Vector3.ZERO)


func _node(mesh: Mesh, sight: float, shadow := true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.visibility_range_end = sight
	mi.visibility_range_end_margin = DecorSet.FADE
	mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	if not shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


func _add_mover(m: Dictionary) -> void:
	var kind: StringName = m.kind
	var node := _node(_mesh(m.model, m.get("tint", Color.WHITE)), CountryDecor.FAR_SIGHT if kind == &"vane" else CountryDecor.SIGHT, kind not in [&"fan", &"cups", &"twitch"])
	node.transform = m.xf
	add_child(node)
	var mover := {"kind": kind, "node": node, "home": m.xf, "at": m.xf.origin, "phase": fposmod(m.xf.origin.x * 0.37 + m.xf.origin.y * 1.7 + m.xf.origin.z * 0.21, TAU)}
	if kind == &"vane":
		var wheel := _node(_mesh(&"wind_pump_rotor"), CountryDecor.FAR_SIGHT)
		wheel.position = CountryPlan.ROTOR
		node.add_child(wheel)
		mover.wheel = wheel
	elif kind == &"rover":
		mover.merge({"track": m.track, "period": m.period, "stops": m.stops})
		mover.body = _body(Vector3(0.6, 0.75, 0.9), rover_at(m.track, seconds() / float(m.period), m.stops))
	_movers.append(mover)


func _add_herd(h: Dictionary) -> void:
	var beast: Dictionary = BEASTS[h.kind]
	var count: int = h.animals.size()
	if count == 0:
		return
	var herd := {"kind": h.kind, "pos": h.pos, "animals": h.animals, "look": PackedFloat32Array(), "bodies": []}
	herd.look.resize(count)
	for part: Array in [["body", h.kind, count], ["leg", h.kind + "_leg", count * 4], ["head", h.kind + "_head", count], ["tail", h.kind + "_tail", count]]:
		if part[0] == "tail" and not beast.has("tail"):
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = _mesh(StringName(part[1]), h.tint)
		mm.instance_count = part[2]
		mm.custom_aabb = AABB(Vector3(-12, -3, -12), Vector3(24, 7, 24))
		for i: int in part[2]:
			@warning_ignore("integer_division")
			var tone: float = h.animals[i / (int(part[2]) / count)].tone
			mm.set_instance_color(i, Color.WHITE.lerp(COATS[h.kind], tone * 0.55))
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.position = h.pos
		mmi.visibility_range_end = CountryDecor.SIGHT
		mmi.visibility_range_end_margin = DecorSet.FADE
		mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		add_child(mmi)
		herd[part[0]] = mm
	for a: Dictionary in h.animals:
		herd.bodies.append(_body(beast.box * float(a.size), (beast_at(h.kind, a, seconds()).xf as Transform3D).orthonormalized()))
	_herds.append(herd)


## at muss schon beim Einhängen stimmen: Sonst steht der Körper im ersten Tick im Ursprung, also in
## der Garage, und schleudert beim Laden alles weg, was dort liegt.
func _body(size: Vector3, at: Transform3D) -> AnimatableBody3D:
	var body := AnimatableBody3D.new()
	body.sync_to_physics = false
	body.transform = at
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	col.shape = shape
	col.position = Vector3.UP * size.y * 0.5
	body.add_child(col)
	add_child(body)
	return body


# --- Bewegen --------------------------------------------------------------------------------------

func _process(delta: float) -> void:
	_step(delta)


func _step(delta: float) -> void:
	_time += delta
	var cam := get_viewport().get_camera_3d()
	var eye := cam.global_position if cam else Vector3.INF
	var now := seconds()
	for herd in _herds:
		if delta == 0.0 or (herd.pos as Vector3).distance_to(eye) < NEAR + 10.0:
			_move_herd(herd, now, eye, delta)
	for m in _movers:
		var kind: StringName = m.kind
		if delta == 0.0 or (m.at as Vector3).distance_to(eye) < (FAR if kind == &"vane" else NEAR):
			_move(m, kind, now)
	_blink(_beacon, _glow.x if fmod(_time, 2.4) < 1.2 else 0.04)
	_blink(_led, _glow.y if fmod(_time, 1.1) < 0.7 else 0.1)
	if _flash and _flash.light_energy > 0.0:
		_flash.light_energy = maxf(_flash.light_energy - delta * 60.0, 0.0)
		_flash.visible = _flash.light_energy > 0.0
	_tick -= delta
	if _tick <= 0.0:
		_tick = 0.1
		var hours := now / DAY * 24.0
		for lamp in _lamps:
			lamp.visible = hours >= EVENING or hours < MORNING
		if _flash:
			_watch(0.1)


## Nur beim Umschalten setzen: Jede Zuweisung lädt das Material neu in den Renderer, auch mit demselben Wert.
static func _blink(m: StandardMaterial3D, energy: float) -> void:
	if not is_equal_approx(m.emission_energy_multiplier, energy):
		m.emission_energy_multiplier = energy


## Sekunden seit Mitternacht nach der Uhr der Welt; ohne Welt (Tests) ist Mittag.
func seconds() -> float:
	var hours: float = _world.day_night.clock.hours if _world and _world.get("day_night") else 12.0
	return hours / 24.0 * DAY


func _move(m: Dictionary, kind: StringName, now: float) -> void:
	var node: Node3D = m.node
	var home: Transform3D = m.home
	var t: float = _time + float(m.phase)
	match kind:
		&"vane":
			node.basis = home.basis * Basis(Vector3.UP, 0.35 * sin(t * 0.13) + 0.08 * sin(t * 0.71))
			(m.wheel as Node3D).rotation.z = -fmod(_time * 1.7, TAU)
		&"fan":
			node.basis = home.basis * Basis(Vector3.BACK, fmod(t * (13.0 + fmod(m.phase, 1.0) * 6.0), TAU))
		&"cups":
			node.basis = home.basis * Basis(Vector3.UP, fmod(-t * 2.6, TAU))
		&"twitch":
			var c := fmod(t, 3.4)
			node.basis = home.basis * Basis(Vector3.UP, sin(c / 0.8 * PI) * 2.0 if c < 0.8 else 0.0)
		&"stuck":
			var push := absf(sin(t * 1.9))
			node.transform = home * Transform3D(Basis(Vector3.UP, sin(t * 0.8) * 0.06) * Basis(Vector3.RIGHT, 0.10 * smoothstep(0.8, 1.0, 1.0 - push)), Vector3(0, 0, push * 0.24))
		&"rover":
			node.transform = rover_at(m.track, now / float(m.period), m.stops)
			(m.body as Node3D).transform = node.transform


## Lieferroboter auf seiner Runde: hält stops-mal kurz an, um über das Leben nachzudenken.
static func rover_at(track: CountryPlan.Track, turns: float, stops: int) -> Transform3D:
	var u := turns - sin(turns * TAU * stops) / (TAU * stops)
	var at := track.at(u * track.legs)
	return Transform3D(_heading(at), at.pos)


## Blick (-Z) in Laufrichtung, Nase mit dem Hang.
static func _heading(at: Dictionary) -> Basis:
	return Basis(Vector3.UP, CountryPlan.facing(at.dir)) * Basis(Vector3.RIGHT, atan(at.slope))


## Wo ein Tier zu dieser Sekunde steht: {"xf", "gait" (0 steht, 1 läuft), "phase" der Beine, "graze" (0–1)}
static func beast_at(kind: StringName, a: Dictionary, now: float) -> Dictionary:
	var track: CountryPlan.Track = a.track
	var u := fposmod(now / float(a.period) + float(a.shift), 1.0) * track.legs
	var f := u - floorf(u)
	var x := clampf(f / WALK, 0.0, 1.0)
	var at := track.at(floorf(u) + x * x * (3.0 - 2.0 * x))
	var gait := 4.0 * x * (1.0 - x)
	var graze := clampf(sin(f * 38.0 + float(a.shift) * 9.0) * 3.0 + 1.6, 0.0, 1.0) * smoothstep(WALK, WALK + 0.05, f) * (1.0 - smoothstep(0.95, 1.0, f))
	return {"xf": Transform3D(_heading(at).scaled(Vector3.ONE * float(a.size)), at.pos), "gait": gait, "phase": float(at.way) / float(BEASTS[kind].stride) * TAU, "graze": graze}


func _move_herd(herd: Dictionary, now: float, eye: Vector3, delta: float) -> void:
	var beast: Dictionary = BEASTS[herd.kind]
	var home := Transform3D(Basis(), -herd.pos)
	var body: MultiMesh = herd.body
	var leg: MultiMesh = herd.leg
	var head: MultiMesh = herd.head
	var tail: MultiMesh = herd.get("tail")
	for i: int in herd.animals.size():
		var a: Dictionary = herd.animals[i]
		var pose := beast_at(herd.kind, a, now)
		var xf: Transform3D = home * (pose.xf as Transform3D)
		var sway: float = sin(pose.phase) * pose.gait
		xf = xf * Transform3D(Basis(Vector3.BACK, sway * 0.025), Vector3(0, absf(sway) * 0.012, 0))
		body.set_instance_transform(i, xf)
		for k in 4:
			var swing: float = sin(float(pose.phase) + float(BEAT[k])) * 0.42 * float(pose.gait)
			leg.set_instance_transform(i * 4 + k, xf * Transform3D(Basis(Vector3.RIGHT, swing), beast.hips[k]))
		# Wer nah herankommt, wird angeschaut; dafür ruht das Gras
		var to: Vector3 = (pose.xf as Transform3D).affine_inverse() * eye if eye != Vector3.INF else Vector3.INF
		var near := to.length() < LOOK and to.z < 0.6
		herd.look[i] = move_toward(herd.look[i], 1.0 if near else 0.0, delta * 1.6)
		var look: float = smoothstep(0.0, 1.0, herd.look[i])
		var yaw := clampf(atan2(-to.x, -to.z), -0.9, 0.9) * look if look > 0.0 else sin(_time * 0.31 + float(a.shift) * 20.0) * 0.12
		var pitch := float(beast.graze) * float(pose.graze) * (1.0 - look) + sin(_time * 2.6 + i) * 0.025
		head.set_instance_transform(i, xf * Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch), beast.neck))
		if tail:
			tail.set_instance_transform(i, xf * Transform3D(Basis(Vector3.BACK, sin(_time * 1.7 + i * 2.1) * 0.22 * maxf(sin(_time * 0.4 + i), 0.15)), beast.tail))
		if delta == 0.0 or (pose.xf as Transform3D).origin.distance_to(eye) < TOUCH:
			(herd.bodies[i] as Node3D).transform = (pose.xf as Transform3D).orthonormalized()


# --- Blitzer --------------------------------------------------------------------------------------

## Fährt jemand zu schnell vorbei, blitzt es auf diesem Rechner. Kostet nichts, außer etwas Würde.
func _watch(step: float) -> void:
	for car: Node3D in get_tree().get_nodes_in_group("vehicles"):
		var at := car.global_position
		var last: Vector3 = _seen.get(car, at)
		_seen[car] = at
		var speed := at.distance_to(last) / step
		if speed < TRAP_SPEED or speed > 90.0 or _time - float(_caught.get(car, -100.0)) < 6.0:
			continue
		for c in plan.cameras:
			if at.distance_to(c.pos) < TRAP_REACH:
				_caught[car] = _time
				_flash.position = (c.xf as Transform3D) * Vector3(0, 1.45, -0.8)
				_flash.light_energy = 14.0
				_flash.visible = true
				return
