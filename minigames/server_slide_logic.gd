class_name ServerSlideLogic
extends MinigameLogic
## „Server einschieben“: schweren Server gerade in die Schienen führen (Hände),
## danach mit dem Akkuschrauber per Timing-Ring verschrauben.
##
## Höhe und Neigung driften durch das Gewicht weg; der Spieler hält gegen (move).
## Wer bei zu großer Abweichung schiebt, verkantet. Zu zweit driftet es halb so stark.

enum Phase { SLIDE, SCREW, DONE }

const CORRECT_SPEED := 2.5     ## Korrektur in Einheiten/s bei voller Eingabe
const PUSH_SPEED := 0.2        ## Einschub-Tiefe pro Sekunde bei vollem Schieben
const JAM_LIMIT := 1.0         ## ab dieser Abweichung verkantet der Server
const RING_SPEED := 0.85       ## Durchläufe des Timing-Zeigers pro Sekunde
const ZONE_HALF := 0.07        ## halbe Breite der Trefferzone (Stufe Baumarkt)
const DRIVE_TIME := 0.7        ## Sekunden pro Schraube (Baumarkt)

# Einstellungen vor setup()
var weight_kg := 28.0
var screw_count := 2
var helpers := 0

# Zustand Einschieben
var height := 0.0
var tilt := 0.0
var depth := 0.0
var drift := Vector2.ZERO
var jams := 0
var blocked := 0.0
var _drift_target := Vector2.ZERO
var _retarget := 0.0
var _err_acc := 0.0
var _dist_acc := 0.0

# Zustand Verschrauben
var ring := 0.0          ## Zeiger 0..1, Ziel ist 0,5
var _ring_dir := 1.0
var screws_done := 0
var driving := 0.0
var slips := 0
var accuracies: Array[float] = []

var _bot_rng := RandomNumberGenerator.new()


func _start() -> void:
	phase = Phase.SLIDE
	_bot_rng.seed = rng.seed + 17
	height = rng.randf_range(-0.4, 0.4)
	tilt = rng.randf_range(-0.4, 0.4)
	ring = rng.randf()


func drift_strength() -> float:
	return (0.25 + weight_kg / 40.0) / (1.0 + helpers)


func misalignment() -> float:
	return maxf(absf(height), absf(tilt)) / JAM_LIMIT


func zone_half() -> float:
	return ZONE_HALF * tolerance()


func step(dt: float, inp: Dictionary) -> void:
	if finished:
		return
	time += dt
	match phase:
		Phase.SLIDE:
			_step_slide(dt, inp)
		Phase.SCREW:
			_step_screw(dt, inp)


func _step_slide(dt: float, inp: Dictionary) -> void:
	var move: Vector2 = inp.get("move", Vector2.ZERO)
	var push := clampf(float(inp.get("push", 0.0)), 0.0, 1.0)
	_retarget -= dt
	if _retarget <= 0.0:
		_drift_target = Vector2(rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * drift_strength()
		_retarget = rng.randf_range(0.35, 0.9)
	drift = drift.lerp(_drift_target, 1.0 - exp(-dt * 3.0))
	# Schwere Server sacken beim Schieben nach unten
	var sag := weight_kg / 70.0 * push / (1.0 + helpers)
	height = clampf(height + (move.y * CORRECT_SPEED + drift.y - sag) * dt, -2.0, 2.0)
	tilt = clampf(tilt + (move.x * CORRECT_SPEED + drift.x) * dt, -2.0, 2.0)
	if blocked > 0.0:
		blocked -= dt
		return
	if push < 0.05:
		return
	var mis := misalignment()
	if mis > 1.0:
		jams += 1
		blocked = 0.45
		depth = maxf(0.0, depth - 0.05)
		_note("Jammed")
		event.emit("jam")
		return
	var adv := push * PUSH_SPEED * dt * (1.0 - 0.5 * mis)
	depth += adv
	_err_acc += mis * adv
	_dist_acc += adv
	if depth >= 1.0:
		depth = 1.0
		phase = Phase.SCREW
		event.emit("click")
		if tool == null or screw_count <= 0:
			if screw_count > 0:
				_note("Not screwed in without a drill")
			_finish()


func _step_screw(dt: float, inp: Dictionary) -> void:
	if driving > 0.0:
		driving -= dt
		if driving <= 0.0:
			screws_done += 1
			event.emit("click")
			if screws_done >= screw_count:
				_finish()
		return
	ring += _ring_dir * RING_SPEED * 2.0 * dt
	if ring > 1.0:
		ring = 2.0 - ring
		_ring_dir = -1.0
	elif ring < 0.0:
		ring = -ring
		_ring_dir = 1.0
	if not inp.get("press", false):
		return
	var d := absf(ring - 0.5)
	var z := zone_half()
	var acc := 0.0
	if d <= z:
		acc = 1.0 - 0.3 * d / z
	elif d <= z * 3.0:
		acc = 0.7 - 0.5 * (d - z) / (2.0 * z)
		_note("Screw went in crooked")
	else:
		slips += 1
		_note("Slipped")
		event.emit("slip")
		return
	accuracies.append(acc)
	driving = DRIVE_TIME / speed()
	event.emit("screw")


func _finish() -> void:
	phase = Phase.DONE
	finished = true
	event.emit("done")


func slide_score() -> float:
	var avg := _err_acc / _dist_acc if _dist_acc > 0.0 else 1.0
	return clampf(100.0 * (1.0 - avg * 0.9) - jams * 8.0, 0.0, 100.0)


func screw_score() -> float:
	if screw_count <= 0:
		return 100.0
	if accuracies.is_empty():
		return 0.0
	var sum := 0.0
	for a in accuracies:
		sum += a
	# Fehlende Schrauben zählen als 0
	return clampf(sum / screw_count * 100.0 - slips * 6.0, 0.0, 100.0)


func raw_score() -> float:
	var s := QualityScore.combine([[slide_score(), 0.6], [screw_score(), 0.4]])
	if time > 45.0:
		s -= (time - 45.0) * 0.5
	return s


func progress() -> float:
	if phase == Phase.SLIDE:
		return depth * 0.6
	if screw_count <= 0:
		return 1.0
	return 0.6 + 0.4 * float(screws_done) / screw_count


func phase_name() -> String:
	return ["Slide it in", "Screw it down", "Done"][phase]


func hint() -> String:
	match phase:
		Phase.SLIDE:
			return "Mouse: hold height and tilt · Hold LMB: push"
		Phase.SCREW:
			return Fmt.t("LMB in the green zone: screw %d/%d") % [screws_done + 1, screw_count]
	return ""


func bot_input(skill: float) -> Dictionary:
	var s := clampf(skill, 0.0, 1.0)
	var noise := Vector2(_bot_rng.randf_range(-1, 1), _bot_rng.randf_range(-1, 1)) * (1.0 - s)
	match phase:
		Phase.SLIDE:
			var target := -Vector2(tilt, height) * 5.0 - drift / CORRECT_SPEED
			target.y += weight_kg / 70.0 / (1.0 + helpers) / CORRECT_SPEED
			var move := (target * s + noise * 1.5).clamp(-Vector2.ONE, Vector2.ONE)
			var push := 1.0
			if s > 0.5 and misalignment() > 0.6:
				push = 0.0
			return MinigameLogic.input(move, push)
		Phase.SCREW:
			var want := absf(ring - 0.5) < zone_half() * (1.0 - s * 0.6) + (1.0 - s) * 0.4
			var press := want and _bot_rng.randf() < 0.2 + 0.8 * s
			return MinigameLogic.input(Vector2.ZERO, 0.0, press)
	return MinigameLogic.input()
