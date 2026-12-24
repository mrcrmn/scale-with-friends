class_name Stream
extends RefCounted
## Strömung des Wassers, ohne Nodes: Der Fluss zieht vom Staudamm in den See und unten wieder hinaus, in der
## Mitte am schnellsten. See und Hafenbecken stehen fast still.

const SPEED := 1.15              ## m/s in der Flussmitte (gut 4 km/h)

var layout: ValleyLayout


func _init(valley: ValleyLayout) -> void:
	layout = valley


## Geschwindigkeit des Wassers (x, z) in m/s.
func at(x: float, z: float) -> Vector2:
	var w := layout.river_weight(x, z)
	if w <= 0.01:
		return Vector2.ZERO
	var p := Vector2(x, z)
	var way := Vector2.ZERO
	var best := INF
	for i in ValleyLayout.RIVER.size() - 1:
		var a: Vector2 = ValleyLayout.RIVER[i]
		var b: Vector2 = ValleyLayout.RIVER[i + 1]
		var ab := b - a
		var t := clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
		var d := p.distance_squared_to(a + ab * t)
		if d < best:
			best = d
			way = ab.normalized()
	# Im See verteilt sich das Wasser
	var e: Vector2 = (p - ValleyLayout.LAKE.center) / Vector2(ValleyLayout.LAKE.radius)
	var still := smoothstep(1.0, 1.35, e.length())
	return way * SPEED * w * w * still
