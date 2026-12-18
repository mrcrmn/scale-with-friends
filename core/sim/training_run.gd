class_name TrainingRun
extends RefCounted
## Ein Trainingslauf: Budget in CE-Stunden, Checkpoints bei 25/50/75/100 %.
## Ab dem 50-%-Checkpoint lässt sich das Modell veröffentlichen, früher heißt schwächer.
## Eine Minor-Version startet bei der Qualität ihres Vorgängers (base_quality).
##
## Sicherungen: Je nach Modus wird alle 5/10/25 % gesichert, häufiger kostet mehr Compute
## (Overhead). Ein Ausfall wirft den Lauf auf die letzte Sicherung zurück (rollback).
## Die Qualitäts-Checkpoints liegen immer auf einer Sicherung.
##
## Evaluation: Jeder Checkpoint kann einen versteckten Ausreißer haben (flaw, Qualitätsverlust).
## Eine Evaluation kostet EVAL_FRACTION des Budgets an Compute, pausiert das Training und
## entschärft einen gefundenen Ausreißer auf FLAW_FIX Qualitätspunkte.

const CHECKPOINTS: Array[float] = [0.25, 0.5, 0.75, 1.0]
const RELEASE_FROM := 1   ## Index des ersten veröffentlichbaren Checkpoints (50 %)
## Sicherungsmodi: Abstand als Anteil des Budgets und Overhead (Anteil der Trainingsleistung)
const SAVE_MODES := {
	&"often": {"every": 0.05, "overhead": 0.08},
	&"normal": {"every": 0.10, "overhead": 0.04},
	&"rare": {"every": 0.25, "overhead": 0.01},
}
const EVAL_FRACTION := 0.04
const FLAW_FIX := 2.0

var model_id: StringName
var display_name := ""
## Version: Generation und Minor (v1.2 = 1, 2)
var major := 0
var minor := 0
var budget_ce_h := 300.0
var progress_ce_h := 0.0
## Qualität, die das Modell bei 100 % erreicht, und Ausgangsqualität bei 0 %
var max_quality := 50.0
var base_quality := 0.0
var running := false
## Anzahl erreichter Checkpoints
var reached := 0
var save_mode: StringName = &"normal"
## Fortschritt bei der letzten Sicherung
var saved_ce_h := 0.0
## Versteckter Ausreißer des besten Checkpoints (Qualitätsverlust, 0 = sauber)
var flaw := 0.0
var evaluated := false
## Restliche Evaluation in CE-Stunden (> 0, solange sie läuft)
var eval_left_ce_h := 0.0


func _init(spec: Dictionary = {}) -> void:
	model_id = StringName(spec.get("id", &"v0_mini"))
	display_name = String(spec.get("name", "v0 Mini"))
	budget_ce_h = float(spec.get("budget_ce_h", budget_ce_h))
	max_quality = float(spec.get("max_quality", max_quality))
	base_quality = clampf(float(spec.get("base_quality", 0.0)), 0.0, max_quality)
	major = int(spec.get("major", 0))
	minor = int(spec.get("minor", 0))
	set_save_mode(StringName(spec.get("save_mode", &"normal")))


func fraction() -> float:
	return clampf(progress_ce_h / budget_ce_h, 0.0, 1.0) if budget_ce_h > 0.0 else 1.0


func is_done() -> bool:
	return reached >= CHECKPOINTS.size()


## Braucht der Lauf gerade Rechenleistung (Training oder Evaluation)?
func is_busy() -> bool:
	return running or is_evaluating()


func is_evaluating() -> bool:
	return eval_left_ce_h > 0.0


func set_save_mode(mode: StringName) -> bool:
	if not SAVE_MODES.has(mode):
		return false
	save_mode = mode
	return true


func save_every() -> float:
	return float(SAVE_MODES[save_mode].every)


func overhead() -> float:
	return float(SAVE_MODES[save_mode].overhead)


func saved_fraction() -> float:
	return clampf(saved_ce_h / budget_ce_h, 0.0, 1.0) if budget_ce_h > 0.0 else 1.0


