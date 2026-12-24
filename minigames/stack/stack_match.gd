class_name StackMatch
extends RefCounted
## Eine Partie „Full Stack“ ohne Nodes. Der Kran schwingt die nächste Lage über den Turm, wer dran ist,
## lässt sie fallen. Reihum, zwei Spielarten:
##   COOP    gemeinsam so hoch wie möglich, die Mannschaft hat drei Herzen für Lagen, die danebengehen.
##           Wer nicht dran ist, hält den Teller ruhig (steady).
##   VERSUS  wer den Turm umwirft, hat verloren; jeder hat zwei Herzen. Einmal je Partie darf man am
##           Tisch rütteln („scope creep“), fällt er dabei, hat der Rüttler verloren.
## Der Host führt die Partie. Das Pendel ist eine reine Funktion der Uhr seit Beginn des Zugs: Wer
## fallen lässt, schickt diese Uhrzeit, der Host rechnet daraus den Treffer.

signal changed                            ## neuer Stand, den alle kennen müssen
signal dropped(result: Dictionary)
signal shaken(peer: int)

const COOP := &"coop"
const VERSUS := &"versus"
const MODES: Array[StringName] = [COOP, VERSUS]
const TURN_SECONDS := 16.0
const HEARTS := {COOP: 3, VERSUS: 2}
const SHAKES := 1                         ## so oft darf jeder rütteln
const SHAKE := 0.022                      ## rad
const SWING := 0.78                       ## m, so weit schwingt der Kran
const PERIOD := Vector2(3.1, 1.25)        ## s für einmal hin und her, am Anfang und ganz oben
const FAST_AT := 26                       ## ab dieser Lage pendelt er so schnell es geht
const FALL_S := 0.42                      ## s, die eine Lage fällt
const PAUSE := 0.95                       ## s nach dem Aufprall bis zum nächsten Zug
const IDLE_OUT := 2
const LATE := 1.2                         ## s, um die die Uhr eines Gasts höchstens abweicht
const CEILING := 40                       ## höher reicht der Kran nicht
const STAMINA_S := 3.5                    ## so lange hält man den Teller am Stück …
const REST_S := 5.0                       ## … und so lange dauert die Erholung

var state := MatchState.new(1, 4, TURN_SECONDS)
var tower := StackTower.new()
var mode := COOP
var salt := 0
var game_no := 0
var number := 0                           ## Nummer der letzten Lage dieser Partie, auch der verfehlten
var clock := 0.0                          ## s seit Beginn des Zugs: hieraus folgt das Pendel
var pause := 0.0
var hearts := {}                          ## Peer → Herzen; im Koop gemeinsam unter 0
var shakes := {}                          ## Peer → wie oft er schon gerüttelt hat
var combo := 0                            ## perfekte Lagen in Folge
var perfects := 0
var last := {}                            ## Ergebnis der letzten Lage samt "by", "layer", "number"
var fallen := {}                          ## Einsturz: {"index", "way", "by", "shaken"}; leer = er steht
var best := 0                             ## so viele Lagen lagen in dieser Partie höchstens aufeinander

var _idle := {}
var _holding := {}                        ## Peer → hält gerade
var _stamina := {}                        ## Peer → 0..1
var _next_bot := -1


static func is_bot(peer: int) -> bool:
	return peer < 0


func playing() -> bool:
	return state.phase == MatchState.Phase.PLAY


func over() -> bool:
	return state.phase == MatchState.Phase.OVER


func humans() -> Array[int]:
	return state.players.filter(func(p: int) -> bool: return not is_bot(p))


# --- Mitmachen ----------------------------------------------------------------------------------

## Vor und nach der Partie, im Koop auch mittendrin.
func join(peer: int) -> bool:
	if state.has(peer) or humans().size() >= state.max_players:
		return false
	if playing():
		if mode != COOP or state.players.size() >= state.max_players:
			return false
		state.players.append(peer)
		state.scores[peer] = tower.size()
	else:
		if state.players.size() >= state.max_players:
			_drop_bot()
		if not state.join(peer):
			return false
	_idle.erase(peer)
	changed.emit()
	return true


func leave(peer: int) -> void:
	if not state.has(peer):
		return
	_idle.erase(peer)
	_holding.erase(peer)
	var others := humans()
	others.erase(peer)
	if others.is_empty():
		_reset()
	else:
		var mine := state.is_turn(peer)
		var was := playing()
		state.leave(peer)
		if was and over():
			last = {"kind": &"left", "by": peer, "number": number}
		elif mine:
			_new_turn()
	changed.emit()


func choose(kind: Variant) -> bool:
	if playing() or not (kind is StringName or kind is String) or not MODES.has(StringName(kind)) or StringName(kind) == mode:
		return false
	mode = StringName(kind)
	while _drop_bot():
		pass
	changed.emit()
	return true


