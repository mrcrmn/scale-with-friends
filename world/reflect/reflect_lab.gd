class_name ReflectLab
extends Node
## --reflect-lab <ordner>[,station,…]: vergleicht die Spiegelungen in einem Lauf. Stellt den eigenen Blob
## nacheinander vor die Spiegel und das Planschbecken, macht je Verfahren ein Bild und misst danach
## abwechselnd (A/B/C, mehrere Runden) die Bildzeiten. Zeilen beginnen mit REFLECT, am Ende Schluss.
## Verglichen wird der Median: Mittelwerte verderben einzelne lange Bilder anderer Programme.

const ROUNDS := 5
const SETTLE := 0.25
const MEASURE := 0.6
## Name, Ort der Augen (y nur in Häusern: Höhe des Bodens), Blickziel (y über dem Boden), Uhrzeit, Garagentor offen
const STATIONS := [
	["mirror", Vector3(1.9, 0.0, -1.5), Vector3(3.45, 1.0, -1.45), 14.0, false],
	["mirror_side", Vector3(2.0, 0.0, -2.75), Vector3(3.45, 0.95, -1.45), 17.5, true],
	["mirror_far", Vector3(-1.8, 0.0, 0.4), Vector3(3.45, 0.95, -1.45), 21.5, false],
	["rack", Vector3(1.0, 0.0, 2.0), Vector3(3.45, 0.9, -1.45), 11.0, true],
	["mirror_night", Vector3(2.75, 0.0, -2.6), Vector3(3.45, 1.0, -1.45), 22.0, true],
	["bath", Vector3(-5.95, 0.1, -0.35), Vector3(-5.89, 1.5, 0.6), 21.0, false],
	["pool", Vector3(11.7, 0.0, 10.9), Vector3(11.6, 0.35, 9.2), 11.0, false],
	["pool_low_sun", Vector3(9.4, 0.0, 9.6), Vector3(11.7, 0.35, 9.2), 19.6, false],
]
const PANE := Vector2(2.6, 1.5)      ## Prüfspiegel am nächsten Überweg: Markierungen, Schilder, viel Straße

var host: Reflections
var folder: String
var only: PackedStringArray            ## nur diese Stationen, leer = alle


## Messwerte eines Verfahrens an einer Stelle.
class Tally:
	var frames: Array[float] = []        ## Bildzeiten (ms)
	var gpu := 0.0
	var mirror_gpu := 0.0
	var cpu := 0.0
	var mirror_cpu := 0.0
	var calls := Vector2i.ZERO           ## Zeichenaufrufe der zweiten Kamera: sichtbar, für Schatten

	func text() -> String:
		var n := maxf(frames.size(), 1.0)
		frames.sort()
		@warning_ignore("integer_division")
		return "Median %.2f ms | Haupt-GPU %.2f | Spiegel-GPU %.2f | CPU Zeichnen %.2f, davon Spiegel %.2f | %d Bilder | Aufrufe %d, Schatten %d" % [
			frames[frames.size() / 2] if frames else 0.0, gpu / n, mirror_gpu / n, cpu / n, mirror_cpu / n, frames.size(), calls.x, calls.y]


func _init(reflections: Reflections, target: String) -> void:
	host = reflections
	only = target.split(",", false)
	folder = only[0]
	only.remove_at(0)
	name = "ReflectLab"


func _ready() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	_run.call_deferred()


func _run() -> void:
	var blob: Blob = host.world.local_blob
	await _wait(5.0 if Args.cable == "" else 14.0)          # --cable geht erst noch ein paar Schritte
	print("REFLECT Treiber %s, Raytracing %s" % [RenderingServer.get_current_rendering_driver_name(), "ja" if Reflections.can_trace() else "nein"])
	# Name → Verfahren; „whole“ ist die zweite Kamera ohne alles, was ihr Arbeit erspart
	var modes := {&"off": ReflectChoice.Mode.OFF, &"whole": ReflectChoice.Mode.SIMPLE, &"simple": ReflectChoice.Mode.SIMPLE}
	if Reflections.can_trace():
		modes[&"raytraced"] = ReflectChoice.Mode.RAYTRACED
	host.world.hud.visible = false
	# Wolken halten für den Vergleich an: Zwischen zwei Bildern zögen sie sonst weiter
	var dome: SkyDome = host.world.day_night.sky.sky
	print("REFLECT Wolken ziehen im Zenit %.2f Grad je Sekunde" % rad_to_deg(atan(dome.wind_speed * 0.01 / (dome.cumulus_size * 0.0212242) / 50.0)))
	dome.process_method = SkyDome.MANUAL
	for s: Array in STATIONS + _street():
		if only and not only.has(s[0]):
			continue
		_stand(blob, s[1], s[2])
		Game.speed = 0.0
		if Game.sim:
			Game.sim.clock.hours = s[3]
		host.world.day_night.set_time(s[3])
		host.world.garage.door.set_open(s[4], true)
		await _wait(1.0)
		var tallies := {}
		for m: StringName in modes:
			_use(m, modes[m])
			tallies[m] = Tally.new()
			await _wait(1.6)
			await _loaded()
			_stand(blob, s[1], s[2])
			await _wait(0.1)
			await RenderingServer.frame_post_draw
			var file := "%s/%s_%s_%s.png" % [folder, RenderingServer.get_current_rendering_driver_name(), s[0], m]
			get_viewport().get_texture().get_image().save_png(file)
		if host.rays:
			print("REFLECT %s: %s" % [s[0], host.rays.scene.text()])
		for r in ROUNDS:
			for m: StringName in modes:
				_use(m, modes[m])
				await _wait(SETTLE)
				await _loaded()
				await _measure(tallies[m])
		for m: StringName in modes:
			print("REFLECT %-12s %-10s %s" % [s[0], m, (tallies[m] as Tally).text()])
	print("REFLECT Speicher %.0f MB" % (RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1048576.0))
	# Zum Schluss umschalten wie im Spiel mit F10: Dabei wird das Verfahren davor aufgelöst
	Args.reflect_lab = ""
	for m: ReflectChoice.Mode in modes.values() + [ReflectChoice.Mode.SIMPLE]:
		host.set_mode(m)
		await _wait(1.2)
	get_viewport().get_texture().get_image().save_png("%s/%s_umgeschaltet.png" % [folder, RenderingServer.get_current_rendering_driver_name()])
	get_tree().quit()


