class_name Courier
extends Node3D
## Paketbote (nur Optik): läuft von der Straße zur Garage, klingelt, stellt das
## Paket ab und geht wieder. Bei allen gleich, über fx_all angestoßen.

const SPEED := 2.6
const COLOR := Color("f2b134")   ## gelbe Weste eines Paketdienstes ohne Namen

var _path: Array[Vector3] = []
var _wait := 0.0
var _rang := false
var _body: Node3D
var _t := 0.0


static func walk(parent: Node, to: Vector3) -> Courier:
	var c := Courier.new()
	var start := Vector3(to.x + 5.0, 0.0, Street.Z - Street.WIDTH * 0.5 - 0.6)
	var door := Vector3(to.x + 0.6, 0.0, to.z + 0.7)
	c._path = [door, Vector3(start.x - 9.0, 0.0, start.z)]
	parent.add_child(c)
	c.global_position = start
	return c


func _ready() -> void:
	name = "Courier"
	_body = Node3D.new()
	add_child(_body)
	_body.add_child(Shapes.at(Shapes.capsule(0.3, 1.1, COLOR), Vector3(0, 0.55, 0)))
	_body.add_child(Shapes.at(Shapes.sphere(0.06, Palette.INK), Vector3(-0.1, 0.85, -0.27)))
	_body.add_child(Shapes.at(Shapes.sphere(0.06, Palette.INK), Vector3(0.1, 0.85, -0.27)))
	# Mütze
	_body.add_child(Shapes.at(Shapes.cylinder(0.24, 0.1, Color("3b4a6b")), Vector3(0, 1.12, 0)))
	_body.add_child(Shapes.at(Shapes.box(Vector3(0.3, 0.03, 0.18), Color("3b4a6b"), 0.01), Vector3(0, 1.08, -0.24)))
	# Klemmbrett
	_body.add_child(Shapes.at(Shapes.box(Vector3(0.18, 0.24, 0.02), Palette.CREAM, 0.01), Vector3(0.22, 0.6, -0.25), Vector3(-0.4, 0, 0)))


func _process(delta: float) -> void:
	_t += delta
	if _wait > 0.0:
		_wait -= delta
		_body.position.y = 0.0
		return
	if _path.is_empty():
		queue_free()
		return
	var target := _path[0]
	var to := target - global_position
	to.y = 0.0
	if to.length() < 0.1:
		_path.pop_front()
		if not _rang:
			_rang = true
			_wait = 2.2
			Sfx.play("bell", global_position + Vector3.UP * 1.5, 0.0, 1.0)
		return
	var step := to.normalized() * minf(SPEED * delta, to.length())
	global_position += step
	rotation.y = lerp_angle(rotation.y, atan2(-to.x, -to.z), delta * 8.0)
	_body.position.y = absf(sin(_t * 9.0)) * 0.08
