class_name PoolBot
extends RefCounted
## Bot am Billardtisch: sucht gerade Wege Weiße → Kugel → Tasche, probiert die besten auf einer Kopie
## des Tischs aus und nimmt den Stoß mit dem besten Ausgang. Denkt häppchenweise (think), damit kein
## Bild stockt, und zielt je nach Können etwas daneben.

const TRIES := 9                          ## so viele Stöße rechnet er höchstens ganz durch
const BLIND := 5                          ## davon ohne klaren Weg, wenn sich keiner anbietet
const WORST_CUT := 1.22                   ## rad; dünner trifft er keine Kugel an
const SPREAD := 0.06                     ## rad daneben bei Können 0
const POWERS: Array[float] = [0.42, 0.62]
const BREAKS: Array[float] = [0.0, 0.012, -0.02]     ## Anstoß auf Dreieck und Raute: so weit neben die Mitte (rad)

var skill := 0.6                          ## 0 trifft kaum, 1 trifft immer, was er plant
var angle := 0.0
var power := 0.5
var done := false

var _table: PoolTable
var _side := 0
var _opening := false
var _targets: Array[int] = []
var _plans: Array[Array] = []             ## [Winkel, Stärke, Vorauswahl]
var _next := 0
var _sim: PoolTable
var _best := -INF
var _rng := RandomNumberGenerator.new()


func _init(table: PoolTable, side: int, how_good := 0.6, start_seed := -1, opening := false) -> void:
	_table = table.copy()
	_side = side
	_opening = opening
	skill = clampf(how_good, 0.0, 1.0)
	if start_seed < 0:
		_rng.randomize()
	else:
		_rng.seed = start_seed
	_targets = PoolRules.targets(_table, side)
	_collect()
	angle = _plans[0][0]
	power = _plans[0][1]


## Alle Wege, bei denen nichts dazwischenliegt; die leichtesten zuerst. Ohne solchen Weg auf gut Glück.
func _collect() -> void:
	var white := _table.pos[PoolTable.WHITE]
	if _opening and _table.game != PoolTable.SHORT:
		# Ein volles Dreieck geht nur mit Wucht auf
		for off in BREAKS:
			_plans.append([(PoolTable.RACK - white).angle() + off, 0.96 - absf(off) * 4.0, 0.0])
		return
	for ball in _targets:
		var at := _table.pos[ball]
		var pockets := PoolTable.pockets()
		for k in pockets.size():
			var goal := pockets[k]
			var way := (goal - at).normalized()
			var ghost := at - way * PoolTable.R * 2.0
			if absf(ghost.x) > PoolTable.HALF.x - PoolTable.R or absf(ghost.y) > PoolTable.HALF.y - PoolTable.R:
				continue
			var cut := absf((ghost - white).angle_to(way))
			# In die Mitteltaschen geht es nur einigermaßen gerade
			if cut > WORST_CUT or k >= 4 and absf(way.y) < 0.5:
				continue
			if not _table.clear_between(white, ghost, [PoolTable.WHITE, ball]) or not _table.clear_between(at, goal, [ball, PoolTable.WHITE]):
				continue
			var far := white.distance_to(ghost) + 1.4 * at.distance_to(goal)
			var ease := cos(cut) * 1.5 - far * 0.45
			for p in POWERS:
				_plans.append([(ghost - white).angle(), clampf(p + far * 0.08 + (1.0 - cos(cut)) * 0.3, 0.2, 1.0), ease - p * 0.1])
	_plans.sort_custom(func(a: Array, b: Array) -> bool: return a[2] > b[2])
	_plans = _plans.slice(0, TRIES - BLIND + 2)
	# Dazu Kugeln voll oder über Bande anspielen, damit es wenigstens kein Foul wird
	for i in BLIND:
		var ball := _targets[i % _targets.size()]
		var to := _table.pos[ball] - white
		if i >= _targets.size():
			var side := 1.0 if i % 2 == 0 else -1.0
			var mirror := Vector2(_table.pos[ball].x, side * 2.0 * (PoolTable.HALF.y - PoolTable.R) - _table.pos[ball].y)
			to = mirror - white
		_plans.append([to.angle(), 0.45 + 0.1 * (i % 3), -10.0])


## Höchstens so viele Schritte weiterrechnen; true, sobald angle und power feststehen.
func think(steps: int) -> bool:
	while steps > 0 and not done:
		if _next >= _plans.size() or _best >= 90.0:
			_aim_badly()
			done = true
			break
		if _sim == null:
			_sim = _table.copy()
			_sim.strike(_plans[_next][0], _plans[_next][1], _opening)
		var part := mini(steps, 40)
		steps -= part
		if _sim.settle(part):
			var worth := _worth(_sim)
			if worth > _best:
				_best = worth
				angle = _plans[_next][0]
				power = _plans[_next][1]
			_sim = null
			_next += 1
	return done


func _worth(after: PoolTable) -> float:
	var r := PoolRules.judge(after, _side, _targets, _opening)
	if r.winner >= 0:
		return 100.0 if r.winner == _side else -100.0
	var worth := -40.0 if r.foul else 0.0
	var free := _table.game == PoolTable.NINE or PoolRules.is_open(_table)
	for ball: int in r.fallen:
		if ball == PoolTable.WHITE:
			continue
		var side := _side if free else PoolRules.side_of(_table, ball)
		worth += 30.0 if side == _side else (-12.0 if side >= 0 else 0.0)
	return worth


## Eine unruhige Hand: Winkel und Stärke streuen, je schlechter der Bot, desto mehr.
func _aim_badly() -> void:
	angle += _rng.randfn(0.0, SPREAD * (1.0 - skill))
	power = clampf(power * (1.0 + _rng.randfn(0.0, 0.12 * (1.0 - skill))), 0.1, 1.0)
