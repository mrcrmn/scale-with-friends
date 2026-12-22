class_name Nature
extends Node3D
## Zeichnet den NaturePlan: je Kachel (256 m) und Form eine MultiMesh aus dem Bausatz, mit
## Sichtweite je Art (Büsche verschwinden früher als Bäume). In der Ferne nimmt Godot je Kachel
## die gröberen Stufen, die der Import der .glb anlegt, und seltene Formen stehen dort als ihre
## Grundform (VariantForm.far): So kosten viele Formen nur in der Nähe Zeichenaufrufe. Stämme, Kakteen, Stümpfe und große Steine
## bekommen Kollision direkt über den PhysicsServer (ein Körper je Kachel, keine Nodes).
## Gras und Blumen rund um die Kamera zeichnet Meadow.

const TILE := 256.0
## Sichtweite je Art in Metern (danach blendet die Kachel aus)
const RANGE := {&"tree_round": 900.0, &"tree_pine": 1100.0, &"bush": 320.0, &"rock": 520.0, &"cactus": 650.0,
	&"reed": 380.0, &"stump": 260.0}
const FADE := 60.0
const NEAR := 235.0              ## bis hierher (Mitte der Kachel) stehen alle Formen, dahinter die Grundformen
const NO_SHADOW := [&"bush", &"reed"]
## Wind je Art: [Ausschlag je Meter, darunter steht alles still]
const WIND := {&"tree_round": [0.012, 1.6], &"tree_pine": [0.009, 1.2], &"bush": [0.02, 0.1], &"reed": [0.05, 0.0]}

var plan: NaturePlan
var ground: GroundPlan
var _bodies: Array[RID] = []
var _shapes: Array[RID] = []


func _init(nature: NaturePlan, ground_plan: GroundPlan) -> void:
	plan = nature
	ground = ground_plan
	name = "Natur"


func _ready() -> void:
	var tiles := Instances.tiles(plan.items, TILE)
	for key: Vector2i in tiles:
		var center := Instances.center(key, TILE)
		var body := _body(center)
		var groups := {}             # Grundform → {Form → Einträge}
		for piece: StringName in tiles[key]:
			var list: Array = tiles[key][piece]
			for it: Dictionary in list:
				_collider(it, body)
			var far: StringName = list[0].form.far if list[0].form.far != &"" else piece
			if not groups.has(far):
				groups[far] = {}
			groups[far][piece] = list
		for far: StringName in groups:
			_tile(far, center, groups[far])
	if not Args.is_headless():
		add_child(Meadow.new(MeadowPlan.new(plan, ground)))


func _exit_tree() -> void:
	for b in _bodies:
		PhysicsServer3D.free_rid(b)
	for s in _shapes:
		PhysicsServer3D.free_rid(s)
	_bodies.clear()
	_shapes.clear()


## Alle Formen, die in der Ferne dieselbe Grundform haben: nah jede für sich, dahinter alle zusammen.
func _tile(far: StringName, center: Vector3, forms: Dictionary) -> void:
	var kind: StringName = forms.values()[0][0].kind
	var mat: Material = Instances.material.callv(WIND.get(kind, []))
	var nodes: Array[MultiMeshInstance3D] = []
	for piece: StringName in forms:
		nodes.append(Instances.batch(piece, forms[piece], center, mat))
	var swaps := forms.size() > 1 or not forms.has(far)
	if swaps:
		var all := []
		for list: Array in forms.values():
			all.append_array(list)
		nodes.append(Instances.batch(far, all, center, mat))
	# Derselbe Kasten für alle, damit Nah und Fern im selben Augenblick wechseln
	var box := nodes[-1].get_aabb()
	for mmi in nodes:
		box = box.merge(mmi.get_aabb())
	for mmi in nodes:
		mmi.custom_aabb = box
		if swaps and mmi != nodes[-1]:
			mmi.visibility_range_end = NEAR
		else:
			Instances.limit(mmi, RANGE.get(kind, 600.0), FADE)
			mmi.visibility_range_begin = NEAR if swaps else 0.0
		if kind in NO_SHADOW:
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


## Kollision: Stamm, Säule und Stumpf als Zylinder, große Steine als flacher Kasten, Rest gar nicht.
func _collider(it: Dictionary, body: RID) -> void:
	var s: float = it.scale
	var shape := RID()
	var offset := Vector3.ZERO
	match it.kind:
		&"tree_round", &"tree_pine", &"cactus":
			shape = PhysicsServer3D.cylinder_shape_create()
			var r := (0.3 if it.kind == &"cactus" else 0.24) * s * float(it.form.girth)
			var h := 3.0 * s
			PhysicsServer3D.shape_set_data(shape, {"radius": r, "height": h})
			offset.y = h * 0.5
		&"stump":
			shape = PhysicsServer3D.cylinder_shape_create()
			PhysicsServer3D.shape_set_data(shape, {"radius": 0.32 * s, "height": 0.44 * s})
			offset.y = 0.22 * s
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
	PhysicsServer3D.body_add_shape(body, shape, Transform3D(Basis(), it.pos + offset - center))
