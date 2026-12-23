class_name VanDodge
extends RefCounted
## Wer dem Van im Weg steht, springt beiseite und kommt zurück, wenn die Luft rein ist. Ohne Nodes und nur
## Optik: Jeder Rechner rechnet für sich, verletzt wird niemand.

enum Phase { HOME, LEAP, ASIDE, BACK }

const SOON := 0.75               ## s: so früh merkt er, dass der Van kommt
const LOOKS := 8                 ## so oft schaut er in dieser Zeit voraus
const ROOM := 0.55               ## m: so nah lässt er den Van an sich heran
const SPARE := 0.45              ## m: so viel weiter springt er
const CRAWL := 0.8               ## m/s: darunter zählt nur, wo der Van steht
const LEAP_S := 0.4
const BACK_S := 0.9
const HIGH := 0.8                ## m Sprunghöhe
const CALM_S := 1.8              ## s Ruhe, bevor er zurückgeht
const HALF := Vector2(VanBody.WIDTH, VanBody.LENGTH) * 0.5

var phase := Phase.HOME
var home := Vector3.ZERO
var at := Vector3.ZERO           ## Füße, samt Höhe im Sprung
var _from := Vector3.ZERO
var _to := Vector3.ZERO
var _t := 0.0


func _init(place: Vector3) -> void:
	home = place
	at = place


func is_home() -> bool:
	return phase == Phase.HOME


## van: Lage des Vans, v: seine Geschwindigkeit. Gibt true zurück, wenn er gerade losspringt.
func step(dt: float, van: Transform3D, v: Vector3) -> bool:
	_t += dt
	match phase:
		Phase.HOME:
			if in_the_way(home, van, v):
				return _leap(home, van, v)
		Phase.LEAP:
			_fly(LEAP_S, 1)
			if _t >= LEAP_S:
				_next(Phase.ASIDE)
		Phase.ASIDE:
			if in_the_way(at, van, v):
				return _leap(at, van, v)
			if in_the_way(home, van, v):
				_t = 0.0
			elif _t > CALM_S:
				_from = at
				_to = home
				_next(Phase.BACK)
		Phase.BACK:
			if in_the_way(_to, van, v) or in_the_way(Vector3(at.x, home.y, at.z), van, v):
				return _leap(Vector3(at.x, home.y, at.z), van, v)
			_fly(BACK_S, 2)
			if _t >= BACK_S:
				_next(Phase.HOME)
	return false


func _next(to: Phase) -> void:
	phase = to
	_t = 0.0


func _leap(from: Vector3, van: Transform3D, v: Vector3) -> bool:
	_from = from
	_to = aside(from, van, v)
	_next(Phase.LEAP)
	return true


func _fly(time: float, hops: int) -> void:
	var k := minf(_t / time, 1.0)
	at = _from.lerp(_to, k)
	at.y += absf(sin(k * PI * hops)) * HIGH / hops if k < 1.0 else 0.0


## Steht der Van gleich auf dieser Stelle (oder schon jetzt)?
static func in_the_way(p: Vector3, van: Transform3D, v: Vector3) -> bool:
	var back := van.affine_inverse()
	var here := back * p
	var go := back.basis * v
	for i in LOOKS + 1:
		var t := SOON * i / LOOKS
		if absf(here.x - go.x * t) < HALF.x + ROOM and absf(here.z - go.z * t) < HALF.y + ROOM:
			return true
	return false


## Nächste Stelle neben der Spur des Vans, auf der Seite, auf der man schon steht.
static func aside(p: Vector3, van: Transform3D, v: Vector3) -> Vector3:
	var way := Vector2(v.x, v.z)
	if way.length() < CRAWL:
		way = Vector2(-van.basis.z.x, -van.basis.z.z)
	way = way.normalized()
	var side := way.orthogonal()
	var off := Vector2(p.x - van.origin.x, p.z - van.origin.z).dot(side)
	if off < 0.0:
		side = -side
		off = -off
	var wide := absf(Vector2(van.basis.x.x, van.basis.x.z).dot(side)) * HALF.x + absf(Vector2(van.basis.z.x, van.basis.z.z).dot(side)) * HALF.y
	var need := maxf(wide + ROOM + SPARE - off, 0.0)
	return p + Vector3(side.x, 0.0, side.y) * need
