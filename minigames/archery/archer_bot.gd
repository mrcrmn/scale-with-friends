class_name ArcherBot
extends RefCounted
## Zielt für die Prüfung (--archery bot) und die Tests: rechnet aus, wohin man halten muss, damit der
## Pfeil trotz Fall und Wind dort ankommt, wo das Ziel dann steht. skill 1 trifft die Mitte, darunter
## verzieht er.

var skill := 0.85
var rng := RandomNumberGenerator.new()


func _init(can := 0.85, start_seed := 1) -> void:
	skill = can
	rng.seed = start_seed


## Richtung für diesen Punkt (bewegt sich nicht). Koordinaten des Schießstands.
static func aim_at(from: Vector3, point: Vector3, wind: Vector2, draw := 1.0) -> Vector3:
	var t := from.distance_to(point) / ArrowFlight.speed(draw)
	var dir := Vector3.FORWARD
	for i in 12:
		var way := point - from - ArrowFlight.pull(wind) * (0.5 * t * t)
		dir = way.normalized()
		t = way.length() / ArrowFlight.speed(draw)
	return dir


## Richtung auf Ziel i, wenn der Pfeil bei clock losgeht.
static func lead(from: Vector3, i: int, salt: int, clock: float, tempo: float, wind: Vector2, draw := 1.0) -> Vector3:
	var t := from.distance_to(TargetWalk.HOMES[i]) / ArrowFlight.speed(draw)
	var dir := Vector3.FORWARD
	for k in 8:
		var point := TargetWalk.center(i, salt, clock + t * tempo)
		dir = aim_at(from, point, wind, draw)
		t = ArrowFlight.crossing({"from": from, "dir": dir, "draw": draw, "wind": wind}, TargetWalk.HOMES[i], TargetWalk.normal(i))
		if t == ArrowFlight.NEVER:
			return dir
	return dir


## Welches Ziel er jetzt nimmt: eines, das gerade steht und noch eine Weile stehen bleibt.
func choose(clock: float) -> int:
	var order: Array[int] = [2, 1, 0]
	if rng.randf() > 0.6:
		order = [1, 2, 0]
	if rng.randf() < 0.15:
		return TargetWalk.BUOY
	for i in order:
		if not TargetWalk.running(i, clock) and not TargetWalk.running(i, clock + 0.8):
			return i
	return TargetWalk.BUOY


## Fehler der Hand (Bogenmaß).
func miss() -> Vector2:
	return Vector2(rng.randfn(0.0, 1.0), rng.randfn(0.0, 1.0)) * (1.0 - skill) * 0.05
