extends GutTest
## Wasseroberfläche: deckt See, Fluss und Hafenbecken ab, sonst nichts.

var layout: ValleyLayout
var cells: Dictionary


func before_all() -> void:
	layout = ValleyLayout.new()
	cells = Water.wet_cells(layout)


func _covered(x: float, z: float) -> bool:
	var r := Water.bounds()
	var k := Vector2i(floori((x - r.position.x) / Water.CELL), floori((z - r.position.y) / Water.CELL))
	return cells.has(k)


func test_see_fluss_und_becken_haben_wasser() -> void:
	assert_true(_covered(ValleyLayout.LAKE.center.x, ValleyLayout.LAKE.center.y), "See")
	assert_true(_covered(ValleyLayout.BASIN.center.x, ValleyLayout.BASIN.center.y), "Hafenbecken")
	var a: Vector2 = ValleyLayout.RIVER[1]
	var b: Vector2 = ValleyLayout.RIVER[2]
	assert_true(_covered((a.x + b.x) * 0.5, (a.y + b.y) * 0.5), "Fluss")


func test_kein_wasser_an_land() -> void:
	assert_false(_covered(0.0, 0.0), "Garage")
	assert_false(_covered(470.0, 610.0), "Hafenfläche")
	# Jede Zelle liegt am Wasser: in ihr oder direkt daneben ist Gelände unter dem Spiegel
	var r := Water.bounds()
	for k: Vector2i in cells:
		var c := r.position + (Vector2(k) + Vector2(0.5, 0.5)) * Water.CELL
		var low := INF
		for dz in range(-1, 2):
			for dx in range(-1, 2):
				low = minf(low, layout.height(c.x + dx * Water.CELL, c.y + dz * Water.CELL))
		assert_lt(low, ValleyLayout.WATER_LEVEL + 1.0, "Zelle %s liegt im Trockenen" % k)
