class_name Water
extends Node3D
## Wasseroberfläche für See, Fluss und Hafenbecken auf Höhe ValleyLayout.WATER_LEVEL.
## Das Netz deckt nur Zellen mit Wasser ab (plus eine Zelle Rand, das Ufer verdeckt den Rest).
## Reine Optik: Wasser hat keine Kollision, der Grund darunter ist das Gelände. Die Wellen rechnet Waves;
## damit man sie sieht, folgt der Kamera ein feines Netz (near), in dessen Bereich das grobe aussetzt.
## Stellenweise liegt das Land neben dem See tiefer als der Wasserspiegel (dort führt auch die
## Lakeshore Road entlang). Damit das Wasser da nicht als Kante in der Luft endet, senkt es sich
## am Rand auf den Grund und blendet aus.

const CELL := 8.0
const RIM := 0.05              ## ab diesem Gewicht (ValleyLayout.water_weight) steht das Wasser voll
const SHADER := preload("res://world/water.gdshader")
## Feines Netz: [halbe Breite, Kantenlänge] je Ring (m)
const RINGS: Array[Vector2] = [Vector2(40, 1), Vector2(80, 2), Vector2(160, 4)]
const SIGHT := 150.0           ## so weit vom Wasser weg lohnt das feine Netz nicht mehr (m)

static var _ripples: NoiseTexture2D

var layout: ValleyLayout
var near := MeshInstance3D.new()
var _surface := []               ## siehe surface()
var _coarse: ShaderMaterial
var _fine: ShaderMaterial
var _wind_wait := 0.0
var _wind := Waves.WIND_NORMAL
var _wet: Rect2                  ## Bereich mit Wasser


func _init(valley: ValleyLayout) -> void:
	layout = valley
	name = "Wasser"
	process_physics_priority = -20       # die Uhr der Wellen geht vor allen, die darauf schwimmen


func _ready() -> void:
	position.y = ValleyLayout.WATER_LEVEL
	WorldBake.plan("water", self, [&"_surface"], func() -> void: _surface = surface(layout))
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _surface)
	var mi := MeshInstance3D.new()
	mi.name = "Oberflaeche"
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_coarse = make_material()
	_coarse.set_shader_parameter(&"part", 1)
	mi.material_override = _coarse
	add_child(mi)
	var box := mesh.get_aabb()
	_wet = Rect2(box.position.x, box.position.z, box.size.x, box.size.z)
	_add_near()


## Das feine Netz: ein Gitter, das auf die Zellen des groben gerastet mit der Kamera wandert.
func _add_near() -> void:
	var maps := cell_maps(_surface)
	_fine = _coarse.duplicate()
	_fine.set_shader_parameter(&"part", 2)
	for mat: ShaderMaterial in [_coarse, _fine]:
		mat.set_shader_parameter(&"cells", ImageTexture.create_from_image(maps[0]))
		mat.set_shader_parameter(&"rim", ImageTexture.create_from_image(maps[1]))
		mat.set_shader_parameter(&"grid", Vector4(bounds().position.x, bounds().position.y, CELL, 0))
		mat.set_shader_parameter(&"near_at", Vector4.ZERO)
	near.name = "Wellen"
	near.mesh = rings_mesh()
	near.material_override = _fine
	near.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	near.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	near.custom_aabb = AABB(Vector3(-160, -6, -160), Vector3(320, 8, 320))
	near.visible = false
	add_child(near)


func _physics_process(delta: float) -> void:
	var sim: GameSim = Game.sim
	_wind_wait -= delta
	if _wind_wait <= 0.0:
		_wind_wait = 0.5
		_wind = sim.weather.at(sim.clock.total_hours()).wind if sim else Waves.WIND_NORMAL
		if Args.wind >= 0.0:
			_wind = maxf(WeatherView.CALM + (Args.wind - 1.0) / WeatherView.GUST, 0.0)
	Waves.follow_wind(delta, _wind)
	WakeField.advance(delta)
	var shared := sim != null and sim.clock.running and Game.speed == 1.0 and sim.clock.rate() > 0.0
	Waves.advance(delta, sim.clock.total_hours() / sim.clock.rate() if shared else NAN)


