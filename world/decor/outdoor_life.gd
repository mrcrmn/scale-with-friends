class_name OutdoorLife
extends Node3D
## Alles Bewegte draußen: Boote auf dem Wasser, Enten, Rehe, Geier, Drachen, Ballon, Feuer und die
## Lichter am UFO. Rein lokal; gerechnet wird nur, was in Sichtweite der Kamera ist. Die Zeit folgt der
## Spieluhr, damit Host und Gast dieselben Bahnen sehen.

const CHECK_S := 0.3                     ## so oft wird die Sichtweite geprüft
const SECONDS_PER_HOUR := 50.0           ## Echtzeit einer Spielstunde (20 Minuten je Tag)
const SNAP := 5.0                        ## ab dieser Abweichung springt die Zeit, darunter gleicht sie an

var layout: ValleyLayout
## Wasserspiegel für alles Schwimmende. Sinkt er später (GDD: Wasserverbrauch), setzen Boote und
## Badeinsel auf dem Grund auf und die Pegellatte liegt frei. Noch ändert ihn niemand.
var lake_level := ValleyLayout.WATER_LEVEL
var time := 0.0
var hours := 12.0
var eye := Vector3.INF                   ## Kamera
var _parts: Array[Part] = []
var _check := 0.0
var _world: Node


## Ein bewegtes Ding: Ort, Reichweite und was es je Frame tut.
class Part:
	var at := Vector3.ZERO
	var reach := 120.0
	var near := false

	func step(_life: OutdoorLife, _delta: float) -> void:
		pass


func _init(valley: ValleyLayout) -> void:
	layout = valley
	name = "Leben"


func add(part: Part, at: Vector3, reach: float) -> void:
	part.at = at
	part.reach = reach
	_parts.append(part)


func _ready() -> void:
	_world = get_tree().get_first_node_in_group("world")
	_read_clock(0.0)
	for p in _parts:
		p.step(self, 0.0)


func _process(delta: float) -> void:
	_read_clock(delta)
	_check -= delta
	if _check <= 0.0:
		_check = CHECK_S
		var cam := get_viewport().get_camera_3d()
		eye = cam.global_position if cam else Vector3.INF
		for p in _parts:
			p.near = cam != null and p.at.distance_squared_to(eye) < p.reach * p.reach
	for p in _parts:
		if p.near:
			p.step(self, delta)


func _read_clock(delta: float) -> void:
	time += delta
	if _world == null or _world.get(&"day_night") == null:
		return
	var clock: DayClock = _world.day_night.clock
	hours = clock.hours
	var off := clock.total_hours() * SECONDS_PER_HOUR - time
	time += off if absf(off) > SNAP else off * minf(delta * 0.5, 1.0)


## Nächster Blob oder Van: [Ort, Schreckfaktor]; INF, wenn niemand da ist.
func threat(to: Vector2) -> Array:
	var best := Vector2.INF
	var haste := 1.0
	var dist := INF
	for group: Array in [["blobs", 1.0], ["vehicles", 1.7]]:
		for n: Node in get_tree().get_nodes_in_group(group[0]):
			if n is Node3D:
				var p := Vector2(n.global_position.x, n.global_position.z)
				var d := to.distance_to(p) / float(group[1])
				if d < dist:
					dist = d
					best = p
					haste = group[1]
	return [best, haste]


# --- Wasser -----------------------------------------------------------------------------

## Boot oder Badeinsel: schaukelt auf dem Wasser, liegt bei Niedrigwasser auf dem Grund.
class Floater extends Part:
	var node: Node3D
	var home: Transform3D
	var draft := 0.2                     ## so tief liegt der Kiel
	var drift := 0.0                     ## > 0: treibt in einer weiten Runde mit diesem Radius
	var phase := 0.0
	var _bed := -INF
	var _over := Vector2.INF             ## hier wurde der Grund zuletzt gemessen

	func _init(what: Node3D, keel: float, loop_radius := 0.0) -> void:
		node = what
		home = what.transform
		draft = keel
		drift = loop_radius
		phase = fposmod(home.origin.x * 1.7 + home.origin.z, TAU)

	func step(life: OutdoorLife, _delta: float) -> void:
		var t := life.time
		var p := Vector2(home.origin.x, home.origin.z)
		var turn := home.basis
		if drift > 0.0:
			var c := p
			p = OutdoorMotion.loop(t, c, drift, 0.22, phase)
			turn = Basis(Vector3.UP, OutdoorPlan.facing(OutdoorMotion.loop(t + 4.0, c, drift, 0.22, phase) - p))
		if _bed == -INF or p.distance_squared_to(_over) > 0.25:
			_over = p
			_bed = life.layout.height(p.x, p.y)
		var afloat := _bed + draft < life.lake_level
		var y := life.lake_level + sin(t * 0.9 + phase) * 0.03 if afloat else _bed + draft
		if afloat:
			turn *= Basis(Vector3.RIGHT, sin(t * 0.7 + phase) * 0.022) * Basis(Vector3.BACK, sin(t * 1.1 + phase * 2.0) * 0.035)
		node.transform = Transform3D(turn, Vector3(p.x, y, p.y))


