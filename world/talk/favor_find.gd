class_name FavorFind
extends Area3D
## Gesuchtes zu einem Gefallen: die Katze Nr. 11. Sie liegt nur da, solange jemand sie sucht, und zwar
## am wärmsten Ort der Straße, oben auf dem Rack in der Garage. Auf jedem Rechner nach dem Buch gestellt.

const MODEL := &"cat_loaf"
const PET := &"garage_cat"       ## die Katze im Körbchen der Garage: Es ist dieselbe
const COAT := Color("e0a25c")
const TAIL_S := 3.4              ## s je Atemzug
const EDGE := 0.27               ## so weit vorn liegt sie auf dem Rack (m), sonst sähe man sie von unten nicht
const BESIDE := 1.0              ## ohne Rack: vor dem abgeklebten Platz

var talk: TalkSync
var favor: FavorData
var _cat := Node3D.new()
var _t := 0.0


func _init(sync: TalkSync, f: FavorData) -> void:
	talk = sync
	favor = f
	name = "Fund_" + f.id
	collision_layer = 0
	collision_mask = 0
	monitoring = false
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.75, 0.8, 0.85)     # ragt vorn über die Kante, damit der Blick von unten sie trifft
	col.shape = shape
	col.position = Vector3(0.0, 0.1, 0.07)
	add_child(col)
	add_child(_cat)


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var meshes := HomesDecor.baked(MODEL, COAT, FacadePlan.FILE)
	for kind: String in meshes:
		var mi := MeshInstance3D.new()
		mi.mesh = MeshSource.drawable(meshes[kind])
		mi.material_override = Kit.material("tint")
		_cat.add_child(mi)
	talk.book_changed.connect(_update)
	_update()


## Oben auf dem Rack; steht noch keins, wartet sie davor auf dem Boden (der Platz fängt sonst den Blick ab).
static func place(world: Node, _id: StringName) -> Transform3D:
	var rack: Rack = world.garage.rack
	var at := rack.global_transform
	if not rack.built:
		return at * Transform3D(Basis(), Vector3(0.0, 0.0, BESIDE))
	return at * Transform3D(Basis(), Vector3(0.0, Rack.HEIGHT, EDGE))


func _update() -> void:
	var state := talk.book.state(favor.id)
	visible = state == FavorBook.State.OPEN
	# Solange Nr. 11 vermisst wird, ist das Körbchen leer; danach schläft er wieder darin
	for pet: Node3D in get_tree().get_nodes_in_group(PET):
		pet.visible = not state in [FavorBook.State.OPEN, FavorBook.State.READY]
	collision_layer = 1 if visible else 0
	set_process(visible)


func _process(delta: float) -> void:
	_t += delta
	global_transform = place(talk.world, favor.id)
	_cat.scale = Vector3(1.0, 1.0 + 0.03 * sin(_t * TAU / TAIL_S), 1.0) * 1.25


func interaction_prompt(_blob: Node) -> String:
	return tr("E: Send Eleven home")


func interact(_blob: Node) -> void:
	talk.found(favor.id)
