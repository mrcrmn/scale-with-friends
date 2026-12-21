class_name MinigameLogic
extends RefCounted
## Basisklasse der Einbau-Minigames: deterministisch per Seed, Schritt für Schritt
## mit einer Eingabe pro Schritt. Die Darstellung liest nur den Zustand.
##
## Eingabe (Dictionary):
##   move: Vector2   – Korrektur (Maus/Stick), Einheiten pro Sekunde
##   push: float     – Halten zum Schieben (0..1)
##   press: bool     – in diesem Schritt gedrückt (Timing)
##   rotate: int     – in diesem Schritt gedreht (-1, 0, 1)

signal event(kind: String)   ## für Sound und Effekte: jam, screw, slip, click, wrong, done

var rng := RandomNumberGenerator.new()
var tool: ToolData
var condition := 1.0
var time := 0.0
var phase := 0
var finished := false
var notes: PackedStringArray = []
var penalty := 0.0
## Timing-Zeiger 0..1, Ziel ist 0,5
var ring := 0.0
var _ring_dir := 1.0
var _bot_rng := RandomNumberGenerator.new()


func setup(seed_value: int, used_tool: ToolData = null, item_condition := 1.0) -> void:
	rng.seed = seed_value
	tool = used_tool
	condition = item_condition
	_start()


func _start() -> void:
	pass


func step(_dt: float, _input: Dictionary) -> void:
	pass


func is_done() -> bool:
	return finished


## 0..1 für Fortschrittsanzeige
func progress() -> float:
	return 0.0


func phase_name() -> String:
	return ""


## Hinweistext für die Anzeige
func hint() -> String:
	return ""


func tolerance() -> float:
	return tool.tolerance_factor if tool else 1.0


func speed() -> float:
	return tool.speed_factor if tool else 1.0


func raw_score() -> float:
	return 0.0


func result() -> MinigameResult:
	var r := MinigameResult.new()
	r.score = QualityScore.apply_condition(clampf(raw_score() - penalty, 0.0, 100.0), condition)
	r.notes = notes
	r.duration = time
	return r


## Eingabe eines simulierten Spielers (für Tests und --autotest). skill 1 = sauber, 0 = planlos.
func bot_input(_skill: float) -> Dictionary:
	return {}


## Timing-Zeiger pendeln lassen (rate Durchläufe pro Sekunde)
func _swing_ring(dt: float, rate: float) -> void:
	ring += _ring_dir * rate * 2.0 * dt
	if ring > 1.0:
		ring = 2.0 - ring
		_ring_dir = -1.0
	elif ring < 0.0:
		ring = -ring
		_ring_dir = 1.0


## Abzug für Trödeln: ein halber Punkt je Sekunde nach der Freizeit
func _time_penalty(free_s: float) -> float:
	return maxf(time - free_s, 0.0) * 0.5


func _note(text: String) -> void:
	if not notes.has(text):
		notes.append(text)


static func input(move := Vector2.ZERO, push := 0.0, press := false, rotate := 0) -> Dictionary:
	return {"move": move, "push": push, "press": press, "rotate": rotate}
