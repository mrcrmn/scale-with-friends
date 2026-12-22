class_name Flock
extends RefCounted
## Taubenschwarm ohne Nodes: Die Tauben picken, fliegen auf, wenn jemand näher als SCARE kommt,
## kreisen über dem Platz und landen wieder, sobald die Luft rein ist. Rein optisch, jeder
## Rechner rechnet für sich; der Seed legt nur fest, wer wo sitzt.

const SCARE := 3.4               ## so nah darf ein Blob heran (m)
const SCARE_FAST := 9.0          ## der Van ist lauter
const CALM := 6.5                ## erst wieder landen, wenn alle so weit weg sind
const RISE_S := 1.7
const LAND_S := 2.6
const MIN_AIR_S := 6.0
const ORBIT := 7.5               ## Radius der Runde
const HEIGHT := 6.0

## Je Taube: home, yaw (am Boden), air (0 Boden … 1 oben), delay, angle, pace, lift, pos, dir, peck
var birds: Array[Dictionary] = []
var center := Vector3.ZERO
var up := false                  ## soll der Schwarm in der Luft sein?
var time := 0.0
var _air_time := 0.0


func _init(at: Vector3, radius: float, count: int, seed_value: int, ground := Callable()) -> void:
	center = at
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	for i in count:
		# Goldener Winkel: verteilt, aber nicht im Raster
		var r := radius * sqrt((i + 0.6) / count)
		var a := i * 2.39996 + rng.randf_range(-0.35, 0.35)
		var home := at + Vector3(cos(a) * r, 0, sin(a) * r)
		if ground.is_valid():
			home.y = ground.call(home.x, home.z)
		birds.append({
			"home": home, "yaw": rng.randf() * TAU, "air": 0.0, "delay": rng.randf_range(0.0, 0.45), "wait": 0.0,
			"angle": rng.randf() * TAU, "pace": rng.randf_range(0.85, 1.15), "lift": rng.randf_range(0.75, 1.25),
			"pos": home, "dir": Vector3.FORWARD, "seed": rng.randf() * 10.0,
		})


## threats: [{"pos": Vector3, "loud": bool}]
func step(delta: float, threats: Array[Dictionary]) -> void:
	time += delta
	var near := INF
	for t in threats:
		var d := center.distance_to(t.pos)
		for b in birds:
			d = minf(d, (b.home as Vector3).distance_to(t.pos))
		near = minf(near, d * (SCARE / SCARE_FAST if t.loud else 1.0))
	if not up and near < SCARE:
		up = true
		_air_time = 0.0
		for b in birds:
			b.wait = b.delay
	elif up:
		_air_time += delta
		if _air_time > MIN_AIR_S and near > CALM:
			up = false
			for b in birds:
				b.wait = float(b.delay) * 2.0
	for b in birds:
		_fly(b, delta)


func _fly(b: Dictionary, delta: float) -> void:
	b.wait = maxf(0.0, float(b.wait) - delta)
	if float(b.wait) <= 0.0:
		b.air = move_toward(b.air, 1.0 if up else 0.0, delta / (RISE_S if up else LAND_S))
	if float(b.air) <= 0.0:
		b.pos = b.home
		return
	b.angle = float(b.angle) + delta * 0.85 * float(b.pace)
	var a: float = b.angle
	var loop := center + Vector3(cos(a) * ORBIT * float(b.lift), HEIGHT * float(b.lift) + sin(time * 0.9 + float(b.seed)) * 0.7, sin(a) * ORBIT * float(b.lift))
	var k: float = smoothstep(0.0, 1.0, b.air)
	var next := (b.home as Vector3).lerp(loop, k)
	next.y = lerpf((b.home as Vector3).y, loop.y, sqrt(k) if up else k)       # beim Start steil hinauf
	var move: Vector3 = next - Vector3(b.pos)
	if move.length() > 0.0005:
		b.dir = (b.dir as Vector3).slerp(move.normalized(), minf(1.0, delta * 8.0)).normalized() if (b.dir as Vector3).dot(move) > -0.95 * move.length() else move.normalized()
	b.pos = next


func grounded(b: Dictionary) -> bool:
	return float(b.air) <= 0.0


## Lage einer Taube. Am Boden pickt sie ab und zu und dreht sich, in der Luft schaut sie nach vorn.
func pose(b: Dictionary) -> Transform3D:
	if grounded(b):
		var t := time * 0.5 + float(b.seed)
		var peck := maxf(0.0, sin(t * 7.0)) * float(fposmod(t, 3.0) < 1.35) * 0.75
		var yaw: float = float(b.yaw) + sin(floorf(t * 0.35) * 2.4 + float(b.seed)) * 0.9
		return Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, -peck), b.home)
	var flat := Vector3(b.dir.x, clampf(b.dir.y, -0.5, 0.6), b.dir.z)
	if Vector2(flat.x, flat.z).length() < 0.05:
		flat = Vector3(0.05, flat.y, 0.05)
	return Transform3D(Basis.looking_at(flat.normalized(), Vector3.UP), b.pos)


## Flügelschlag (rad): kräftig beim Steigen, oben auch einmal gleiten.
func flap(b: Dictionary) -> float:
	var hard := 1.0 - 0.45 * float(b.air) if up else 0.7
	var glide := smoothstep(0.55, 0.8, sin(time * 0.8 + float(b.seed) * 3.0)) * float(b.air) if up else 0.0
	return lerpf(sin(time * 21.0 * float(b.pace) + float(b.seed) * 5.0) * 1.05 * hard + 0.15, 0.22, glide)


func any_in_air() -> bool:
	for b in birds:
		if not grounded(b):
			return true
	return false
