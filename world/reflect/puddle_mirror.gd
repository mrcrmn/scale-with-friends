class_name PuddleMirror
extends Node
## Pfützen und nasse Straßen spiegeln wirklich: legt eine waagerechte Ebene auf die Straße vor der Kamera
## (PuddlePlane), lässt das Spiegelbild malen (PuddleView) und gibt es mit seiner Lage als globale
## Shader-Werte an alle Böden (water_image() in wet.gdshaderinc). Läuft nur, wenn es nass ist und die
## Kamera Boden im Freien sieht; trocken gibt es kein zweites Bild. Nur Optik auf dem eigenen Bildschirm.

const REST := 20.0               ## s nach dem Abtrocknen wird das Bild samt Speicher freigegeben
const DROP := 14.0               ## so tief unter der Kamera wird noch Boden gesucht (m)
const BRIDGE_STEP := 40           ## Bilder zwischen zwei Prüfungen, ob die Messpunkte auf einer Brücke liegen
const LIFT := 1.0                ## Messpunkte weiter vorn beginnen so viel höher als das Auge (bergauf)
## Unter Dach: Blicke, die nach draußen suchen (Anteil des halben Bilds, quer und hoch), je Bild einer
const LOOKS: Array[Vector2] = [Vector2(0, 0), Vector2(-0.35, 0), Vector2(0.35, 0), Vector2(0, -0.35),
	Vector2(-0.75, -0.1), Vector2(0.75, -0.1), Vector2(-0.4, -0.5), Vector2(0.4, -0.5)]
const LOOK_FAR := 40.0           ## m
const LOOK_HOLD := 1.5           ## s, so lange läuft das Bild nach dem letzten Blick ins Freie weiter

var host: Reflections
var view: PuddleView
var plane := PuddlePlane.new()
var _hits: Array[Vector2] = []
var _bridge: Array[bool] = []
var _turn := 0                   ## welcher Messpunkt und welcher Blick dran ist
var _dry := 0.0
var _idle := true
var _out := 0.0                  ## s, die der letzte Blick ins Freie noch gilt
var _ray := PhysicsRayQueryParameters3D.new()


func _init(reflections: Reflections) -> void:
	host = reflections
	name = "PuddleMirror"
	process_priority = 101               # nach Kamera und Spiegeln
	_ray.collision_mask = ShelterMap.LAYER
	for far: float in PuddlePlane.PROBES:
		_hits.append(Vector2(far, NAN))
		_bridge.append(false)


func _exit_tree() -> void:
	_tell(Vector3.ZERO, 0.0)
	_show_nothing()


func _process(delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	var damp := maxf(Game.sim.weather.wet, Game.sim.weather.puddles) if Game.sim else 0.0
	if cam == null or host.mode == ReflectChoice.Mode.OFF or damp <= PuddlePlane.DAMP.x:
		_stop(delta)
		return
	_dry = 0.0
	_idle = false
	_turn += 1
	if cam.projection != Camera3D.PROJECTION_PERSPECTIVE or not PuddlePlane.looks_down(cam.global_basis, cam.fov) or not _sees_out(delta, cam):
		_pause()
		return
	plane.follow(delta, _ground(cam), damp)
	if plane.strength <= 0.0:
		_pause()
		return
	if view == null:
		_build()
	host._show_self(cam)
	cam.cull_mask &= ~PuddleView.LAYER_SUN
	if host.planar:
		host.planar.camera.cull_mask &= ~PuddleView.LAYER_SUN
	view.paint(cam, plane.height, get_viewport().get_visible_rect().size * get_viewport().scaling_3d_scale, host._sky())
	_tell(cam.global_position, plane.strength)


## Malt sie gerade? Dann bleibt der eigene Blob für Spiegel sichtbar (Reflections).
func busy() -> bool:
	return view != null and view.busy()


func _build() -> void:
	view = PuddleView.new()
	add_child(view.soft)
	var sky: Sky3D = host.world.day_night.sky if host.world.day_night else null
	if sky:
		view.light_by([sky.sun, sky.moon])
	RenderingServer.global_shader_parameter_set(&"puddle_sharp", view.get_texture().get_rid())
	RenderingServer.global_shader_parameter_set(&"puddle_soft", view.soft.get_texture().get_rid())


## Kein Boden im Bild: anhalten. Danach blendet das Bild neu ein.
func _pause() -> void:
	if _idle:
		return
	_idle = true
	if busy():
		view.rest()
		_tell(Vector3.ZERO, 0.0)
	plane.forget()
	for i in _hits.size():
		_hits[i].y = NAN


## Trocken oder abgeschaltet: anhalten und nach einer Weile wegwerfen.
func _stop(delta: float) -> void:
	_pause()
	_dry += delta
	if view and _dry > REST:
		_show_nothing()
		view.soft.queue_free()
		view = null


func _show_nothing() -> void:
	RenderingServer.global_shader_parameter_set(&"puddle_sharp", RID())
	RenderingServer.global_shader_parameter_set(&"puddle_soft", RID())


func _tell(eye: Vector3, strength: float) -> void:
	RenderingServer.global_shader_parameter_set(&"puddle_eye", Vector4(eye.x, eye.y, eye.z, strength))
	RenderingServer.global_shader_parameter_set(&"puddle_height", plane.height)


## Höhe der Straße vor der Kamera. Je Bild wird ein Punkt neu gemessen, nach einer Pause alle.
func _ground(cam: Camera3D) -> float:
	var eye := cam.global_position
	var ahead := Vector3(-cam.global_basis.z.x, 0.0, -cam.global_basis.z.z).normalized()
	var fresh := _hits.all(func(h: Vector2) -> bool: return is_nan(h.y))
	for i in _hits.size():
		if fresh or i == _turn % _hits.size():
			var from := eye + ahead * _hits[i].x + Vector3.UP * (LIFT if i > 0 else 0.0)
			_ray.from = from
			_ray.to = from + Vector3.DOWN * DROP
			var hit := cam.get_world_3d().direct_space_state.intersect_ray(_ray)
			# Die Höhe des Geländes zu rechnen dauert länger als der Strahl: nicht in jeder Runde
			if hit and (fresh or _turn % BRIDGE_STEP < _hits.size()):
				_bridge[i] = hit.position.y - float(host.world.valley.height(from.x, from.z)) > PuddlePlane.HOLLOW
			_hits[i].y = (INF if _bridge[i] else float(hit.position.y)) if hit else NAN
	return PuddlePlane.level(_hits)


## Unter freiem Himmel immer. Unter Dach nur, solange ein Blick durch Tor oder Fenster ins Freie fällt.
func _sees_out(delta: float, cam: Camera3D) -> bool:
	var weather: WeatherView = host.world.get_node_or_null("Weather")
	_out -= delta
	if weather == null or weather.outside > 0.0:
		_out = LOOK_HOLD
	else:
		var at := LOOKS[_turn % LOOKS.size()]
		var tall := tan(deg_to_rad(cam.fov * 0.5))
		var wide := tall * get_viewport().get_visible_rect().size.aspect()
		_ray.from = cam.global_position
		_ray.to = _ray.from + cam.global_basis * Vector3(at.x * wide, at.y * tall, -1.0).normalized() * LOOK_FAR
		var hit := cam.get_world_3d().direct_space_state.intersect_ray(_ray)
		var there: Vector3 = hit.position + hit.normal * 0.1 if hit else _ray.to
		if weather.roof_above(there) == INF:
			_out = LOOK_HOLD
	return _out > 0.0
