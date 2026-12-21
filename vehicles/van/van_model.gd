class_name VanModel
extends Node3D
## Der Van als Baukasten: lädt assets/models/van.glb (tools/blender/build_van.py) und hält jedes
## Bauteil einzeln beweglich. Die Lage eines Teils setzt sich zusammen aus Ruhelage (Blender),
## Bewegung (Aufhängung, Türen, Lenkrad) und Verschiebung der Explosionsansicht.

const FILE := "van.glb"
## Ebenen wie in Blender, von innen nach außen
enum Layer { CHASSIS, SUSPENSION, WHEELS, FLOOR, CABIN, BODY, PANELS }

## Offene Türen und Klappen: Drehwinkel (rad) bzw. Weg der Schiebetür
const GATE_OPEN := -1.75
const HOOD_OPEN := 0.95
const DOOR_OPEN := 1.05
const SLIDE_OUT := 0.075
const SLIDE_BACK := 0.94

var parts := {}                 ## Name → MeshInstance3D
var _rest := {}                 ## Name → Ruhelage (im Elternteil)
var _pose := {}                 ## Name → Lage ohne Explosionsansicht
var _vec := {}                  ## Name → Verschiebung bei voller Explosionsansicht
var _layer := {}

## Stand der Explosionsansicht: 0 zusammengebaut, 1 ganz auseinander
var explosion := 0.0:
	set(value):
		if is_equal_approx(value, explosion):
			return
		explosion = value
		for part: StringName in parts:
			_apply(part)
		_shadows()


func _init() -> void:
	name = "Body"
	var root := ModelLib.scene(FILE)
	if root == null:
		return
	for mi in ModelLib.meshes(root):
		var part := StringName(mi.name)
		var extras: Dictionary = mi.get_meta("extras", {})
		var v: Array = extras.get("explode", [0.0, 0.0, 0.0])
		parts[part] = mi
		_rest[part] = mi.transform
		_pose[part] = mi.transform
		_vec[part] = Vector3(v[0], v[1], v[2])
		_layer[part] = int(extras.get("layer", Layer.BODY))
	for part: StringName in parts:
		var mi: MeshInstance3D = parts[part]
		if mi.get_parent() is MeshInstance3D:
			continue   # Scheiben bleiben an ihrer Tür
		mi.owner = null
		mi.get_parent().remove_child(mi)
		add_child(mi)
	root.free()
	_shadows()


func part(part_name: StringName) -> MeshInstance3D:
	return parts.get(part_name)


func layer_of(part_name: StringName) -> int:
	return _layer.get(part_name, Layer.BODY)


func explode_vector(part_name: StringName) -> Vector3:
	return _vec.get(part_name, Vector3.ZERO)


func rest(part_name: StringName) -> Transform3D:
	return _rest.get(part_name, Transform3D())


## Aktuelle Lage ohne Explosionsansicht.
func pose_of(part_name: StringName) -> Transform3D:
	return _pose.get(part_name, Transform3D())


## Bauteil gegenüber seiner Ruhelage bewegen (motion in Fahrzeugkoordinaten).
func move(part_name: StringName, motion: Transform3D) -> void:
	if parts.has(part_name):
		_pose[part_name] = motion * (_rest[part_name] as Transform3D)
		_apply(part_name)


## Bauteil direkt an eine Lage setzen (Räder und Radträger, Ursprung in der Nabe).
func place_part(part_name: StringName, xf: Transform3D) -> void:
	if parts.has(part_name):
		_pose[part_name] = xf
		_apply(part_name)


## Bauteil um seinen Ursprung drehen (Scharnier, Lenksäule), turn in lokalen Achsen.
func turn(part_name: StringName, basis: Basis) -> void:
	if parts.has(part_name):
		_pose[part_name] = (_rest[part_name] as Transform3D) * Transform3D(basis, Vector3.ZERO)
		_apply(part_name)


## Tür, Klappe oder Haube auf Stand t bringen (0 zu, 1 offen).
func open_part(part_name: StringName, t: float) -> void:
	match part_name:
		&"Tailgate":
			turn(part_name, Basis(Vector3.RIGHT, GATE_OPEN * t))
		&"Hood":
			turn(part_name, Basis(Vector3.RIGHT, HOOD_OPEN * t))
		&"DoorL":
			turn(part_name, Basis(Vector3.UP, -DOOR_OPEN * t))
		&"DoorR":
			turn(part_name, Basis(Vector3.UP, DOOR_OPEN * t))
		&"SlideDoor":
			move(part_name, Transform3D(Basis(), slide_path(t)))


## Schiebetür: erst ein Stück nach außen, dann an der Bordwand entlang nach hinten.
static func slide_path(t: float) -> Vector3:
	return Vector3(SLIDE_OUT * smoothstep(0.0, 0.22, t), 0.0, SLIDE_BACK * smoothstep(0.1, 1.0, t))


func _apply(part_name: StringName) -> void:
	var xf: Transform3D = _pose[part_name]
	xf.origin += ExplodedView.offset(_vec[part_name], _layer[part_name], Layer.size(), explosion)
	(parts[part_name] as MeshInstance3D).transform = xf


## Zusammengebaut wirft nur die Hülle Schatten; was darunter steckt, kostet dann nichts extra.
func _shadows() -> void:
	var apart := explosion > 0.001
	for part_name: StringName in parts:
		var inside: bool = _layer[part_name] in [Layer.CHASSIS, Layer.SUSPENSION, Layer.CABIN]
		(parts[part_name] as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF \
			if inside and not apart else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