## Entenfamilie: eine führt, die anderen paddeln hinterher.
class Ducks extends Part:
	const GAP := 1.15
	const SPEED := 0.55

	var nodes: Array[Node3D] = []
	var center: Vector2
	var radius := 9.0
	var _sizes: Array[float] = []

	func _init(ducks: Array[Node3D], around: Vector2, loop_radius: float) -> void:
		nodes = ducks
		for d in ducks:
			_sizes.append(d.scale.x)
		center = around
		radius = loop_radius

	func step(life: OutdoorLife, _delta: float) -> void:
		for i in nodes.size():
			var t := life.time - i * GAP / SPEED
			var p := OutdoorMotion.loop(t, center, radius, SPEED)
			var q := OutdoorMotion.loop(t + 0.6, center, radius, SPEED)
			var wag := sin(life.time * 5.0 + i * 1.3) * 0.05
			# Ab und zu gründelt eine: Kopf unter Wasser, Bürzel hoch
			var dip := smoothstep(0.93, 0.97, sin(life.time * 0.35 + i * 2.1)) if i > 0 else 0.0
			var turn := Basis(Vector3.UP, OutdoorPlan.facing(q - p) + wag) * Basis(Vector3.RIGHT, -1.25 * dip)
			nodes[i].transform = Transform3D(turn.scaled_local(Vector3.ONE * _sizes[i]),
					Vector3(p.x, life.lake_level + sin(life.time * 1.6 + i) * 0.018 - (0.055 + dip * 0.06) * _sizes[i], p.y))


# --- Tiere ------------------------------------------------------------------------------

class Deer extends Part:
	var herd: OutdoorMotion.Herd
	var nodes: Array[Node3D] = []
	var _turn: Array[float] = []
	var _down: Array[float] = []
	var _stride := 0.0
	var _joints: Array[Array] = []       ## je Tier: Kopf, Vorderläufe, Hinterläufe
	var _feet: Array[Vector3] = []       ## je Tier: letzter Stand; die Bodenhöhe ist teuer

	func _init(animals: Array[Node3D], start: Vector2, away: Array[Vector2]) -> void:
		nodes = animals
		herd = OutdoorMotion.Herd.new(start, away)
		for i in animals.size():
			_joints.append(["*_head", "*_front", "*_rear"].map(func(part: String) -> Node: return animals[i].find_child(part, true, false)))
			_turn.append(i * 2.2)
			_down.append(1.0)
			_feet.append(Vector3.INF)

	func step(life: OutdoorLife, delta: float) -> void:
		var danger := life.threat(herd.at)
		herd.step(delta, danger[0], danger[1])
		at = Vector3(herd.at.x, at.y, herd.at.y)
		_stride += delta * herd.moving * (1.7 if herd.state == OutdoorMotion.Herd.RUN else 4.0)
		for i in nodes.size():
			_pose(life, i, delta)

	func _pose(life: OutdoorLife, i: int, delta: float) -> void:
		var spot := herd.at + Vector2.from_angle(i * TAU / nodes.size() + 0.5) * (1.6 + i * 0.7)
		var busy := herd.state != OutdoorMotion.Herd.GRAZE or herd.moving > 0.0
		# Beim Grasen schaut jedes woanders hin und hebt zwischendurch den Kopf
		var goal := OutdoorPlan.facing(herd.heading) if busy else i * 2.2 + sin(life.time * 0.05 + i) * 0.8
		var pause := sin(life.time * 0.31 + i * 2.4) > 0.55
		_turn[i] = lerp_angle(_turn[i], goal, minf(delta * 5.0, 1.0))
		_down[i] = lerpf(_down[i], 0.0 if busy or pause else 1.0, minf(delta * 3.5, 1.0))
		var run := herd.state == OutdoorMotion.Herd.RUN and herd.moving > 0.0
		var phase := _stride + i * 1.1
		var hop := maxf(sin(phase), 0.0) * 0.28 if run else 0.0
		var pitch := cos(phase) * 0.14 if run else -0.07 * _down[i]
		if _feet[i].x != spot.x or _feet[i].z != spot.y:
			_feet[i] = Vector3(spot.x, life.layout.height(spot.x, spot.y), spot.y)
		nodes[i].transform = Transform3D(Basis(Vector3.UP, _turn[i]) * Basis(Vector3.RIGHT, pitch), _feet[i] + Vector3(0, hop, 0))
		var swing := (0.85 if run else 0.35) if herd.moving > 0.0 else 0.0
		var joints := _joints[i]
		(joints[0] as Node3D).rotation.x = -2.15 * _down[i] + (0.12 * sin(phase) if run else 0.0)
		(joints[1] as Node3D).rotation.x = sin(phase) * swing + 0.07 * _down[i]
		(joints[2] as Node3D).rotation.x = -sin(phase + 0.5) * swing + 0.07 * _down[i]


