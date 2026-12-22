class_name CableRules
extends RefCounted
## Regeln rund ums Stromkabel, ohne Szene: wie es den Träger bremst, wann der Stecker
## aus der Hand oder aus der Dose rutscht, welche Dose frei ist und wer stolpert.

## Länge des Rack-Kabels (m)
const LENGTH := 6.8
## So weit darf das Kabel den Stecker aus der Hand ziehen, dann geht es nicht weiter (m)
const SLACK := 0.3
## Unter diesem Zug ist eine Lücke nur Nachschwingen (N)
const TAUT := 25.0
## Eingesteckt hält die Dose diesen Zug aus (N), aber nur kurz
const SOCKET_HOLD := 95.0
const SOCKET_TIME := 0.12
## Stolpern: nur im Laufschritt, und nur über ein Kabel, das in Schienbeinhöhe hängt
const TRIP_SPEED := 5.2
const TRIP_LOW := 0.06
const TRIP_HIGH := 0.45
const TRIP_REACH := 0.22
const TRIP_PAUSE := 6.0


## Wie fest jemand den Stecker noch hält. Gehen am straffen Kabel hält man eine Weile
## aus, wer rennt oder ruckt, verliert ihn sofort.
class Grip extends RefCounted:
	var worry := 0.0

	## Gibt true zurück, wenn der Stecker aus der Hand rutscht
	func pull(gap: float, strain: float, speed: float, delta: float) -> bool:
		if strain < TAUT or gap < SLACK * 0.5:
			worry = maxf(0.0, worry - delta * 1.5)
			return false
		var hard := clampf(gap / SLACK, 0.0, 1.5)
		worry += delta * hard * hard * (5.0 if speed > TRIP_SPEED else 0.75)
		return worry >= 1.0


## Tempo des Trägers: Vom Kabelende weg wird er langsamer, bis es nicht mehr geht.
## `to_end` zeigt von der Hand zum Kabelende.
static func brake(v: Vector3, to_end: Vector3, strain: float) -> Vector3:
	var flat := Vector3(to_end.x, 0, to_end.z)
	var gap := to_end.length()
	if strain < TAUT or gap < 0.02 or flat.length() < 0.01:
		return v
	var back := flat.normalized()
	var away := -v.dot(back)
	if away <= 0.0:
		return v
	return v + back * away * clampf(gap / SLACK, 0.0, 1.0)


## Freie Dose, die der gewünschten am nächsten liegt; -1, wenn alle belegt sind
static func free_socket(taken: Array[int], wanted: int, count := 4) -> int:
	var best := -1
	for i in count:
		if not taken.has(i) and (best < 0 or absi(i - wanted) < absi(best - wanted)):
			best = i
	return best


## Über welches Stück jemand gerade stolpert, sonst -1. `skip_end` lässt so viele
## Stücke am freien Ende aus: Wer den Stecker trägt, fällt nicht über die eigene Hand.
static func trips(points: PackedVector3Array, feet: Vector3, v: Vector3, skip_end := 0) -> int:
	var flat := Vector2(v.x, v.z)
	if flat.length() < TRIP_SPEED:
		return -1
	var at := Vector2(feet.x, feet.z)
	for i in points.size() - 1 - skip_end:
		var a := Vector2(points[i].x, points[i].z)
		var b := Vector2(points[i + 1].x, points[i + 1].z)
		if a.distance_squared_to(at) > 0.36:
			continue
		var near := Geometry2D.get_closest_point_to_segment(at, a, b)
		if near.distance_to(at) > TRIP_REACH:
			continue
		var t := a.distance_to(near) / maxf(a.distance_to(b), 1e-5)
		var lift := lerpf(points[i].y, points[i + 1].y, t) - feet.y
		if lift < TRIP_LOW or lift > TRIP_HIGH:
			continue
		# Längs des Kabels läuft man daran entlang, nicht dagegen
		var along := (b - a).normalized()
		if along == Vector2.ZERO or absf(along.dot(flat.normalized())) < 0.8:
			return i
	return -1


