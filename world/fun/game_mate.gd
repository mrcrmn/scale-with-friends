class_name GameMate
extends Node3D
## Figur, die für einen Bot mitspielt: läuft an ihren Platz und dreht sich zum Spiel. Ein BlobVisual
## ohne Physik; was sie tut, entscheidet der Host, wo sie steht, sagt ihr das Spiel.

const SPEED := 4.4

var visual: BlobVisual
var id := -1
var _title := ""
var _hat := &""
var _pace := 0.0


## who: [Name, Farbe, Hut]; at: Platz, an dem sie erscheint (Koordinaten des Orts)
func _init(bot: int, who: Array, at: Vector3, yaw: float) -> void:
	id = bot
	_title = who[0]
	_hat = who[2]
	name = "Mitspieler%d" % -bot
	position = at
	rotation.y = yaw
	visual = BlobVisual.new(who[1], self)
	visual.hat = _hat
	add_child(visual)


func _ready() -> void:
	visual.set_name_tag(_title)
	Sfx.play("pop", global_position + Vector3.UP, -8.0, 0.8)
	visual.squash(4.0)


func go() -> void:
	Sfx.play("pop", global_position + Vector3.UP, -10.0, 1.1)
	queue_free()


## post: [Platz, wohin er schaut] oder [] (bleibt stehen); intern: trägt den Praktikanten-Hut
func step(delta: float, post: Array, intern: bool) -> void:
	visual.restyle(visual.color, InternSync.HAT if intern else _hat)
	if post.is_empty():
		_pace = 0.0
		return
	var way: Vector3 = post[0] - position
	var far := Vector2(way.x, way.z).length()
	_pace = move_toward(_pace, SPEED if far > 0.04 else 0.0, delta * 16.0)
	position = position.move_toward(post[0], minf(_pace, far * 9.0) * delta)
	var look: Vector3 = way if far > 1.4 else post[1] - position
	if Vector2(look.x, look.z).length() > 0.05:
		rotation.y = lerp_angle(rotation.y, atan2(-look.x, -look.z), 1.0 - exp(-delta * 9.0))
