class_name PoolMatch
extends RefCounted
## Eine Partie Billard ohne Nodes: wer mitspielt (MatchState), welche Seite er hat, Stöße annehmen und
## werten, Zeitlimit, Aussteigen, Revanche. Zwei Spieler oder zwei gegen zwei; fehlt jemand, spielt ein
## Bot mit (negative ids). Der Host führt die Partie, Gäste spiegeln sie über to_dict() und spielen
## jeden Stoß mit denselben Zahlen selbst ab.

signal changed                            ## neuer Stand, den alle kennen müssen
signal struck(number: int, angle: float, power: float)
signal judged(verdict: Dictionary)

const TURN_SECONDS := MatchState.TURN_SECONDS
const PAUSE := 0.9                        ## s nach einem Stoß, bis die Uhr für den Nächsten läuft
const IDLE_OUT := 2                       ## so oft darf man seinen Zug verschlafen, dann ist man raus

var match_state := MatchState.new(2, 4, TURN_SECONDS)
var table := PoolTable.new()
var shot := 0                             ## Nummer des letzten Stoßes in dieser Partie
var game_no := 0               ## die wievielte Partie an diesem Tisch; match_state.round_no zählt nur Durchgänge darin
var rolling := false
var verdict := {}                         ## Wertung des letzten Stoßes (PoolRules.judge) samt "by"
var pause := 0.0
var end := {}                             ## Tisch am Ende des letzten Stoßes, bevor die Weiße zurückkam

var _angle := 0.0                         ## laufender Stoß, für spätes Beitreten
var _power := 0.0
var _before := {}                         ## Tisch vor dem Stoß
var _targets: Array[int] = []
var _idle := {}                           ## Peer-id → verschlafene Züge in Folge
var _next_bot := -1


static func is_bot(peer: int) -> bool:
	return peer < 0


func playing() -> bool:
	return match_state.phase == MatchState.Phase.PLAY


func over() -> bool:
	return match_state.phase == MatchState.Phase.OVER


## Wer mitspielt oder mitspielen will, ohne Bots.
func humans() -> Array[int]:
	return match_state.players.filter(func(p: int) -> bool: return not is_bot(p))


# --- Mitmachen ----------------------------------------------------------------------------------

func join(peer: int) -> bool:
	if playing() or match_state.has(peer) or humans().size() >= match_state.max_players:
		return false
	# Ein Mensch geht vor: Sitzt auf dem letzten Platz ein Bot aus der alten Partie, macht er Platz
	if match_state.players.size() >= match_state.max_players:
		_drop_bot()
	if not match_state.join(peer):
		return false
	_idle.erase(peer)
	changed.emit()
	return true


## Aussteigen oder Verbindung weg. Zu viert übernimmt ein Bot den Platz, zu zweit gewinnt der andere.
func leave(peer: int) -> void:
	if not match_state.has(peer):
		return
	_idle.erase(peer)
	var others := humans()
	others.erase(peer)
	if others.is_empty():
		_reset()
	elif playing() and match_state.players.size() > 2:
		_replace(peer, _new_bot())
	else:
		var was := playing()
		match_state.leave(peer)
		if was:
			rolling = false
			verdict = {"kind": &"left", "foul": false, "again": false, "winner": -1, "fallen": [], "by": peer}
	changed.emit()


## Spielart wählen: geht vor der Partie und danach, die Kugeln liegen dann gleich neu.
func choose(kind: Variant) -> bool:
	if playing() or not (kind is StringName or kind is String) or not PoolTable.BALLS.has(StringName(kind)):
		return false
	table.rack(StringName(kind))
	rolling = false
	end = {}
	changed.emit()
	return true


## Die Spielart nach der jetzigen.
func next_game() -> StringName:
	return PoolTable.GAMES[(PoolTable.GAMES.find(table.game) + 1) % PoolTable.GAMES.size()]


func _reset() -> void:
	match_state.reset()
	table.rack()
	rolling = false
	verdict = {}
	shot = 0
	_idle.clear()


## Platz in der Reihenfolge, Punkte und Zug gehen an den Bot über.
func _replace(peer: int, bot: int) -> void:
	var i := match_state.players.find(peer)
	match_state.players[i] = bot
	match_state.scores.erase(peer)
	match_state.scores[bot] = 0


func _new_bot() -> int:
	while match_state.has(_next_bot):
		_next_bot -= 1
	var id := _next_bot
	_next_bot = -1
	return id


func _drop_bot() -> bool:
	for p in match_state.players:
		if is_bot(p):
			match_state.leave(p)
			return true
	return false


## Spielerzahl gerade machen: Zu eins und zu drei kommt ein Bot dazu, sonst braucht es keinen.
func _fill() -> void:
	var want := humans().size() % 2
	while match_state.players.size() - humans().size() > want and _drop_bot():
		pass
	while match_state.players.size() - humans().size() < want:
		match_state.join(_new_bot())


func can_start() -> bool:
	return not playing() and not humans().is_empty()


## Anstoß oder Revanche.
func start() -> bool:
	if not can_start():
		return false
	_fill()
	return _begin()


## Nur zum Zuschauen (--pool bots): zwei Bots gegeneinander.
func start_bots() -> bool:
	_reset()
	match_state.join(-1)
	match_state.join(-2)
	return _begin()


