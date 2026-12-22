extends SceneTree
## Misst das Fahrverhalten des Vans mit festen Manövern und schreibt eine Tabelle.
## Aufruf: $GODOT --headless --fixed-fps 120 --path . -s tools/drive_bench.gd [-- --only bremsen,kreis] [--json <datei>]
## Mit --fixed-fps rechnet er so schnell, wie der Rechner kann. Grenzwerte stehen in
## tests/unit/test_van_handling.gd, die Stellschrauben mit Erklärung in vehicles/van/van_tuning.gd.
## Werte ausprobieren, ohne etwas zu ändern: --tune peak_torque=200,steer_g=1.0 (geht auch im Spiel).

const BENCH := "res://tests/support/drive_bench.gd"

var _rows: Array = []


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
	for part: Array in _parts(b):
		if only.is_empty() or only.has(part[0]):
			for e: Array in part[1]:
				var r: Variant = await (e[1] as Callable).call()
				_row(e[0], r)
	at = args.find("--json")
	if at >= 0:
		var f := FileAccess.open(args[at + 1], FileAccess.WRITE)
		f.store_string(JSON.stringify(_rows, "\t"))
	quit()


func _parts(b: Node3D) -> Array:
	return [
		["gas", [["Beschleunigen leer", b.accelerate], ["Beschleunigen beladen", b.accelerate.bind(true)]]],
		["bremsen", [["Bremsen 50 leer", b.brake_from.bind(50.0)], ["Bremsen 50 beladen", b.brake_from.bind(50.0, true)],
			["Bremsen 100 leer", b.brake_from.bind(100.0)]]],
		["einschlag", [["Volleinschlag 30", b.full_lock.bind(30.0)], ["Volleinschlag 60", b.full_lock.bind(60.0)],
			["Volleinschlag 90", b.full_lock.bind(90.0)], ["Volleinschlag 60 beladen", b.full_lock.bind(60.0, true)],
			["Volleinschlag 90 beladen", b.full_lock.bind(90.0, true)]]],
		["lenken", [["Antippen 50", b.tap.bind(50.0)], ["Antippen 90", b.tap.bind(90.0)], ["Loslassen 50", b.let_go.bind(50.0)],
			["Loslassen 90", b.let_go.bind(90.0)], ["Loslassen 90 beladen", b.let_go.bind(90.0, true)], ["Ausrollen 50", b.coast.bind(50.0)]]],
		["kreis", [["Kreis 40 m leer", b.circle], ["Kreis 40 m beladen", b.circle.bind(true)]]],
		["slalom", [["Slalom 45", b.slalom.bind(45.0)], ["Slalom 60", b.slalom.bind(60.0)], ["Slalom 60 beladen", b.slalom.bind(60.0, true)]]],
		["lastwechsel", [["Gas weg 60", b.lift_off.bind(60.0)], ["Kurvenbremsung 60", b.lift_off.bind(60.0, true)],
			["Gas weg 90", b.lift_off.bind(90.0)]]],
		["handbremse", [["Handbremse 40", b.handbrake_turn.bind(40.0)], ["Handbremse 60", b.handbrake_turn.bind(60.0)],
			["Handbremse 60 kurz", b.handbrake_turn.bind(60.0, 0.4)],
			["Handbremse 60 beladen", b.handbrake_turn.bind(60.0, 0.9, true)], ["Drift 55", b.drift.bind(55.0)]]],
		["bordstein", [["Bordstein 20 gerade", b.curb.bind(20.0)], ["Bordstein 40 schräg", b.curb.bind(40.0, 30.0)]]],
		["schlagloch", [["Schlaglöcher 30", b.potholes.bind(30.0)], ["Schlaglöcher 60", b.potholes.bind(60.0)], ["Schlaglöcher 90", b.potholes.bind(90.0)],
			["Schlaglöcher 60 beladen", b.potholes.bind(60.0, true)]]],
		["kuppe", [["Kuppe 50", b.crest.bind(50.0)], ["Kuppe 80", b.crest.bind(80.0)], ["Kuppe 80 beladen", b.crest.bind(80.0, true)]]],
		["steigung", [["Steigung 8 %", b.hill.bind(0.08)], ["Steigung 8 % beladen", b.hill.bind(0.08, true)],
			["Steigung 18 % beladen", b.hill.bind(0.18, true)]]],
		["aussteigen", [["Ohne Fahrer 5", b.abandoned.bind(5.0)], ["Ohne Fahrer 15", b.abandoned.bind(15.0)], ["Ohne Fahrer 15 beladen", b.abandoned.bind(15.0, 0.0, true)],
			["Ohne Fahrer 50", b.abandoned.bind(50.0)], ["Ohne Fahrer 15, 8 % bergab", b.abandoned.bind(15.0, 0.08)],
			["Ohne Fahrer 15, 18 % bergab", b.abandoned.bind(15.0, 0.18)], ["Ohne Fahrer 15, 18 % bergauf", b.abandoned.bind(15.0, -0.18)]]],
		["belag", _surfaces(b)],
		["kosten", [["µs je Schritt", b.cost]]],
	]


## Dieselben Manöver auf weichem Boden.
func _surfaces(b: Node3D) -> Array:
	var out := []
	for e: Array in _grounds():
		var on := func(what: Callable) -> Variant:
			var before: Variant = b.surface
			b.surface = e[1]
			var r: Variant = await what.call()
			b.surface = before
			return r
		out.append(["%s: Gas" % e[0], on.bind(b.accelerate.bind(false, 12.0))])
		out.append(["%s: Bremsen 50" % e[0], on.bind(b.brake_from.bind(50.0))])
		out.append(["%s: Volleinschlag 45" % e[0], on.bind(b.full_lock.bind(45.0))])
		out.append(["%s: Handbremse 45" % e[0], on.bind(b.handbrake_turn.bind(45.0))])
		out.append(["%s: 18 %% beladen" % e[0], on.bind(b.hill.bind(0.18, true))])
	return out


func _grounds() -> Array:
	return [["Gras", 1], ["Sand", 2], ["Schotter", {"grip": 0.78, "roll": 0.045, "bump": 0.007}]]


func _row(title: String, r: Variant) -> void:
	_rows.append([title, r])
	if r is Dictionary:
		var words := PackedStringArray()
		for k: String in r:
			words.append("%s %s" % [k, r[k] if not r[k] is float else String.num(r[k], 2)])
		print("BENCH %-24s %s" % [title, "  ".join(words)])
	else:
		print("BENCH %-24s %s" % [title, String.num(r, 1)])
