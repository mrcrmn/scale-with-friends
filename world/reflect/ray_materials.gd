class_name RayMaterials
extends RefCounted
## Übersetzt die Materialien des Spiels in Einträge für den Raytracing-Shader (ray_mirror.glsl, „Look“):
## Farbe, Leuchten und je nach Art ein paar Zusatzwerte. Shader-Materialien lassen sich nicht ablesen,
## deshalb kennt diese Klasse die eigenen Shader des Spiels beim Namen; ein unbekannter erscheint in
## der Farbe, die am ehesten passt. Ohne Nodes und Grafikkarte, damit Tests ihn prüfen können.

## Reihenfolge wie die Konstanten im Shader
enum Kind { PLAIN, UNLIT, VERTEX, SKIN, FIXED, PAVED, BAKED, SLOTS, MARKS }

const FLOATS := 20                ## je Eintrag: Farbe und Art, Leuchten und Saum, a, b, c
const CLEAR := 0.5                ## durchsichtiger als das: im Spiegel weglassen (Glas, Zaun aus Draht)
## Diese Shader sind im Spiegel nicht zu sehen: Übermalungen, Lichthöfe, Rauch, Wirkungen
const LEFT_OUT: Array[String] = ["skid_marks", "signal_halo", "chimney_smoke", "fountain_rain", "glow", "puff", "solid", "board_ink",
	"rain", "splash", "windscreen", "dented_glass", "shimmer", "exhaust", "night_window", "power_station_steam", "power_station_flare", "power_station_glass",
	"wake", "mooring", "pennant"]
const DEFAULT := Color("8f8a83")


## Einträge für ein Material, meist einer; leer, wenn die Fläche wegbleibt. extra: Werte der Instanz
## („part“ der Blobs, Farben der Autos). picture(Texture2D) → Ebene im Bilderstapel oder -1.
static func looks(mat: Material, extra := {}, picture := Callable()) -> PackedFloat32Array:
	if mat is StandardMaterial3D:
		return _standard(mat, picture)
	if mat is ShaderMaterial and (mat as ShaderMaterial).shader:
		return _shader(mat, extra, picture)
	return entry(Kind.PLAIN, _linear(DEFAULT))


## Braucht die Übersetzung Werte der einzelnen Instanz? Namen der Shaderwerte.
static func instance_values(mat: Material) -> Array[StringName]:
	match file_of(mat):
		"blob_skin": return [&"part"]
		"car_paint": return [&"color_a", &"color_b", &"color_c", &"rim_color"]
	return []


static func file_of(mat: Material) -> String:
	if mat is ShaderMaterial and (mat as ShaderMaterial).shader:
		return (mat as ShaderMaterial).shader.resource_path.get_file().get_basename()
	return ""


## Ein Eintrag. a.x ist die Ebene im Bilderstapel (-1 ohne).
static func entry(kind: Kind, color: Color, glow := Color.BLACK, rim := 0.0, a := Vector4(-1, 1, 0, 0),
		b := Vector4.ZERO, c := Vector4.ZERO) -> PackedFloat32Array:
	return PackedFloat32Array([color.r, color.g, color.b, kind, glow.r, glow.g, glow.b, rim,
			a.x, a.y, a.z, a.w, b.x, b.y, b.z, b.w, c.x, c.y, c.z, c.w])


static func _standard(m: StandardMaterial3D, picture: Callable) -> PackedFloat32Array:
	if m.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED and m.albedo_color.a < CLEAR:
		return PackedFloat32Array()
	var color := _linear(m.albedo_color)
	var glow := Color.BLACK
	if m.emission_enabled:
		glow = _linear(m.emission) * m.emission_energy_multiplier
	var kind := Kind.UNLIT if m.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED else Kind.PLAIN
	var a := Vector4(-1, 1, 0, 0)
	var b := Vector4.ZERO
	if m.vertex_color_use_as_albedo and kind == Kind.PLAIN:
		kind = Kind.VERTEX
		b.x = 1.0 if m.vertex_color_is_srgb else 0.0
	var tex := m.albedo_texture
	if tex == null and m.emission_enabled and m.emission_texture:
		tex = m.emission_texture
	if tex and picture.is_valid():
		a.x = picture.call(tex)
		a.y = m.uv1_scale.x
		if m.uv1_triplanar:
			a.z = 1.0 if m.uv1_world_triplanar else 0.0
		else:
			a.z = 2.0
			b.y = m.uv1_offset.x
			b.z = m.uv1_offset.y
			b.w = 1.0 if m.emission_texture else 0.0
	return entry(kind, color, glow, m.rim if m.rim_enabled else 0.0, a, b)


