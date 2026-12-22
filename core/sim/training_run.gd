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
##
## Glück: Jeder Lauf hat ein Schicksal (fortune), das sich an den Checkpoints zeigt (luck). Je mehr
## Können im Forschungsteam mitarbeitet (crew, Mittel über den Lauf), desto kleiner wird das Pech
## und desto größer der mögliche Glücksgriff.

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
## Spanne des Glücks als Anteil des Qualitätsgewinns: ohne Team und mit sehr starkem Team
const LUCK_ALONE := Vector2(-0.08, 0.12)
const LUCK_TEAM := Vector2(0.02, 0.18)
## Können im Team, bei dem die halbe Wirkung erreicht ist
const CREW_HALF := 5.0
## Minor-Versionen gewinnen wenig, deshalb schwankt ihr Gewinn stärker
const MINOR_SWING := 4.0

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
## Zuletzt veröffentlichter Checkpoint; derselbe geht erst nach einer Evaluation noch einmal live
var shipped := 0
var save_mode: StringName = &"normal"
## Fortschritt bei der letzten Sicherung
var saved_ce_h := 0.0
## Versteckter Ausreißer des besten Checkpoints (Qualitätsverlust, 0 = sauber)
var flaw := 0.0
var evaluated := false
## Restliche Evaluation in CE-Stunden (> 0, solange sie läuft)
var eval_left_ce_h := 0.0
## Schicksal des Laufs von 0 (schlecht) bis 1 (großartig), −1 = ohne Glück
var fortune := -1.0
## Mittleres Können des Forschungsteams über den bisherigen Lauf
var crew := 0.0
## Am letzten Checkpoint sichtbar gewordenes Glück (Anteil des Qualitätsgewinns)
var luck := 0.0
## Streuung je Benchmark (BenchSuite.roll_luck), zeigt sich mit dem ersten Checkpoint
var bench_luck := {}


func _init(spec: Dictionary = {}) -> void:
	model_id = StringName(spec.get("id", &"v0_mini"))
	display_name = String(spec.get("name", "v0 Mini"))
	budget_ce_h = float(spec.get("budget_ce_h", budget_ce_h))
	max_quality = float(spec.get("max_quality", max_quality))
	base_quality = clampf(float(spec.get("base_quality", 0.0)), 0.0, max_quality)
	major = int(spec.get("major", 0))
	minor = int(spec.get("minor", 0))
	set_save_mode(StringName(spec.get("save_mode", &"normal")))
	fortune = float(spec.get("fortune", -1.0))
	bench_luck = BenchSuite.numbers(spec.get("bench_luck", {}))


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
## skill ist das Können des Forschungsteams, das gerade mitarbeitet.
func step(ce: float, dt_h: float, skill := 0.0) -> Array[Dictionary]:
	var events: Array[Dictionary] = []
	if ce <= 0.0 or dt_h <= 0.0:
		return events
	if is_evaluating():
		eval_left_ce_h = maxf(0.0, eval_left_ce_h - ce * dt_h)
		if not is_evaluating():
			evaluated = true
			shipped = 0
			var found := flaw > 0.0
			events.append({"type": &"evaluation_done", "model": model_id, "name": display_name,
				"flaw": flaw, "found": found})
			if found:
				flaw = minf(flaw, FLAW_FIX)
		return events
	if not running or is_done():
		return events
	var before := progress_ce_h
	progress_ce_h = minf(budget_ce_h, progress_ce_h + ce * (1.0 - overhead()) * dt_h)
	if progress_ce_h > 0.0:
		crew = lerpf(crew, maxf(skill, 0.0), (progress_ce_h - before) / progress_ce_h)
	var step_ce := save_every() * budget_ce_h
	if step_ce > 0.0:
		saved_ce_h = maxf(saved_ce_h, floorf(progress_ce_h / step_ce + 0.00001) * step_ce)
	while reached < CHECKPOINTS.size() and fraction() >= CHECKPOINTS[reached] - 0.00001:
		reached += 1
		saved_ce_h = maxf(saved_ce_h, CHECKPOINTS[reached - 1] * budget_ce_h)
		flaw = 0.0
		evaluated = false
		luck = luck_for(fortune, crew)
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


## Glück eines Laufs mit diesem Schicksal, wenn ein Team mit crew_skill daran arbeitet.
static func luck_for(fate: float, crew_skill: float) -> float:
	if fate < 0.0:
		return 0.0
	var span := luck_span(crew_skill)
	return lerpf(span.x, span.y, clampf(fate, 0.0, 1.0))


## Schlechtestes und bestes Glück mit diesem Team
static func luck_span(crew_skill: float) -> Vector2:
	var steady := maxf(crew_skill, 0.0) / (maxf(crew_skill, 0.0) + CREW_HALF)
	return LUCK_ALONE.lerp(LUCK_TEAM, steady)


## Qualitätspunkte, die Glück amount bei diesem Gewinn ausmacht
static func luck_points(base_q: float, max_q: float, amount: float) -> float:
	var points := (max_q - base_q) * amount * (MINOR_SWING if base_q > 0.0 else 1.0)
	# Wer früh veröffentlicht hat, holt viel auf; das Glück darf dabei nicht mitwachsen
	return clampf(points, -absf(max_q * amount), absf(max_q * amount))


## Qualität am Ende, so wie der Lauf bisher läuft
func final_quality() -> float:
	return max_quality + luck_points(base_quality, max_quality, luck)


## Was der beste Checkpoint ohne Glück gebracht hätte
func planned_quality() -> float:
	return _at_checkpoint(reached - 1, max_quality)


## Spanne in Qualitätspunkten, in der das Glück am besten Checkpoint liegen konnte
func luck_range() -> Vector2:
	var span := luck_span(crew)
	var plan := planned_quality()
	return Vector2(_at_checkpoint(reached - 1, max_quality + luck_points(base_quality, max_quality, span.x)) - plan,
		_at_checkpoint(reached - 1, max_quality + luck_points(base_quality, max_quality, span.y)) - plan)


## Qualität des Modells an einem Checkpoint: die letzten Prozent bringen weniger.
func checkpoint_quality(index: int) -> float:
	return _at_checkpoint(index, final_quality())


func _at_checkpoint(index: int, final_q: float) -> float:
	if index < 0:
		return 0.0
	var cp := CHECKPOINTS[mini(index, CHECKPOINTS.size() - 1)]
	return base_quality + (final_q - base_quality) * pow(cp, 0.6)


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
		"saved": saved_ce_h, "flaw": flaw, "evaluated": evaluated, "eval_left": eval_left_ce_h, "shipped": shipped,
		"fortune": fortune, "crew": crew, "luck": luck, "bench_luck": bench_luck.duplicate()}


## Wie to_dict, aber ohne versteckten Ausreißer und ohne das Schicksal des Laufs (für Anzeigen).
## Nach der Evaluation steht der gefundene Rest-Ausreißer drin.
func public_dict() -> Dictionary:
	var d := to_dict()
	if not evaluated:
		d.erase("flaw")
	d.erase("fortune")
	d.erase("bench_luck")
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
	t.shipped = int(d.get("shipped", 0))
	t.eval_left_ce_h = maxf(0.0, float(d.get("eval_left", 0.0)))
	t.crew = float(d.get("crew", 0.0))
	t.luck = float(d.get("luck", 0.0))
	return t
