class_name Reflections
extends Node
## Spiegelungen der Welt: sucht jedes Bild die nächsten Flächen (MirrorSurface) vor der Kamera und
## malt ihr Spiegelbild, je nach Einstellung mit einer zweiten Kamera (PlanarView) oder mit
## Raytracing (RayView). Nur Optik auf dem eigenen Bildschirm, nichts davon geht übers Netz.

## So viele Flächen bekommen gleichzeitig ein Bild: Die zweite Kamera zeichnet die Welt je Fläche neu
const AT_ONCE := {ReflectChoice.Mode.OFF: 0, ReflectChoice.Mode.SIMPLE: 1, ReflectChoice.Mode.RAYTRACED: 3}

var world: Node
var mode := ReflectChoice.Mode.OFF     ## läuft gerade (nach Prüfung des Treibers)
var planar: PlanarView
var rays: RayView
var puddles: PuddleMirror
var _self_shown := false


func _init(game_world: Node) -> void:
	world = game_world
	name = "Reflections"
	process_priority = 100               # nach Blob und Kamera


func _ready() -> void:
	set_mode(wanted())
	puddles = PuddleMirror.new(self)
	add_child(puddles)
	if _comparing():
		add_child(ReflectLab.new(self, Args.reflect_lab))


## Wunsch aus --reflect oder den Einstellungen.
static func wanted() -> ReflectChoice.Mode:
	return ReflectChoice.parse(Args.reflect, FxSettings.shared().reflections)


## Kann der Treiber Raytracing? (Unter Windows heute nur mit --rendering-driver vulkan.)
static func can_trace() -> bool:
	var rd := RenderingServer.get_rendering_device()
	return rd != null and rd.has_feature(RenderingDevice.SUPPORTS_RAYTRACING_PIPELINE)


func set_mode(to: ReflectChoice.Mode) -> void:
	mode = ReflectChoice.effective(to, can_trace())
	_hide_self()
	for s in _surfaces():
		s.hide_view()
	if mode == ReflectChoice.Mode.SIMPLE and planar == null:
		planar = PlanarView.new()
		add_child(planar)
		if world.day_night and world.day_night.sky:
			planar.light_by([world.day_night.sky.sun, world.day_night.sky.moon])
	elif mode != ReflectChoice.Mode.SIMPLE and planar:
		planar.rest()
		if not _comparing():
			planar.queue_free()
			planar = null
	if mode == ReflectChoice.Mode.RAYTRACED and rays == null:
		rays = RayView.new(world)
		add_child(rays)
	elif mode != ReflectChoice.Mode.RAYTRACED and rays:
		rays.rest()
		if not _comparing():
			rays.queue_free()
			rays = null


func _process(_delta: float) -> void:
	if mode == ReflectChoice.Mode.OFF:
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var eye := cam.global_position
	var all := _surfaces()
	var list: Array[Dictionary] = []
	for s in all:
		var at := s.plane()
		var far := MirrorView.distance(at, s.size, eye)
		var near := far < s.reach and MirrorView.depth(at, eye) > 0.0
		list.append({"distance": far, "reach": s.reach, "facing": near, "seen": near and s.is_visible_in_tree() and s.in_view(cam) and not s.behind_wall(eye)})
	var chosen := ReflectChoice.pick(list, AT_ONCE[mode])
	if rays:
		rays.forget_unused(all.filter(func(s: MirrorSurface) -> bool: return list[all.find(s)].facing))
	for i in all.size():
		if i not in chosen:
			all[i].hide_view()
	if chosen.is_empty():
		if not puddles.busy():
			_hide_self()
		if planar:
			planar.rest()
		if rays:
			rays.rest()
		return
	_show_self(cam)
	var screen := float(get_viewport().get_visible_rect().size.y) * get_viewport().scaling_3d_scale
	for i in chosen:
		var s := all[i]
		var px := ReflectChoice.pixels(s.size, list[i].distance, cam.fov, screen, s.edge)
		s.edge = maxi(px.x, px.y)
		var tex: Texture2D
		if mode == ReflectChoice.Mode.RAYTRACED:
			tex = rays.paint(s, eye, px, _sky())
		else:
			planar.room = s.room
			planar.paint(s.plane(), s.size, eye, px, _sky())
			tex = planar.get_texture()
		s.show_view(tex, ReflectChoice.strength(list[i].distance, s.reach))


## Der Vergleichslauf wechselt ständig hin und her und behält deshalb beide Verfahren.
func _comparing() -> bool:
	return Args.reflect_lab != ""


func _surfaces() -> Array[MirrorSurface]:
	var out: Array[MirrorSurface] = []
	out.assign(get_tree().get_nodes_in_group(MirrorSurface.GROUP) if is_inside_tree() else [])
	return out


func _sky() -> Environment:
	return world.day_night.sky.environment if world.day_night and world.day_night.sky else null


## Vor einem Spiegel ist der eigene Blob ganz da, aber nicht für die eigene Kamera; dafür fehlen im
## Spiegel die Arme der Ich-Ansicht.
func _show_self(cam: Camera3D) -> void:
	cam.cull_mask &= ~(BlobModel.LAYER_SELF | MirrorSun.LAYER)
	for n: GeometryInstance3D in cam.find_children("*", "GeometryInstance3D", true, false):
		n.layers = BlobModel.LAYER_HANDS
	var me := _me()
	if me and me._first_person:
		me.model.show_in_mirror()
		_self_shown = true


func _hide_self() -> void:
	if _self_shown:
		_self_shown = false
		var me := _me()
		if me:
			me.model.set_shadow_only(me._first_person)


func _me() -> BlobVisual:
	var b: Variant = world.local_blob
	return (b as Blob).visual if is_instance_valid(b) and (b as Blob).visual and (b as Blob).visual.model else null


## Zeit der Grafikkarte für die Spiegelbilder (ms, nur bei --reflect-lab gemessen).
func gpu_time() -> float:
	if mode == ReflectChoice.Mode.RAYTRACED:
		return rays.gpu_time()
	return RenderingServer.viewport_get_measured_render_time_gpu(planar.get_viewport_rid()) if planar and planar.busy() else 0.0


func cpu_time() -> float:
	if mode == ReflectChoice.Mode.RAYTRACED:
		return rays.last_cpu
	return RenderingServer.viewport_get_measured_render_time_cpu(planar.get_viewport_rid()) if planar and planar.busy() else 0.0
