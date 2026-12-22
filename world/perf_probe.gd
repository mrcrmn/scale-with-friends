class_name PerfProbe
extends Node
## --perf <s>: misst nach dem Einschwingen s Sekunden lang die Frame-Zeiten, schreibt eine
## Zusammenfassung (Zeile beginnt mit PERF) und beendet das Spiel. Die längsten Frames nennt es
## mit Zeitpunkt und Position, damit man Ruckler einem Ort zuordnen kann, und sagt dazu, wie viele
## Shader-Varianten die Grafikkarte in diesem Frame neu übersetzt hat (nur beim ersten Mal, danach
## liegen sie im Shader-Speicher).

const WARMUP := 4.0
const COMPILES: Array[Performance.Monitor] = [Performance.PIPELINE_COMPILATIONS_CANVAS, Performance.PIPELINE_COMPILATIONS_MESH,
	Performance.PIPELINE_COMPILATIONS_SURFACE, Performance.PIPELINE_COMPILATIONS_DRAW, Performance.PIPELINE_COMPILATIONS_SPECIALIZATION]

var world: Node
var seconds: float
var stats := FrameStats.new()
var _t := 0.0
var _worst: Array = []    ## [[ms, t, pos, neue Shader-Varianten]]
var _compiled := 0


func _init(game_world: Node, duration: float) -> void:
	world = game_world
	seconds = duration
	name = "PerfProbe"
	process_mode = Node.PROCESS_MODE_ALWAYS


func _process(delta: float) -> void:
	_t += delta
	var compiled := 0
	for m in COMPILES:
		compiled += int(Performance.get_monitor(m))
	var fresh := compiled - _compiled
	_compiled = compiled
	if _t < WARMUP:
		return
	var ms := delta * 1000.0
	stats.add(ms)
	var b: Node3D = world.get("local_blob")
	_worst.append([ms, _t - WARMUP, b.global_position if b and is_instance_valid(b) else Vector3.ZERO, fresh])
	_worst.sort_custom(func(a: Array, c: Array) -> bool: return a[0] > c[0])
	if _worst.size() > 5:
		_worst.resize(5)
	if _t >= WARMUP + seconds:
		print("PERF %s" % stats.text())
		var k: Node3D = world.get("van")
		if k:
			print("PERF Van %.0f km/h, Ende bei %s" % [k.call("km_h") if k.has_method("km_h") else 0.0, k.global_position.round()])
		for w: Array in _worst:
			print("PERF  %.1f ms bei %.1f s, Position %s, %d Shader neu" % [w[0], w[1], (w[2] as Vector3).round(), w[3]])
		get_tree().quit()
