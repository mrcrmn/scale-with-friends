class_name HouseDoor
extends Node3D
## Eine Tür der WG: Blatt an der Angel, E öffnet und schließt. Fest ist sie nur, solange sie ganz zu
## ist; ein offenes Blatt lässt jeden durch, auch mit einer Kiste im Arm. Der Host entscheidet
## (HouseSync), Maße und Winkel stehen in HousePlan.DOORS.

const SECONDS := 0.45

var house: House42
var index := 0
var open := false
var _amount := 0.0             ## 0 = zu, 1 = offen
var _leaf := Node3D.new()
var _data: Dictionary
var _collider := CollisionShape3D.new()


func _init(h: House42, i: int, model: MeshInstance3D) -> void:
	house = h
	index = i
	_data = HousePlan.DOORS[i]
	name = "Tuer_%s" % _data.id
	position = Vector3(_data.hinge.x, HousePlan.FLOOR, _data.hinge.y)
	_leaf.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_leaf)
	_leaf.add_child(model)
	var size := Vector3(_data.size.x, _data.size.y, 0.1)
	_leaf.add_child(House42.touch(size, Vector3(size.x * 0.5, size.y * 0.5, 0)))
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	body.rotation.y = deg_to_rad(_data.shut)
	var shape := BoxShape3D.new()
	shape.size = size
	_collider.shape = shape
	_collider.position = Vector3(size.x * 0.5, size.y * 0.5, 0)
	_collider.disabled = true
	body.add_child(_collider)
	add_child(body)
	_apply()


func interaction_prompt(_blob: Node) -> String:
	return tr("E: Close door") if open else tr("E: Open door")


func interact(_blob: Node) -> void:
	house.ask(index, not open)


func set_open(v: bool, instant := false) -> void:
	if v == open and not instant:
		return
	open = v
	if instant:
		_amount = 1.0 if open else 0.0
		_apply()
	else:
		Sfx.play("clack", middle(), -9.0, 1.15 if open else 0.8)
	set_process(true)


## Ganz zu, man sieht nicht mehr hindurch (MirrorRoom).
func is_shut() -> bool:
	return _amount == 0.0


## Mitte der Türöffnung in der Welt.
func middle() -> Vector3:
	var a := deg_to_rad(_data.shut)
	return to_global(Vector3(cos(a), 0, -sin(a)) * _data.size.x * 0.5 + Vector3.UP * 1.0)


## Steht niemand (und nichts) in der Öffnung?
func is_free() -> bool:
	if not is_inside_tree():
		return true
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = _collider.shape
	q.transform = _collider.global_transform
	q.collision_mask = 2 | 4 | 16
	return get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()


func _process(delta: float) -> void:
	var goal := 1.0 if open else 0.0
	if _amount != goal:
		_amount = move_toward(_amount, goal, delta / SECONDS)
		_apply()
	# Erst fest, wenn das Blatt zu und die Öffnung frei ist: Sonst klemmt jemand darin fest
	var solid := _amount == 0.0 and (not _collider.disabled or is_free())
	_collider.disabled = not solid
	if _amount == goal and solid != open:
		set_process(false)


func _apply() -> void:
	_leaf.rotation.y = deg_to_rad(lerpf(_data.shut, _data.open, smoothstep(0.0, 1.0, _amount)))
