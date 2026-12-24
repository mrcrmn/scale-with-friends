class_name PerfTour
extends Node
## --perf-tour [ort,ort…]: misst an festen Orten der Karte, wohin die Bildzeit geht, und beendet das Spiel. Zeilen
## beginnen mit TOUR. Ohne Bildgrenze; genannt wird der Median, einzelne lange Bilder anderer Programme zählen nicht.
## what:<ort>  blendet dort nacheinander Schatten, Kantenglättung und jeden Teil der Welt aus: was spart Grafikzeit?
## looks:<ort> nur die Hebel der Grafik, mit --perf-shots je Hebel ein Bild
## who:<ort>   ruft alle _process und _physics_process einzeln auf: Rechenzeit je Klasse
## lamps:<ort> je Lampe: wer wirft Schatten, wer bewegt sich und lässt sie neu malen, wie viele Aufrufe kostet das?
## In einem Fenster rechnet er so viele Bildpunkte wie im Vollbild; ist das Fenster schon so groß (--size), gilt die
## Bildqualität aus den Einstellungen oder --quality.

const SETTLE := 1.6
const MEASURE := 1.4
const BRIEF := 0.35              ## je Teil bei what und who
const ROUNDS := 9                ## so oft ruft who jedes Skript auf
const LEAD := 6.0                ## bis der Aufbau samt Nebenfäden zur Ruhe kommt
## Name, Platz (y wie --spawn), Blick in Grad, Uhrzeit, Garagentor offen
const PLACES := [
	["garage", Vector3(0.6, 0.1, 2.6), 20.0, 13.0, false],
	["garage_open", Vector3(-1.0, 0.1, -1.8), 180.0, 13.0, true],
	["street", Vector3(6.0, 0.1, 16.0), 100.0, 13.0, false],
	["homes", Vector3(-60.0, 0.1, -20.0), 60.0, 13.0, false],
	["old_town", Vector3(14.0, 21.2, 207.0), 0.0, 13.0, false],
	["hall", Vector3(-345.0, 0.2, 6.6), 0.0, 13.0, false],
	["datacenter", Vector3(-430.0, 12.2, -478.0), 15.0, 13.0, false],
	["overlook", Vector3(575.0, 32.2, -508.0), -90.0, 13.0, false],
	["night", Vector3(-79.0, 0.2, 29.5), -55.0, 21.5, false],
	["garage_night", Vector3(5.5, 0.1, 14.0), 25.0, 21.5, false],          # Tor zu: Scheint Licht durch die Wände?
]

var world: Node
var what := ""                   ## "", „what“, „looks“, „who“ oder „lamps“
var only: PackedStringArray
var _t0 := 0                     ## Beginn der Physikschritte dieses Bildes (µs)
var _t1 := 0                     ## Beginn von _process
var _t2 := 0                     ## Beginn des Zeichnens
var _last := 0
var _scale := 1.0                ## so viele Bildpunkte wie im Vollbild, auch wenn das Fenster kleiner ist: Unter macOS ist die
								 ## Bildzeit auf den Takt des Bildschirms begrenzt, und mit Zeit übrig taktet die Grafikkarte herunter
var _tally: Tally


## Messwerte eines Orts, je Bild ein Eintrag (ms)
class Tally:
	var rows := {"frame": [], "gpu": [], "draw": [], "process": [], "physics": []}
	var calls := Vector2i.ZERO   ## sichtbar, für Schatten
	var tris := Vector2i.ZERO

	func add(key: String, ms: float) -> void:
		rows[key].append(ms)

	func mid(key: String) -> float:
		var list: Array = rows[key].duplicate()
		list.sort()
		return list[list.size() / 2] if not list.is_empty() else 0.0

	func text() -> String:
		return "%5.1f fps | Bild %5.2f ms | GPU %5.2f | Zeichnen CPU %5.2f | Skripte %5.2f | Physik %5.2f | Aufrufe %d + %d Schatten | Dreiecke %.1f + %.1f Mio" % [
			1000.0 / maxf(mid("frame"), 0.001), mid("frame"), mid("gpu"), mid("draw"), mid("process"), mid("physics"), calls.x, calls.y, tris.x / 1e6, tris.y / 1e6]


