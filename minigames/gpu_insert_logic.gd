class_name GpuInsertLogic
extends MinigameLogic
## „GPU einsetzen“: Slot treffen, Halteklammer im richtigen Moment einrasten,
## Stromstecker richtig herum anstecken. Ohne Antistatik-Armband gibt es Abzug
## und ein Schadensrisiko.

enum Phase { ALIGN, CLIP, PLUG, DONE }

const CORRECT_SPEED := 2.0
const LOWER_SPEED := 0.45
const HIT_LIMIT := 0.35        ## Abweichung, ab der die Karte den Slot verfehlt
const RING_SPEED := 1.1
const ZONE_HALF := 0.08
const ESD_PENALTY := 15.0
const ESD_DAMAGE_CHANCE := 0.35

var esd_protected := true

var offset := 0.0        ## seitliche Abweichung zum Slot
var lower := 0.0         ## 0 = über dem Slot, 1 = eingesteckt
var drift := 0.0
var misses := 0
var _drift_target := 0.0
var _retarget := 0.0
var _err_acc := 0.0
var _dist_acc := 0.0
var _bounce := 0.0

var ring := 0.0
var _ring_dir := 1.0
var clip_accuracy := 0.0
var clip_fails := 0

var orientation := 0     ## 0..3, richtig ist 0
var wrong_plugs := 0
var damaged := false

var _bot_rng := RandomNumberGenerator.new()


func _start() -> void:
	phase = Phase.ALIGN
	_bot_rng.seed = rng.seed + 31
	offset = rng.randf_range(-0.8, 0.8)
	ring = rng.randf()
	orientation = rng.randi_range(1, 3)
	if not esd_protected:
		penalty += ESD_PENALTY
		_note("Installed without a strap")


func zone_half() -> float:
	return ZONE_HALF * tolerance()


func step(dt: float, inp: Dictionary) -> void:
	if finished:
		return
	time += dt
	match phase:
		Phase.ALIGN:
			_step_align(dt, inp)
		Phase.CLIP:
			_step_clip(dt, inp)
		Phase.PLUG:
			_step_plug(inp)


func _step_align(dt: float, inp: Dictionary) -> void:
	var move: Vector2 = inp.get("move", Vector2.ZERO)
	var push := clampf(float(inp.get("push", 0.0)), 0.0, 1.0)
	_retarget -= dt
	if _retarget <= 0.0:
		_drift_target = rng.randf_range(-0.5, 0.5)
		_retarget = rng.randf_range(0.3, 0.8)
	drift = lerpf(drift, _drift_target, 1.0 - exp(-dt * 4.0))
	offset = clampf(offset + (move.x * CORRECT_SPEED + drift) * dt, -1.5, 1.5)
	if _bounce > 0.0:
		_bounce -= dt
		lower = maxf(0.0, lower - dt * 1.5)
		return
	if push < 0.05:
		return
	var mis := absf(offset) / HIT_LIMIT
	# Erst kurz vor dem Slot entscheidet sich, ob die Karte trifft
	if lower > 0.55 and mis > 1.0:
		misses += 1
		_bounce = 0.35
		_note("Missed the slot")
		event.emit("jam")
		return
	var adv := push * LOWER_SPEED * dt
	lower += adv
	if lower > 0.55:
		_err_acc += minf(mis, 1.0) * adv
		_dist_acc += adv
	if lower >= 1.0:
		lower = 1.0
		phase = Phase.CLIP
		event.emit("click")


func _step_clip(dt: float, inp: Dictionary) -> void:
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
	if d <= z * 2.0:
		clip_accuracy = 1.0 - 0.4 * d / (z * 2.0)
		phase = Phase.PLUG
		event.emit("click")
	else:
		clip_fails += 1
		_note("Latch got stuck")
		event.emit("slip")


func _step_plug(inp: Dictionary) -> void:
	var r := int(inp.get("rotate", 0))
	if r != 0:
		orientation = posmod(orientation + r, 4)
		event.emit("rotate")
	if not inp.get("press", false):
		return
	if orientation != 0:
		wrong_plugs += 1
		_note("Plug the wrong way round")
		event.emit("wrong")
		return
	_finish()


func _finish() -> void:
	phase = Phase.DONE
	finished = true
	if not esd_protected and rng.randf() < ESD_DAMAGE_CHANCE:
		damaged = true
		_note("GPU fried by static")
	event.emit("done")


func align_score() -> float:
	var avg := _err_acc / _dist_acc if _dist_acc > 0.0 else 0.0
	return clampf(100.0 * (1.0 - avg * 0.8) - misses * 10.0, 0.0, 100.0)


func clip_score() -> float:
	return clampf(clip_accuracy * 100.0 - clip_fails * 10.0, 0.0, 100.0)


func plug_score() -> float:
	return clampf(100.0 - wrong_plugs * 25.0, 0.0, 100.0)


func raw_score() -> float:
	var s := QualityScore.combine([[align_score(), 0.45], [clip_score(), 0.3], [plug_score(), 0.25]])
	if time > 30.0:
		s -= (time - 30.0) * 0.5
	return s


func result() -> MinigameResult:
	var r := super.result()
	r.damaged = damaged
	if damaged:
		r.score = minf(r.score, 30.0)
	return r


func progress() -> float:
	match phase:
		Phase.ALIGN:
			return lower * 0.5
		Phase.CLIP:
			return 0.6
		Phase.PLUG:
			return 0.8
	return 1.0


func phase_name() -> String:
	return ["Find the slot", "Snap the latch", "Connect the plug", "Done"][phase]


func hint() -> String:
	match phase:
		Phase.ALIGN:
			return "Mouse: line it up · Hold LMB: lower"
		Phase.CLIP:
			return "LMB in the green zone: snap the latch"
		Phase.PLUG:
			return "Q/R: turn the plug · LMB: plug in"
	return ""


func bot_input(skill: float) -> Dictionary:
	var s := clampf(skill, 0.0, 1.0)
	match phase:
		Phase.ALIGN:
			var noise := _bot_rng.randf_range(-1, 1) * (1.0 - s) * 1.5
			var mv := clampf(-offset * 6.0 * s - drift / CORRECT_SPEED * s + noise, -1.0, 1.0)
			var push := 1.0
			if s > 0.5 and absf(offset) > HIT_LIMIT * 0.5 and lower > 0.4:
				push = 0.0
			return MinigameLogic.input(Vector2(mv, 0.0), push)
		Phase.CLIP:
			var want := absf(ring - 0.5) < zone_half() * (1.0 - s * 0.5) + (1.0 - s) * 0.4
			return MinigameLogic.input(Vector2.ZERO, 0.0, want and _bot_rng.randf() < 0.2 + 0.8 * s)
		Phase.PLUG:
			if orientation != 0 and _bot_rng.randf() < s:
				return MinigameLogic.input(Vector2.ZERO, 0.0, false, -1 if orientation == 1 else 1)
			return MinigameLogic.input(Vector2.ZERO, 0.0, _bot_rng.randf() < 0.3)
	return MinigameLogic.input()
