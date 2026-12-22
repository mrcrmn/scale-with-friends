class_name Intro
extends Node
## Vorfahrt-Intro bei einem neuen Spiel: Der Van biegt von der Main Street in die Einfahrt,
## das Tor geht auf, der eigene Blob steigt vor der leeren Garage aus. Drei Kameraeinstellungen,
## Kinobalken und ein Untertitel; jede Taste überspringt es.
## Der Van folgt dabei einem festen Weg (Van.script_to), damit er sicher ankommt.
##
## Der Van bewegt sich im Physiktakt, gezeichnet wird er geglättet dazwischen. Die Kamera rechnet
## deshalb mit der gezeichneten Lage und Zeit und wird selbst nicht noch einmal geglättet: Sonst
## zittert der Van im Bild um mehrere Zentimeter.

const DRIVE := 11.0        ## Sekunden Fahrt bis zum Halt
const OUT_AT := 0.7        ## so lange nach dem Halt steigt der Blob aus
const HOLD := 2.6          ## so lange nach dem Halt übernimmt der Spieler
const DOOR_AT := 6.6       ## Tor geht auf
const SHOTS := [4.2, 7.6]  ## Schnitte: Totale → mitfahren → aus der Garage
const LANE := Street.Z + 1.8           ## rechte Spur Richtung Osten
## Endlage: Schnauze zur Garage, mitten in der Einfahrt
const STOP := Vector3(0.0, 0.0, 9.4)
const BAR := 0.11          ## Höhe der Kinobalken (Anteil am Bild)

var world: Node
var _t := 0.0
var _path := Curve3D.new()
var _len := 0.0
var _cam: Camera3D
var _ui: CanvasLayer
var _bars: Array[ColorRect] = []
var _title: Label
var _sub: Label
var _skip: Label
var _side_y := INF         ## Höhe der mitfahrenden Kamera, läuft dem Boden weich nach
var _seated := false
var _out := false
var _door := false
var _done := false
var _ray := PhysicsRayQueryParameters3D.new()


## Läuft nur bei einem neuen Spiel im Fenster und ohne Prüf-Optionen (oder mit --intro).
static func wanted(new_game: bool) -> bool:
	if Args.intro == "off":
		return false
	if Args.intro == "on":
		return true
	if not new_game or not Net.is_host() or Args.is_headless():
		return false
	return not (Args.smoke or Args.autotest or Args.starter or Args.dummy or Args.flop or Args.wardrobe or Args.kit
		or Args.friends or Args.screenshot_path != "" or Args.perf > 0.0 or Args.seat >= 0
		or Args.spawn.x != INF or Args.laptop != "" or Args.phone != "" or Args.minigame != &"" or Args.whiteboard != "")


func _init(game_world: Node) -> void:
	world = game_world
	name = "Intro"
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 100   # nach dem Blob, der seinen Körper sonst für die eigene Kamera versteckt


func _ready() -> void:
	# Weg: Main Street von Westen, Linkskurve in die Einfahrt, ausrollen vor dem Tor
	_path.add_point(Vector3(-78.0, 0, LANE), Vector3.ZERO, Vector3(20, 0, 0))
	_path.add_point(Vector3(-16.0, 0, LANE), Vector3(-10, 0, 0), Vector3(9, 0, 0))
	_path.add_point(Vector3(STOP.x, 0, LANE - 6.5), Vector3(0, 0, 4.5), Vector3(0, 0, -2))
	_path.add_point(STOP, Vector3(0, 0, 2), Vector3.ZERO)
	_path.bake_interval = 0.25
	_len = _path.get_baked_length()
	var k: Van = world.van
	_ray.collision_mask = 1
	_ray.exclude = [k.get_rid()]
	k.set_scripted(true)
	k.place(_pose(0.0))
	world.garage.door.set_open(false, true)
	k.set_panel(Van.Flap.TRUNK, false, true)
	_cam = Camera3D.new()
	_cam.fov = 55.0
	_cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	world.add_child(_cam)
	_cam.make_current()
	_build_ui()
	if world.hud:
		world.hud.visible = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


