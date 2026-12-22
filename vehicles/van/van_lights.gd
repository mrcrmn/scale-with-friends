class_name VanLights
extends Node3D
## Scheinwerfer, Rück- und Bremslichter des Vans. Sitzt jemand am Steuer, gehen sie bei Dunkelheit und
## im Tunnel von selbst an, zur selben Zeit wie beim Verkehr. Jeder Rechner entscheidet das für sich aus
## Uhr, Ort und Sitzen; übers Netz läuft dafür nichts.

const LAMP := Vector3(0.68, 0.72, -2.47)      ## Glas des rechten Scheinwerfers, links gespiegelt
const COLOR := Color("ffe2b0")
const ENERGY := 14.0
const REACH := 42.0
const ANGLE := 34.0
const DOWN := 0.075                           ## rad: Abblendlicht, soll niemandem ins Gesicht leuchten
const OUT := 0.05                             ## rad: jede Lampe schaut etwas nach außen
const GLASS := [0.8, 5.0]                     ## Leuchtkraft der Gläser vorn: aus, an
const TAIL := [0.5, 1.6, 5.0]                 ## hinten: aus, Rücklicht, Bremse
const BRAKING := 2.2                          ## m/s²: so stark verzögert, leuchtet die Bremse auch bei Mitspielern
const STEP := 0.2                             ## s zwischen zwei Blicken auf Uhr und Ort
const FADE := 9.0                             ## 1/s

var lit := false
var beams: Array[SpotLight3D] = []
var _van: Van
var _front: StandardMaterial3D
var _rear: StandardMaterial3D
var _air: TunnelAir
var _wait := 0.0
var _level := 0.0
var _tail := -1.0


func _init(van: Van) -> void:
	_van = van
	name = "VanLights"


func _ready() -> void:
	_front = _own(&"light")
	_rear = _own(&"rear")
	for side: float in [-1.0, 1.0]:
		var l := SpotLight3D.new()
		l.position = Vector3(LAMP.x * side, LAMP.y, LAMP.z)
		l.rotation = Vector3(-DOWN, -OUT * side, 0.0)
		l.light_color = COLOR
		l.spot_range = REACH
		l.spot_angle = ANGLE
		l.spot_angle_attenuation = 1.6
		l.spot_attenuation = 0.9
		l.light_specular = 0.4
		l.light_energy = 0.0
		l.visible = false
		add_child(l)
		beams.append(l)


## Brennt das Licht? closeness: wie tief der Van im Tunnel steckt (TunnelTube.closeness).
static func wanted(driven: bool, hours: float, closeness: float) -> bool:
	return driven and (hours > Traffic.LIGHTS_FROM or hours < Traffic.LIGHTS_TO or closeness > 0.02)


## Tritt gerade jemand auf die Bremse? Der Fahrer weiß es, alle anderen sehen es an der Bewegung.
static func braking(pedal: float, speed: float, slowdown: float) -> bool:
	return pedal > 0.1 or (speed > 1.0 and slowdown > BRAKING)


func _process(dt: float) -> void:
	_wait -= dt
	if _wait <= 0.0:
		_wait = STEP
		lit = wanted(_van.seats.driver() != 0 or _van.scripted, _hours(), _in_tunnel())
	var goal := 1.0 if lit else 0.0
	if _level != goal:
		_level = move_toward(_level, goal, dt * FADE)
		_front.emission_energy_multiplier = lerpf(GLASS[0], GLASS[1], _level)
		for l in beams:
			l.visible = _level > 0.0
			l.light_energy = ENERGY * _level
	var tail: float = TAIL[1] if lit else TAIL[0]
	if _van.seats.driver() != 0 and braking(_van.brake if _van.simulating else 0.0, _van.speed, _van.feel.acc.z):
		tail = TAIL[2]
	if tail != _tail:
		_tail = tail
		_rear.emission_energy_multiplier = tail


func _hours() -> float:
	var w := get_tree().get_first_node_in_group(&"world")
	var sky: Variant = w.get(&"day_night") if w else null
	return sky.clock.hours if sky else 12.0


func _in_tunnel() -> float:
	if _air == null:
		var w := get_tree().get_first_node_in_group(&"world")
		_air = w.find_child("Tunnelhall", true, false) as TunnelAir if w else null
	return _air.at(_van.global_position) if _air else 0.0


## Eigene Fassung eines Leuchtenmaterials für alle Teile des Vans: Die gemeinsame teilen sich viele Modelle.
func _own(material: StringName) -> StandardMaterial3D:
	var shared := ModelLib.material(material)
	var mine := shared.duplicate() as StandardMaterial3D
	for part: StringName in _van.model.parts:
		var mi: MeshInstance3D = _van.model.parts[part]
		for i in mi.mesh.get_surface_count():
			if mi.get_active_material(i) == shared:
				mi.set_surface_override_material(i, mine)
	return mine
