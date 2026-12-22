class_name MatchState
extends RefCounted
## Gemeinsame Basis der Kneipen- und Freizeitspiele: wer mitmacht, wer dran ist, Punkte, Zeitlimit,
## Aussteigen, Revanche. Kennt keine Spielregeln; die Spiele rufen next_turn() und finish() auf.
## Der Host führt den Zustand, Gäste bekommen ihn als to_dict().

signal changed

enum Phase { LOBBY, PLAY, OVER }

const TURN_SECONDS := 25.0

var min_players := 1
var max_players := 4
var turn_seconds := TURN_SECONDS   ## 0 = ohne Zeitlimit

var phase := Phase.LOBBY
var players: Array[int] = []       ## Peer-ids in Zugreihenfolge
var scores := {}                   ## Peer-id → Punkte
var turn := 0                      ## Index in players
var round_no := 0                  ## zählt ab 1, sobald gespielt wird
var time_left := 0.0
var winners: Array[int] = []
var _starter := 0                  ## Index, der die Partie begonnen hat; bei der Revanche der Nächste


func _init(least := 1, most := 4, seconds := TURN_SECONDS) -> void:
	min_players = least
	max_players = most
	turn_seconds = seconds


# --- Mitmachen ----------------------------------------------------------------------------------

## Mitmachen geht nur vor der Partie und danach (für die Revanche).
func join(peer: int) -> bool:
	if phase == Phase.PLAY or players.has(peer) or players.size() >= max_players:
		return false
	players.append(peer)
	scores[peer] = 0
	changed.emit()
	return true


## Aussteigen oder Verbindung weg. War der Spieler dran, ist der Nächste an der Reihe.
## Reichen die Übrigen nicht mehr, endet die Partie: Wer noch da ist, hat gewonnen.
func leave(peer: int) -> void:
	var i := players.find(peer)
	if i < 0:
		return
	var was_last := i == players.size() - 1
	players.remove_at(i)
	scores.erase(peer)
	winners.erase(peer)
	if _starter > i:
		_starter -= 1
	if phase == Phase.PLAY:
		if players.is_empty() or players.size() < min_players:
			finish(players.duplicate())
			return
		if i < turn:
			turn -= 1
		elif i == turn:
			if was_last:
				turn = 0
				round_no += 1
			time_left = turn_seconds
	elif players.is_empty():
		reset()
		return
	changed.emit()


func has(peer: int) -> bool:
	return players.has(peer)


func can_start() -> bool:
	return phase != Phase.PLAY and players.size() >= min_players


# --- Ablauf -------------------------------------------------------------------------------------

func start(points := 0) -> bool:
	if not can_start():
		return false
	if phase == Phase.OVER:
		_starter = (_starter + 1) % players.size()
	else:
		_starter = clampi(_starter, 0, players.size() - 1)
	# Wer beginnt, steht vorn: So ist eine Runde immer einmal die Liste entlang
	players = _rotated(players, _starter)
	_starter = 0
	for p in players:
		scores[p] = points
	winners.clear()
	phase = Phase.PLAY
	turn = 0
	round_no = 1
	time_left = turn_seconds
	changed.emit()
	return true


## Peer-id des Spielers am Zug, 0 = niemand
func current() -> int:
	return players[turn] if phase == Phase.PLAY and turn < players.size() else 0


func is_turn(peer: int) -> bool:
	return peer != 0 and current() == peer


func next_turn() -> void:
	if phase != Phase.PLAY:
		return
	turn += 1
	if turn >= players.size():
		turn = 0
		round_no += 1
	time_left = turn_seconds
	changed.emit()


## Uhr weiterdrehen. true = Zeit abgelaufen, das Spiel wertet den Zug und ruft next_turn().
func step(dt: float) -> bool:
	if phase != Phase.PLAY or turn_seconds <= 0.0 or time_left <= 0.0:
		return false
	time_left = maxf(time_left - dt, 0.0)
	return time_left <= 0.0


func finish(who: Array[int]) -> void:
	phase = Phase.OVER
	winners = who
	time_left = 0.0
	changed.emit()


func reset() -> void:
	phase = Phase.LOBBY
	players.clear()
	scores.clear()
	winners.clear()
	turn = 0
	round_no = 0
	time_left = 0.0
	_starter = 0
	changed.emit()


# --- Punkte -------------------------------------------------------------------------------------

func score(peer: int) -> int:
	return int(scores.get(peer, 0))


func set_score(peer: int, value: int) -> void:
	if players.has(peer):
		scores[peer] = value


func add_score(peer: int, value: int) -> void:
	set_score(peer, score(peer) + value)


## Alle mit dem besten Stand; low = der niedrigste gewinnt (Dart)
func leaders(low := false) -> Array[int]:
	var out: Array[int] = []
	var best := 0
	for p in players:
		var s := score(p)
		if out.is_empty() or (s < best if low else s > best):
			out = [p]
			best = s
		elif s == best:
			out.append(p)
	return out


# --- Netz ---------------------------------------------------------------------------------------

func to_dict() -> Dictionary:
	return {"phase": phase, "players": players.duplicate(), "scores": scores.duplicate(), "turn": turn,
		"round": round_no, "time": time_left, "winners": winners.duplicate(), "starter": _starter}


func apply_dict(d: Dictionary) -> void:
	phase = clampi(int(d.get("phase", Phase.LOBBY)), Phase.LOBBY, Phase.OVER) as Phase
	players = _ids(d.get("players", []))
	scores.clear()
	var raw: Dictionary = d.get("scores", {})
	for p in players:
		scores[p] = int(raw.get(p, 0))
	turn = clampi(int(d.get("turn", 0)), 0, maxi(players.size() - 1, 0))
	round_no = int(d.get("round", 0))
	time_left = float(d.get("time", 0.0))
	winners = _ids(d.get("winners", []))
	_starter = clampi(int(d.get("starter", 0)), 0, maxi(players.size() - 1, 0))
	changed.emit()


static func _ids(raw: Array) -> Array[int]:
	var out: Array[int] = []
	for v: Variant in raw:
		out.append(int(v))
	return out


static func _rotated(list: Array[int], by: int) -> Array[int]:
	var out: Array[int] = []
	for i in list.size():
		out.append(list[(i + by) % list.size()])
	return out
