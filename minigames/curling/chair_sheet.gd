class_name ChairSheet
extends RefCounted
## Bürostühle auf der Bahn „Rolling Release“, ohne Nodes. Bahnkoordinaten: x quer (rechts positiv),
## y nach vorn; der Stuhl wird bei y = 0 losgelassen, die Ringe liegen um HOUSE. Fester Zeitschritt,
## damit jeder Rechner aus denselben Zahlen dasselbe rechnet; gültig ist am Ende der Stand des Hosts.
##
## Jeder Stuhl hat eine klemmende Rolle und zieht zu einer Seite (pull), je langsamer er wird, desto
## mehr fällt das auf. Wischen (sweep 0..1) lässt den geschobenen Stuhl weiter und gerader rollen.

const DT := 1.0 / 60.0
const HALF := 1.5                 ## halbe Breite der Bahn
const R := 0.29                   ## Radius des Fußkreuzes
const HOG := 6.4                  ## bis hierher muss ein Stuhl kommen
const HOUSE := Vector2(0.0, 13.0)
const END := 15.3                 ## dahinter geht es in den Container
const RINGS: Array[Vector2] = [Vector2(0.38, 5), Vector2(0.84, 3), Vector2(1.32, 1)]     ## Radius, Punkte
const ROLL := 0.56                ## Rollreibung in m/s²
const CURL := 0.055               ## seitlicher Zug in m/s² bei pull = 1
const SWEEP_ROLL := 0.36          ## so viel weniger Reibung bei vollem Wischen
const SWEEP_CURL := 0.75          ## … und so viel weniger Zug
const BOUNCE := 0.84              ## Stuhl gegen Stuhl
const RAIL := 0.5                 ## Stuhl gegen Bande
const SPEED := Vector2(2.0, 5.0)  ## Tempo bei Stärke 0 und 1
const SHIFT := 0.95               ## so weit neben der Mitte darf man ansetzen
const ANGLE := 0.15               ## so schräg darf man schieben (rad)
const HEAVY := 1.7                ## Masse des Chefsessels
const MAX_STEPS := 1500           ## 25 s, dann steht alles
const LEGACY := 2                 ## Seite der Altstühle, die im Koop im Weg stehen

const SHORT := &"short"           ## vor der Linie liegen geblieben
const PAST := &"past"             ## hinten hinausgerollt


class Chair:
	var side := 0
	var p := Vector2.ZERO
	var v := Vector2.ZERO
	var mass := 1.0
	var turn := 0.0               ## Drehung des Sitzes (rad)
	var spin := 0.0
	var out := &""                ## leer = steht auf der Bahn

	func on() -> bool:
		return out == &""


var chairs: Array[Chair] = []
var steps := 0                    ## Schritte seit dem letzten Schubs
var live := -1                    ## Index des geschobenen Stuhls
var pull := 0.0                   ## wohin er zieht, −1..1
var hits: Array[Dictionary] = []  ## {"kind": &"chair"/&"rail"/&"past", "at", "speed"}; wer sie hört, leert sie
var _rest := 0.0                  ## Zeit, die noch keinen ganzen Schritt ergibt


static func speed_of(power: float) -> float:
	return lerpf(SPEED.x, SPEED.y, clampf(power, 0.0, 1.0))


## Stärke, mit der ein Stuhl ohne Wischen genau so weit rollt.
static func power_for(far: float) -> float:
	return clampf(inverse_lerp(SPEED.x, SPEED.y, sqrt(2.0 * ROLL * maxf(far, 0.0))), 0.0, 1.0)


## Punkte für diese Stelle (Mitte des Stuhls zählt).
static func points_at(p: Vector2) -> int:
	var d := p.distance_to(HOUSE)
	for r in RINGS:
		if d <= r.x:
			return int(r.y)
	return 0


func clear() -> void:
	chairs.clear()
	live = -1
	steps = 0
	hits.clear()


func put(side: int, at: Vector2, turned := 0.0, mass := 1.0) -> Chair:
	var c := Chair.new()
	c.side = side
	c.p = at
	c.turn = turned
	c.mass = mass
	chairs.append(c)
	return c


## Neuer Stuhl rollt los: x0 = seitlicher Ansatz, angle = Richtung (0 geradeaus, positiv nach rechts).
func push(side: int, x0: float, angle: float, power: float, drift: float, heavy := false) -> Chair:
	var c := put(side, Vector2(clampf(x0, -SHIFT, SHIFT), 0.0), 0.0, HEAVY if heavy else 1.0)
	c.v = Vector2(0.0, speed_of(power)).rotated(-clampf(angle, -ANGLE, ANGLE))
	c.spin = clampf(drift, -1.0, 1.0) * 0.7
	live = chairs.size() - 1
	pull = clampf(drift, -1.0, 1.0)
	steps = 0
	_rest = 0.0
	return c


func moving() -> bool:
	if steps >= MAX_STEPS:
		return false
	for c in chairs:
		if c.on() and c.v != Vector2.ZERO:
			return true
	return false


func live_chair() -> Chair:
	return chairs[live] if live >= 0 and live < chairs.size() else null


