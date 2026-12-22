class_name SignLamps
extends Node3D
## Strahler über einem Schild: Die Lampen selbst stecken im Modell (Material „light“), hier kommt
## nachts ihr Licht dazu, je Lampe ein kleiner Kegel schräg nach unten auf die Tafel. Schaltet wie
## die übrigen Außenlampen (PorchLights.ON bis OFF). Ohne Fenster entsteht kein Licht.

const ENERGY := 5.0
const ANGLE := 52.0
const FADE := [70.0, 25.0]             ## m: ab hier blendet das Licht aus, Länge des Übergangs

var _at: PackedVector3Array
var _aim: float
var _lights: Array[SpotLight3D] = []
var _game: Node
var _wait := 0.0
var _level := -1.0


## at: Orte der Lampengläser, aim: Höhe der Schildmitte darunter; die Tafel liegt bei z = 0,
## die Lampen davor.
func _init(at: PackedVector3Array, aim: float) -> void:
	name = "Schildstrahler"
	_at = at
	_aim = aim


func _ready() -> void:
	set_process(false)
	if DisplayServer.get_name() == "headless":
		return
	_game = get_node_or_null(^"/root/Game")
	for p in _at:
		var l := SpotLight3D.new()
		# Etwas weiter weg als das Glas, sonst brennt direkt darunter ein Fleck in die Tafel
		l.position = p + Vector3(0, 0.05, 0.12)
		l.basis = Basis.looking_at(Vector3(p.x, _aim, 0.0) - l.position)
		l.light_color = PorchLights.COLOR
		l.spot_range = 3.0
		l.spot_angle = ANGLE
		l.spot_angle_attenuation = 0.8
		l.spot_attenuation = 0.6
		l.light_specular = 0.1
		l.distance_fade_enabled = true
		l.distance_fade_begin = FADE[0]
		l.distance_fade_length = FADE[1]
		add_child(l)
		_lights.append(l)
	set_process(not _lights.is_empty())
	update(_game.sim.clock.hours if _game and _game.sim else 12.0)


func _process(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = PorchLights.STEP
	update(_game.sim.clock.hours if _game and _game.sim else 12.0)


func update(hours: float) -> void:
	var level := PorchLights.glow(hours, PorchLights.ON, PorchLights.OFF)
	if level == _level:
		return
	_level = level
	for l in _lights:
		l.visible = level > 0.0
		l.light_energy = ENERGY * level
