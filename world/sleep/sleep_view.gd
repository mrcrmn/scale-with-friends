class_name SleepView
extends Node3D
## Blick aus dem Garagenfenster während der Nacht im Zeitraffer, mit dem Wecker auf der Fensterbank.
## Der Wecker geht immer richtig und klingelt, wenn nachts etwas schiefgeht.

const EYE := Vector3(0.62, 1.34, -2.55)            ## Kamera im Raum …
const LOOK_AT := Vector3(0.63, 1.60, -4.0)         ## … und knapp unter die Fenstermitte
const FOV := 53.0
const PANE := Rect2(0.0, 1.18, 1.25, 0.94)         ## lichte Öffnung in der Rückwand (WIN in build_garage.py)
const PANE_Z := -4.085                             ## gleich vor dem Glas
const NIGHT_LAMPS := 0.025                         ## so viel bleibt von den Lampen, wenn alle schlafen
const SKY := preload("res://world/sleep/night_window.gdshader")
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
var _pane := MeshInstance3D.new()
var _glow := OmniLight3D.new()                     ## Licht, das durchs Fenster hereinfällt
var _lamps := {}                                   ## Lampe → Helligkeit, solange man hinausschaut
var _walls := {}                                   ## Raumlicht → [Farbe, Helligkeit]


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
	_build_sky()


func _build_sky() -> void:
	var quad := QuadMesh.new()
	quad.size = PANE.size
	var mat := ShaderMaterial.new()
	mat.shader = SKY
	mat.render_priority = 1               # nach dem Glas, sonst liegt dessen Schleier darüber
	mat.set_shader_parameter(&"aspect", PANE.size.x / PANE.size.y)
	quad.material = mat
	_pane.mesh = quad
	_pane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_pane.position = Vector3(PANE.get_center().x, PANE.get_center().y, PANE_Z)
	_pane.visible = false
	add_child(_pane)
	_glow.position = Vector3(PANE.get_center().x, PANE.end.y - 0.3, PANE_Z + 0.32)
	_glow.omni_range = 2.6
	_glow.omni_attenuation = 1.3
	_glow.visible = false
	add_child(_glow)


## Hinausschauen: Im Raum geht das Licht aus, draußen zieht die Nacht vorbei. Danach ist alles wie vorher.
func gaze(on: bool) -> void:
	_pane.visible = on
	_glow.visible = on
	if on:
		camera.current = true
		for l: Light3D in _room.find_children("*", "Light3D", true, false):
			_lamps[l] = l.light_energy
			l.light_energy *= NIGHT_LAMPS
		for p: ReflectionProbe in _room.find_children("*", "ReflectionProbe", true, false):
			_walls[p] = [p.ambient_color, p.ambient_color_energy]
		return
	for l: Variant in _lamps:
		if is_instance_valid(l):
			l.light_energy = _lamps[l]
	for p: Variant in _walls:
		if is_instance_valid(p):
			p.ambient_color = _walls[p][0]
			p.ambient_color_energy = _walls[p][1]
	_lamps.clear()
	_walls.clear()


## Farbe und Stärke des Lichts, das um diese Zeit durchs Fenster fällt.
static func outside_light(hour: float) -> Color:
	var h := fposmod(hour - 18.0, 24.0)
	var dusk := 1.0 - smoothstep(2.4, 4.6, h)
	var dawn := smoothstep(9.8, 11.3, h)
	var day := smoothstep(11.6, 13.0, h)
	var c := Color(0.40, 0.50, 0.96, 0.42)
	c = c.lerp(Color(1.0, 0.52, 0.34, 0.75), dusk)
	c = c.lerp(Color(1.0, 0.66, 0.50, 0.95), dawn)
	return c.lerp(Color(1.0, 0.86, 0.66, 2.0), day)


func show_time(hour: float) -> void:
	if _hour and _minute:
		_hour.rotation.z = -TAU * fmod(hour, 12.0) / 12.0
		_minute.rotation.z = -TAU * fmod(hour, 1.0)
	if not _pane.visible:
		return
	(_pane.mesh as QuadMesh).material.set_shader_parameter(&"hour", hour)
	var light := outside_light(hour)
	_glow.light_color = Color(light, 1.0)
	_glow.light_energy = light.a
	for p: ReflectionProbe in _walls:
		p.ambient_color = Color(light, 1.0)
		p.ambient_color_energy = float(_walls[p][1]) * light.a * 0.4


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
