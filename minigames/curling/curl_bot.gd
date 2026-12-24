class_name CurlBot
extends RefCounted
## Bot auf der Bahn: überlegt sich ein paar Stühle (in die Ringe legen, fremde hinauswerfen), rechnet
## jeden auf einer Kopie der Bahn durch und nimmt den mit dem besten Ausgang. Denkt häppchenweise
## (think). Beim Wischen schaut er voraus, ob der Stuhl zu kurz bleibt (should_sweep).

const ANGLE_ERR := 0.026          ## rad daneben bei Können 0
const SPEED_ERR := 0.036          ## Anteil des Tempos daneben bei Können 0
const SWEEP := 0.7                ## damit rechnet er, wenn einer wischt
const LAYS: Array[Vector2] = [Vector2(0.0, 13.0), Vector2(0.55, 13.0), Vector2(-0.55, 13.0), Vector2(0.0, 12.35), Vector2(0.0, 13.6)]

var skill := 0.6
var x := 0.0
var angle := 0.0
var power := 0.5
var target := ChairSheet.HOUSE    ## hier soll der Stuhl hin, danach wischt er
var done := false

var _sheet: ChairSheet
var _side := 0
var _pull := 0.0
var _heavy := false
var _plans: Array[Dictionary] = []
var _next := 0
var _sim: ChairSheet
var _best := -INF
var _rng := RandomNumberGenerator.new()


func _init(sheet: ChairSheet, side: int, pull: float, heavy: bool, how_good := 0.6, start_seed := -1) -> void:
	_sheet = sheet.copy()
	_side = side
	_pull = pull
	_heavy = heavy
	skill = clampf(how_good, 0.0, 1.0)
	if start_seed < 0:
		_rng.randomize()
	else:
		_rng.seed = start_seed
	_collect()
	_take(_plans[0])


## Richtung, mit der ein Stuhl bei diesem Tempo und Zug über das Ziel rollt.
static func aim_at(goal: Vector2, x0: float, strength: float, pull: float) -> float:
	var v := ChairSheet.speed_of(strength)
	var left := maxf(v * v - 2.0 * ChairSheet.ROLL * goal.y, 0.0)
	var t := (v - sqrt(left)) / ChairSheet.ROLL
	var drift := 0.5 * ChairSheet.CURL * pull * t * t
	return clampf(atan2(goal.x - x0 - drift, goal.y), -ChairSheet.ANGLE, ChairSheet.ANGLE)


func _collect() -> void:
	for goal in LAYS:
		for x0: float in [0.0, -0.6 * signf(_pull)]:
			var p := ChairSheet.power_for(goal.y)
			_plans.append({"x": x0, "angle": aim_at(goal, x0, p, _pull), "power": p, "target": goal})
	for c in _sheet.chairs:
		if c.on() and c.side != _side and ChairSheet.points_at(c.p) > 0:
			for far: float in [2.5, 6.0]:
				var p := ChairSheet.power_for(c.p.y + far)
				_plans.append({"x": 0.0, "angle": aim_at(c.p, 0.0, p, _pull), "power": p, "target": c.p + Vector2(0, far)})


func _take(plan: Dictionary) -> void:
	x = plan.x
	angle = plan.angle
	power = plan.power
	target = plan.target


## Höchstens so viele Schritte weiterrechnen; true, sobald der Schubs feststeht.
func think(budget: int) -> bool:
	while budget > 0 and not done:
		if _next >= _plans.size():
			_shake()
			done = true
			break
		if _sim == null:
			_sim = _sheet.copy()
			var plan := _plans[_next]
			_sim.push(_side, plan.x, plan.angle, plan.power, _pull, _heavy)
		var part := mini(budget, 60)
		budget -= part
		if _sim.settle(0.0, part):
			var worth := _worth(_sim)
			if worth > _best:
				_best = worth
				_take(_plans[_next])
			_sim = null
			_next += 1
	return done


func _worth(after: ChairSheet) -> float:
	var mine := after.points(_side)
	var other := after.points(1 - _side) if _side < 2 else 0
	var c := after.live_chair()
	# Bei gleichem Stand lieber einer, der auch mit etwas Streuung noch in den Ringen steht
	var near := -c.p.distance_to(ChairSheet.HOUSE) * 0.3 if c and c.on() else -1.5
	return mine - other + after.retired() + near


## Unruhige Hand: Richtung und Tempo streuen, je schlechter der Bot, desto mehr.
func _shake() -> void:
	angle = clampf(angle + _rng.randfn(0.0, ANGLE_ERR * (1.0 - skill)), -ChairSheet.ANGLE, ChairSheet.ANGLE)
	var v := ChairSheet.speed_of(power) * (1.0 + _rng.randfn(-0.4, 1.0) * SPEED_ERR * (1.0 - skill))
	power = clampf(inverse_lerp(ChairSheet.SPEED.x, ChairSheet.SPEED.y, v), 0.0, 1.0)


## Wo der geschobene Stuhl allein ankäme, wenn ab jetzt so stark gewischt wird.
static func forecast(sheet: ChairSheet, sweep: float) -> Vector2:
	var c := sheet.live_chair()
	if c == null or not c.on():
		return Vector2.INF
	var s := ChairSheet.new()
	var one := s.push(c.side, 0.0, 0.0, 0.0, sheet.pull, c.mass > 1.01)
	one.p = c.p
	one.v = c.v
	s.settle(sweep)
	return one.p


## Bleibt der Stuhl ohne Wischen zu kurz, oder zieht er zu weit vom Ziel weg?
static func should_sweep(sheet: ChairSheet, goal: Vector2) -> bool:
	var c := sheet.live_chair()
	if c == null or not c.on() or c.v.length() < 0.15:
		return false
	var ends := forecast(sheet, 0.0)
	var off := (ends.x - goal.x) * signf(sheet.pull)
	return ends.y < goal.y - 0.12 or off > 0.22 and ends.y < goal.y + 0.35
