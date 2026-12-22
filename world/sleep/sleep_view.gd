class_name SleepView
extends Node3D
## Blick aus dem Garagenfenster während der Nacht im Zeitraffer, mit dem Wecker auf der Fensterbank.
## Der Wecker geht immer richtig und klingelt, wenn nachts etwas schiefgeht.

const EYE := Vector3(0.60, 1.30, -2.55)            ## Kamera im Raum …
const LOOK_AT := Vector3(0.63, 1.72, -4.0)         ## … und die Fenstermitte
const FOV := 60.0
const CLOCK := Vector3(0.60, 1.183, -3.925)        ## auf der Fensterbank, zwischen den Pflanzen
const RING := 5.0                                  ## s, die der Wecker klingelt

var camera := Camera3D.new()
var _room: Node3D
var _clock: Node3D
var _hour: Node3D
var _minute: Node3D
var _hammer: Node3D
var _ring := 0.0
var _beat := 0.0
var _t := 0.0


func _init(room: Node3D) -> void:
	_room = room
	name = "Fensterblick"


func _ready() -> void:
	global_transform = _room.global_transform
	SleepSounds.ensure()
	_clock = ModelShelf.take(CotStand.FILE, &"wecker")
	if _clock:
		_clock.position = CLOCK
		_clock.rotation.y = 0.12
		add_child(_clock)
		_hour = _clock.find_child("Stunde", true, false)
		_minute = _clock.find_child("Minute", true, false)
		_hammer = _clock.find_child("Klöppel", true, false)
	camera.fov = FOV
	camera.near = 0.04
	camera.far = 2400.0
	add_child(camera)
	camera.transform = Transform3D.IDENTITY.translated(EYE).looking_at(LOOK_AT)


func show_time(hour: float) -> void:
	if _hour and _minute:
		_hour.rotation.z = -TAU * fmod(hour, 12.0) / 12.0
		_minute.rotation.z = -TAU * fmod(hour, 1.0)


func ring() -> void:
	_ring = RING
	_beat = 0.0


func _process(delta: float) -> void:
	_t += delta
	if _ring <= 0.0 or _clock == null:
		return
	_ring -= delta
	_beat -= delta
	if _beat <= 0.0:
		_beat = 0.96
		Sfx.play(SleepSounds.RATTLE, _clock.global_position, 3.0)
	var on := 1.0 if _ring > 0.0 else 0.0
	_hammer.rotation.z = sin(_t * 95.0) * 0.42 * on
	_clock.position = CLOCK + Vector3(sin(_t * 71.0) * 0.004, absf(sin(_t * 53.0)) * 0.008, 0.0) * on
	_clock.rotation.z = sin(_t * 61.0) * 0.06 * on
