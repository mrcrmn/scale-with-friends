class_name BeeperCall
extends Node
## „The Beep“ gibt auch zu Hause keine Ruhe: Der gefundene Rauchmelder piept alle paar Minuten weiter, egal
## ob er im Regal steht oder in einer Tasche steckt. Jeder Rechner hört das für sich.

const EVERY := Vector2(70.0, 160.0)   ## s bis zum nächsten Piepsen
const ID := &"beeper"

var world: Node
var _wait := 45.0
var _voice := AudioStreamPlayer3D.new()


func _init(w: Node) -> void:
	world = w
	name = "Piepser"


func _ready() -> void:
	_voice.stream = BeepStump.chirp()
	_voice.unit_size = 4.0
	_voice.max_distance = 30.0
	_voice.volume_db = -14.0
	_voice.bus = Sfx.BUS_WORLD
	add_child(_voice)


func _process(dt: float) -> void:
	_wait -= dt
	if _wait > 0.0:
		return
	_wait = randf_range(EVERY.x, EVERY.y)
	var at := where()
	if at != Vector3.INF:
		_voice.global_position = at
		_voice.play()


## Wo er gerade ist: als Gegenstand in der Welt oder in der eigenen Tasche; INF, wenn nirgends.
func where() -> Vector3:
	for p: Variant in (world.get("props") as Dictionary if world.get("props") else {}).values():
		if is_instance_valid(p) and p is Prop and (p as Prop).data.id == ID:
			return (p as Prop).global_position
	var b: Blob = world.local_blob
	if is_instance_valid(b) and b.inventory.all_items().any(func(it: ItemInstance) -> bool: return it.data.id == ID):
		return b.global_position + Vector3.UP * 0.6
	return Vector3.INF
