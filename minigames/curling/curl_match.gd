class_name CurlMatch
extends RefCounted
## Eine Partie „Rolling Release“ ohne Nodes: wer mitspielt (MatchState), welche Seite schiebt, Wischen,
## Wertung, Zeitlimit, Aussteigen, Revanche. Zwei Spielarten:
##   VERSUS  „Move Fast“ gegen „Break Things“, zwei Sprints mit je drei Stühlen pro Seite. Fehlt
##           jemand, rücken Bots nach (negative ids).
##   COOP    alle zusammen mit acht Stühlen gegen den Rekord. In den Ringen stehen schon Altstühle:
##           Wer sie hinauswirft, bekommt je einen Punkt dazu.
## Der Host führt die Partie. Er rechnet voraus und meldet, bis zu welchem Schritt mit welchem Wischen
## gerechnet ist (progress); Gäste rechnen genau diese Schritte nach (follow).

signal changed                            ## neuer Stand, den alle kennen müssen
signal pushed(number: int, push: Dictionary)
signal judged(verdict: Dictionary)

const VERSUS := &"versus"
const COOP := &"coop"
const MODES: Array[StringName] = [VERSUS, COOP]
const PER_SIDE := 3                       ## Stühle je Seite und Sprint
const SPRINTS := 2
const COOP_CHAIRS := 8
const TURN_SECONDS := 30.0
const PAUSE := 1.1                        ## s nach einem Stuhl, bis die Uhr weiterläuft
const PAUSE_SPRINT := 5.0                 ## … und nach einem Sprint, zum Nachzählen
const IDLE_OUT := 2                       ## so oft darf man seinen Zug verschlafen
const GOAL := 12                          ## ab so vielen Punkten ist der Koop-Release „shipped“
const LEGACY_SPOTS: Array[Vector2] = [Vector2(0.05, 12.75), Vector2(-0.75, 13.3), Vector2(0.8, 12.2), Vector2(-0.35, 11.2)]

var state := MatchState.new(1, 4, TURN_SECONDS)
var sheet := ChairSheet.new()
var mode := VERSUS
var salt := 0                             ## würfelt je Partie, wohin die Stühle ziehen
var game_no := 0
var shot := 0                             ## Nummer des letzten Stuhls dieser Partie
var sprint := 0
var thrown := 0                           ## Stühle in diesem Sprint, auch verschlafene
var totals: Array[int] = [0, 0]           ## Punkte aus fertigen Sprints
var rolling := false
var pause := 0.0
var sweeping := 0.0                       ## 0..1, setzt der Host
var sweeps: Array[Vector2] = []           ## Änderungen beim Wischen: (Schritt, Stärke)
var verdict := {}
var end := {}                             ## Bahn am Ende des letzten Stuhls, wie sie dieser Rechner sah

var _push := {}
var _before := {}
var _by := 0                              ## wer geschoben hat
var _side := 0
var _moved_on := false                    ## der Schieber ist mitten im Rollen ausgestiegen
var _wipe := false                        ## nach der Pause wird die Bahn frei
var _idle := {}
var _next_bot := -1
var _ahead := 0                           ## Gast: bis zu diesem Schritt hat der Host gerechnet
var _done := false                        ## Gast: … und dort ist Schluss


static func is_bot(peer: int) -> bool:
	return peer < 0


func playing() -> bool:
	return state.phase == MatchState.Phase.PLAY


func over() -> bool:
	return state.phase == MatchState.Phase.OVER


func humans() -> Array[int]:
	return state.players.filter(func(p: int) -> bool: return not is_bot(p))


# --- Mitmachen ----------------------------------------------------------------------------------

## Mitmachen geht vor und nach der Partie, im Koop auch mittendrin.
func join(peer: int) -> bool:
	if state.has(peer) or humans().size() >= state.max_players:
		return false
	if playing():
		if mode != COOP or state.players.size() >= state.max_players:
			return false
		state.players.append(peer)
		state.scores[peer] = score(0)
	else:
		if state.players.size() >= state.max_players:
			_drop_bot()
		if not state.join(peer):
			return false
	_idle.erase(peer)
	changed.emit()
	return true


## Aussteigen oder Verbindung weg. Zu viert übernimmt ein Bot, zu zweit gewinnt der andere, im Koop
## spielen die Übrigen weiter.
func leave(peer: int) -> void:
	if not state.has(peer):
		return
	_idle.erase(peer)
	var others := humans()
	others.erase(peer)
	if others.is_empty():
		_reset()
	elif playing() and mode == VERSUS and state.players.size() > 2:
		_replace(peer, _new_bot())
	else:
		if playing() and rolling and state.is_turn(peer):
			_moved_on = true
		var was := playing()
		state.leave(peer)
		if was and over():
			rolling = false
			verdict = {"kind": &"left", "by": peer, "points": 0, "tally": [], "bumped": 0}
	changed.emit()