## Rechnet ce CE für dt_h Stunden ein. Gibt erreichte Checkpoints und das Ende einer
## Evaluation als Ereignisse zurück. Eine laufende Evaluation hat Vorrang vor dem Training.
func step(ce: float, dt_h: float) -> Array[Dictionary]:
	var events: Array[Dictionary] = []
	if ce <= 0.0 or dt_h <= 0.0:
		return events
	if is_evaluating():
		eval_left_ce_h = maxf(0.0, eval_left_ce_h - ce * dt_h)
		if not is_evaluating():
			evaluated = true
			var found := flaw > 0.0
			events.append({"type": &"evaluation_done", "model": model_id, "name": display_name,
				"flaw": flaw, "found": found})
			if found:
				flaw = minf(flaw, FLAW_FIX)
		return events
	if not running or is_done():
		return events
	progress_ce_h = minf(budget_ce_h, progress_ce_h + ce * (1.0 - overhead()) * dt_h)
	var step_ce := save_every() * budget_ce_h
	if step_ce > 0.0:
		saved_ce_h = maxf(saved_ce_h, floorf(progress_ce_h / step_ce + 0.00001) * step_ce)
	while reached < CHECKPOINTS.size() and fraction() >= CHECKPOINTS[reached] - 0.00001:
		reached += 1
		saved_ce_h = maxf(saved_ce_h, CHECKPOINTS[reached - 1] * budget_ce_h)
		flaw = 0.0
		evaluated = false
		var done := reached == CHECKPOINTS.size()
		events.append({"type": &"training_done" if done else &"checkpoint", "model": model_id,
			"percent": roundi(CHECKPOINTS[reached - 1] * 100.0), "quality": checkpoint_quality(reached - 1)})
		if done:
			running = false
	return events


## Ausfall: zurück auf die letzte Sicherung. Gibt den verlorenen Anteil des Budgets zurück.
## Eine laufende Evaluation beginnt von vorn.
func rollback() -> float:
	var lost := 0.0
	if running and progress_ce_h > saved_ce_h:
		lost = (progress_ce_h - saved_ce_h) / budget_ce_h if budget_ce_h > 0.0 else 0.0
		progress_ce_h = saved_ce_h
	if is_evaluating():
		eval_left_ce_h = EVAL_FRACTION * budget_ce_h
	return lost


## Startet die Evaluation des besten Checkpoints (pausiert das Training).
func start_evaluation() -> bool:
	if reached <= 0 or evaluated or is_evaluating():
		return false
	eval_left_ce_h = EVAL_FRACTION * budget_ce_h
	return true


func eval_fraction() -> float:
	if evaluated:
		return 1.0
	if not is_evaluating():
		return 0.0
	return 1.0 - eval_left_ce_h / (EVAL_FRACTION * budget_ce_h)


## Qualität des Modells an einem Checkpoint: die letzten Prozent bringen weniger.
func checkpoint_quality(index: int) -> float:
	if index < 0:
		return 0.0
	var cp := CHECKPOINTS[mini(index, CHECKPOINTS.size() - 1)]
	return base_quality + (max_quality - base_quality) * pow(cp, 0.6)


## Qualität des besten erreichten Checkpoints (0 ohne Checkpoint).
func best_quality() -> float:
	return checkpoint_quality(reached - 1)


func can_release() -> bool:
	return reached > RELEASE_FROM


## Restdauer in Spielstunden bis 100 % bei ce CE (inklusive Overhead und laufender Evaluation).
## INF ohne Leistung.
func eta_hours(ce: float) -> float:
	if is_done() and not is_evaluating():
		return 0.0
	if ce <= 0.0:
		return INF
	var left := 0.0 if is_done() else (budget_ce_h - progress_ce_h) / (1.0 - overhead())
	return (left + eval_left_ce_h) / ce


## Restdauer der Evaluation in Spielstunden bei ce CE.
func eval_eta_hours(ce: float) -> float:
	if not is_evaluating():
		return 0.0
	return eval_left_ce_h / ce if ce > 0.0 else INF


func to_dict() -> Dictionary:
	return {"id": model_id, "name": display_name, "budget_ce_h": budget_ce_h, "max_quality": max_quality,
		"base_quality": base_quality, "major": major, "minor": minor,
		"progress": progress_ce_h, "running": running, "reached": reached, "save_mode": save_mode,
		"saved": saved_ce_h, "flaw": flaw, "evaluated": evaluated, "eval_left": eval_left_ce_h}


## Wie to_dict, aber ohne versteckten Ausreißer (für Anzeigen und Gäste).
## Nach der Evaluation steht der gefundene Rest-Ausreißer drin.
func public_dict() -> Dictionary:
	var d := to_dict()
	if not evaluated:
		d.erase("flaw")
	return d


static func from_dict(d: Dictionary) -> TrainingRun:
	var t := TrainingRun.new(d)
	t.progress_ce_h = float(d.get("progress", 0.0))
	t.running = bool(d.get("running", false))
	t.reached = int(d.get("reached", 0))
	# Alte Spielstände ohne Sicherung: der letzte Checkpoint gilt als gesichert
	var last_cp := CHECKPOINTS[t.reached - 1] * t.budget_ce_h if t.reached > 0 else 0.0
	t.saved_ce_h = clampf(float(d.get("saved", last_cp)), 0.0, t.progress_ce_h)
	t.flaw = maxf(0.0, float(d.get("flaw", 0.0)))
	t.evaluated = bool(d.get("evaluated", false))
	t.eval_left_ce_h = maxf(0.0, float(d.get("eval_left", 0.0)))
	return t