## Geier: schaut sich langsam um; wer nahe kommt, wird gemustert.
class Vulture extends Part:
	var head: Node3D
	var _yaw := 0.0

	func _init(bird: Node3D) -> void:
		head = bird.get_child(0)

	func step(life: OutdoorLife, delta: float) -> void:
		var goal := sin(life.time * 0.23) * 1.1
		var tilt := 0.0
		if life.eye.is_finite() and life.eye.distance_to(head.global_position) < 22.0:
			var way := (head.get_parent() as Node3D).to_local(life.eye) - head.position
			goal = clampf(atan2(-way.x, -way.z), -2.0, 2.0)
			tilt = sin(life.time * 0.9) * 0.16
		_yaw = lerp_angle(_yaw, goal, minf(delta * 2.5, 1.0))
		head.rotation = Vector3(0.0, _yaw, tilt)


# --- Himmel -----------------------------------------------------------------------------

class Kite extends Part:
	var node: Node3D
	var line: Node3D
	var peg: Vector3
	var wind: Vector2
	var phase := 0.0

	func _init(what: Node3D, string: Node3D, stake: Vector3, toward: Vector2, offset: float) -> void:
		node = what
		line = string
		peg = stake
		wind = toward
		phase = offset

	func step(life: OutdoorLife, _delta: float) -> void:
		var p := peg + OutdoorMotion.kite(life.time, wind, phase)
		var lean := Basis(Vector3.BACK, cos(life.time * 0.43 + phase) * 0.35)
		node.transform = Transform3D(Basis.looking_at(peg - p) * lean, p)
		line.transform = Transform3D(Basis.looking_at(p - peg) * Basis.from_scale(Vector3(1, 1, peg.distance_to(p))), (p + peg) * 0.5)


class Balloon extends Part:
	var node: Node3D
	var flame: Node3D
	var center: Vector2
	var height := 80.0
	var _glow := 0.0
	var _skin: Array[StandardMaterial3D] = []

	func _init(what: Node3D, around: Vector2, above: float, skin: Array[StandardMaterial3D]) -> void:
		node = what
		flame = what.get_child(0)
		center = around
		height = above
		_skin = skin

	func step(life: OutdoorLife, delta: float) -> void:
		node.transform = OutdoorMotion.balloon(life.time, center, height)
		var on := OutdoorMotion.burner(life.time)
		flame.visible = on
		flame.scale.y = 1.0 + sin(life.time * 31.0) * 0.15
		# Abends leuchtet die Hülle von innen, wenn der Brenner faucht
		_glow = lerpf(_glow, OutdoorMotion.dark(life.hours) * (0.55 if on else 0.05), minf(delta * 3.0, 1.0))
		for m in _skin:
			m.emission_energy_multiplier = _glow


# --- Feuer und Lichter ------------------------------------------------------------------

## Lagerfeuer: Glut und Flamme nur am Abend und in der Nacht.
class Fire extends Part:
	var embers: Node3D
	var flame: Node3D
	var light: OmniLight3D

	func _init(glow: Node3D, fire: Node3D, lamp: OmniLight3D) -> void:
		embers = glow
		flame = fire
		light = lamp

	func step(life: OutdoorLife, _delta: float) -> void:
		var dark := OutdoorMotion.dark(life.hours)
		var t := life.time
		embers.visible = dark > 0.02
		flame.visible = dark > 0.3
		light.visible = dark > 0.02
		var flicker := 0.85 + 0.10 * sin(t * 9.0) + 0.07 * sin(t * 23.0 + 1.0)
		light.light_energy = 2.2 * dark * flicker
		flame.scale = Vector3(1.0 + 0.06 * sin(t * 7.0), dark * (0.9 + 0.16 * sin(t * 11.0) + 0.08 * sin(t * 19.0)) + 0.01, 1.0 + 0.06 * cos(t * 6.0))
		flame.rotation.y = sin(t * 2.3) * 0.25


## UFO: zwei Lampengruppen im Wechsel, nachts ein schwacher grüner Schein.
class Saucer extends Part:
	var groups: Array[Node3D] = []
	var light: OmniLight3D

	func _init(a: Node3D, b: Node3D, lamp: OmniLight3D) -> void:
		groups = [a, b]
		light = lamp

	func step(life: OutdoorLife, _delta: float) -> void:
		var first := fposmod(life.time, 1.4) < 0.7
		groups[0].visible = first
		groups[1].visible = not first
		var dark := OutdoorMotion.dark(life.hours)
		light.visible = dark > 0.05
		light.light_energy = 1.4 * dark * (1.0 if first else 0.65)