func _init(game_world: Node, mode: String) -> void:
	world = game_world
	name = "PerfTour"
	process_mode = Node.PROCESS_MODE_ALWAYS
	var part := mode.split(":")
	if part[0] in ["what", "who", "looks", "lamps"]:
		what = part[0]
		only = (part[1] if part.size() > 1 else "street").split(",")
	elif mode != "all":
		only = mode.split(",")


func _ready() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	get_tree().physics_frame.connect(func() -> void:
		if _t0 == 0:
			_t0 = Time.get_ticks_usec())
	get_tree().process_frame.connect(func() -> void: _t1 = Time.get_ticks_usec())
	RenderingServer.frame_pre_draw.connect(func() -> void: _t2 = Time.get_ticks_usec())
	RenderingServer.frame_post_draw.connect(_frame)
	_run.call_deferred()


func _frame() -> void:
	var now := Time.get_ticks_usec()
	if _tally and _last > 0:
		_tally.add("frame", (now - _last) / 1000.0)
		_tally.add("physics", (_t1 - _t0) / 1000.0 if _t0 > 0 else 0.0)
		_tally.add("process", (_t2 - _t1) / 1000.0)
		_tally.add("draw", RenderingServer.viewport_get_measured_render_time_cpu(get_viewport().get_viewport_rid()) + RenderingServer.get_frame_setup_time_cpu())
		_tally.add("gpu", RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid()))
	_last = now
	_t0 = 0


## Nach der Uhr, nicht mit create_timer(): Das lange erste Bild nach dem Aufbau verschluckte sonst den ganzen Vorlauf.
func _wait(seconds: float) -> void:
	var until := Time.get_ticks_usec() + int(seconds * 1e6)
	while Time.get_ticks_usec() < until:
		await get_tree().process_frame


func _measure(seconds: float) -> Tally:
	_tally = Tally.new()
	var out := _tally
	await _wait(seconds)
	_tally = null
	var v := get_viewport().get_viewport_rid()
	for kind: Array in [[RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, 0], [RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW, 1]]:
		out.calls[kind[1]] = RenderingServer.viewport_get_render_info(v, kind[0], RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME)
		out.tris[kind[1]] = RenderingServer.viewport_get_render_info(v, kind[0], RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME)
	return out


func _run() -> void:
	await _wait(LEAD)
	var screen := DisplayServer.screen_get_size()
	var window := get_window().size          # nicht die Größe der Viewport-Textur, die ist nur gerechnet
	_scale = clampf(sqrt(float(screen.x * screen.y) / (window.x * window.y)), 1.0, 2.0)
	if _scale < 1.05:
		_scale = 1.0                         # Hochskalieren (looks) lässt sich nur in einem Fenster in voller Größe messen
	if _scale > 1.0 or what == "looks":
		get_viewport().scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
		get_viewport().scaling_3d_scale = _scale
	var size := Vector2i(Vector2(window) * get_viewport().scaling_3d_scale)
	print("TOUR %s, %d × %d Bildpunkte, %s" % [RenderingServer.get_video_adapter_name(), size.x, size.y, RenderingServer.get_current_rendering_driver_name()])
	for p: Array in PLACES:
		if only and not only.has(p[0]):
			continue
		_stand(p)
		await _wait(SETTLE)
		var base := await _measure(MEASURE)
		print("TOUR %-12s %s" % [p[0], base.text()])
		if Args.perf_shots != "":
			get_viewport().get_texture().get_image().save_png("%s/%s.png" % [Args.perf_shots, p[0]])
		if what in ["what", "looks"]:
			await _search(base, p[0])
		elif what == "lamps":
			await _list_casters()
		elif what == "who":
			for method: StringName in [&"_process", &"_physics_process"]:
				await _time_scripts(method)
	get_tree().quit()


