class_name Rain
extends Node3D
## Regen um die Kamera: drei Schichten Striche und kleine Krönchen am Boden. Alles
## rechnet die Grafikkarte; hier laufen nur Weg, Neigung und Farbe mit. Ohne Regen unsichtbar.

## Kasten, Anzahl, Breite und Länge (Sekunden Flugweg) je Schicht
const LAYERS := [
	{"box": Vector3(12, 9, 12), "count": 3200, "width": 0.0065, "blur": 0.03, "near": 1.3, "alpha": 0.34},
	{"box": Vector3(28, 15, 28), "count": 5200, "width": 0.0125, "blur": 0.045, "near": 5.0, "alpha": 0.3},
	{"box": Vector3(64, 28, 64), "count": 7600, "width": 0.032, "blur": 0.075, "near": 13.0, "alpha": 0.22},
]
const SPLASHES := 1700
const SPLASH_LIFE := 0.34        ## s
const FALL := 11.0               ## m/s
const DRIFT := 7.0               ## m/s zur Seite bei vollem Wind
const WIND := Vector3(0.87, 0, 0.49)   ## Richtung wie im Laub (instanced.gdshader)
const DAY := Color(0.9, 0.95, 1.0)
const NIGHT := Color(0.34, 0.41, 0.55)

var _materials: Array[ShaderMaterial] = []
var _splash: ShaderMaterial
var _fallen := Vector3.ZERO
var _clock := 0.0
var _eye := Vector3.INF


func _init() -> void:
	name = "Rain"
	visible = false
	for l: Dictionary in LAYERS:
		var m := _material(preload("res://world/weather/rain.gdshader"))
		m.set_shader_parameter(&"box", l.box)
		m.set_shader_parameter(&"width", l.width)
		m.set_shader_parameter(&"near_fade", l.near)
		_materials.append(m)
		add_child(_instance(mesh(l.count, 11 + l.count), m))
	_splash = _material(preload("res://world/weather/splash.gdshader"))
	add_child(_instance(mesh(SPLASHES, 5), _splash))


## Je Bild: Wind 0–1, Nacht 0–1, Van (oder null).
func advance(delta: float, eye: Vector3, wind: float, night: float, van: Node3D) -> void:
	var speed := WIND * DRIFT * wind + Vector3.DOWN * FALL
	_fallen += speed * delta
	# Beim Fahren kommen die Striche entgegen; ein Sprung der Kamera zählt nicht als Fahrt
	var pace := (eye - _eye) / maxf(delta, 0.001) if _eye != Vector3.INF else Vector3.ZERO
	_eye = eye
	if pace.length() > 60.0:
		pace = Vector3.ZERO
	var color := DAY.lerp(NIGHT, night)
	for i in LAYERS.size():
		var l: Dictionary = LAYERS[i]
		var box: Vector3 = l.box
		_fallen_to(_materials[i], box)
		_materials[i].set_shader_parameter(&"streak", (speed - pace * 0.6) * float(l.blur))
		_materials[i].set_shader_parameter(&"tint", Color(color, l.alpha))
	_clock = fmod(_clock + delta / SPLASH_LIFE, 4096.0)
	_splash.set_shader_parameter(&"clock", _clock)
	_splash.set_shader_parameter(&"tint", Color(color, 0.5))
	if van:
		var back := van.get_global_transform_interpolated().affine_inverse()
		for m: ShaderMaterial in _materials + [_splash]:
			m.set_shader_parameter(&"cabin_inverse", Projection(back))
			m.set_shader_parameter(&"cabin_min", EngineSound.CABIN.position - Vector3(0.05, 0.6, 0.1))
			m.set_shader_parameter(&"cabin_max", EngineSound.CABIN.end + Vector3(0.05, 0.1, 0.1))


func _fallen_to(m: ShaderMaterial, box: Vector3) -> void:
	m.set_shader_parameter(&"fallen", Vector3(fposmod(_fallen.x, box.x), fposmod(_fallen.y, box.y), fposmod(_fallen.z, box.z)))


## count Rechtecke mit Zufallsplatz in 0–1, siehe rain.gdshader.
static func mesh(count: int, start: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = start
	var at := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var index := PackedInt32Array()
	for i in count:
		var p := Vector3(rng.randf(), rng.randf(), rng.randf())
		var rank := Vector2((i + 0.5) / count, rng.randf_range(0.7, 1.25))
		for c: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
			at.append(p)
			uv.append(c)
			uv2.append(rank)
		var b := i * 4
		index.append_array([b, b + 1, b + 2, b, b + 2, b + 3])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = at
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_TEX_UV2] = uv2
	arrays[Mesh.ARRAY_INDEX] = index
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	m.custom_aabb = AABB(Vector3.ONE * -20000.0, Vector3.ONE * 40000.0)
	return m


func _material(shader: Shader) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = shader
	m.render_priority = 1
	return m


func _instance(m: ArrayMesh, material: ShaderMaterial) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = material
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.layers = PuddlePlane.LAYER_SKIP            # in den Pfützen zeigen ihn die Ringe
	mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	return mi
