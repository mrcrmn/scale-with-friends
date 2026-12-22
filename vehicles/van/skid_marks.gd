class_name SkidMarks
extends MultiMeshInstance3D
## Reifenspuren auf festem Boden: kurze dunkle Streifen hinter rutschenden Rädern, gezeichnet mit
## einem Aufruf. Die ältesten verblassen nach einer Weile und werden wiederverwendet. Jeder Rechner malt sie für sich
## aus der Bewegung, die er sieht.

const COUNT := 700                 ## Streifen insgesamt
const STEP := 0.32                 ## Länge eines Streifens (m)
const WIDTH := 0.19
const FROM := 1.8                  ## m/s Rutschen, ab hier bleibt eine Spur
const FULL := 6.0
const LIFT := RoadBuilder.LIFT + 0.02   ## die sichtbare Fahrbahn liegt über der Kollision; knapp über den Linien
const LIFE := 75.0                 ## s, danach ist die Spur weg (skid_marks.gdshader)

var _next := 0
var _last: Array[Vector3] = [Vector3.INF, Vector3.INF, Vector3.INF, Vector3.INF]
var _now := 0.0
var _used := false


func _init() -> void:
	name = "SkidMarks"
	top_level = true
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3.ONE * -3000.0, Vector3.ONE * 6000.0)
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var quad := PlaneMesh.new()
	quad.size = Vector2(1, 1)
	var mat := ShaderMaterial.new()
	mat.shader = load("res://vehicles/van/skid_marks.gdshader")
	mat.set_shader_parameter("life", LIFE)
	quad.material = mat
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = quad
	visible = false


## i: Nummer des Rads, slide: Rutschen in m/s, firm: fester Belag.
func update(i: int, at: Vector3, normal: Vector3, slide: float, firm: bool) -> void:
	if not firm or slide < FROM:
		_last[i] = Vector3.INF
		return
	var from := _last[i]
	if from == Vector3.INF or from.distance_to(at) > 2.5:
		_last[i] = at
		return
	var along := at - from
	var length := along.length()
	if length < STEP:
		return
	_last[i] = at
	if not _used:
		_used = true
		visible = true
		multimesh.instance_count = COUNT
		multimesh.visible_instance_count = 0
	var fwd := along / length
	var side := fwd.cross(normal).normalized()
	var xf := Transform3D(Basis(side * WIDTH, normal, -fwd * length), (from + at) * 0.5 + normal * LIFT)
	multimesh.set_instance_transform(_next, xf)
	multimesh.set_instance_custom_data(_next, Color(_now, smoothstep(FROM, FULL, slide), 0, 0))
	_next = (_next + 1) % COUNT
	multimesh.visible_instance_count = mini(maxi(multimesh.visible_instance_count, _next if _next > 0 else COUNT), COUNT)


func _process(delta: float) -> void:
	if _used:
		_now += delta
		(multimesh.mesh as PlaneMesh).material.set_shader_parameter("now", _now)