func _begin() -> bool:
	if not match_state.start():
		return false
	game_no += 1
	table.rack()
	shot = 0
	rolling = false
	verdict = {}
	pause = 0.0
	_idle.clear()
	changed.emit()
	return true


# --- Seiten -------------------------------------------------------------------------------------

## Seite eines Spielers: Die Plätze wechseln sich ab, der Erste hat Seite 0. −1 = spielt nicht mit.
func side_of(peer: int) -> int:
	var i := match_state.players.find(peer)
	return i % 2 if i >= 0 else -1


func side_players(side: int) -> Array[int]:
	return match_state.players.filter(func(p: int) -> bool: return side_of(p) == side)


func current() -> int:
	return match_state.current()


## Wer die Partie verloren hat, auch Bots; zu viert die ganze Seite.
func losers() -> Array[int]:
	if not over():
		return []
	return match_state.players.filter(func(p: int) -> bool: return not match_state.winners.has(p))


## Darf dieser Spieler jetzt stoßen?
func may_shoot(peer: int) -> bool:
	return match_state.is_turn(peer) and not rolling


# --- Stoßen -------------------------------------------------------------------------------------

## Stoß annehmen und losrollen lassen. Prüft Zug, Nummer und Werte.
func shoot(peer: int, number: int, angle: Variant, power: Variant) -> bool:
	if not may_shoot(peer) or number != shot + 1:
		return false
	if not (angle is float and power is float) or not is_finite(angle) or not is_finite(power) or power < 0.0 or power > 1.0:
		return false
	_idle.erase(peer)
	play(number, angle, power)
	struck.emit(number, angle, power)
	return true


## Stoß abspielen, auf jedem Rechner gleich.
func play(number: int, angle: float, power: float) -> void:
	shot = number
	_angle = wrapf(angle, -PI, PI)
	_power = power
	_before = table.to_dict()
	_targets = PoolRules.targets(table, side_of(current()))
	rolling = true
	verdict = {}
	table.strike(_angle, _power, number == 1)


## Kugeln weiterrollen lassen. Nur der Host (decides) wertet den Stoß und lässt die Uhr laufen.
func step(delta: float, decides: bool) -> void:
	if rolling:
		table.advance(delta)
		if decides and table.at_rest():
			_judge()
		return
	table.hits.clear()
	if not playing():
		return
	if pause > 0.0:
		pause = maxf(pause - delta, 0.0)
		return
	if match_state.step(delta) and decides:
		_time_up()


func _judge() -> void:
	var by := current()
	var side := side_of(by)
	rolling = false
	verdict = PoolRules.judge(table, side, _targets, shot == 1)
	verdict.by = by
	verdict.side = side
	pause = PAUSE
	end = table.to_dict()
	var heard := table.hits.duplicate()
	if verdict.foul or table.down[PoolTable.WHITE] == 1:
		table.place_white()
	for ball: int in verdict.back:
		table.respot(ball)
	if verdict.solids >= 0:
		table.solids = verdict.solids
	table.stop()
	table.hits = heard
	if verdict.winner >= 0:
		for p in side_players(verdict.winner):
			match_state.add_score(p, 1)
		match_state.finish(side_players(verdict.winner))
	elif verdict.again:
		match_state.time_left = match_state.turn_seconds
	else:
		match_state.next_turn()
	judged.emit(verdict)
	changed.emit()


func _time_up() -> void:
	var by := current()
	_idle[by] = int(_idle.get(by, 0)) + 1
	verdict = {"kind": &"time", "foul": false, "again": false, "winner": -1, "fallen": [], "by": by, "side": side_of(by)}
	if int(_idle[by]) >= IDLE_OUT and not is_bot(by):
		var next := match_state.players[(match_state.turn + 1) % match_state.players.size()]
		leave(by)
		if playing() and current() != next:
			match_state.next_turn()
			changed.emit()
		return
	pause = PAUSE
	match_state.next_turn()
	judged.emit(verdict)
	changed.emit()


# --- Netz ---------------------------------------------------------------------------------------

## Kompletter Stand. Rollt gerade etwas, steckt der Stoß mit seinem Alter darin: Wer später kommt,
## rechnet ihn bis hierher nach.
func to_dict() -> Dictionary:
	var d := {"match": match_state.to_dict(), "shot": shot, "game": game_no, "verdict": verdict.duplicate(), "pause": pause,
		"table": _before.duplicate() if rolling else table.to_dict()}
	if rolling:
		d.rolling = [_angle, _power, table.steps]
	elif not end.is_empty():
		d.end = end.duplicate()
	return d


func apply_dict(d: Variant) -> bool:
	if not (d is Dictionary) or not (d.get("match") is Dictionary and d.get("table") is Dictionary):
		return false
	if not table.apply_dict(d.table):
		return false
	match_state.apply_dict(d.match)
	shot = int(d.get("shot", 0))
	game_no = int(d.get("game", 0))
	pause = float(d.get("pause", 0.0))
	rolling = false
	var last: Variant = d.get("end")
	end = (last as Dictionary).duplicate() if last is Dictionary else {}
	var run: Variant = d.get("rolling")
	if run is Array and (run as Array).size() == 3:
		play(shot, float(run[0]), float(run[1]))
		for i in clampi(int(run[2]), 0, int(PoolTable.MAX_SECONDS / PoolTable.DT)):
			table.step()
		table.hits.clear()
	var v: Variant = d.get("verdict", {})
	verdict = (v as Dictionary).duplicate() if v is Dictionary else {}
	return true
