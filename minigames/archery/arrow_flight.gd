class_name ArrowFlight
extends RefCounted
## Flugbahn eines Saugnapfpfeils als geschlossene Formel: Anfangstempo, Schwerkraft und ein seitlicher
## Schub durch den Wind beim Loslassen. Kein Aufsummieren, deshalb kommt auf jedem Rechner dieselbe
## Bahn heraus und der Host kann einen Treffer nachrechnen. Alles in den Koordinaten des Schießstands
## (Schütze bei 0, geschossen wird nach −Z).

const GRAVITY := 9.8
const FAST := 42.0             ## m/s voll gespannt
const SLOW := 13.0             ## m/s, wenn die Sehne kaum gezogen ist
const MIN_DRAW := 0.22         ## weniger Zug lässt den Pfeil nicht los
const WIND_PUSH := 0.55        ## m/s² Schub je m/s Wind
const MAX_TIME := 4.0          ## s; danach ist der Pfeil weg
const NEVER := INF


static func speed(draw: float) -> float:
	return lerpf(SLOW, FAST, clampf(draw, 0.0, 1.0))


## Beschleunigung während des ganzen Flugs. wind: x quer (+ nach rechts), y = entlang der Bahn (+ zum Schützen).
static func pull(wind: Vector2) -> Vector3:
	return Vector3(wind.x * WIND_PUSH, -GRAVITY, wind.y * WIND_PUSH)


static func at(shot: Dictionary, t: float) -> Vector3:
	return shot.from + shot.dir * speed(shot.draw) * t + pull(shot.wind) * (0.5 * t * t)


static func velocity(shot: Dictionary, t: float) -> Vector3:
	return shot.dir * speed(shot.draw) + pull(shot.wind) * t


## Zeit, zu der der Pfeil von vorn durch die Ebene (Punkt, Normale zum Schützen) fliegt. NEVER = gar nicht.
static func crossing(shot: Dictionary, point: Vector3, normal: Vector3) -> float:
	var c := normal.dot(shot.from - point)
	var b := normal.dot(shot.dir) * speed(shot.draw)
	var a := 0.5 * normal.dot(pull(shot.wind))
	if c <= 0.0:
		return NEVER               # steht schon dahinter
	var t := NEVER
	if absf(a) < 1e-6:
		t = -c / b if b < 0.0 else NEVER
	else:
		var d := b * b - 4.0 * a * c
		if d < 0.0:
			return NEVER
		var root := sqrt(d)
		for s: float in [(-b - root) / (2.0 * a), (-b + root) / (2.0 * a)]:
			if s > 0.0 and s < t:
				t = s
	return t if t <= MAX_TIME else NEVER


## Winkel unter der Ziellinie, den ein voll gespannter Pfeil auf diese Entfernung fällt (Marken im Visier).
static func drop_angle(distance: float, draw := 1.0) -> float:
	var v := speed(draw)
	return 0.5 * asin(clampf(GRAVITY * distance / (v * v), 0.0, 1.0))
