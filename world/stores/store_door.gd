class_name StoreDoor
extends Node3D
## Automatische Schiebetür: Zwei Glasflügel fahren auf, sobald jemand vor der Tür steht, und wieder zu, wenn
## niemand mehr in der Nähe ist. Das entscheidet jeder Rechner für sich, alle sehen ja dieselben Blobs.
## Ursprung wie StorePlan: Boden in der Mitte der Fassade, innen ist −Z.

const FILE := "store_kit.glb"
const HALF := 0.85                          ## halbe lichte Breite, wie DOOR in tools/blender/store_parts.py
const HIGH := 2.33
const LEAF := 0.44                          ## halbe Breite eines Flügels
const TRAVEL := 0.90
const RUNS_AT := -0.30                      ## z der Laufschiene, innen vor der Wand
const SECONDS := 0.42
const STAY := 0.9                           ## s bleibt sie offen, nachdem der Letzte gegangen ist
## So weit schaut der Sensor vor und hinter die Tür: Wer rennt, soll nicht bremsen müssen
const EYE := Vector3(1.7, 2.6, 2.9)         ## halbe Breite, Höhe, Tiefe je Seite

signal opened                               ## für den Gong und den Blick des Verkäufers

var _amount := 0.0                          ## 0 = zu, 1 = offen
var _stay := 0.0
var _leaves: Array[Node3D] = []
var _collider := CollisionShape3D.new()


func _init() -> void:
	name = "Schiebetuer"
	var track := ModelShelf.take(FILE, &"Track")
	track.position = Vector3(0, StorePlan.FLOOR - 0.02, RUNS_AT)
	BakedMesh.bake(track)
	add_child(track)
	for part: StringName in [&"LeafL", &"LeafR"]:
		var leaf := ModelShelf.take(FILE, part)
		BakedMesh.bake(leaf)
		leaf.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		var glass := ModelShelf.take(FILE, &"LeafGlass")
		glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		leaf.add_child(glass)
		add_child(leaf)
		_leaves.append(leaf)
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	var shape := BoxShape3D.new()
	shape.size = Vector3(HALF * 2.0 + 0.1, HIGH, 0.08)
	_collider.shape = shape
	_collider.position = Vector3(0, StorePlan.FLOOR + HIGH * 0.5, RUNS_AT)
	body.add_child(_collider)
	add_child(body)
	_apply()


## Steht dieser Punkt (Koordinaten der Tür) im Blick des Sensors?
static func sees(p: Vector3) -> bool:
	return absf(p.x) < EYE.x and absf(p.z - RUNS_AT) < EYE.z and p.y > -1.0 and p.y < EYE.y


func is_open() -> bool:
	return _amount > 0.6


func amount() -> float:
	return _amount


func _process(delta: float) -> void:
	step(delta, _wanted())


func _wanted() -> bool:
	for b: Node3D in get_tree().get_nodes_in_group(&"blobs"):
		if sees(to_local(b.global_position)):
			return true
	return _amount > 0.0 and not _is_free()   # eine Kiste in der Tür hält sie auf


## Ein Schritt der Bewegung; ohne Baum und ohne Blobs prüfbar.
func step(delta: float, wanted: bool) -> void:
	_stay = STAY if wanted else maxf(_stay - delta, 0.0)
	var goal := 1.0 if _stay > 0.0 else 0.0
	if goal == _amount:
		if goal == 0.0 and _collider.disabled and _is_free():
			_collider.disabled = false        # erst fest, wenn niemand mehr in der Öffnung steht
		return
	if is_inside_tree():
		if goal > _amount and _amount == 0.0:
			Sfx.play("whoosh", global_position + Vector3.UP, -17.0, 0.62)
			opened.emit()
		elif goal < _amount and _amount == 1.0:
			Sfx.play("whoosh", global_position + Vector3.UP, -20.0, 0.5)
	_collider.disabled = true
	_amount = move_toward(_amount, goal, delta / SECONDS)
	if _amount == 0.0 and is_inside_tree():
		Sfx.play("clack", global_position + Vector3.UP, -20.0, 0.75)
	_apply()


func _apply() -> void:
	var way := smoothstep(0.0, 1.0, _amount) * TRAVEL
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		_leaves[i].position = Vector3(side * (LEAF + way), StorePlan.FLOOR, RUNS_AT)


func _is_free() -> bool:
	if not is_inside_tree():
		return true
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = _collider.shape
	q.transform = _collider.global_transform
	q.collision_mask = 2 | 4 | 16
	return get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()
