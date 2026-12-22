extends SceneTree
## Haben Host und Gast dasselbe Wetter? Schreibt jede Sekunde eine Zeile, die tools/weather_pair.sh
## vergleicht: Spielstunde, Startwert, Prüfsumme der nächsten zehn Tage, was der Himmel gerade zeigt, Nässe
## und was der Van an Haftung hat. Aufruf (headless, nach -- die üblichen Startargumente; mit --until läuft es,
## bis es diese Datei gibt):
##   $GODOT --headless --path . -s tools/weather_pair.gd -- --host --port <n> [--for <s>] [--until <datei>]

const TIMEOUT := 400.0

var _left := 20.0
var _until := ""
var _age := 0.0
var _tick := 0.0


func _init() -> void:
	var a := OS.get_cmdline_user_args()
	for i in a.size() - 1:
		if a[i] == "--for":
			_left = float(a[i + 1])
		elif a[i] == "--until":
			_until = a[i + 1]
	change_scene_to_file.call_deferred(ProjectSettings.get_setting("application/run/main_scene"))


func _process(delta: float) -> bool:
	_age += delta
	if _age > TIMEOUT:
		printerr("ERROR: Zeitüberschreitung")
		quit(1)
		return true
	var world := root.find_child("World", true, false)
	var game := root.get_node_or_null("Game")
	if world == null or game == null or game.sim == null or world.get("local_blob") == null or world.get("van") == null:
		return false
	_left -= delta
	_tick -= delta
	if _tick <= 0.0:
		_tick = 1.0
		var w: RefCounted = game.sim.weather
		var view: Node = world.get_node("Weather")
		print("PAAR t=%.3f seed=%d plan=%d id=%s regen=%.3f wolken=%.3f nass=%.3f pfuetzen=%.3f griff=%.3f" % [game.sim.clock.total_hours(),
			w.seed, _outlook(w), view.now.get("id", "-"), view.now.get("rain", -1.0), view.now.get("veil", -1.0), w.wet, w.puddles, view.van_grip(0.0)])
	if _left > 0.0 if _until == "" else not FileAccess.file_exists(_until):
		return false
	var saver := world.get_node_or_null("Saver")
	if saver and game.save_name != "" and not game.mirror:
		saver.save()
	quit(0)
	return true


## Wetter der nächsten zehn Tage ab Tag 1, alle halbe Stunde.
static func _outlook(w: RefCounted) -> int:
	var all := []
	for i in 480:
		var now: Dictionary = w.at(i * 0.5)
		all.append([now.id, snappedf(now.rain, 0.001), snappedf(now.veil, 0.001), w.strikes(i * 0.5, i * 0.5 + 0.5).size()])
	return hash(all) % 100000
