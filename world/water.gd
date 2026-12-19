class_name Water
extends Node3D
## Wasseroberfläche für See, Fluss und Hafenbecken auf Höhe ValleyLayout.WATER_LEVEL.
## Das Netz deckt nur Zellen mit Wasser ab (plus eine Zelle Rand, das Ufer verdeckt den Rest).
## Reine Optik: Wasser hat keine Kollision, der Grund darunter ist das Gelände.

const CELL := 8.0
const SHADER := preload("res://world/water.gdshader")

var layout: ValleyLayout


func _init(valley: ValleyLayout) -> void:
	layout = valley
	name = "Wasser"


func _ready() -> void:
	position.y = ValleyLayout.WATER_LEVEL
	var mi := MeshInstance3D.new()
	mi.name = "Oberflaeche"
	mi.mesh = build_mesh(layout)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := ShaderMaterial.new()
	mat.shader = SHADER
	var noise := FastNoiseLite.new()
	noise.frequency = 0.02
	noise.fractal_octaves = 3
	var tex := NoiseTexture2D.new()
	tex.width = 256
	tex.height = 256
	tex.seamless = true
	tex.as_normal_map = true
	tex.bump_strength = 6.0
	tex.noise = noise
	mat.set_shader_parameter("ripples", tex)
	mi.material_override = mat
	add_child(mi)


## Rechteck, das See, Fluss und Hafenbecken umschließt.
static func bounds() -> Rect2:
	var lake: Dictionary = ValleyLayout.LAKE
	var r := Rect2(Vector2(lake.center) - Vector2(lake.radius), Vector2(lake.radius) * 2.0)
	for p in ValleyLayout.RIVER:
		r = r.expand(p)
	var b: Dictionary = ValleyLayout.BASIN
	r = r.merge(Rect2(Vector2(b.center) - Vector2(b.half), Vector2(b.half) * 2.0))
	r = r.grow(ValleyLayout.RIVER_WIDTH + ValleyLayout.RIVER_BANK + CELL)
	var edge := ValleyLayout.HALF
	return r.intersection(Rect2(-edge, -edge, edge * 2.0, edge * 2.0))


## Zellen (Index im Raster von bounds()), in denen Wasser steht, mit einer Zelle Rand.
static func wet_cells(valley: ValleyLayout) -> Dictionary:
	var r := bounds()
	var nx := ceili(r.size.x / CELL)
	var nz := ceili(r.size.y / CELL)
	var wet := {}
	for iz in nz:
		for ix in nx:
			var c := r.position + Vector2(ix + 0.5, iz + 0.5) * CELL
			if valley.water_weight(c.x, c.y) > 0.0 and valley.height(c.x, c.y) < ValleyLayout.WATER_LEVEL + 1.0:
				for dz in range(-1, 2):
					for dx in range(-1, 2):
						var k := Vector2i(ix + dx, iz + dz)
						if k.x >= 0 and k.y >= 0 and k.x < nx and k.y < nz:
							wet[k] = true
	return wet


static func build_mesh(valley: ValleyLayout) -> ArrayMesh:
	var r := bounds()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	for k: Vector2i in wet_cells(valley):
		var p := r.position + Vector2(k) * CELL
		var a := Vector3(p.x, 0, p.y)
		var b := a + Vector3(CELL, 0, 0)
		var c := a + Vector3(CELL, 0, CELL)
		var d := a + Vector3(0, 0, CELL)
		for v: Vector3 in [a, b, c, a, c, d]:
			st.add_vertex(v)
	st.index()
	return st.commit()