func _process(_delta: float) -> void:
	var late := (1.0 - Engine.get_physics_interpolation_fraction()) * get_physics_process_delta_time()
	RenderingServer.global_shader_parameter_set(&"water_sea", Vector4(Waves.time - late, Waves.hs, 0, 0))
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var at := Vector2(cam.global_position.x, cam.global_position.z)
	var show := _wet.grow(SIGHT).has_point(at) and cam.global_position.y < 160.0
	if show:
		var from := bounds().position
		var mid := from + ((at - from) / CELL).round() * CELL
		near.position = Vector3(mid.x, 0, mid.y)
		for mat: ShaderMaterial in [_coarse, _fine]:
			mat.set_shader_parameter(&"near_at", Vector4(mid.x, mid.y, RINGS[-1].x, 1))
			mat.set_shader_parameter(&"eye", at)
	elif near.visible:
		_coarse.set_shader_parameter(&"near_at", Vector4.ZERO)
	near.visible = show


## Bilder für das feine Netz aus der fertigen Oberfläche: welche Zellen Wasser haben, und je Ecke, wie voll
## es steht und wie weit es am Rand absinkt.
static func cell_maps(arrays: Array) -> Array[Image]:
	var r := bounds()
	var nx := ceili(r.size.x / CELL)
	var nz := ceili(r.size.y / CELL)
	var wet := Image.create_empty(nx, nz, false, Image.FORMAT_R8)
	var rim := Image.create_empty(nx + 1, nz + 1, false, Image.FORMAT_RGF)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	for i in points.size():
		var k := Vector2i(((Vector2(points[i].x, points[i].z) - r.position) / CELL).round())
		rim.set_pixelv(k, Color(colors[i].r, points[i].y, 0))
	for i in range(0, index.size(), 3):
		var mid := (points[index[i]] + points[index[i + 1]] + points[index[i + 2]]) / 3.0
		wet.set_pixelv(Vector2i(((Vector2(mid.x, mid.z) - r.position) / CELL).floor()), Color.WHITE)
	return [wet, rim]


## Gitter aus drei Ringen, innen 1 m fein. UV2 nennt an der Naht zum gröberen Ring den Weg zu den beiden
## Nachbarn, zwischen denen die Ecke liegen muss.
static func rings_mesh() -> ArrayMesh:
	var points := PackedVector3Array()
	var seams := PackedVector2Array()
	var index := PackedInt32Array()
	var inner := 0.0
	for ring in RINGS:
		var half := ring.x
		var step := ring.y
		var n := int(half * 2.0 / step)
		var base := {}
		for iz in n:
			for ix in n:
				var a := Vector2(-half + ix * step, -half + iz * step)
				var mid := a + Vector2(step, step) * 0.5
				if maxf(absf(mid.x), absf(mid.y)) < inner:
					continue
				var quad := PackedInt32Array()
				for c: Vector2i in [Vector2i(ix, iz), Vector2i(ix + 1, iz), Vector2i(ix + 1, iz + 1), Vector2i(ix, iz + 1)]:
					if not base.has(c):
						base[c] = points.size()
						var p := Vector2(-half + c.x * step, -half + c.y * step)
						points.append(Vector3(p.x, 0, p.y))
						var seam := Vector2.ZERO
						if (c.x == 0 or c.x == n) and c.y % 2 == 1:
							seam = Vector2(0, step)
						elif (c.y == 0 or c.y == n) and c.x % 2 == 1:
							seam = Vector2(step, 0)
						seams.append(seam)
					quad.append(base[c])
				index.append_array([quad[0], quad[1], quad[2], quad[0], quad[2], quad[3]])
		inner = half
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_TEX_UV2] = seams
	arrays[Mesh.ARRAY_INDEX] = index
	var normals := PackedVector3Array()
	normals.resize(points.size())
	normals.fill(Vector3.UP)
	arrays[Mesh.ARRAY_NORMAL] = normals
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## Material der Wasserfläche (auch für Stausee und Teich in Landmarks).
static func make_material() -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = SHADER
	mat.set_shader_parameter("ripples", ripple_texture())
	return mat


## Kleine Kräusel als Normal-Map, geteilt von allen Wasserflächen und dem Kielwasser der Boote.
static func ripple_texture() -> NoiseTexture2D:
	if _ripples:
		return _ripples
	var noise := FastNoiseLite.new()
	noise.frequency = 0.02
	noise.fractal_octaves = 3
	_ripples = NoiseTexture2D.new()
	_ripples.width = 256
	_ripples.height = 256
	_ripples.seamless = true
	_ripples.as_normal_map = true
	_ripples.bump_strength = 6.0
	_ripples.noise = noise
	return _ripples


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
