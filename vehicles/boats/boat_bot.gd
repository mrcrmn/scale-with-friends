class_name BoatBot
extends RefCounted
## Steuert ein fahrbares Boot eine Strecke entlang (Vorführung, Prüfungen). Schaut je nach Tempo voraus, nimmt
## vor engen Bögen Gas weg und hält gegen die Drift. Ohne Nodes, gibt nur Gas und Ruder zurück.

const NEAR := 5.0                ## m: Wegpunkt erreicht

## Eine Runde: aus der Marina hinaus auf den See, einmal herum und zurück.
const LAKE_LAP: Array[Vector2] = [Vector2(640, 588), Vector2(604, 560), Vector2(578, 520), Vector2(632, 470), Vector2(640, 400), Vector2(590, 345),
	Vector2(510, 340), Vector2(450, 390), Vector2(462, 455), Vector2(530, 490), Vector2(572, 525), Vector2(606, 566)]

var path: Array[Vector2]
var at := 0
var laps := 0
var loop := true
var gas := 1.0


func _init(points: Array[Vector2], throttle := 1.0, again := true) -> void:
	path = points
	gas = throttle
	loop = again


func done() -> bool:
	return not loop and laps > 0


## xf: Lage des Boots, vel: Geschwindigkeit (m/s), turn_r: kleinster Bogen bei diesem Tempo (m).
func drive(xf: Transform3D, vel: Vector3, turn_r := 9.0) -> Dictionary:
	if done():
		return {"gas": 0.0, "helm": 0.0}
	var p := Vector2(xf.origin.x, xf.origin.z)
	var pace := Vector2(vel.x, vel.z).length()
	var to := path[at] - p
	if to.length() < NEAR + pace * 0.9:
		at += 1
		if at >= path.size():
			at = 0
			laps += 1
		if done():
			return {"gas": 0.0, "helm": 0.0}
		to = path[at] - p
	var fwd := Vector2(-xf.basis.z.x, -xf.basis.z.z).normalized()
	# Kurs über Grund zählt mehr als der Bug: So hält es gegen Wind und Strömung
	var way := Vector2(vel.x, vel.z).normalized() if pace > 2.5 and Vector2(vel.x, vel.z).dot(fwd) > 0.0 else fwd
	var off := fwd.lerp(way, 0.5).normalized().angle_to(to.normalized())      # + = Ziel rechts (z zeigt nach unten)
	var helm := clampf(-off * 1.9, -1.0, 1.0)
	var slow := 1.0 if to.length() > turn_r * 2.5 else 1.0 - 0.55 * smoothstep(0.5, 1.6, absf(off))
	return {"gas": gas * slow, "helm": helm}
