extends "res://tools/weather_sheet.gd"
## Bildzeit je Wetter, gestartet von tools/weather_review.gd mit
##   --ab clear,rain,storm --at street:13,town:13 [--rounds 6]
## Alle Lagen laufen im selben Prozess reihum. So trifft Last von anderen Programmen jede gleich, und nur
## die Unterschiede zur ersten Lage zählen, nicht die absoluten Werte.

const PAUSE := 1.0            ## s Einschwingen nach jedem Wechsel
const MEASURE := 1.5          ## s Messung

var _states := PackedStringArray()
var _spots := PackedStringArray()
var _rounds := 6


func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	for i in a.size() - 1:
		match a[i]:
			"--ab":
				_states = a[i + 1].split(",")
			"--at":
				_spots = a[i + 1].split(",")
			"--rounds":
				_rounds = int(a[i + 1])
	_run.call_deferred()


func _run() -> void:
	var world := await _open()
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var view := get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(view, true)
	for spot in _spots:
		var place := spot.get_slice(":", 0)
		_aim(world, place)
		var all := {}             # Lage → {"bild": [ms je Runde], "gpu": …, "cpu": …}
		for id in _states:
			all[id] = {"bild": [], "gpu": [], "cpu": []}
		for r in _rounds + 1:
			for id in _states:
				_set_weather(id, float(spot.get_slice(":", 1)))
				await get_tree().create_timer(PAUSE).timeout
				var got := {"bild": [], "gpu": [], "cpu": []}
				var end := Time.get_ticks_msec() + int(MEASURE * 1000.0)
				var last := Time.get_ticks_usec()
				while Time.get_ticks_msec() < end:
					await get_tree().process_frame
					var t := Time.get_ticks_usec()
					got.bild.append((t - last) / 1000.0)
					last = t
					got.gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(view))
					got.cpu.append(RenderingServer.viewport_get_measured_render_time_cpu(view))
				if r > 0:         # die erste Runde baut noch Shader
					for k: String in got:
						all[id][k].append(_median(got[k]))
		for id in _states:
			var line := "WETTERZEIT %-7s %-12s" % [id, spot]
			for k: String in ["bild", "gpu", "cpu"]:
				var gap := []
				for r in _rounds:
					gap.append(all[id][k][r] - all[_states[0]][k][r])
				line += "  %s %6.2f ms (%+.2f)" % [k, _median(all[id][k]), _median(gap)]
			print(line)
	get_tree().quit()


static func _median(v: Array) -> float:
	var s := v.duplicate()
	s.sort()
	return s[s.size() / 2]
