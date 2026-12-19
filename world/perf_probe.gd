class_name PerfProbe
extends Node
## --perf <s>: misst nach dem Einschwingen s Sekunden lang die Frame-Zeiten, schreibt eine
## Zusammenfassung (Zeile beginnt mit PERF) und beendet das Spiel. Die längsten Frames nennt es
## mit Zeitpunkt und Position, damit man Ruckler einem Ort zuordnen kann.

const WARMUP := 4.0

var world: Node
var seconds: float
var stats := FrameStats.new()
var _t := 0.0
var _worst: Array = []    ## [[ms, t, pos]]


func _init(game_world: Node, duration: float) -> void:
	world = game_world
	seconds = duration
	name = "PerfProbe"
	process_mode = Node.PROCESS_MODE_ALWAYS


func _process(delta: float) -> void:
	_t += delta
	if _t < WARMUP:
		return
	var ms := delta * 1000.0
	stats.add(ms)
	var b: Node3D = world.get("local_blob")
	_worst.append([ms, _t - WARMUP, b.global_position if b and is_instance_valid(b) else Vector3.ZERO])
	_worst.sort_custom(func(a: Array, c: Array) -> bool: return a[0] > c[0])
	if _worst.size() > 5:
		_worst.resize(5)
	if _t >= WARMUP + seconds:
		print("PERF %s" % stats.text())
		var k: Node3D = world.get("kombi")
		if k:
			print("PERF Kombi %.0f km/h, Ende bei %s" % [k.call("km_h") if k.has_method("km_h") else 0.0, k.global_position.round()])
		for w: Array in _worst:
			print("PERF  %.1f ms bei %.1f s, Position %s" % [w[0], w[1], (w[2] as Vector3).round()])
		get_tree().quit()