func choose(kind: Variant) -> bool:
	if playing() or not (kind is StringName or kind is String) or not MODES.has(StringName(kind)) or StringName(kind) == mode:
		return false
	mode = StringName(kind)
	for p in state.players.duplicate():
		if is_bot(p):
			state.leave(p)
	_lay_out()
	changed.emit()
	return true


func next_mode() -> StringName:
	return MODES[(MODES.find(mode) + 1) % MODES.size()]


func _reset() -> void:
	state.reset()
	rolling = false
	verdict = {}
	shot = 0
	sprint = 0
	thrown = 0
	totals = [0, 0]
	_idle.clear()
	_lay_out()


func _replace(peer: int, bot: int) -> void:
	var i := state.players.find(peer)
	state.players[i] = bot
	state.scores[bot] = state.score(peer)
	state.scores.erase(peer)


func _new_bot() -> int:
	while state.has(_next_bot):
		_next_bot -= 1
	var id := _next_bot
	_next_bot = -1
	return id


func _drop_bot() -> bool:
	for p in state.players:
		if is_bot(p):
			state.leave(p)
			return true
	return false


func _fill() -> void:
	var want := humans().size() % 2 if mode == VERSUS else 0
	while state.players.size() - humans().size() > want and _drop_bot():
		pass
	while state.players.size() - humans().size() < want:
		state.join(_new_bot())


func can_start() -> bool:
	return not playing() and not humans().is_empty()


func start(seeded := -1) -> bool:
	if not can_start():
		return false
	_fill()
	return _begin(seeded)


## Nur zum Zuschauen (--curling bots): zwei gegen zwei Bots.
func start_bots(seeded := -1) -> bool:
	_reset()
	for id in range(-1, -5, -1):
		state.join(id)
	return _begin(seeded)


func _begin(seeded: int) -> bool:
	state.min_players = 2 if mode == VERSUS else 1
	if not state.start():
		return false
	game_no += 1
	salt = seeded if seeded >= 0 else randi() & 0xffffff
	shot = 0
	sprint = 1
	thrown = 0
	totals = [0, 0]
	rolling = false
	verdict = {}
	pause = 0.0
	_moved_on = false
	_wipe = false
	_idle.clear()
	_lay_out()
	changed.emit()
	return true


## Bahn frei räumen; im Koop stehen die Altstühle schon da.
func _lay_out() -> void:
	sheet.clear()
	end = {}
	sweeps.clear()
	sweeping = 0.0
	if mode == COOP:
		for i in LEGACY_SPOTS.size():
			sheet.put(ChairSheet.LEGACY, LEGACY_SPOTS[i], i * 1.9 - 2.4)


# --- Seiten und Stühle --------------------------------------------------------------------------

func side_of(peer: int) -> int:
	var i := state.players.find(peer)
	if i < 0:
		return -1
	return i % 2 if mode == VERSUS else 0


func side_players(side: int) -> Array[int]:
	return state.players.filter(func(p: int) -> bool: return side_of(p) == side)


func current() -> int:
	return state.current()


## Wer den laufenden Stuhl geschoben hat und auf welcher Seite; für Wischer.
func pushing_side() -> int:
	return _side if rolling else side_of(current())


func thrower() -> int:
	return _by if rolling else current()


## So viele Stühle hat ein Sprint.
func chairs_total() -> int:
	return PER_SIDE * 2 if mode == VERSUS else COOP_CHAIRS


func chairs_left(side: int) -> int:
	if not playing():
		return 0
	if mode == COOP:
		return COOP_CHAIRS - thrown
	var first := _opening_side()
	var gone := ceili(thrown / 2.0) if side == first else floori(thrown / 2.0)
	return PER_SIDE - gone


## Seite, die diesen Sprint beginnt: der erste, dann der andere.
func _opening_side() -> int:
	return (sprint - 1) % 2


## Wohin der Stuhl mit dieser Nummer zieht (−1 links … 1 rechts), nie fast gar nicht.
func pull_of(number: int) -> float:
	var h := hash(Vector2i(salt, number * 7919))
	var side := 1.0 if h & 1 else -1.0
	return side * lerpf(0.4, 1.0, float((h >> 3) & 255) / 255.0)


## Der letzte Stuhl jeder Seite im Sprint ist der Chefsessel: schwerer, räumt besser auf.
func heavy_next() -> bool:
	return chairs_left(side_of(current())) == 1


