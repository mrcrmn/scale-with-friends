class_name TunnelTube
extends RefCounted
## Röhre eines Straßentunnels ohne Szene: Wie tief steckt ein Punkt darin? Danach richtet sich der
## Hall (TunnelAir).

const BEFORE := 10.0             ## m vor dem Tunnelmund, ab denen es leise zu hallen beginnt
const FULL := 30.0               ## m hinter dem Mund, ab denen der Hall voll da ist

var line := PackedVector3Array() ## Mitte der Fahrbahn von Mund zu Mund
var half := 0.0                  ## halbe Breite zwischen den Wänden
var top := 0.0                   ## Scheitel über der Fahrbahn
var length := 0.0                ## m, waagerecht gemessen
var _start := PackedFloat32Array()


func _init(points: PackedVector3Array, half_width: float, height: float) -> void:
	line = points
	half = half_width
	top = height
	for i in line.size():
		if i > 0:
			length += _flat(line[i] - line[i - 1]).length()
		_start.append(length)


static func _flat(v: Vector3) -> Vector2:
	return Vector2(v.x, v.z)


## Meter bis zum näheren Tunnelmund: positiv in der Röhre, negativ davor. Wer daneben oder oben auf
## dem Berg steht, bekommt -INF.
func depth(p: Vector3) -> float:
	var best := -INF
	var side := INF
	var last := line.size() - 2
	for i in last + 1:
		var run := _flat(line[i + 1] - line[i])
		var t := _flat(p - line[i]).dot(run) / maxf(run.length_squared(), 0.0001)
		# vor dem ersten und hinter dem letzten Punkt geht die Achse geradeaus weiter
		t = clampf(t, -INF if i == 0 else 0.0, INF if i == last else 1.0)
		var foot := line[i] + (line[i + 1] - line[i]) * t
		var off := _flat(p - foot).length()
		if off < side and off <= half and p.y > foot.y - 1.0 and p.y < foot.y + top:
			side = off
			var s := _start[i] + run.length() * t
			best = minf(s, length - s)
	return best


## Wie sehr es hier nach Tunnel klingt: 0 im Freien, 1 ab FULL Metern hinter dem Mund.
func closeness(p: Vector3) -> float:
	return smoothstep(-BEFORE, FULL, maxf(depth(p), -BEFORE))
