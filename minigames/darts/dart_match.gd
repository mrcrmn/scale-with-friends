class_name DartMatch
extends RefCounted
## Eine Partie 301 für 1 bis 4: Jeder wirft reihum drei Pfeile und zählt von 301 herunter. Wer genau
## auf 0 kommt, gewinnt; überwerfen zählt nicht. Nach zehn Runden gewinnt der niedrigste Stand.
## Mitspieler, Reihenfolge und Zeitlimit führt MatchState, hier stehen nur die Dart-Regeln.
## Der Host rechnet, Gäste bekommen to_dict().

signal changed

const START := 301
const DARTS := 3
const ROUNDS := 10
const REST := 2.2                  ## s nach dem Zug: Pfeile bleiben kurz stecken, dann ist der Nächste dran
const GAP := 0.5                   ## s zwischen zwei Pfeilen; schneller wirft niemand
const IDLE_TURNS := 2              ## so viele Züge ohne Wurf, dann ist man raus

var state := MatchState.new(1, 4)
var hits: Array[Vector2] = []      ## Pfeile dieses Zuges, Punkte auf der Scheibe
var before := START                ## Stand am Anfang des Zuges
var bust := false                  ## in diesem Zug überworfen
var rest := 0.0                    ## > 0: Zug vorbei, gleich ist der Nächste dran
var thrown := {}                   ## Peer → Pfeile in dieser Partie (nur auf dem Host, für die Bestmarke)

var _idle := {}                    ## Peer → Züge hintereinander ohne Wurf
var _since := INF                  ## s seit dem letzten Pfeil


func _init() -> void:
	state.changed.connect(func() -> void: changed.emit())


# --- Mitmachen ----------------------------------------------------------------------------------

func join(peer: int) -> bool:
	return state.join(peer)


## Aussteigen: Seine Pfeile kommen aus der Scheibe, der Nächste wirft.
func leave(peer: int) -> void:
	if not state.has(peer):
		return
	var his_turn := state.is_turn(peer)
	_idle.erase(peer)
	if his_turn:
		_clear_turn()
	state.leave(peer)
	if his_turn and state.phase == MatchState.Phase.PLAY:
		before = state.score(state.current())
		_end_if_done()


func start() -> bool:
	if not state.can_start():
		return false
	# Allein drängt niemand: ohne Zeitlimit
	state.turn_seconds = 0.0 if state.players.size() == 1 else MatchState.TURN_SECONDS
	_clear_turn()
	_idle.clear()
	thrown.clear()
	before = START
	return state.start(START)


func playing() -> bool:
	return state.phase == MatchState.Phase.PLAY


func darts_left() -> int:
	return DARTS - hits.size() if playing() and rest <= 0.0 else 0


## Darf dieser Spieler jetzt werfen? Der Host prüft das für jeden gemeldeten Wurf.
func may_throw(peer: int) -> bool:
	return playing() and state.is_turn(peer) and rest <= 0.0 and hits.size() < DARTS and _since >= GAP


# --- Werfen -------------------------------------------------------------------------------------

## Pfeil auswerten. {} = nicht erlaubt, sonst das Feld aus DartBoard mit „bust“ und „won“.
func throw(peer: int, at: Vector2) -> Dictionary:
	if not may_throw(peer) or not at.is_finite():
		return {}
	at = at.limit_length(DartBoard.REACH)
	var f := DartBoard.field(at)
	hits.append(at)
	_since = 0.0
	_idle[peer] = 0
	thrown[peer] = int(thrown.get(peer, 0)) + 1
	var left := state.score(peer) - int(f.points)
	bust = left < 0
	f.bust = bust
	f.won = left == 0
	state.set_score(peer, before if bust else left)
	if f.won:
		state.finish([peer] as Array[int])
		return f
	if bust or hits.size() >= DARTS:
		rest = REST
	changed.emit()
	return f


## Uhr weiterdrehen (Host). true = der Zug hat gewechselt, die Partie ist aus oder jemand ist raus.
func step(dt: float) -> bool:
	if not playing():
		return false
	_since += dt
	if rest > 0.0:
		rest -= dt
		if rest > 0.0:
			return false
		_next()
		return true
	if not state.step(dt):
		return false
	# Zeit um: Was steckt, zählt, der Rest des Zuges verfällt
	var peer := state.current()
	if hits.is_empty():
		_idle[peer] = int(_idle.get(peer, 0)) + 1
		if _idle[peer] >= IDLE_TURNS:
			leave(peer)
			return true
	_next()
	return true


func _next() -> void:
	_clear_turn()
	state.next_turn()
	before = state.score(state.current())
	_end_if_done()


func _end_if_done() -> void:
	if state.round_no > ROUNDS:
		state.finish(state.leaders(true))


func _clear_turn() -> void:
	hits.clear()
	bust = false
	rest = 0.0
	_since = INF


## Reihenfolge am Ende: der niedrigste Stand zuerst
func ranking() -> Array[int]:
	var out := state.players.duplicate()
	out.sort_custom(func(a: int, b: int) -> bool: return state.score(a) < state.score(b))
	return out


## Wer die Partie verloren hat: der Letzte, sofern jemand besser war. 0 = niemand.
func loser() -> int:
	if state.phase != MatchState.Phase.OVER or state.players.size() < 2:
		return 0
	var last: int = ranking()[-1]
	return 0 if state.winners.has(last) else last


func losers() -> Array[int]:
	var out: Array[int] = []
	if loser() != 0:
		out.append(loser())
	return out


# --- Netz ---------------------------------------------------------------------------------------

func to_dict() -> Dictionary:
	return {"match": state.to_dict(), "hits": PackedVector2Array(hits), "before": before, "bust": bust, "rest": rest,
		"limit": state.turn_seconds}


func apply_dict(d: Dictionary) -> void:
	hits.clear()
	var raw: Variant = d.get("hits", PackedVector2Array())
	if raw is PackedVector2Array:
		for at: Vector2 in raw:
			if at.is_finite() and hits.size() < DARTS:
				hits.append(at)
	before = int(d.get("before", START))
	bust = bool(d.get("bust", false))
	rest = float(d.get("rest", 0.0))
	state.turn_seconds = float(d.get("limit", MatchState.TURN_SECONDS))
	state.apply_dict(d.get("match", {}))