func next_mode() -> StringName:
	return MODES[(MODES.find(mode) + 1) % MODES.size()]


## Alle weg: Der Turm bleibt stehen, bis die Nächsten anfangen.
func _reset() -> void:
	state.reset()
	last = {}
	_idle.clear()
	_holding.clear()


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


func can_start() -> bool:
	return not playing() and not humans().is_empty()


## Im Duell spielt gegen einen Einzelnen ein Stammgast.
func start(seeded := -1) -> bool:
	if not can_start():
		return false
	var want := 1 if mode == VERSUS and humans().size() == 1 else 0
	while state.players.size() - humans().size() > want and _drop_bot():
		pass
	while state.players.size() - humans().size() < want:
		state.join(_new_bot())
	return _begin(seeded)


## Nur zum Zuschauen (--stack bots).
func start_bots(seeded := -1) -> bool:
	_reset()
	for id in range(-1, -4, -1):
		state.join(id)
	return _begin(seeded)


func _begin(seeded: int) -> bool:
	state.min_players = 2 if mode == VERSUS else 1
	if not state.start():
		return false
	game_no += 1
	salt = seeded if seeded >= 0 else randi() & 0xffffff
	number = 0
	combo = 0
	perfects = 0
	best = 0
	last = {}
	fallen = {}
	tower.clear()
	hearts.clear()
	shakes.clear()
	_idle.clear()
	_holding.clear()
	_stamina.clear()
	if mode == COOP:
		hearts[0] = HEARTS[COOP]
	else:
		for p in state.players:
			hearts[p] = HEARTS[VERSUS]
	_new_turn()
	pause = 0.0
	changed.emit()
	return true


# --- Stand --------------------------------------------------------------------------------------

func current() -> int:
	return state.current()


func hearts_of(peer: int) -> int:
	return int(hearts.get(0 if mode == COOP else peer, 0))


func layer_next() -> StackLayer:
	return StackLayer.pick(salt, number + 1)


func score() -> int:
	return best


func losers() -> Array[int]:
	if not over() or mode == COOP:
		return []
	return state.players.filter(func(p: int) -> bool: return not state.winners.has(p))


## Der Kran schwingt abwechselnd längs und quer.
static func axis(n: int) -> Vector2:
	return Vector2.RIGHT if n % 2 == 1 else Vector2.DOWN


static func period(layers: int) -> float:
	return lerpf(PERIOD.x, PERIOD.y, clampf(float(layers) / FAST_AT, 0.0, 1.0))


## Wo die nächste Lage gerade hängt, bezogen auf den Teller. Er fährt mit der Mitte des Turms mit.
func hook_at(t: float) -> Vector2:
	var side := 1.0 if (salt >> (number % 16)) & 1 else -1.0
	return tower.top() - axis(number + 1) * cos(t * TAU / period(tower.size())) * SWING * side


## Mitte der Lage bezogen auf die (schwankende) oberste Fläche, wenn sie zur Uhrzeit t losgelassen wird.
func offset_at(t: float) -> Vector2:
	return hook_at(t) - tower.top() - tower.drift_at(tower.time + (t - clock) + FALL_S)


# --- Zug ----------------------------------------------------------------------------------------

func may_drop(peer: int) -> bool:
	return state.is_turn(peer) and pause <= 0.0


## Lage fallen lassen; at = Uhr des Zugs, wie der Spieler sie sah.
func drop(peer: int, n: int, at: Variant) -> bool:
	if not may_drop(peer) or n != number + 1 or not (at is float) or not is_finite(at):
		return false
	_idle.erase(peer)
	_let_go(peer, at if absf(at - clock) <= LATE and at >= 0.0 else clock)
	return true


func _let_go(peer: int, at: float) -> void:
	var kind := layer_next()
	var from := hook_at(at)
	var turn := fposmod(float(hash(Vector2i(salt, number))) * 0.001, TAU)
	var result := tower.drop(kind, offset_at(at), turn)
	number += 1
	result.merge({"by": peer, "layer": kind.id, "number": number, "from": from, "turn": turn})
	last = result
	best = maxi(best, tower.size() - (1 if result.kind == &"fall" else 0))
	for p in state.players:
		state.set_score(p, best)
	pause = PAUSE + FALL_S
	match result.kind:
		&"perfect":
			combo += 1
			perfects += 1
			# Drei Perfekte in Folge heilen im Koop ein Herz
			if mode == COOP and combo % 3 == 0 and int(hearts[0]) < HEARTS[COOP]:
				hearts[0] += 1
				last.healed = true
		&"ok":
			combo = 0
		&"miss":
			combo = 0
			var whose := 0 if mode == COOP else peer
			hearts[whose] = int(hearts.get(whose, 1)) - 1
			if int(hearts[whose]) <= 0:
				_end(peer)
		&"fall":
			fallen = {"index": result.index, "way": result.way, "by": peer, "shaken": false}
			_end(peer)
	if playing() and tower.size() >= CEILING:
		state.finish(state.players.duplicate())
	dropped.emit(last)
	if playing():
		state.next_turn()
		_new_turn()
	changed.emit()


