class_name CableDemo
extends Node
## --cable: führt das Stromkabel des Garagen-Racks ohne Eingaben vor (Aussehen, Netzwerk).
##   coil     aufgerollt neben dem Rack
##   plugged  eingesteckt
##   hand     der eigene Blob nimmt den Stecker und geht ein paar Schritte
##   box      er zieht das Kabel um eine Kiste
##   plug     er trägt den Stecker zur Leiste am Tor und steckt ihn ein
## Danach gehört der Blob wieder dem Spieler.

const MODES: Array[String] = ["coil", "plugged", "hand", "box", "plug"]
const BOX := Vector3(1.1, 0.35, -0.6)
const WAYS := {
	"hand": [Vector2(1.9, -1.4), Vector2(1.2, -0.4)],
	"box": [Vector2(1.9, -1.8), Vector2(0.3, -1.7), Vector2(0.1, 0.5), Vector2(1.6, 0.5)],
	"plug": [Vector2(1.9, -1.2), Vector2(2.1, 1.6), Vector2(2.4, 2.4)],
}
const NEAR := 0.2
## So lange zeigt der Blick zum Schluss auf das Kabel
const SHOW := 1.0

var world: Node
var mode := ""

var _way: Array = []
var _wait := 1.5
var _grabbed := false
var _shown := 0.0


func _init(w: Node, m: String) -> void:
	world = w
	mode = m
	_way = (WAYS.get(m, []) as Array).duplicate()


## Steckt das Rack bei dieser Vorführung von Anfang an?
static func starts_plugged(m: String) -> bool:
	return m == "" or m == "plugged"


func _ready() -> void:
	if mode == "box" and Net.is_host():
		world.spawn_prop(world.make_item(&"kiste_server"), Transform3D(Basis(), BOX))


func _physics_process(delta: float) -> void:
	var b: Blob = world.local_blob
	if b == null:
		return
	_wait -= delta
	if _wait > 0.0:
		return
	b.bot = true
	var c: RackCord = world.cords.cord_at(0)
	if _way.is_empty():
		_look(b, _sight(c))
		_shown += delta
		if _shown > SHOW:
			b.bot = false
			set_physics_process(false)
		return
	if not _grabbed:
		if _go(b, Vector2(2.2, -2.1)):
			_grabbed = true
			c.target.interact(b)
		return
	if not _go(b, _way[0]):
		return
	_way.pop_front()
	if not _way.is_empty():
		return
	if mode == "plug":
		var strip: PowerStripVisual = world.cords.strip_of(c.rack, 2)
		world.cords.request_plug(c, strip, 1)


func _sight(c: RackCord) -> Vector3:
	match mode:
		"box", "hand":
			return _middle(c)
		"plug":
			return c.plug_position()
	return c.rack.global_transform * RackCord.COIL


func _middle(c: RackCord) -> Vector3:
	var sum := Vector3.ZERO
	for p in c.cable.rope.pos:
		sum += p
	return sum / c.points()


func _go(b: Blob, to: Vector2) -> bool:
	var way := Vector3(to.x - b.global_position.x, 0, to.y - b.global_position.z)
	if way.length() < NEAR:
		b.bot_wish = Vector3.ZERO
		return true
	b.bot_wish = way.normalized() * 0.7
	b.look_yaw = lerp_angle(b.look_yaw, atan2(-way.x, -way.z), 0.06)
	return false


func _look(b: Blob, at: Vector3) -> void:
	var d := at - (b.global_position + Vector3.UP * Blob.EYE_HEIGHT)
	b.look_yaw = atan2(-d.x, -d.z)
	b.look_pitch = atan2(d.y, Vector2(d.x, d.z).length())
