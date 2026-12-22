class_name ArcheryRound
extends RefCounted
## Regeln von „Moving Targets“ ohne Nodes: drei Runden, je Spieler drei Pfeile, Punkte = Ring mal
## Entfernung. Der Host führt den Zustand und rechnet jeden Schuss selbst nach; Gäste schicken nur, wie
## sie gezielt haben. Wer mitmacht und wer dran ist, führt MatchState.

const ROUNDS := 3
const ARROWS := 3
const SHOT_TIME := 12.0        ## s, die nach einem Schuss mindestens für den nächsten bleiben
const RELOAD := 0.7            ## s bis zum nächsten Pfeil
const PAUSE := 1.8             ## s nach dem letzten Treffer, dann ist der Nächste dran
const REACH := 3.4             ## m um den Stand; nur von dort zählt ein Schuss
const EYE := Vector2(0.4, 2.4) ## so hoch darf der Bogen beim Loslassen sein
const CLOCK_SLACK := 1.0       ## s, die die Uhr eines Gasts abweichen darf
const KEEP := 24               ## so viele Pfeile bleiben kleben
const ON_BODY := 120.0         ## s, die ein Pfeil an einem Mitspieler hält
const TEMPO: Array[float] = [0.7, 0.85, 1.05, 1.3]   ## Uhr der Ziele je Runde; 0 = Üben

signal landed(hit: Dictionary)        ## Pfeil ist angekommen (nur auf dem Host)
signal round_began(number: int)
signal finished

var state := MatchState.new(1, 4, 25.0)
var wind := RangeWind.new()
var rng := RandomNumberGenerator.new()
var salt := 1
var clock := 0.0                      ## Uhr der Ziele; läuft nur vorwärts
var arrows := ARROWS                  ## Pfeile des Spielers am Zug
var rest := 0.0                       ## Pause bis zum nächsten Spieler
var stuck: Array[Dictionary] = []     ## klebende Pfeile, für später Beitretende
var turn_points := 0                  ## Punkte in diesem Zug
var _flying: Array[Dictionary] = []
var _ready_at := {}                   ## Peer → Uhrzeit des Hosts, ab der der nächste Schuss gilt
var _time := 0.0                      ## echte Zeit auf dem Host
var _next_id := 1


func _init() -> void:
	rng.randomize()
	salt = rng.randi_range(1, 0xffff)
	wind.roll(rng, 0)


# --- Ablauf -------------------------------------------------------------------------------------

func playing() -> bool:
	return state.phase == MatchState.Phase.PLAY


## So schnell läuft die Uhr der Ziele. Von Runde zu Runde schneller.
func tempo() -> float:
	return TEMPO[clampi(state.round_no, 1, ROUNDS)] if playing() else TEMPO[0]


func start() -> bool:
	if not state.start():
		return false
	stuck = stuck.filter(func(s: Dictionary) -> bool: return s.on != &"target")
	_flying.clear()
	_begin_turn()
	_begin_round()
	return true


func leave(peer: int) -> void:
	if not state.has(peer):
		return
	var was_on := state.is_turn(peer)
	var before := state.round_no
	state.leave(peer)
	_ready_at.erase(peer)
	if state.players.is_empty():
		state.reset()
	elif playing() and was_on:
		_advance(before)


## Uhren weiterdrehen (Host). true = der Zustand hat sich so geändert, dass ihn alle brauchen.
func step(dt: float) -> bool:
	_time += dt
	clock += dt * tempo()
	var news := false
	for shot in _flying.duplicate():
		if _time >= float(shot.lands):
			_flying.erase(shot)
			_book(shot)
			news = true
	if not playing():
		return news
	if rest > 0.0:
		rest -= dt
		if rest <= 0.0:
			_pass_on()
			return true
	elif state.step(dt):
		_pass_on()          # Zeit um: Die übrigen Pfeile verfallen
		return true
	return news


## Gäste drehen nur mit, entschieden wird beim Host.
func follow(dt: float) -> void:
	clock += dt * tempo()
	if playing() and rest <= 0.0:
		state.time_left = maxf(state.time_left - dt, 0.0)


func _pass_on() -> void:
	var before := state.round_no
	state.next_turn()
	_advance(before)


func _advance(before: int) -> void:
	_begin_turn()
	if state.round_no > ROUNDS:
		state.finish(state.leaders())
		finished.emit()
	elif state.round_no != before:
		_begin_round()


func _begin_turn() -> void:
	arrows = ARROWS
	turn_points = 0
	rest = 0.0


func _begin_round() -> void:
	wind.roll(rng, state.round_no)
	round_began.emit(state.round_no)


# --- Schießen -----------------------------------------------------------------------------------

## Darf dieser Spieler jetzt? Vor und nach der Partie üben alle, die mitmachen.
func may_shoot(peer: int) -> bool:
	if not state.has(peer):
		return false
	return not playing() or state.is_turn(peer) and arrows > 0 and rest <= 0.0