## Aufgerollt auf dem Boden: von `exit` am Gerät zur Rolle um `center`, außen beginnend,
## der Stecker liegt daneben. Alles in einer Ebene, `floor_y` ist die Höhe des Bodens.
static func coil(exit: Vector3, center: Vector3, floor_y: float, length: float, front := Vector3.BACK) -> PackedVector3Array:
	var y := floor_y + CableRope.RADIUS
	var out := PackedVector3Array([exit])
	var from := Vector2(exit.x - center.x, exit.z - center.z)
	var r := 0.24
	var turn := from.angle()
	out.append(Vector3(exit.x, y, exit.z) + Vector3(-from.x, 0, -from.y).normalized() * 0.03)
	var left := length - CableRope.length_of(out) - 0.32
	left -= maxf(0.0, from.length() - r)
	while left > 0.0 and r > 0.05:
		out.append(Vector3(center.x + cos(turn) * r, y, center.z + sin(turn) * r))
		var step := 0.05 / r
		turn += step
		r -= 0.022 * step / TAU
		left -= 0.05
	# Das Ende liegt quer über der Rolle nach vorn, damit man den Stecker sieht
	var last := out[out.size() - 1]
	var over := Vector3.UP * CableRope.RADIUS * 2.0
	out.append(last.lerp(center + front * 0.10 + Vector3.UP * (y - center.y), 0.7) + over)
	out.append(Vector3(center.x, y, center.z) + front * 0.36)
	return out


## Eingesteckt, ohne dass jemand gezogen hat (alter Spielstand, Startoptionen): vom Gerät
## zur Rolle um `center`, dort ganze Runden für die übrige Länge, dann zum Stecker.
## `to_dir` zeigt vom Stecker weg in Richtung seines Kabels.
static func run(exit: Vector3, center: Vector3, floor_y: float, length: float, to: Vector3, to_dir: Vector3) -> PackedVector3Array:
	var y := floor_y + CableRope.RADIUS
	var down := Vector3(exit.x, y, exit.z)
	var lead := Vector3(to.x, y, to.z) + Vector3(to_dir.x, 0, to_dir.z).normalized() * 0.16
	var out := PackedVector3Array([exit, down])
	var start := Vector3(down.x - center.x, 0, down.z - center.z).normalized()
	var r := 0.2
	var rim := Vector3(center.x, y, center.z) + start * r
	var left := length - CableRope.length_of(PackedVector3Array([exit, down, rim, lead, to]))
	var rounds := roundi(left / (TAU * r))
	if rounds >= 1:
		r = left / (rounds * TAU)
		var steps := rounds * 24
		var turn := atan2(start.z, start.x)
		for i in steps + 1:
			var t := float(i) / steps
			# Runden liegen leicht versetzt nebeneinander, im Mittel stimmt der Umfang
			var ring := r + sin(t * TAU * rounds * 0.37) * 0.02
			var w := turn + t * TAU * rounds
			out.append(Vector3(center.x + cos(w) * ring, y, center.z + sin(w) * ring))
	out.append(lead)
	out.append(to)
	return out


## Liegt ein Punkt in einem stehenden Körper mit Füßen bei `feet`? Über dem Knöchel gezählt,
## darunter berührt das Kabel niemanden.
static func near_body(points: PackedVector3Array, feet: Vector3, radius: float, height: float) -> bool:
	for p in points:
		var d := p - feet
		if d.y > CableContacts.ANKLE and d.y < height and d.x * d.x + d.z * d.z < radius * radius:
			return true
	return false


## Punkte fürs Netz und den Spielstand: Millimeter relativ zum Anfang, je Punkt sechs Bytes.
static func pack(points: PackedVector3Array, origin: Vector3) -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(points.size() * 6)
	for i in points.size():
		var p := (points[i] - origin) * 1000.0
		for a in 3:
			out.encode_s16(i * 6 + a * 2, clampi(roundi(p[a]), -32768, 32767))
	return out


## Gegenstück; leer, wenn die Anzahl nicht passt.
static func unpack(data: PackedByteArray, origin: Vector3, count: int) -> PackedVector3Array:
	var out := PackedVector3Array()
	if data.size() != count * 6:
		return out
	out.resize(count)
	for i in count:
		out[i] = origin + Vector3(data.decode_s16(i * 6), data.decode_s16(i * 6 + 2), data.decode_s16(i * 6 + 4)) * 0.001
	return out