## Ein fester Schritt.
func step(sweep := 0.0) -> void:
	steps += 1
	for i in chairs.size():
		var c := chairs[i]
		if not c.on():
			continue
		c.turn = wrapf(c.turn + c.spin * DT, -PI, PI)
		c.spin = move_toward(c.spin, 0.0, (0.25 + absf(c.spin) * 0.5) * DT)
		var speed := c.v.length()
		if speed <= 0.0:
			continue
		var way := c.v / speed
		var drag := ROLL
		if i == live:
			drag *= 1.0 - SWEEP_ROLL * sweep
			c.v += Vector2(way.y, -way.x) * pull * CURL * (1.0 - SWEEP_CURL * sweep) * DT
		c.v = c.v.limit_length(maxf(speed - drag * DT, 0.0))
		c.p += c.v * DT
		_edges(c)
	for i in chairs.size():
		for k in range(i + 1, chairs.size()):
			_meet(chairs[i], chairs[k])
	if not moving():
		_settle()


func _edges(c: Chair) -> void:
	var room := HALF - R
	if absf(c.p.x) > room:
		var hard := absf(c.v.x)
		c.p.x = signf(c.p.x) * room
		c.v.x *= -RAIL
		c.spin += c.v.y * 0.35 * signf(c.p.x)
		if hard > 0.05:
			hits.append({"kind": &"rail", "at": c.p, "speed": hard})
	if c.p.y > END:
		c.out = PAST
		hits.append({"kind": &"past", "at": c.p, "speed": c.v.length()})
		c.v = Vector2.ZERO


func _meet(a: Chair, b: Chair) -> void:
	if not a.on() or not b.on() or (a.v == Vector2.ZERO and b.v == Vector2.ZERO):
		return
	var gap := b.p - a.p
	var d := gap.length()
	if d >= R * 2.0:
		return
	var n := gap / d if d > 0.0001 else Vector2.DOWN
	var sum := a.mass + b.mass
	var deep := R * 2.0 - d
	a.p -= n * deep * b.mass / sum
	b.p += n * deep * a.mass / sum
	var closing := (a.v - b.v).dot(n)
	if closing <= 0.0:
		return
	var j := (1.0 + BOUNCE) * closing * a.mass * b.mass / sum
	a.v -= n * j / a.mass
	b.v += n * j / b.mass
	# Wer streift, dreht sich: Sitze sind drehbar gelagert
	var graze := (a.v - b.v).cross(n)
	a.spin += graze * 1.6 + closing * 0.4
	b.spin += graze * 1.6 - closing * 0.9
	hits.append({"kind": &"chair", "at": a.p + n * R, "speed": closing})


## Alles steht: Wer nicht über die Linie kam, wird weggeräumt.
func _settle() -> void:
	for c in chairs:
		c.v = Vector2.ZERO
	var c := live_chair()
	if c and c.on() and c.p.y < HOG:
		c.out = SHORT


## Zeit vergehen lassen, höchstens bis Schritt limit (Gäste rechnen nur, was der Host bestätigt hat).
## sweep: Callable(schritt) -> float.
func advance(delta: float, sweep: Callable, limit := MAX_STEPS) -> void:
	_rest += delta
	while _rest >= DT and moving() and steps < limit:
		_rest -= DT
		step(sweep.call(steps))
	_rest = minf(_rest, DT)


## Bis zum Ende rechnen (Bots, Tests), sweep bleibt gleich.
func settle(sweep := 0.0, most := MAX_STEPS) -> bool:
	while moving() and most > 0:
		step(sweep)
		most -= 1
	return not moving()


## Punkte einer Seite.
func points(side: int) -> int:
	var sum := 0
	for c in chairs:
		if c.on() and c.side == side:
			sum += points_at(c.p)
	return sum


## So viele Altstühle sind von der Bahn geflogen.
func retired() -> int:
	return chairs.filter(func(c: Chair) -> bool: return c.side == LEGACY and not c.on()).size()


func copy() -> ChairSheet:
	var s := ChairSheet.new()
	s.apply_dict(to_dict())
	return s


## Größter Abstand zweier Stände (m), für Prüfungen.
func distance_to(d: Dictionary) -> float:
	var other := ChairSheet.new()
	if not other.apply_dict(d) or other.chairs.size() != chairs.size():
		return INF
	var worst := 0.0
	for i in chairs.size():
		if chairs[i].on() != other.chairs[i].on():
			return INF
		worst = maxf(worst, chairs[i].p.distance_to(other.chairs[i].p))
	return worst


## Ruhender Stand als flache Liste: Seite, x, y, Drehung, Masse, draußen. Kein laufender Schubs.
func to_dict() -> Dictionary:
	var list := []
	for c in chairs:
		list.append([c.side, c.p.x, c.p.y, c.turn, c.mass, c.out])
	return {"chairs": list}


func apply_dict(d: Variant) -> bool:
	if not (d is Dictionary) or not (d.get("chairs") is Array):
		return false
	clear()
	for raw: Variant in d.chairs:
		if not (raw is Array) or (raw as Array).size() < 6:
			return false
		var c := put(int(raw[0]), Vector2(float(raw[1]), float(raw[2])), float(raw[3]), maxf(float(raw[4]), 0.1))
		c.out = StringName(raw[5])
	return true