## Lage auf dem Weg nach s Metern (Höhe vom Boden, Blick in Fahrtrichtung).
func _pose(s: float) -> Transform3D:
	s = clampf(s, 0.0, _len)
	var p := _path.sample_baked(s)
	var ahead := _path.sample_baked(minf(s + 1.0, _len))
	var dir := ahead - p
	if s >= _len - 0.5:
		dir = p - _path.sample_baked(s - 1.0)
	dir.y = 0.0
	dir = dir.normalized() if dir.length() > 0.01 else Vector3.FORWARD
	var y := _ground(p)
	return Transform3D(Basis.looking_at(dir, Vector3.UP), Vector3(p.x, y, p.z))


func _ground(p: Vector3) -> float:
	_ray.from = Vector3(p.x, 30.0, p.z)
	_ray.to = Vector3(p.x, -30.0, p.z)
	var hit: Dictionary = world.get_world_3d().direct_space_state.intersect_ray(_ray)
	return (hit.position.y if not hit.is_empty() else 0.0) + 0.05


## Weg über die Zeit: zügig ankommen, in der Kurve langsamer, sanft ausrollen.
func _s_at(t: float) -> float:
	var u := clampf(t / DRIVE, 0.0, 1.0)
	return _len * (1.0 - pow(1.0 - u, 1.7))


func _physics_process(delta: float) -> void:
	if _done:
		return
	_t += delta
	var k: Van = world.van
	var b: Blob = world.local_blob
	if not _seated and b:
		_seated = true
		world.sync.request_seat(0)
	var s := _s_at(_t)
	var xf := _pose(s)
	var v := (_pose(_s_at(_t + 0.1)).origin - xf.origin) / 0.1
	var fwd := -xf.basis.z
	var steer := clampf(fwd.cross(-_pose(minf(s + 4.0, _len)).basis.z).y * -2.0, -1.0, 1.0)
	k.script_to(xf, v, steer, 0.45 if _t < DRIVE * 0.6 else 0.1)
	if not _door and _t >= DOOR_AT:
		_door = true
		world.sync.request_door(true)
	if not _out and _t >= DRIVE + OUT_AT:
		_out = true
		world.sync.request_seat(-1)
	if _t >= DRIVE + HOLD:
		_finish()


func _process(delta: float) -> void:
	if _done or _cam == null:
		return
	_show_blob()
	_update_camera(delta)
	_update_ui()


## Zeit des gezeichneten Bildes: Es liegt zwischen dem vorigen und dem letzten Physiktakt.
static func shown_time(t: float, fraction: float, tick: float) -> float:
	return maxf(t - (1.0 - clampf(fraction, 0.0, 1.0)) * tick, 0.0)


## Der eigene Blob sieht sich sonst nie von außen: Im Van wie mit der Außenkamera, danach von Hand.
func _show_blob() -> void:
	var b: Blob = world.local_blob
	if b == null:
		return
	if b.vehicle:
		b._outside_cam = true
	elif _out:
		b.visual.set_first_person(false)
		b.viewmodel.visible = false


## Drei Einstellungen: Totale von schräg oben, seitlich mitfahren, aus der Garage hinaus.
func _update_camera(delta: float) -> void:
	var t := shown_time(_t, Engine.get_physics_interpolation_fraction(), get_physics_process_delta_time())
	var seen: Transform3D = (world.van as Van).get_global_transform_interpolated()
	var car := seen.origin + Vector3.UP * 1.0
	if t < SHOTS[0]:
		var u := t / SHOTS[0]
		_cam.global_position = Vector3(-21.0, lerpf(8.6, 8.0, u), Street.Z - 9.0)
		_cam.look_at(car.lerp(Vector3(-20.0, 0.0, Street.Z), 0.35), Vector3.UP)
	elif t < SHOTS[1]:
		var side := seen * Vector3(-4.2, 1.1, -3.2)
		var high := maxf(side.y, _ground(side) + 0.8)
		_side_y = high if _side_y == INF else lerpf(_side_y, high, 1.0 - exp(-6.0 * delta))
		side.y = _side_y
		_cam.global_position = side
		_cam.look_at(car + Vector3.UP * 0.1, Vector3.UP)
	else:
		var u := smoothstep(0.0, 1.0, (t - SHOTS[1]) / 4.0)
		_cam.global_position = Vector3(-0.9, 1.45, lerpf(-1.6, -0.6, u))
		_cam.look_at(Vector3(0.2, 1.1, 11.0), Vector3.UP)