func _new_turn() -> void:
	clock = 0.0


## Der hat ihn umgeworfen (oder keine Herzen mehr).
func _end(by: int) -> void:
	if mode == COOP:
		state.finish(state.players.duplicate())
		return
	var others: Array[int] = state.players.filter(func(p: int) -> bool: return p != by)
	state.finish(others)


func may_shake(peer: int) -> bool:
	return playing() and mode == VERSUS and state.has(peer) and not state.is_turn(peer) and pause <= 0.0 \
			and int(shakes.get(peer, 0)) < SHAKES and tower.size() > 2


## Am Tisch rütteln.
func shake(peer: int) -> bool:
	if not may_shake(peer):
		return false
	shakes[peer] = int(shakes.get(peer, 0)) + 1
	tower.kick(SHAKE)
	shaken.emit(peer)
	var s := tower.falls()
	if not s.is_empty():
		fallen = {"index": s.index, "way": s.way, "by": peer, "shaken": true}
		last = {"kind": &"fall", "by": peer, "number": number, "index": s.index, "way": s.way, "shaken": true}
		_end(peer)
	changed.emit()
	return true


## Teller halten (Koop, wer nicht dran ist).
func hold(peer: int, on: bool) -> void:
	if on and playing() and mode == COOP and state.has(peer) and not state.is_turn(peer):
		_holding[peer] = true
	else:
		_holding.erase(peer)


func holds(peer: int) -> bool:
	return _holding.has(peer) and stamina(peer) > 0.0


func stamina(peer: int) -> float:
	return float(_stamina.get(peer, 1.0))


func steady() -> bool:
	return state.players.any(holds)


func step(delta: float, decides: bool) -> void:
	for p in state.players:
		if _holding.has(p) and (state.is_turn(p) or not playing()):
			_holding.erase(p)
		var s := stamina(p) + (-delta / STAMINA_S if _holding.has(p) else delta / REST_S)
		_stamina[p] = clampf(s, 0.0, 1.0)
		if s <= 0.0:
			_holding.erase(p)               # erst loslassen, dann wieder zugreifen
	tower.step(delta, steady())
	if not playing():
		return
	if pause > 0.0:
		pause = maxf(pause - delta, 0.0)
		return
	clock += delta
	if state.step(delta) and decides:
		_time_up()


## Zeit um: Der Kran lässt von selbst los.
func _time_up() -> void:
	var by := current()
	_idle[by] = int(_idle.get(by, 0)) + 1
	if int(_idle[by]) >= IDLE_OUT and not is_bot(by):
		leave(by)
		return
	var n: int = _idle[by]
	_let_go(by, clock)
	_idle[by] = n


# --- Netz ---------------------------------------------------------------------------------------

func to_dict() -> Dictionary:
	return {"match": state.to_dict(), "mode": mode, "salt": salt, "game": game_no, "number": number, "clock": clock, "pause": pause,
		"hearts": hearts.duplicate(), "shakes": shakes.duplicate(), "combo": combo, "perfects": perfects, "last": last.duplicate(),
		"fallen": fallen.duplicate(), "best": best, "holding": _holding.keys(), "stamina": _stamina.duplicate(), "tower": tower.to_dict()}


func apply_dict(d: Variant) -> bool:
	if not (d is Dictionary) or not (d.get("match") is Dictionary) or not tower.apply_dict(d.get("tower")):
		return false
	mode = StringName(d.get("mode", COOP))
	state.min_players = 2 if mode == VERSUS else 1
	state.apply_dict(d.match)
	salt = int(d.get("salt", 0))
	game_no = int(d.get("game", 0))
	number = int(d.get("number", 0))
	clock = float(d.get("clock", 0.0))
	pause = float(d.get("pause", 0.0))
	combo = int(d.get("combo", 0))
	perfects = int(d.get("perfects", 0))
	best = int(d.get("best", 0))
	hearts = _dict(d.get("hearts"))
	shakes = _dict(d.get("shakes"))
	last = _dict(d.get("last"))
	fallen = _dict(d.get("fallen"))
	_stamina = _dict(d.get("stamina"))
	_holding.clear()
	var held: Variant = d.get("holding")
	if held is Array:
		for p: Variant in held:
			_holding[int(p)] = true
	return true


static func _dict(raw: Variant) -> Dictionary:
	return (raw as Dictionary).duplicate() if raw is Dictionary else {}


## Was vom Turm im Spielstand bleibt: nur er selbst, nicht die Partie.
func remains() -> Dictionary:
	return tower.to_dict() if fallen.is_empty() else {}