## Punkte einer Seite, samt dem, was gerade auf der Bahn steht.
func score(side: int) -> int:
	var now := 0 if _wipe or (over() and mode == VERSUS) else sheet.points(side)
	if mode == COOP:
		return sheet.points(0) + sheet.retired()
	return totals[side] + now


func losers() -> Array[int]:
	if not over() or mode == COOP:
		return []
	return state.players.filter(func(p: int) -> bool: return not state.winners.has(p))


# --- Schieben -----------------------------------------------------------------------------------

func may_push(peer: int) -> bool:
	return state.is_turn(peer) and not rolling and pause <= 0.0


## Schubs annehmen: {"x", "angle", "power"}. Prüft Zug, Nummer und Werte.
func push(peer: int, number: int, wish: Variant) -> bool:
	if not may_push(peer) or number != shot + 1 or not (wish is Dictionary):
		return false
	for key: String in ["x", "angle", "power"]:
		if not (wish.get(key) is float) or not is_finite(wish[key]):
			return false
	if absf(wish.x) > ChairSheet.SHIFT + 0.001 or absf(wish.angle) > ChairSheet.ANGLE + 0.001 or wish.power < 0.0 or wish.power > 1.0:
		return false
	_idle.erase(peer)
	var p := {"x": wish.x, "angle": wish.angle, "power": wish.power, "pull": pull_of(number), "heavy": heavy_next(), "side": side_of(peer), "by": peer}
	play(number, p)
	pushed.emit(number, p)
	return true


## Stuhl losrollen lassen, auf jedem Rechner gleich.
func play(number: int, p: Dictionary) -> void:
	shot = number
	_push = p
	_by = int(p.by)
	_side = int(p.side)
	_moved_on = false
	_before = sheet.to_dict()
	rolling = true
	sweeping = 0.0
	sweeps.clear()
	_ahead = 0
	_done = false
	verdict = {}
	sheet.push(_side, float(p.x), float(p.angle), float(p.power), float(p.pull), bool(p.heavy))


## Host: So stark wird gerade gewischt.
func set_sweep(strength: float) -> void:
	var s := snappedf(clampf(strength, 0.0, 1.0), 0.05)
	if rolling and not is_equal_approx(s, sweeping):
		sweeping = s
		sweeps.append(Vector2(sheet.steps, s))


func sweep_at(n: int) -> float:
	var s := 0.0
	for e in sweeps:
		if e.x > n:
			break
		s = e.y
	return s


func step(delta: float) -> void:
	if rolling:
		sheet.advance(delta, func(_n: int) -> float: return sweeping)
		if not sheet.moving():
			_judge()
		return
	if not playing():
		return
	if pause > 0.0:
		pause = maxf(pause - delta, 0.0)
		if pause <= 0.0 and _wipe:
			_next_sprint()
		return
	if state.step(delta):
		_time_up()


func _judge() -> void:
	rolling = false
	sweeping = 0.0
	end = sheet.to_dict()
	var c := sheet.live_chair()
	var bumped := 0
	for i in sheet.chairs.size():
		var was: Array = _before.chairs[i] if i < (_before.chairs as Array).size() else []
		if not was.is_empty() and StringName(was[5]) == &"" and not sheet.chairs[i].on() and int(was[0]) != _side:
			bumped += 1
	verdict = {"kind": c.out if c.out != &"" else &"in", "points": ChairSheet.points_at(c.p) if c.on() else 0, "by": _by, "side": _side,
		"bumped": bumped, "tally": []}
	_count_chair()


## Zug verschlafen: Der Stuhl zählt als verbraucht.
func _time_up() -> void:
	var by := current()
	_by = by
	_side = side_of(by)
	_moved_on = false
	_idle[by] = int(_idle.get(by, 0)) + 1
	verdict = {"kind": &"time", "points": 0, "by": by, "side": _side, "bumped": 0, "tally": []}
	if int(_idle[by]) >= IDLE_OUT and not is_bot(by):
		var n := state.players.size()
		leave(by)
		if not playing():
			return
		_moved_on = state.players.size() < n     # der Nächste ist schon nachgerückt
	_count_chair()


## Ein Stuhl ist verbraucht: weiter zum Nächsten, zum nächsten Sprint oder ans Ende.
func _count_chair() -> void:
	thrown += 1
	pause = PAUSE
	for p in state.players:
		state.set_score(p, score(side_of(p)))
	if thrown >= chairs_total():
		_finish_sprint()
	else:
		_pass_on()
	judged.emit(verdict)
	changed.emit()