func _stand(p: Array) -> void:
	var b: Blob = world.local_blob
	b.velocity = Vector3.ZERO
	b.global_position = p[1]
	b.look_yaw = deg_to_rad(p[2])
	b.look_pitch = 0.0
	b.reset_physics_interpolation()
	Game.speed = 0.0
	if Game.sim:
		Game.sim.clock.hours = p[3]
	world.day_night.set_time(p[3])
	world.garage.door.set_open(p[4], true)


# --- Wer war es? ------------------------------------------------------------------------------------

func _search(base: Tally, place: String) -> void:
	var rows := []
	var tricks := _looks()
	var parts := _parts() if what == "what" else {}
	for id: String in parts:
		tricks.append([id, _hide.bind(parts[id]), _show.bind(parts[id])])
	for t: Array in tricks:
		# Davor und danach ohne den Eingriff messen: Der Rechner wird wärmer und die Welt lebt weiter
		var before := await _measure(BRIEF)
		(t[1] as Callable).call()
		await _wait(0.12)
		var without := await _measure(BRIEF)
		if what == "looks" and Args.perf_shots != "":
			get_viewport().get_texture().get_image().save_png("%s/%s_%02d.png" % [Args.perf_shots, place, rows.size()])
			print("TOUR   Bild %02d: %s" % [rows.size(), t[0]])
		(t[2] as Callable).call()
		await _wait(0.12)
		rows.append([_cost(before) - _cost(without), t[0], before.calls - without.calls])
	rows.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	print("TOUR   ohne diese Teile (Grafikkarte und Zeichnen, von %.2f ms):" % _cost(base))
	for r: Array in rows.slice(0, 22):
		print("TOUR   %6.2f ms  %-26s Aufrufe %d + %d Schatten" % [r[0], r[1], r[2].x, r[2].y])


static func _cost(t: Tally) -> float:
	return t.mid("gpu") + t.mid("draw")


## Je Lampe mit Schatten im Umkreis: wer Schatten wirft und wer sich bewegt. Schon ein Teil, das sich je Bild einen
## Hauch bewegt, lässt alle Schatten seiner Lampe neu malen.
func _list_casters() -> void:
	var eye: Vector3 = get_viewport().get_camera_3d().global_position
	for l: Light3D in world.find_children("*", "Light3D", true, false):
		if l is DirectionalLight3D or not l.shadow_enabled or not l.is_visible_in_tree() or l.global_position.distance_to(eye) > 25.0:
			continue
		var reach: float = l.get(&"omni_range") if l is OmniLight3D else l.get(&"spot_range")
		var box := AABB(l.global_position - Vector3.ONE * reach, Vector3.ONE * reach * 2.0)
		var casters := {}
		for id in RenderingServer.instances_cull_aabb(box, (world as Node3D).get_world_3d().scenario):
			var g := instance_from_id(id) as GeometryInstance3D
			if g and g.is_visible_in_tree() and g.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF and g.layers & l.shadow_caster_mask:
				casters[g] = [g.get_global_transform_interpolated(), 0]
		for i in 20:
			await RenderingServer.frame_post_draw
			for g: Variant in casters:
				if is_instance_valid(g):
					var now := (g as GeometryInstance3D).get_global_transform_interpolated()
					if now != casters[g][0]:
						casters[g] = [now, casters[g][1] + 1]
		var groups := {}
		var restless := {}
		for g: Variant in casters:
			if not is_instance_valid(g):
				continue
			var path := String(world.get_path_to(g))
			var id := "/".join(path.split("/").slice(0, 4))
			var mesh: Mesh = (g as MeshInstance3D).mesh if g is MeshInstance3D else null
			groups[id] = groups.get(id, 0) + (mesh.get_surface_count() if mesh else 1)
			if casters[g][1] > 0:
				restless["/".join(path.split("/").slice(0, 3))] = casters[g][1]
		var ids := groups.keys()
		ids.sort_custom(func(a: String, b: String) -> bool: return groups[a] > groups[b])
		var with := await _shadow_calls()
		l.shadow_enabled = false
		var without := await _shadow_calls()
		l.shadow_enabled = true
		print("TOUR   Lampe %s, Reichweite %.1f m: %d Teile werfen Schatten, %d Zeichenaufrufe je Bild" % [world.get_path_to(l), reach, casters.size(), with - without])
		print("TOUR     Flächen: " + ", ".join(ids.slice(0, 14).map(func(k: String) -> String: return "%s %d" % [k, groups[k]])))
		print("TOUR     bewegt sich (Bilder von 20): " + ", ".join(restless.keys().slice(0, 14).map(func(k: String) -> String: return "%s %d" % [k, restless[k]])))


