class_name Water
extends Node3D
## Wasseroberfläche für See, Fluss und Hafenbecken auf Höhe ValleyLayout.WATER_LEVEL.
## Das Netz deckt nur Zellen mit Wasser ab (plus eine Zelle Rand, das Ufer verdeckt den Rest).
## Reine Optik: Wasser hat keine Kollision, der Grund darunter ist das Gelände.
## Stellenweise liegt das Land neben dem See tiefer als der Wasserspiegel (dort führt auch die
## Lakeshore Road entlang). Damit das Wasser da nicht als Kante in der Luft endet, senkt es sich
## am Rand auf den Grund und blendet aus.

const CELL := 8.0
const RIM := 0.05              ## ab diesem Gewicht (ValleyLayout.water_weight) steht das Wasser voll
const SHADER := preload("res://world/water.gdshader")

var layout: ValleyLayout
var _surface := []               ## siehe surface()


func _init(valley: ValleyLayout) -> void:
	layout = valley
	name = "Wasser"


func _ready() -> void:
	position.y = ValleyLayout.WATER_LEVEL
	WorldBake.plan("water", self, [&"_surface"], func() -> void: _surface = surface(layout))
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _surface)
	var mi := MeshInstance3D.new()
	mi.name = "Oberflaeche"
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.material_override = make_material()
	add_child(mi)


## Material der Wasserfläche (auch für Stausee und Teich in Landmarks).
static func make_material() -> ShaderMaterial:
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
	return mat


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


## Ecken und Dreiecke der Oberfläche (Mesh.ARRAY_*).
static func surface(valley: ValleyLayout) -> Array:
	var r := bounds()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	var index := {}            # Rasterpunkt → Nummer der Ecke
	for k: Vector2i in wet_cells(valley):
		for q: Vector2i in [k, k + Vector2i(1, 0), k + Vector2i(1, 1), k, k + Vector2i(1, 1), k + Vector2i(0, 1)]:
			if not index.has(q):
				index[q] = index.size()
				var p := r.position + Vector2(q) * CELL
				var full := fullness(valley, p.x, p.y)
				var low := minf(valley.height(p.x, p.y) - ValleyLayout.WATER_LEVEL, 0.0) if full < 1.0 else 0.0
				st.set_color(Color(full, 1, 1))
				st.add_vertex(Vector3(p.x, low * (1.0 - full), p.y))
			st.add_index(index[q])
	return st.commit_to_arrays()


## Wie voll das Wasser hier steht: 1 im See und überall, wo das Ufer über den Spiegel steigt,
## 0 am Rand des Sees, wenn das Land dahinter tiefer liegt.
static func fullness(valley: ValleyLayout, x: float, z: float) -> float:
	var weight := valley.water_weight(x, z)
	if weight >= RIM or valley.height(x, z) > ValleyLayout.WATER_LEVEL:
		return 1.0
	return smoothstep(0.0, RIM, weight)
