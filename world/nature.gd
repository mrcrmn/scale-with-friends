class_name Nature
extends Node3D
## Zeichnet den NaturePlan: je Kachel (256 m) und Art eine MultiMesh aus dem Bausatz, mit
## Sichtweite je Art (Büsche verschwinden früher als Bäume). Stämme, Kakteen und große Steine
## bekommen Kollision direkt über den PhysicsServer (ein Körper je Kachel, keine Nodes).

const TILE := 256.0
## Sichtweite je Art in Metern (danach blendet die Kachel aus)
const RANGE := {&"tree_round": 900.0, &"tree_pine": 1100.0, &"bush": 320.0, &"rock": 520.0, &"cactus": 650.0}
const FADE := 60.0

var plan: NaturePlan
var _bodies: Array[RID] = []
var _shapes: Array[RID] = []


func _init(nature: NaturePlan) -> void:
	plan = nature
	name = "Natur"


func _ready() -> void:
	var tiles := {}          # Vector2i → {kind → Array[Dictionary]}
	for it in plan.items:
		var p: Vector3 = it.pos
		var key := Vector2i(floori(p.x / TILE), floori(p.z / TILE))
		if not tiles.has(key):
			tiles[key] = {}
		var by_kind: Dictionary = tiles[key]
		if not by_kind.has(it.kind):
			by_kind[it.kind] = []
		by_kind[it.kind].append(it)
	for key: Vector2i in tiles:
		var center := Vector3((key.x + 0.5) * TILE, 0.0, (key.y + 0.5) * TILE)
		var body := _body(center)
		for kind: StringName in tiles[key]:
			_tile(kind, center, tiles[key][kind], body)


func _exit_tree() -> void:
	for b in _bodies:
		PhysicsServer3D.free_rid(b)
	for s in _shapes:
		PhysicsServer3D.free_rid(s)
	_bodies.clear()
	_shapes.clear()


func _tile(kind: StringName, center: Vector3, list: Array, body: RID) -> void:
	var mesh := Kit.mesh(kind)
	if mesh == null:
		push_warning("Natur fehlt im Bausatz: %s" % kind)
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = list.size()
	for i in list.size():
		var it: Dictionary = list[i]
		var s: float = it.scale
		var xf := Transform3D(Basis(Vector3.UP, float(it.yaw)).scaled(Vector3.ONE * s), Vector3(it.pos) - center)
		mm.set_instance_transform(i, xf)
		mm.set_instance_color(i, it.color)
		_collider(kind, Vector3(it.pos), s, body)
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "%s_%d_%d" % [kind, int(center.x), int(center.z)]
	mmi.multimesh = mm
	mmi.position = center
	mmi.visibility_range_end = RANGE.get(kind, 600.0)
	mmi.visibility_range_end_margin = FADE
	mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	if kind == &"bush":
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)


func _body(center: Vector3) -> RID:
	var body := PhysicsServer3D.body_create()
	PhysicsServer3D.body_set_mode(body, PhysicsServer3D.BODY_MODE_STATIC)
	PhysicsServer3D.body_set_collision_layer(body, 1)
	PhysicsServer3D.body_set_collision_mask(body, 0)
	PhysicsServer3D.body_set_space(body, get_world_3d().space)
	PhysicsServer3D.body_set_state(body, PhysicsServer3D.BODY_STATE_TRANSFORM, Transform3D(Basis(), center))
	_bodies.append(body)
	return body


## Kollision: Stamm bzw. Säule als Zylinder, große Steine als flacher Kasten, Büsche gar nicht.
func _collider(kind: StringName, pos: Vector3, s: float, body: RID) -> void:
	var shape := RID()
	var offset := Vector3.ZERO
	match kind:
		&"tree_round", &"tree_pine", &"cactus":
			shape = PhysicsServer3D.cylinder_shape_create()
			var r := (0.3 if kind == &"cactus" else 0.24) * s
			var h := 3.0 * s
			PhysicsServer3D.shape_set_data(shape, {"radius": r, "height": h})
			offset.y = h * 0.5
		&"rock":
			if s < 0.9:
				return
			shape = PhysicsServer3D.box_shape_create()
			PhysicsServer3D.shape_set_data(shape, Vector3(2.2, 1.0, 1.8) * s * 0.5)
			offset.y = 0.35 * s
		_:
			return
	_shapes.append(shape)
	var center: Vector3 = PhysicsServer3D.body_get_state(body, PhysicsServer3D.BODY_STATE_TRANSFORM).origin
	PhysicsServer3D.body_add_shape(body, shape, Transform3D(Basis(), pos + offset - center))
