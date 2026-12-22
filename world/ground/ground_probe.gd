class_name GroundProbe
extends RefCounted
## Höhe und Neigung des Geländes für alles, was darauf liegt. Im Spiel aus dem Raster von Terrain3D
## (schnell und genau das Netz, das man sieht), ohne Szene aus ValleyLayout.

const REACH := 1.0

var layout: ValleyLayout
var data: Terrain3DData
var step := 1.0                 ## Abstand der Rasterpunkte


func _init(valley: ValleyLayout, terrain: Terrain3D = null) -> void:
	layout = valley
	if terrain:
		data = terrain.data
		step = terrain.vertex_spacing


func height(x: float, z: float) -> float:
	if data:
		# get_height liefert je Zelle nur den Wert einer Ecke, deshalb rechnen wir die Zelle selbst aus
		var cx := floorf(x / step) * step
		var cz := floorf(z / step) * step
		var h := in_cell(
			data.get_height(Vector3(cx, 0, cz)), data.get_height(Vector3(cx + step, 0, cz)),
			data.get_height(Vector3(cx, 0, cz + step)), data.get_height(Vector3(cx + step, 0, cz + step)),
			(x - cx) / step, (z - cz) / step)
		if not is_nan(h):                         # Loch im Gelände (Tunnel)
			return h
	return layout.height(x, z)


## Höhe in einer Zelle mit den Ecken a (0, 0), b (1, 0), c (0, 1) und d (1, 1). Das Netz besteht aus je
## zwei Dreiecken; gerechnet wird mit der höheren der beiden möglichen Faltungen, damit nichts, was auf
## dem Gelände liegt, vom Hang durchstoßen wird.
static func in_cell(a: float, b: float, c: float, d: float, x: float, z: float) -> float:
	if a + d > b + c:
		return a + (b - a) * x + (d - b) * z if x > z else a + (c - a) * z + (d - c) * x
	return a + (b - a) * x + (c - a) * z if x + z < 1.0 else d + (c - d) * (1.0 - x) + (b - d) * (1.0 - z)


func normal(x: float, z: float) -> Vector3:
	return Vector3(height(x - REACH, z) - height(x + REACH, z), 2.0 * REACH, height(x, z - REACH) - height(x, z + REACH)).normalized()
