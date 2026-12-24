class_name BoatLights
extends Node3D
## Positionslichter: rot links, grün rechts, weiß rundum, dazu ein Scheinwerfer nach vorn. Sie gehen bei
## Dunkelheit an, sobald jemand am Steuer sitzt, zur selben Zeit wie beim Van. Jeder Rechner entscheidet selbst.

const GLOW := 5.5
const FADE := 5.0
const STEP := 0.3
const NAMES: Array[StringName] = [&"LampWhite", &"LampStarboard", &"LampPort", &"SearchBulb"]
## Scheinwerfer je Boot: Ort, Energie, Reichweite; ohne Eintrag keiner
const BEAMS := {&"dinghy": [Vector3(0, 0.62, -1.72), 5.0, 26.0], &"workboat": [Vector3(0, 2.56, -1.30), 16.0, 48.0]}

var lit := false
var _boat: Boat
var _mats: Array[StandardMaterial3D] = []
var _dim := PackedFloat32Array()
var _beam: SpotLight3D
var _round: OmniLight3D
var _level := 0.0
var _wait := 0.0


func _init(boat: Boat) -> void:
	_boat = boat
	name = "Lichter"


func _ready() -> void:
	for id in NAMES:
		var mi := _boat.model.part(id)
		if mi == null:
			continue
		for i in mi.mesh.get_surface_count():
			var m := mi.get_active_material(i) as StandardMaterial3D
			if m and m.emission_enabled:
				m = m.duplicate()
				mi.set_surface_override_material(i, m)
				_mats.append(m)
				_dim.append(m.emission_energy_multiplier)
	if BEAMS.has(_boat.tune.id):
		var b: Array = BEAMS[_boat.tune.id]
		_beam = SpotLight3D.new()
		_beam.position = b[0]
		_beam.rotation.x = -0.13
		_beam.light_color = Color("ffe8c4")
		_beam.spot_range = b[2]
		_beam.spot_angle = 30.0
		_beam.spot_attenuation = 0.9
		_beam.visible = false
		add_child(_beam)
	var white := _boat.model.part(&"LampWhite")
	_round = OmniLight3D.new()
	_round.position = (white.position if white else Vector3(0, 1.2, 1)) + Vector3(0, 0.12, 0)
	_round.light_color = Color("fff1cc")
	_round.omni_range = 5.0
	_round.omni_attenuation = 1.4
	_round.visible = false
	add_child(_round)


func _process(dt: float) -> void:
	_wait -= dt
	if _wait <= 0.0:
		_wait = STEP
		lit = VanLights.wanted(_boat.seats.driver() != 0 or not _boat.auto_input.is_empty(), hours(self), 0.0)
	var goal := 1.0 if lit else 0.0
	if _level == goal:
		return
	_level = move_toward(_level, goal, dt * FADE)
	for i in _mats.size():
		_mats[i].emission_energy_multiplier = lerpf(_dim[i], GLOW, _level)
	_round.visible = _level > 0.0
	_round.light_energy = 0.55 * _level
	if _beam:
		_beam.visible = _level > 0.0
		_beam.light_energy = float(BEAMS[_boat.tune.id][1]) * _level


static func hours(node: Node) -> float:
	var w := node.get_tree().get_first_node_in_group(&"world")
	var sky: Variant = w.get(&"day_night") if w else null
	return sky.clock.hours if sky else 12.0