## Zeichenaufrufe für Schatten, Mitte aus elf Bildern
func _shadow_calls() -> int:
	var list := []
	for i in 14:
		await RenderingServer.frame_post_draw
		if i > 2:
			list.append(RenderingServer.viewport_get_render_info(get_viewport().get_viewport_rid(), RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME))
	list.sort()
	return list[5]


## Ruft method an jedem Knoten auf, der gerade daran teilnimmt, und stoppt die Zeit. Je Knoten zählt der Median aus
## mehreren Bildern. Bei _physics_process ist das je Schritt, davon gibt es 120 je Sekunde.
func _time_scripts(method: StringName) -> void:
	var physics := method == &"_physics_process"
	var times := {}                  # Knoten → Messwerte (µs)
	for round_ in ROUNDS:
		if physics:
			await get_tree().physics_frame
		else:
			await get_tree().process_frame
		for n: Node in get_tree().root.find_children("*", "", true, false):
			if n == self or not n.can_process() or not n.has_method(method) or not (n.is_physics_processing() if physics else n.is_processing()):
				continue
			var from := Time.get_ticks_usec()
			n.call(method, 1.0 / 120.0)
			var took := Time.get_ticks_usec() - from
			if not times.has(n):
				times[n] = []
			times[n].append(took)
	var sums := {}                   # Klasse → [µs, Knoten]
	var total := 0.0
	for n: Variant in times:
		if not is_instance_valid(n):
			continue
		var list: Array = times[n]
		list.sort()
		var script := (n as Node).get_script() as Script
		var id := String(script.get_global_name()) if script and script.get_global_name() != &"" else (script.resource_path.get_file() if script else (n as Node).get_class())
		var row: Array = sums.get_or_add(id, [0.0, 0])
		row[0] += list[list.size() / 2]
		row[1] += 1
		total += list[list.size() / 2]
	var ids := sums.keys()
	ids.sort_custom(func(a: String, b: String) -> bool: return sums[a][0] > sums[b][0])
	print("TOUR   %s: %.2f ms in %d Knoten aus %d Klassen" % [method, total / 1000.0, times.size(), ids.size()])
	for id: String in ids.slice(0, 24):
		print("TOUR   %6.3f ms  %-26s %d Knoten" % [sums[id][0] / 1000.0, id, sums[id][1]])


## Teile der Welt nach Klasse zusammengefasst: Name → Knoten
func _parts() -> Dictionary:
	var out := {}
	for n in world.get_children():
		if n == self or not n is Node3D:
			continue
		var script := n.get_script() as Script
		var id := String(script.get_global_name()) if script else String(n.name)
		if not out.has(id):
			out[id] = []
		out[id].append(n)
	return out


