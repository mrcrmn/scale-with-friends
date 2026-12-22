extends SceneTree
## Misst das Fahren mit Anhänger und schreibt eine Tabelle, wie tools/drive_bench.gd ohne ihn.
## Aufruf: $GODOT --headless --fixed-fps 120 --path . -s tools/tow_bench.gd [-- --only schlingern,rueckwaerts]
## Grenzwerte stehen in tests/unit/test_trailer.gd, die Stellschrauben oben in vehicles/trailer/trailer.gd.

const BENCH := "res://tests/support/tow_bench.gd"


func _initialize() -> void:
	_go.call_deferred()


func _go() -> void:
	await process_frame
	var args := OS.get_cmdline_user_args()
	var at := args.find("--only")
	var only := args[at + 1].split(",") if at >= 0 else PackedStringArray()
	var b: Node3D = load(BENCH).new()
	root.add_child(b)
	b.ground()
	var parts := [
		["stand", "Stehen", b.still], ["gas", "Anfahren", b.pull_away], ["gas", "Anfahren beladen", b.pull_away.bind(true)],
		["bremsen", "Bremsen 50", b.tow_stop.bind(50.0)], ["bremsen", "Bremsen 90", b.tow_stop.bind(90.0)],
		["schlingern", "Schlenker 50", b.sway.bind(50.0)], ["schlingern", "Schlenker 80", b.sway.bind(80.0)],
		["schlingern", "Schlenker 110", b.sway.bind(110.0)],
		["einschlag", "Volleinschlag 15", b.tow_lock.bind(15.0)], ["einschlag", "Volleinschlag 40", b.tow_lock.bind(40.0)],
		["einschlag", "Volleinschlag 70", b.tow_lock.bind(70.0)],
		["rueckwaerts", "Rückwärts gerade", b.back_straight], ["rueckwaerts", "Rückwärts um die Ecke", b.back_corner],
		["rueckwaerts", "Rückwärts andersherum", b.back_corner.bind(-90.0)], ["rueckwaerts", "Eingeklappt", b.jackknife],
		["steigung", "Steigung 8 %", b.tow_hill.bind(0.08)], ["steigung", "Steigung 14 %", b.tow_hill.bind(0.14)],
		["kuppe", "Kuppe 50", b.tow_crest.bind(50.0)], ["kuppe", "Kuppe 80", b.tow_crest.bind(80.0)],
	]
	for p: Array in parts:
		if not only.is_empty() and not only.has(p[0]):
			continue
		var r: Dictionary = await (p[2] as Callable).call()
		var words := PackedStringArray()
		for k: String in r:
			words.append("%s %s" % [k, r[k] if not r[k] is float else String.num(r[k], 2)])
		print("TOW %-24s %s" % [p[1], "  ".join(words)])
	quit()
