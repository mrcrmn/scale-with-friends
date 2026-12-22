class_name DartLane
extends RefCounted
## Die Wurfbahn als Geometrie: wo man stehen muss, wie der Pfeil fliegt und wer ihm im Weg ist.
## Koordinaten der Scheibe: Mitte auf (0, 0, 0), Vorderseite nach +Z, der Werfer steht bei +Z.

const LINE := 2.55                 ## m von der Scheibe bis zur Wurflinie
const DEEP := 1.9                  ## so weit dahinter darf man noch werfen
const SIDE := 1.15                 ## … und so weit daneben
const SLACK := 0.35                ## Zugabe bei der Prüfung auf dem Host (Netzverzug)
const FLIGHT := 0.34               ## s Flug
const ARC := 0.10                  ## m Bogen in der Mitte des Flugs


## Steht jemand hier richtig zum Werfen? at sind die Füße in den Koordinaten der Scheibe.
static func behind_line(at: Vector3, slack := 0.0) -> bool:
	return at.z > LINE - 0.08 - slack and at.z < LINE + DEEP + slack and absf(at.x) < SIDE + slack


## Zu weit vorn (für den Hinweis), aber noch vor der Scheibe.
static func too_close(at: Vector3) -> bool:
	return at.z > 0.0 and at.z <= LINE - 0.08 and absf(at.x) < SIDE


## Lage des Pfeils nach t (0..1) auf dem Weg von from nach to; die Spitze zeigt nach −Z.
static func flight(from: Vector3, to: Vector3, t: float) -> Transform3D:
	var at := from.lerp(to, t) + Vector3.UP * ARC * 4.0 * t * (1.0 - t)
	var way := (to - from) + Vector3.UP * ARC * 4.0 * (1.0 - 2.0 * t)
	if way.length_squared() < 0.0001:
		way = Vector3.FORWARD
	return Transform3D(Basis.looking_at(way.normalized(), Vector3.UP if absf(way.normalized().y) < 0.98 else Vector3.RIGHT), at)


## Wo der Strahl von der Kamera die Scheibenebene trifft, als Punkt der Scheibe; INF = gar nicht.
static func on_board(from: Vector3, dir: Vector3) -> Vector2:
	if dir.z > -0.05 or from.z <= 0.0:
		return Vector2.INF
	var hit := from - dir * (from.z / dir.z)
	return Vector2(hit.x, hit.y)


## Trifft der Flug einen Blob? feet = Füße, dazu Radius und Höhe des Körpers.
## Gibt die Stelle auf dem Weg zurück (0..1) oder −1.
static func crosses(from: Vector3, to: Vector3, feet: Vector3, radius: float, height: float) -> float:
	var way := Vector2(to.x - from.x, to.z - from.z)
	var rel := Vector2(from.x - feet.x, from.z - feet.z)
	var a := way.length_squared()
	if a < 0.0001:
		return -1.0
	var b := rel.dot(way)
	var c := rel.length_squared() - radius * radius
	var root := b * b - a * c
	if root < 0.0:
		return -1.0
	var t := (-b - sqrt(root)) / a
	if t <= 0.0 or t >= 1.0:
		return -1.0
	var y := flight(from, to, t).origin.y - feet.y
	return t if y > 0.0 and y < height else -1.0