static func _shader(m: ShaderMaterial, extra: Dictionary, picture: Callable) -> PackedFloat32Array:
	var id := file_of(m)
	if id in LEFT_OUT:
		return PackedFloat32Array()
	match id:
		"blob_skin":
			var tummy := _linear(m.get_shader_parameter(&"tummy"))
			var blush := _linear(m.get_shader_parameter(&"blush"))
			return entry(Kind.SKIN, _linear(m.get_shader_parameter(&"base")), Color.BLACK, 0.18,
					Vector4(tummy.r, tummy.g, tummy.b, 0), Vector4(blush.r, blush.g, blush.b, 0), extra.get(&"part", Vector4(0, 0.6, 0, 0)))
		"instanced":
			if float(_value(m, &"upright", 0.0)) > 0.5:
				return PackedFloat32Array()            # Gras: zu fein, der Boden darunter hat dieselbe Farbe
			var out := entry(Kind.FIXED, Color.WHITE, Color.BLACK, _value(m, &"glow", 0.0))
			for c: Color in m.get_shader_parameter(&"fixed_colors"):
				out.append_array(entry(Kind.PLAIN, _linear(c)))
			return out
		"marks":                                           # Linien, Flicken, Gullys; ihre Form rechnet der Strahl aus
			var tar := _triple(m, &"tar_color", Vector3(0.03, 0.03, 0.035))
			var line := _triple(m, &"paint_color", Vector3(0.7, 0.68, 0.62))
			var more: Array[Vector4] = []
			for c: Vector3 in [_triple(m, &"yellow_color", Vector3(0.7, 0.45, 0.05)), _triple(m, &"patch_color", Vector3(0.09, 0.09, 0.1)),
					_triple(m, &"stone_color", Vector3(0.3, 0.28, 0.26))]:
				more.append(Vector4(c.x, c.y, c.z, 0.0))
			return entry(Kind.MARKS, Color(line.x, line.y, line.z), Color(tar.x, tar.y, tar.z), 0.0, more[0], more[1], more[2])
		"baked":
			return entry(Kind.BAKED, Color.WHITE)
		"paved":
			var out := entry(Kind.PAVED, Color.WHITE)
			var colors: Array = m.get_shader_parameter(&"s_color")
			var aged: Array = m.get_shader_parameter(&"s_aged")
			for i in 32:
				var k := mini(i, colors.size() - 1)
				out.append_array(entry(Kind.PLAIN, _tone(colors[k]), Color.BLACK, 0.0, aged[k]))
			return out
		"car_paint":
			var out := entry(Kind.SLOTS, Color.WHITE, Color.BLACK, 0.0, Vector4(_value(m, &"slot_fixed", -1), 1, 0, 0))
			var slots := (m.get_shader_parameter(&"slots") as PackedColorArray).duplicate()
			var own: Array[StringName] = [&"color_a", &"color_b", &"rim_color", &"color_c"]
			for i in slots.size():
				var c: Color = extra.get(own[i], slots[i]) if i < own.size() else slots[i]
				out.append_array(entry(Kind.PLAIN, _linear(c)))
			return out
		"house_wall":
			var layer: float = picture.call(m.get_shader_parameter(&"plaster")) if picture.is_valid() and m.get_shader_parameter(&"plaster") else -1.0
			var lift := maxf(_value(m, &"plaster_lift", 1.0), 1.0)
			return entry(Kind.VERTEX, Color(lift, lift, lift), Color.BLACK, 0.1, Vector4(layer, 0.2, 1.0, 0), Vector4(1, 0, 0, 0))
		"plant_wind":                                      # Farbe an den Ecken wie bei Kit.material("tint")
			var c: Variant = m.get_shader_parameter(&"albedo")
			return entry(Kind.VERTEX, _linear(c if c is Color else Color.WHITE), Color.BLACK, 0.1, Vector4(-1, 1, 0, 0), Vector4(1, 0, 0, 0))
		"house_paint":
			return entry(Kind.PLAIN, _linear(Color(0.46, 0.53, 0.68)), Color.BLACK, 0.1)
		"house_lamp":
			return entry(Kind.PLAIN, _linear(Color(0.86, 0.8, 0.67)))
		"room_window":
			return entry(Kind.PLAIN, _linear(Color("55606e")))
		"mirror_glass":
			return entry(Kind.PLAIN, _linear(Color(0.76, 0.85, 0.89)))
		"garage_screen", "hall_screens":
			return entry(Kind.UNLIT, _linear(Color(0.1, 0.2, 0.22)))
		"pool_water":
			return entry(Kind.PLAIN, _linear(Color(0.373, 0.69, 0.812)))
		"water", "fountain_water":
			return entry(Kind.PLAIN, _linear(Color(0.38, 0.66, 0.76)))
		"power_station_pool":
			return entry(Kind.PLAIN, Color(0.05, 0.09, 0.04))
		"power_station":
			return entry(Kind.PLAIN, _linear(Color("a9a49a")))
		"waterfall":
			return entry(Kind.PLAIN, _linear(Color(0.8, 0.9, 0.95)))
		"panel":
			return entry(Kind.PLAIN, _linear(Color(0.09, 0.13, 0.28)))
		"board_face":
			return entry(Kind.PLAIN, _linear(Color("e9e8e3")))
	for key: StringName in [&"albedo", &"base", &"color", &"tint", &"main_color", &"jacket", &"cloth", &"tone"]:
		var v: Variant = m.get_shader_parameter(key)
		if v is Color:
			return entry(Kind.PLAIN, _linear(v))
	return entry(Kind.PLAIN, _linear(DEFAULT))


static func _value(m: ShaderMaterial, key: StringName, fallback: float) -> float:
	var v: Variant = m.get_shader_parameter(key)
	return fallback if v == null else float(v)


## Farbe, die schon linear im Shader steht (GroundLook).
static func _triple(m: ShaderMaterial, key: StringName, fallback: Vector3) -> Vector3:
	var v: Variant = m.get_shader_parameter(key)
	return Vector3(v.r, v.g, v.b) if v is Color else (v if v is Vector3 else fallback)


static func _linear(c: Color) -> Color:
	return c.srgb_to_linear()


## Farbe aus einer Tabelle, die schon linear ist (Surfaces.upload).
static func _tone(v: Vector4) -> Color:
	return Color(v.x, v.y, v.z)