func _use(id: StringName, mode: ReflectChoice.Mode) -> void:
	PlanarView.whole = id == &"whole"
	if host.mode != mode:
		host.set_mode(mode)


## Raytracing lädt die Umgebung nach und nach; gemessen wird erst, wenn alles da ist.
func _loaded() -> void:
	var until := Time.get_ticks_msec() + 8000
	while host.mode == ReflectChoice.Mode.RAYTRACED and Time.get_ticks_msec() < until and (host.rays.scene == null or not host.rays.scene.ready()):
		await get_tree().process_frame


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, true, false, true).timeout


func _measure(into: Tally) -> void:
	var main := get_viewport().get_viewport_rid()
	var until := Time.get_ticks_usec() + int(MEASURE * 1e6)
	var last := Time.get_ticks_usec()
	while last < until:
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		into.frames.append((now - last) / 1000.0)
		last = now
		into.gpu += RenderingServer.viewport_get_measured_render_time_gpu(main)
		into.mirror_gpu += host.gpu_time()
		into.mirror_cpu += host.cpu_time()
		into.cpu += RenderingServer.viewport_get_measured_render_time_cpu(main) + host.cpu_time()
	if host.mode == ReflectChoice.Mode.SIMPLE:
		var view := host.planar.get_viewport_rid()
		const CALLS := RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME
		into.calls = Vector2i(RenderingServer.viewport_get_render_info(view, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, CALLS),
				RenderingServer.viewport_get_render_info(view, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW, CALLS))


## Blob hinstellen und auf das Ziel schauen lassen.
func _stand(b: Blob, at: Vector3, target: Vector3) -> void:
	var inside := at.y > 0.0 or (absf(at.x) < 3.5 and at.z < 4.5)
	var ground: float = at.y if inside else host.world.valley.height(at.x, at.z)
	b.global_position = Vector3(at.x, ground + 0.02, at.z)
	b.velocity = Vector3.ZERO
	var way := target + Vector3.UP * (0.0 if at.y > 0.0 else ground) - (b.global_position + Vector3.UP * Blob.EYE_HEIGHT)
	b.look_yaw = atan2(-way.x, -way.z)
	b.look_pitch = atan2(way.y, Vector2(way.x, way.z).length())
	b.reset_physics_interpolation()


## Stellt am Überweg, der der Garage am nächsten liegt, einen Spiegel quer auf die Straße. Nur hier im
## Vergleich, im Spiel steht dort keiner.
func _street() -> Array:
	var net: RoadNetwork = host.world.valley.roads
	var built: Array[Node] = host.world.find_children("*", "RoadBuilder", false, false)
	if built.is_empty():
		return []
	var best := INF
	var at := Vector2.ZERO
	var way := Vector2.ZERO
	for n in (built[0] as RoadBuilder).junctions.nodes:
		for a: JunctionPlan.Arm in n.arms:
			var p: Vector2 = net.point_at(a.road, a.at(a.cross.y))
			if a.cross != Vector2.ZERO and p.length() < best:
				best = p.length()
				at = p + a.dir * 4.5
				way = a.dir
	if best == INF:
		return []
	var ground: float = host.world.valley.height(at.x, at.y)
	var pane := MirrorSurface.pane(PANE, 9.0)
	host.world.add_child(pane)
	pane.global_position = Vector3(at.x, ground + 0.2 + PANE.y * 0.5, at.y)
	pane.rotation.y = atan2(-way.x, -way.y)
	var eye := at - way * 2.6 + way.orthogonal() * 0.7
	return [["street", Vector3(eye.x, 0.0, eye.y), Vector3(at.x, 0.75, at.y), 10.0, false]]