func _pass_on() -> void:
	if not _moved_on:
		state.next_turn()
	elif state.phase == MatchState.Phase.PLAY:
		state.time_left = state.turn_seconds
	_moved_on = false
	if mode == VERSUS:
		_seek((_opening_side() + thrown) % 2)


## Weiterschalten, bis jemand von dieser Seite dran ist.
func _seek(side: int) -> void:
	for k in state.players.size():
		if side_of(current()) == side:
			return
		state.next_turn()


func _finish_sprint() -> void:
	if mode == COOP:
		verdict.tally = [sheet.points(0), sheet.retired()]
		state.finish(state.players.duplicate())
		return
	var got: Array[int] = [sheet.points(0), sheet.points(1)]
	verdict.tally = got
	for side in 2:
		totals[side] += got[side]
	if sprint >= SPRINTS:
		for p in state.players:
			state.set_score(p, totals[side_of(p)])
		state.finish(state.leaders())
		return
	pause = PAUSE_SPRINT
	_wipe = true


func _next_sprint() -> void:
	_wipe = false
	sprint += 1
	thrown = 0
	_lay_out()
	state.next_turn()
	_seek(_opening_side())
	changed.emit()


# --- Netz ---------------------------------------------------------------------------------------

## Host: wie weit gerechnet ist, samt allen Wechseln beim Wischen.
func progress() -> Dictionary:
	return {"shot": shot, "steps": sheet.steps, "sweeps": sweeps.duplicate()}


## Gast: Meldung des Hosts übernehmen.
func hear(d: Dictionary) -> void:
	if not rolling or int(d.get("shot", -1)) != shot or int(d.get("steps", 0)) < _ahead:
		return
	_ahead = int(d.steps)
	var list: Variant = d.get("sweeps")
	if list is Array:
		sweeps.clear()
		for e: Variant in list:
			if e is Vector2:
				sweeps.append(e)


## Gast: So viele Schritte hinkt das Bild dem Host hinterher.
func lag() -> int:
	return maxi(_ahead - sheet.steps, 0) if rolling else 0


## Gast: nachrechnen, was der Host schon weiß; hinkt das Bild zu weit hinterher, läuft es etwas schneller.
func follow(delta: float) -> void:
	if not rolling:
		pause = maxf(pause - delta, 0.0)
		if playing() and pause <= 0.0:
			state.step(delta)
		return
	var fast := 1.0 + clampf((lag() - 12) / 30.0, 0.0, 2.0)
	sheet.advance(delta * fast, sweep_at, _ahead)
	sweeping = sweep_at(sheet.steps)


## Gast: Ist der eigene Stuhl so weit wie der des Hosts am Ende?
func caught_up(d: Dictionary) -> bool:
	return not rolling or not sheet.moving() or sheet.steps >= int(d.get("ran", 0))


func to_dict() -> Dictionary:
	var d := {"match": state.to_dict(), "mode": mode, "salt": salt, "game": game_no, "shot": shot, "sprint": sprint, "thrown": thrown,
		"totals": totals.duplicate(), "verdict": verdict.duplicate(true), "pause": pause, "wipe": _wipe, "ran": sheet.steps,
		"sweeps": sweeps.duplicate(), "sheet": _before.duplicate(true) if rolling else sheet.to_dict()}
	if rolling:
		d.push = _push.duplicate()
	return d


func apply_dict(d: Variant) -> bool:
	if not (d is Dictionary) or not (d.get("match") is Dictionary):
		return false
	if not sheet.apply_dict(d.get("sheet")):
		return false
	mode = StringName(d.get("mode", VERSUS))
	state.min_players = 2 if mode == VERSUS else 1
	state.apply_dict(d.match)
	salt = int(d.get("salt", 0))
	game_no = int(d.get("game", 0))
	shot = int(d.get("shot", 0))
	sprint = int(d.get("sprint", 0))
	thrown = int(d.get("thrown", 0))
	totals = [0, 0]
	var t: Variant = d.get("totals")
	if t is Array and (t as Array).size() == 2:
		totals = [int(t[0]), int(t[1])]
	pause = float(d.get("pause", 0.0))
	_wipe = bool(d.get("wipe", false))
	rolling = false
	var run: Variant = d.get("push")
	if run is Dictionary and not (run as Dictionary).is_empty():
		play(shot, run)
		hear({"shot": shot, "steps": int(d.get("ran", 0)), "sweeps": d.get("sweeps", [])})
		while sheet.steps < _ahead and sheet.moving():
			sheet.step(sweep_at(sheet.steps))
		sheet.hits.clear()
	var v: Variant = d.get("verdict", {})
	verdict = (v as Dictionary).duplicate(true) if v is Dictionary else {}
	return true
