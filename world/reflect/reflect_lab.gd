class_name ReflectLab
extends Node
## --reflect-lab <ordner>: vergleicht die Spiegelungen in einem Lauf. Stellt den eigenen Blob
## nacheinander vor Spiegel und Planschbecken, macht je Verfahren ein Bild und misst danach
## abwechselnd (A/B/C, mehrere Runden) die Bildzeiten. Zeilen beginnen mit REFLECT, am Ende Schluss.

const ROUNDS := 3
const SETTLE := 0.35
const MEASURE := 1.1
## Name, Ort der Augen, Blickziel (y über dem Boden), Uhrzeit
const STATIONS := [
	["mirror", Vector3(1.9, 0.0, -1.5), Vector3(3.45, 1.0, -1.45), 14.0],
	["mirror_side", Vector3(2.0, 0.0, -2.75), Vector3(3.45, 0.95, -1.45), 17.5],
	["pool", Vector3(11.7, 0.0, 10.9), Vector3(11.6, 0.35, 9.2), 11.0],
	["pool_low_sun", Vector3(9.4, 0.0, 9.6), Vector3(11.7, 0.35, 9.2), 19.6],
]

var host: Reflections
var folder: String


func _init(reflections: Reflections, target: String) -> void:
	host = reflections
	folder = target
	name = "ReflectLab"


func _ready() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	_run.call_deferred()


func _run() -> void:
	var blob: Blob = host.world.local_blob
	await _wait(5.0)
	print("REFLECT Treiber %s, Raytracing %s" % [RenderingServer.get_current_rendering_driver_name(), "ja" if Reflections.can_trace() else "nein"])
	# Name, Verfahren, Sichtweite der zweiten Kamera
	var modes: Array[Array] = [["off", ReflectChoice.Mode.OFF, 0.0], ["simple", ReflectChoice.Mode.SIMPLE, PlanarView.FAR], ["simple70", ReflectChoice.Mode.SIMPLE, 70.0]]
	if Reflections.can_trace():
		modes.append(["raytraced", ReflectChoice.Mode.RAYTRACED, 0.0])
	host.world.hud.visible = false
	for s: Array in STATIONS:
		_stand(blob, s[1], s[2])
		Game.speed = 0.0
		if Game.sim:
			Game.sim.clock.hours = s[3]
		host.world.day_night.set_time(s[3])
		await _wait(1.0)
		var sums := {}
		for m: Array in modes:
			_use(m)
			sums[m] = [0.0, 0.0, 0.0, 0.0, 0]
			await _wait(1.6)
			await _loaded()
			_stand(blob, s[1], s[2])
			await _wait(0.1)
			await RenderingServer.frame_post_draw
			var file := "%s/%s_%s_%s.png" % [folder, RenderingServer.get_current_rendering_driver_name(), s[0], m[0]]
			get_viewport().get_texture().get_image().save_png(file)
		if host.rays:
			print("REFLECT %s: %s" % [s[0], host.rays.scene.text()])
		for r in ROUNDS:
			for m: Array in modes:
				_use(m)
				await _wait(SETTLE)
				await _loaded()
				await _measure(sums[m])
		for m: Array in modes:
			var a: Array = sums[m]
			var n := maxf(a[4], 1.0)
			print("REFLECT %-13s %-10s Bild %.2f ms | Haupt-GPU %.2f | Spiegel-GPU %.2f | CPU Zeichnen %.2f | %d Bilder" % [
				s[0], m[0], a[0] / n, a[1] / n, a[2] / n, a[3] / n, a[4]])
	print("REFLECT Speicher %.0f MB" % (RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1048576.0))
	get_tree().quit()


func _use(m: Array) -> void:
	host.set_mode(m[1])
	if host.mode == ReflectChoice.Mode.SIMPLE:
		host.planar.sight = m[2]


## Raytracing lädt die Umgebung nach und nach; gemessen wird erst, wenn alles da ist.
func _loaded() -> void:
	var until := Time.get_ticks_msec() + 8000
	while host.mode == ReflectChoice.Mode.RAYTRACED and Time.get_ticks_msec() < until and (host.rays.scene == null or not host.rays.scene.ready()):
		await get_tree().process_frame


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, true, false, true).timeout


func _measure(into: Array) -> void:
	var main := get_viewport().get_viewport_rid()
	var until := Time.get_ticks_usec() + int(MEASURE * 1e6)
	var last := Time.get_ticks_usec()
	while last < until:
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		into[0] += (now - last) / 1000.0
		last = now
		into[1] += RenderingServer.viewport_get_measured_render_time_gpu(main)
		into[2] += host.gpu_time()
		into[3] += RenderingServer.viewport_get_measured_render_time_cpu(main) + host.cpu_time()
		into[4] += 1


## Blob hinstellen und auf das Ziel schauen lassen.
func _stand(b: Blob, at: Vector3, target: Vector3) -> void:
	var ground: float = host.world.valley.height(at.x, at.z) if absf(at.x) > 3.5 or at.z > 4.5 else 0.0
	b.global_position = Vector3(at.x, ground + 0.02, at.z)
	b.velocity = Vector3.ZERO
	var way := target + Vector3.UP * ground - (b.global_position + Vector3.UP * Blob.EYE_HEIGHT)
	b.look_yaw = atan2(-way.x, -way.z)
	b.look_pitch = atan2(way.y, Vector2(way.x, way.z).length())
	b.reset_physics_interpolation()