## Bringt die Meldung eines (womöglich fremden) Rechners in Form. {} = gilt nicht.
## „from“ und „dir“ in den Koordinaten des Schießstands.
func admit(peer: int, raw: Variant) -> Dictionary:
	if not may_shoot(peer) or _time < float(_ready_at.get(peer, 0.0)) or typeof(raw) != TYPE_DICTIONARY:
		return {}
	var d: Dictionary = raw
	if not (d.get("from") is Vector3 and d.get("dir") is Vector3):
		return {}
	for key: String in ["draw", "clock"]:
		if not (typeof(d.get(key)) in [TYPE_INT, TYPE_FLOAT]) or not is_finite(float(d[key])):
			return {}
	var from: Vector3 = d.from
	var dir: Vector3 = d.dir
	if not from.is_finite() or not dir.is_finite() or dir.length() < 0.5 or float(d.draw) < ArrowFlight.MIN_DRAW:
		return {}
	if Vector2(from.x, from.z).length() > REACH or from.y < EYE.x or from.y > EYE.y or absf(float(d.clock) - clock) > CLOCK_SLACK:
		return {}
	return {"from": from, "dir": dir.normalized(), "draw": minf(float(d.draw), 1.0), "clock": float(d.clock),
		"wind": wind.at(float(d.clock)), "peer": peer}


## Was dieser Schuss trifft. block: was die Welt dem Pfeil in den Weg stellt ({"t", "on", …}, siehe
## ArcheryRange.obstacle); ein Ziel dahinter bleibt heil. „dir“ ist die Flugrichtung beim Aufprall.
static func outcome(shot: Dictionary, block: Dictionary, match_salt: int, speed: float) -> Dictionary:
	var hit := TargetWalk.trace(shot, match_salt, speed)
	if not block.is_empty() and (hit.is_empty() or float(block.t) < float(hit.t)):
		hit = block.duplicate()
	elif not hit.is_empty():
		hit.on = &"target"
		hit.dir = ArrowFlight.velocity(shot, float(hit.t)).normalized()
	else:
		hit = {"t": ArrowFlight.MAX_TIME, "on": &"none"}
	hit.shot = shot
	return hit


## Treffer ausrechnen und verbuchen, sobald der Pfeil ankommt.
func shoot(shot: Dictionary, block := {}) -> Dictionary:
	var hit := outcome(shot, block, salt, tempo())
	hit.points = TargetWalk.points(hit.i, hit.ring) if hit.on == &"target" else 0
	hit.id = _next_id
	hit.peer = shot.peer
	hit.counts = playing()
	hit.lands = _time + float(hit.t)
	_next_id += 1
	_ready_at[shot.peer] = _time + RELOAD * 0.7       # etwas Luft für das Netz
	_flying.append(hit)
	if playing():
		arrows -= 1
		state.time_left = maxf(state.time_left, SHOT_TIME)
		if arrows <= 0:
			rest = float(hit.t) + PAUSE
	return hit


func _book(hit: Dictionary) -> void:
	if hit.counts and playing() and state.has(hit.peer):
		state.add_score(hit.peer, hit.points)
		if state.is_turn(hit.peer):
			turn_points += int(hit.points)
	keep(hit)
	landed.emit(hit)


## Pfeil bleibt kleben. Die ältesten fallen ab.
func keep(hit: Dictionary) -> void:
	if hit.on == &"none" or hit.on == &"water":
		return
	stuck.append({"id": hit.id, "on": hit.on, "i": hit.get("i", 0), "to": hit.get("to", 0),
		"at": hit.at, "dir": hit.get("dir", Vector3.FORWARD), "born": _time})
	if stuck.size() > KEEP:
		stuck = stuck.slice(stuck.size() - KEEP)


## Klebende Pfeile für einen Gast, der gerade beitritt. An Mitspielern halten sie nicht ewig.
func still_stuck() -> Array:
	return stuck.filter(func(s: Dictionary) -> bool: return s.on != &"blob" or _time - float(s.born) < ON_BODY)


# --- Netz ---------------------------------------------------------------------------------------

func to_dict() -> Dictionary:
	return {"match": state.to_dict(), "wind": wind.to_dict(), "salt": salt, "clock": clock, "arrows": arrows,
		"rest": rest, "turn_points": turn_points}


func apply_dict(d: Dictionary) -> void:
	if d.get("match") is Dictionary:
		state.apply_dict(d.match)
	if d.get("wind") is Dictionary:
		wind.apply_dict(d.wind)
	salt = int(d.get("salt", salt))
	clock = float(d.get("clock", clock))
	arrows = clampi(int(d.get("arrows", ARROWS)), 0, ARROWS)
	rest = float(d.get("rest", 0.0))
	turn_points = int(d.get("turn_points", 0))
