extends SceneTree
## Fahrwerte aller Boote als Tabelle: Beschleunigung, Gleiten, Wendekreis, Ausrollen, Rollen und Stampfen.
## Aufruf: $GODOT --headless --path . -s tools/boat_bench.gd


func _initialize() -> void:
	_start.call_deferred()


func _start() -> void:
	var bench: GDScript = load("res://tests/support/boat_bench.gd")
	for file in DirAccess.get_files_at("res://data/boats"):
		var tune: BoatTuning = load("res://data/boats/" + file.trim_suffix(".remap"))
		for people in [1, tune.seats.size()]:
			var b: RefCounted = bench.new(tune, people)
			var s: Dictionary = b.sprint()
			var c: Dictionary = b.coast()
			var b2: RefCounted = bench.new(tune, people)
			b2.sprint(25.0)
			var k: Dictionary = b2.circle()
			var b3: RefCounted = bench.new(tune, people)
			var slow: Dictionary = b3.circle(0.35, 40.0)
			var b4: RefCounted = bench.new(tune, people)
			b4.gas = -1.0
			b4.run(15.0)
			print("%s mit %d: Masse %d kg, Tiefgang %.2f m, Ursprung %+.2f m, Trimm %.1f°, Schlagseite %.1f°" % [tune.id, people, b.load.mass, s.draft, s.ride, s.rest_trim, s.rest_heel])
			print("   15 km/h %.1f s, 25 km/h %.1f s, 40 km/h %.1f s, Spitze %.1f km/h; gleitet ab %.0f km/h, Bug höchstens %.1f°, bei Spitze %.1f°, Druck trägt %.0f %%" % [
				s.t15, s.t25, s.t40, s.top, s.plane, s.max_trim, s.run_trim, s.lifted * 100.0])
			print("   Ausrollen %.0f m in %.1f s, rückwärts %.1f km/h" % [c.way, c.time, -b4.kmh()])
			print("   Wendekreis Vollgas %.1f m (%.0f km/h, %.0f°/s, Krängung %.1f°, Schwimmwinkel %.1f°), langsam %.1f m (%.0f km/h)" % [
				k.width, k.kmh, k.rate, k.heel, k.slip, slow.width, slow.kmh])
			var r: Dictionary = bench.new(tune, people).sway(2)
			var p: Dictionary = bench.new(tune, people).sway(0, 0.3)
			print("   Rollen %.2f Hz (Rest %.0f %%), Stampfen %.2f Hz (Rest %.0f %%)" % [r.hz, r.decay * 100.0, p.hz, p.decay * 100.0])
		for sea: float in [0.17, 0.4, 0.68]:
			var w: RefCounted = bench.new(tune, 1, [], sea)
			w.xf.origin.z = 500.0                 # quer über den offenen See, dort sind die Wellen am höchsten
			w.gas = 1.0
			w.run(4.0)
			var air := [0]
			var lo := [90.0, -90.0, 0.0]
			w.max_impact = 0.0
			w.run(13.0, func() -> void:
				if w.hull.wet <= 0.02:
					air[0] += 1
				lo[0] = minf(lo[0], w.trim())
				lo[1] = maxf(lo[1], w.trim())
				lo[2] = maxf(lo[2], absf(w.heel())))
			print("   Welle %.2f m: %.0f km/h, in der Luft %.1f %%, Trimm %.1f bis %.1f°, Rollen bis %.1f°, Stoß %.1f g" % [
				sea, w.kmh(), air[0] / 15.6, lo[0], lo[1], lo[2], w.max_impact / 9.81])
	quit()