func _looks() -> Array:
	var sun: DirectionalLight3D = world.day_night.sky.sun
	var env: Environment = world.day_night.sky.environment
	var v := get_viewport()
	var msaa := v.msaa_3d
	var lamps := world.find_children("*", "Light3D", true, false).filter(func(l: Light3D) -> bool: return not l is DirectionalLight3D and l.visible)
	var throwing := lamps.filter(func(l: Light3D) -> bool: return l.shadow_enabled)
	return [
		["* Sonnenschatten", func() -> void: sun.shadow_enabled = false, func() -> void: sun.shadow_enabled = true],
		["* Lampenschatten", func() -> void: _each(throwing, "shadow_enabled", false), func() -> void: _each(throwing, "shadow_enabled", true)],
		["* alle Lampen", func() -> void: _each(lamps, "visible", false), func() -> void: _each(lamps, "visible", true)],
		["* Kantenglättung", func() -> void: v.msaa_3d = Viewport.MSAA_DISABLED, func() -> void: v.msaa_3d = msaa],
		["* Kantenglättung 2×", func() -> void: v.msaa_3d = Viewport.MSAA_2X, func() -> void: v.msaa_3d = msaa],
		["* Umgebungsschatten einfach", func() -> void: _ssao(RenderingServer.ENV_SSAO_QUALITY_LOW), func() -> void: _ssao(RenderingServer.ENV_SSAO_QUALITY_MEDIUM)],
		["* Umgebungsschatten sehr einfach", func() -> void: _ssao(RenderingServer.ENV_SSAO_QUALITY_VERY_LOW), func() -> void: _ssao(RenderingServer.ENV_SSAO_QUALITY_MEDIUM)],
		["* 3D auf 84 % bilinear", _scale_to.bind(0.84, Viewport.SCALING_3D_MODE_BILINEAR), _scale_to.bind(1.0, Viewport.SCALING_3D_MODE_BILINEAR)],
		["* 3D auf 84 % MetalFX", _scale_to.bind(0.84, Viewport.SCALING_3D_MODE_METALFX_SPATIAL), _scale_to.bind(1.0, Viewport.SCALING_3D_MODE_BILINEAR)],
		["* 3D auf 70 % MetalFX", _scale_to.bind(0.7, Viewport.SCALING_3D_MODE_METALFX_SPATIAL), _scale_to.bind(1.0, Viewport.SCALING_3D_MODE_BILINEAR)],
		["* 3D auf 70 % FSR", _scale_to.bind(0.7, Viewport.SCALING_3D_MODE_FSR), _scale_to.bind(1.0, Viewport.SCALING_3D_MODE_BILINEAR)],
		["* Umgebungsschatten", func() -> void: env.ssao_enabled = false, func() -> void: env.ssao_enabled = true],
		["* Leuchten (Glow)", func() -> void: env.glow_enabled = false, func() -> void: env.glow_enabled = true],
		["* 3D auf 75 %", func() -> void: v.scaling_3d_scale = _scale * 0.75, func() -> void: v.scaling_3d_scale = _scale],
		["* HUD", func() -> void: world.hud.visible = false, func() -> void: world.hud.visible = true],
	]


static func _ssao(quality: RenderingServer.EnvironmentSSAOQuality) -> void:
	RenderingServer.environment_set_ssao_quality(quality, true, 0.5, 2, 50.0, 300.0)


func _scale_to(share: float, mode: Viewport.Scaling3DMode) -> void:
	get_viewport().scaling_3d_mode = mode
	get_viewport().scaling_3d_scale = _scale * share


static func _each(list: Array, key: String, value: Variant) -> void:
	for n: Variant in list:          # Lampen von Verkehrsautos verschwinden zwischendurch
		if is_instance_valid(n):
			(n as Node).set(key, value)


func _hide(list: Array) -> void:
	for n: Variant in list:
		if is_instance_valid(n):
			(n as Node3D).set_meta(&"tour", (n as Node3D).visible)
			(n as Node3D).visible = false


func _show(list: Array) -> void:
	for n: Variant in list:
		if is_instance_valid(n):
			(n as Node3D).visible = (n as Node3D).get_meta(&"tour", true)
