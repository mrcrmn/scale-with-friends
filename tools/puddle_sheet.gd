extends "res://tools/weather_sheet.gd"
## Bilder und Bildzeiten für tools/puddle_review.gd.

const SPOTS := {
	"yard": [7, 19, -3, 8, 1.7],
	"road": [-14, 17.5, -60, 15.5, 1.65],
}
const PAUSE := 0.6            ## s Einschwingen nach jedem Wechsel
const MEASURE := 1.2          ## s Messung
const ROUNDS := 5

var _ab: Array[PackedStringArray] = []


func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	for i in a.size() - 1:
		match a[i]:
			"--out":
				_out = a[i + 1]
			"--sheet":
				_columns = int(a[i + 1])
			"--shots":
				_shots = _split(a[i + 1])
			"--ab":
				_ab = _split(a[i + 1])
	if _out != "":
		DirAccess.make_dir_recursive_absolute(_out)
	_run.call_deferred()


static func _split(list: String) -> Array[PackedStringArray]:
	var out: Array[PackedStringArray] = []
	for s in list.split(","):
		out.append(s.split(":"))
	return out


func _run() -> void:
	var world := await _open()
	for s in _shots:
		await _shoot(world, s)
	if _columns > 0:
		_montage()
	if not _ab.is_empty():
		await _measure_all(world)
	get_tree().quit()


func _shoot(world: Node, s: PackedStringArray) -> void:
	_set_weather(s[0], float(s[1]))
	_aim(world, s[2])
	_use(world, s.size() < 4 or s[3] != "off")
	await get_tree().create_timer(SETTLE).timeout
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if _columns > 0:
		_images.append(img)
	img.save_png(_out.path_join("_".join(s).replace("/", "_") + ".png"))
	var m: PuddleMirror = world.get_node("Reflections/PuddleMirror")
	print("PUDDLE Bild %s: Ebene %.2f, Auge %.2f, Stärke %.2f" % [":".join(s), m.plane.height, _cam.global_position.y, m.plane.strength])


func _use(world: Node, on: bool) -> void:
	world.get_node("Reflections").set_mode(ReflectChoice.Mode.SIMPLE if on else ReflectChoice.Mode.OFF)


func _set_weather(id: String, hour: float) -> void:
	super("clear" if id == "after" else id, hour)
	if id == "after":
		Game.sim.weather.wet = 1.0
		Game.sim.weather.puddles = 1.0
	Game.speed = 0.0


func _aim(world: Node, at: String) -> void:
	var p: Array = SPOTS.get(at, Array(at.split_floats("/")))
	var high: float = p[4] if p.size() > 4 else 1.6
	_cam.global_position = _over_ground(world, Vector3(p[0], high, p[1]))
	_cam.look_at(_over_ground(world, Vector3(p[2], 1.0, p[3])))
	_cam.make_current()


func _measure_all(world: Node) -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var root_view := get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(root_view, true)
	var m: PuddleMirror = world.get_node("Reflections/PuddleMirror")
	for s in _ab:
		_set_weather(s[0], float(s[1]))
		_aim(world, s[2])
		var all := {}
		for on: bool in [false, true]:
			all[on] = {"bild": [], "haupt": [], "zweit": [], "cpu": []}
		for r in ROUNDS + 1:
			for on: bool in [false, true]:
				_use(world, on)
				await get_tree().create_timer(PAUSE).timeout
				var second := RID()
				if on and m.busy():
					second = m.view.get_viewport_rid()
					RenderingServer.viewport_set_measure_render_time(second, true)
				var got := {"bild": [], "haupt": [], "zweit": [], "cpu": []}
				var end := Time.get_ticks_msec() + int(MEASURE * 1000.0)
				var last := Time.get_ticks_usec()
				while Time.get_ticks_msec() < end:
					await get_tree().process_frame
					var t := Time.get_ticks_usec()
					got.bild.append((t - last) / 1000.0)
					last = t
					got.haupt.append(RenderingServer.viewport_get_measured_render_time_gpu(root_view))
					got.zweit.append(RenderingServer.viewport_get_measured_render_time_gpu(second) if second.is_valid() else 0.0)
					got.cpu.append(RenderingServer.viewport_get_measured_render_time_cpu(root_view)
							+ (RenderingServer.viewport_get_measured_render_time_cpu(second) if second.is_valid() else 0.0))
				if r > 0:
					for k: String in got:
						all[on][k].append(_mid(got[k]))
		for on: bool in [false, true]:
			var a: Dictionary = all[on]
			var gap := []
			for r in ROUNDS:
				gap.append(a.bild[r] - all[false].bild[r])
			print("PUDDLE %-34s %-6s Bild %.2f ms (%+.2f) | GPU Hauptbild %.2f, Spiegelbild %.2f | CPU Zeichnen %.2f" % [
				":".join(s), "simple" if on else "off", _mid(a.bild), _mid(gap), _mid(a.haupt), _mid(a.zweit), _mid(a.cpu)])


static func _mid(v: Array) -> float:
	var s := v.duplicate()
	s.sort()
	return s[s.size() / 2]