func _build_ui() -> void:
	_ui = CanvasLayer.new()
	_ui.layer = 20
	add_child(_ui)
	for top: bool in [true, false]:
		var r := ColorRect.new()
		r.color = Color(0.06, 0.05, 0.09)
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_ui.add_child(r)
		_bars.append(r)
	_title = UiKit.label(tr("Valley County"), 46, Palette.WHITE, &"title")
	_sub = UiKit.label(tr("Day 1. A garage, a car, big plans."), 22, Palette.WHITE)
	_skip = UiKit.label(tr("Any key: skip"), 15, Color(Palette.WHITE, 0.6))
	for l: Label in [_title, _sub, _skip]:
		l.add_theme_color_override("font_outline_color", Color(0.06, 0.05, 0.09))
		l.add_theme_constant_override("outline_size", 8)
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_ui.add_child(l)


func _update_ui() -> void:
	var size: Vector2 = _ui.get_viewport().get_visible_rect().size
	# Balken fahren am Anfang ein und vor dem Aussteigen wieder heraus
	var bar := size.y * BAR * clampf(minf(_t / 0.6, (DRIVE + HOLD - _t) / 0.6), 0.0, 1.0)
	_bars[0].position = Vector2.ZERO
	_bars[0].size = Vector2(size.x, bar)
	_bars[1].position = Vector2(0, size.y - bar)
	_bars[1].size = Vector2(size.x, bar)
	var a := clampf(minf((_t - 0.8) / 0.6, (4.6 - _t) / 0.6), 0.0, 1.0)
	_title.modulate.a = a
	_sub.modulate.a = a
	_title.reset_size()
	_sub.reset_size()
	_title.position = Vector2(size.x * 0.07, size.y * (1.0 - BAR) - _title.size.y - _sub.size.y - 18.0)
	_sub.position = Vector2(size.x * 0.07 + 2.0, size.y * (1.0 - BAR) - _sub.size.y - 14.0)
	_skip.reset_size()
	_skip.position = Vector2(size.x - _skip.size.x - 24.0, size.y - bar * 0.5 - _skip.size.y * 0.5)
	_skip.modulate.a = clampf((_t - 1.0) / 0.5, 0.0, 1.0) * clampf((DRIVE - _t) / 0.5, 0.0, 1.0)


## Eingaben gehören dem Intro: der Blob am Steuer bekommt nichts davon. Jede Taste überspringt.
func _input(event: InputEvent) -> void:
	if _done:
		return
	get_viewport().set_input_as_handled()
	var press: bool = (event is InputEventKey and event.pressed and not event.echo) \
		or (event is InputEventMouseButton and event.pressed) \
		or (event is InputEventJoypadButton and event.pressed)
	if press and _t > 0.4:
		_skip_to_end()


func _skip_to_end() -> void:
	_t = DRIVE + HOLD
	world.van.script_to(_pose(_len), Vector3.ZERO, 0.0, 0.0)
	world.van.place(_pose(_len))
	if not _door:
		_door = true
		world.sync.request_door(true)
	_finish()


## Aussteigen, Kamera zurück an den Blob, HUD an, ein Satz zum Einstieg.
func _finish() -> void:
	if _done:
		return
	_done = true
	var k: Van = world.van
	k.script_to(_pose(_len), Vector3.ZERO, 0.0, 0.0)
	k.set_scripted(false)
	if not _out:
		world.sync.request_seat(-1)
	var b: Blob = world.local_blob
	if b and b.camera:
		b.camera.make_current()
	if world.hud:
		world.hud.visible = true
		world.hud.toast(tr("Home sweet garage. Empty for now: the laptop on the workbench has a shop."))
	if _cam:
		_cam.queue_free()
	queue_free()
