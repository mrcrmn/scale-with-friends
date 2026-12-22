class_name Lightning
extends Node3D
## Blitz: ein weicher Schein über Himmel und Land und ein gezackter Strahl in der Ferne. Bewusst kein
## Stroboskop: Ein Blitz ist ein einziger Puls, der an- und langsam wieder ausgeht; FlashGate bremst
## zusätzlich. Regler „Lightning“ (F10) mildert ihn bis ganz aus.

const RISE := 0.09               ## s bis zur vollen Helligkeit
const FALL := 0.55               ## s bis zum Verlöschen
const LIGHT := 0.9               ## Kraft des Scheins auf der Welt
const SKY := 0.9                 ## so viel heller wird der Himmel
const CLOUDS := 320.0            ## Höhe der Wolken über dem Grund (m)
const COLOR := Color(0.82, 0.86, 1.0)

var brightness := 0.0            ## 0–1, was gerade zu sehen ist

var _gate := FlashGate.new()
var _age := INF
var _power := 0.0
var _light := DirectionalLight3D.new()
var _bolt := MeshInstance3D.new()
var _glow := StandardMaterial3D.new()


func _init() -> void:
	name = "Lightning"
	_light.light_color = COLOR
	_light.shadow_enabled = false
	_light.light_specular = 0.2
	_light.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	_light.rotation_degrees = Vector3(-55, 30, 0)
	_light.visible = false
	add_child(_light)
	_glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_glow.cull_mode = BaseMaterial3D.CULL_DISABLED
	_glow.disable_fog = true
	_bolt.material_override = _glow
	_bolt.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_bolt.visible = false
	add_child(_bolt)


## power 0–1, foot = Einschlag, eye = Kamera (der Strahl zeigt zu ihr).
func strike(power: float, foot: Vector3, eye: Vector3, rand: int, now: float) -> void:
	var share := FxSettings.amount(&"lightning")
	if share <= 0.0 or not _gate.allow(now):
		return
	_age = 0.0
	_power = power * share
	_bolt.mesh = bolt(foot, eye, rand)
	_bolt.visible = true
	_light.look_at_from_position(foot + Vector3.UP * CLOUDS, Vector3(eye.x, foot.y, eye.z))


## open = wie frei die Kamera steht (0 drinnen): Drinnen soll das Licht nicht durch die Wände gehen.
func advance(delta: float, open: float) -> void:
	if _age == INF:
		return
	_age += delta
	brightness = pulse(_age) * _power
	if _age > RISE + FALL:
		_age = INF
		brightness = 0.0
	_light.visible = brightness > 0.0
	_light.light_energy = brightness * LIGHT * open
	_bolt.visible = brightness > 0.0
	_glow.albedo_color = Color(COLOR * 1.6, clampf(brightness * 1.3, 0.0, 1.0))


## Verlauf eines Blitzes: weich an, langsam aus.
static func pulse(age: float) -> float:
	if age < RISE:
		return smoothstep(0.0, RISE, age)
	var left := 1.0 - clampf((age - RISE) / FALL, 0.0, 1.0)
	return left * left


## Gezacktes Band vom Himmel zum Einschlag mit zwei Ästen, zur Kamera gedreht.
static func bolt(foot: Vector3, eye: Vector3, rand: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = rand
	var side := (foot - eye).cross(Vector3.UP).normalized()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var wide := clampf(eye.distance_to(foot) * 0.0045, 1.6, 6.0)
	var trunk := _path(foot + Vector3.UP * CLOUDS + side * rng.randf_range(-60, 60), foot, side, 9, 24.0, rng)
	_ribbon(st, trunk, side, wide)
	for i: int in [3, 5]:
		var from: Vector3 = trunk[i]
		var lean := 1.0 if rng.randf() < 0.5 else -1.0
		_ribbon(st, _path(from, from + side * lean * rng.randf_range(40, 80) + Vector3.DOWN * rng.randf_range(50, 90), side, 4, 10.0, rng), side, wide * 0.55)
	return st.commit()


static func _path(from: Vector3, to: Vector3, side: Vector3, steps: int, swing: float, rng: RandomNumberGenerator) -> PackedVector3Array:
	var out := PackedVector3Array([from])
	for i in range(1, steps):
		out.append(from.lerp(to, float(i) / steps) + side * rng.randf_range(-swing, swing))
	out.append(to)
	return out


static func _ribbon(st: SurfaceTool, path: PackedVector3Array, side: Vector3, wide: float) -> void:
	for i in path.size() - 1:
		var a := side * wide * (1.0 - float(i) / path.size() * 0.75) * 0.5
		var b := side * wide * (1.0 - float(i + 1) / path.size() * 0.75) * 0.5
		for v: Vector3 in [path[i] - a, path[i] + a, path[i + 1] + b, path[i] - a, path[i + 1] + b, path[i + 1] - b]:
			st.add_vertex(v)
