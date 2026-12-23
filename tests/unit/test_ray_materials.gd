extends GutTest
## Übersetzung der Materialien für das Raytracing (ohne Grafikkarte).

const N := RayMaterials.FLOATS


func _kind(data: PackedFloat32Array) -> int:
	return int(data[3])


func test_plain_material_keeps_color_and_glow() -> void:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.5, 0.25, 1.0)
	m.emission_enabled = true
	m.emission = Color(1.0, 0.0, 0.0)
	m.emission_energy_multiplier = 2.0
	var d := RayMaterials.looks(m)
	assert_eq(d.size(), N)
	assert_eq(_kind(d), RayMaterials.Kind.PLAIN)
	assert_almost_eq(d[0], m.albedo_color.srgb_to_linear().r, 0.001)
	assert_almost_eq(d[4], 2.0, 0.001, "Leuchten mal Stärke")
	assert_eq(d[8], -1.0, "ohne Bild")


func test_glass_is_left_out() -> void:
	assert_eq(RayMaterials.looks(Palette.mat(Palette.GLASS)).size(), 0)
	assert_eq(RayMaterials.looks(Palette.mat(Palette.WOOD)).size(), N)


func test_vertex_color_and_picture() -> void:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.albedo_texture = PlaceholderTexture2D.new()
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE * 0.2
	var d := RayMaterials.looks(m, {}, func(_t: Texture2D) -> int: return 7)
	assert_eq(_kind(d), RayMaterials.Kind.VERTEX)
	assert_eq(d.slice(8, 11), PackedFloat32Array([7.0, 0.2, 1.0]))
	assert_eq(d[12], 1.0, "Farbe der Ecken ist sRGB")


func test_blob_skin_takes_the_part_from_the_instance() -> void:
	var skin: Material = BlobModel.materials(Palette.blob(0)).skin
	assert_eq(RayMaterials.instance_values(skin), [&"part"] as Array[StringName])
	var d := RayMaterials.looks(skin, {&"part": Vector4(0.1, 0.2, 0.3, 1.0)})
	assert_eq(_kind(d), RayMaterials.Kind.SKIN)
	assert_eq(d.slice(16, 20), PackedFloat32Array([0.1, 0.2, 0.3, 1.0]))


func test_tables_follow_their_first_entry() -> void:
	assert_eq(RayMaterials.looks(Instances.material()).size(), N * (1 + Instances.FIXED.size()))
	var car := RayMaterials.looks(CarPaint.material(), {&"color_a": Color.RED})
	assert_eq(car.size(), N * (1 + CarPaint.SLOTS.size()))
	assert_almost_eq(car[N], 1.0, 0.001, "Lack des Autos auf Platz 0")
	assert_almost_eq(car[N + 1], 0.0, 0.001)
	assert_eq(RayMaterials.looks(GroundLook.new().paved).size(), N * 33)


func test_paint_on_the_road_brings_its_colours() -> void:
	var marks := GroundLook.new().marks
	var d := RayMaterials.looks(marks)
	assert_eq(_kind(d), RayMaterials.Kind.MARKS)
	var line: Vector3 = marks.get_shader_parameter("paint_color")
	assert_almost_eq(Vector3(d[0], d[1], d[2]), line, Vector3.ONE * 0.001, "weiße Linie, schon linear")
	var yellow: Vector3 = marks.get_shader_parameter("yellow_color")
	assert_almost_eq(Vector3(d[8], d[9], d[10]), yellow, Vector3.ONE * 0.001)


## Räder, Rauch und Lichthöfe bleiben durchsichtige Wirkungen und fehlen im Strahlenbild.
func test_effects_are_left_out() -> void:
	for file: String in ["res://vehicles/van/skid_marks.gdshader"]:
		var m := ShaderMaterial.new()
		m.shader = load(file)
		assert_eq(RayMaterials.looks(m).size(), 0, file)


func test_cable_keeps_its_colour() -> void:
	var cable := Cable.new(Palette.LED_YELLOW)
	var m := cable._mat
	var d := RayMaterials.looks(m)
	assert_eq(_kind(d), RayMaterials.Kind.PLAIN)
	var c := Palette.natural(Palette.LED_YELLOW).srgb_to_linear()
	assert_almost_eq(Vector3(d[0], d[1], d[2]), Vector3(c.r, c.g, c.b), Vector3.ONE * 0.001)
	var push := RayCable.values(m, 120, 640)
	assert_eq(push.size(), 48, "wie der Block in ray_cable.glsl")
	assert_almost_eq(push.decode_float(16), Cable.THICK, 0.0001, "Dicke")
	assert_eq([push.decode_s32(32), push.decode_s32(36)], [120, 640])
	cable.free()


## Kommt ein neuer Shader dazu, erscheint er grau, aber nichts bricht.
func test_every_shader_of_the_game_translates() -> void:
	for dir: String in ["res://world", "res://world/life", "res://world/decor", "res://world/decor/shaders", "res://casino", "res://vehicles/van"]:
		for file in ResourceLoader.list_directory(dir):
			if file.ends_with(".gdshader"):
				var m := ShaderMaterial.new()
				m.shader = load(dir + "/" + file)
				if RayMaterials.file_of(m) in ["instanced", "paved", "blob_skin"]:
					continue
				assert_eq(RayMaterials.looks(m).size() % N, 0, file)


func test_plants_in_the_wind_keep_their_colours() -> void:
	var d := RayMaterials.looks(PlantWind.material())
	assert_eq(_kind(d), RayMaterials.Kind.VERTEX, "Farbe steht an den Ecken")
	assert_almost_eq(d[0], 1.0, 0.001, "ohne eigene Farbe nicht graubraun")


func test_see_through_effects_stay_out() -> void:
	for file: String in ["res://world/weather/rain.gdshader", "res://world/weather/windscreen.gdshader", "res://vehicles/damage/dented_glass.gdshader"]:
		var m := ShaderMaterial.new()
		m.shader = load(file)
		assert_eq(RayMaterials.looks(m).size(), 0, file)
