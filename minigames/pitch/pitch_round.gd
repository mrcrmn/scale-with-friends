class_name PitchRound
extends RefCounted
## Regeln von Pitch & Guess ohne Nodes: Einer malt 75 Sekunden lang einen Begriff, die anderen wählen
## aus sechs. Wer mitspielt und an der Reihe ist, führt MatchState; hier stehen Begriff, Antworten,
## Punkte und der Ablauf je Zug. Den ganzen Zustand kennt nur der Host. Was ein Spieler wissen darf,
## stellt view() zusammen: Der Begriff steht vor der Auflösung nur beim Zeichner.

signal stage_changed(stage: Stage)      ## für das Whiteboard: leeren, freigeben, sperren
signal changed                          ## alles andere, was die Mitspieler sehen sollen

enum Stage { LOBBY, READY, DRAW, REVEAL, OVER }
enum Answer { IGNORED, WRONG, OUT, RIGHT }

const DRAW_S := 75.0
const READY_S := 5.0                    ## Begriff lesen, Stift nehmen
const REVEAL_S := 7.0
const OVER_S := 25.0                    ## so lange steht das Ergebnis, dann kommt das alte Bild zurück
const TRIES := 2                        ## der zweite Versuch zählt halb
const BEST := 100                       ## Punkte für eine Antwort sofort …
const LEAST := 40                       ## … und in der letzten Sekunde

var game := MatchState.new(2, 4, DRAW_S)
var deck: PitchDeck
var rng := RandomNumberGenerator.new()
var stage := Stage.LOBBY
var rounds := 0                         ## so oft malt jeder
var turns := 0                          ## gespielte Züge dieser Partie
var turn_no := 0                        ## zählt jeden Zug; eine Antwort von gestern gilt nicht
var drawer := 0
var word := ""
var options := PackedStringArray()
var solved := {}                        ## Peer → Punkte, in der Reihenfolge der Antworten
var wrong := {}                         ## Peer → PackedInt32Array der falschen Antworten
var gains := {}                         ## Peer → Punkte aus diesem Zug (ab der Auflösung)
var used := {}                          ## Begriffe, die schon gesucht waren, auch über die Revanche hinaus
var known := {}                         ## Peer → Begriffe, die er zeichnen kann (nur der Bot)

var _clock := 0.0                       ## Restzeit außerhalb des Malens
var _late: Array[int] = []              ## mitten im Zug dazugekommen
var _moved_on := false                  ## Zeichner ist gegangen: MatchState steht schon beim Nächsten


func _init(words: PitchDeck = null, seed_value := -1) -> void:
	deck = words if words else PitchDeck.standard()
	if seed_value >= 0:
		rng.seed = seed_value
	else:
		rng.randomize()


## Läuft gerade eine Partie?
func live() -> bool:
	return stage == Stage.READY or stage == Stage.DRAW or stage == Stage.REVEAL


func empty() -> bool:
	return game.players.is_empty()


func can_draw(peer: int) -> bool:
	return stage == Stage.DRAW and peer == drawer


func time_left() -> float:
	return game.time_left if stage == Stage.DRAW else _clock


# --- Mitmachen ----------------------------------------------------------------------------------

## Mitmachen geht jederzeit. Mitten in der Partie kommt man hinten in die Reihe, darf gleich mitraten
## und fängt mit den Punkten des Letzten an, sonst hätte man keine Chance mehr.
func join(peer: int) -> bool:
	if game.has(peer) or game.players.size() >= game.max_players:
		return false
	if not live():
		game.join(peer)
		changed.emit()
		return true
	var lowest := game.score(game.players[0])
	for p in game.players:
		lowest = mini(lowest, game.score(p))
	game.players.append(peer)
	game.scores[peer] = lowest
	if stage == Stage.DRAW:
		_late.append(peer)
	changed.emit()
	return true


func start() -> bool:
	if live() or not game.start():
		return false
	# Zu zweit kommt jeder dreimal dran, sonst wäre nach vier Zügen Schluss
	turns = 0
	rounds = 3 if game.players.size() == 2 else 2
	_begin_turn()
	return true


## Aussteigen oder Verbindung weg. Geht der Zeichner, wird aufgelöst und der Nächste ist dran.
func leave(peer: int) -> void:
	if not game.has(peer):
		return
	var drew := live() and peer == drawer and not _moved_on
	game.leave(peer)
	solved.erase(peer)
	wrong.erase(peer)
	gains.erase(peer)
	_late.erase(peer)
	if empty():
		_set_stage(Stage.LOBBY, 0.0)
	elif live() and game.phase == MatchState.Phase.OVER:
		_set_stage(Stage.OVER, OVER_S)
	elif drew:
		_moved_on = true
		if stage == Stage.READY:
			_next()
		elif stage == Stage.DRAW:
			_reveal()
	elif stage == Stage.DRAW and _all_done():
		_reveal()
	changed.emit()


# --- Raten --------------------------------------------------------------------------------------

func guessers() -> Array[int]:
	return game.players.filter(func(p: int) -> bool: return p != drawer)


func is_out(peer: int) -> bool:
	return wrong.has(peer) and (wrong[peer] as PackedInt32Array).size() >= TRIES


## Darf dieser Spieler jetzt eine Antwort geben?
func may_guess(peer: int) -> bool:
	return stage == Stage.DRAW and game.has(peer) and peer != drawer and not solved.has(peer) and not is_out(peer)


## Antwort Nummer option im Zug turn.
func guess(peer: int, turn: int, option: int) -> Answer:
	if turn != turn_no or option < 0 or option >= options.size() or not may_guess(peer):
		return Answer.IGNORED
	var missed: PackedInt32Array = wrong.get(peer, PackedInt32Array())
	if missed.has(option):
		return Answer.IGNORED
	var out := Answer.RIGHT
	if options[option] == word:
		solved[peer] = points(game.time_left / DRAW_S, missed.size())
	else:
		missed.append(option)
		wrong[peer] = missed
		out = Answer.OUT if is_out(peer) else Answer.WRONG
	if _all_done():
		_reveal()
	changed.emit()
	return out


## Punkte für die richtige Antwort: share = Anteil der Zeit, der noch übrig ist, missed = Fehlversuche.
static func points(share: float, missed := 0) -> int:
	var p := lerpf(LEAST, BEST, clampf(share, 0.0, 1.0)) * pow(0.5, missed)
	return roundi(p / 5.0) * 5


## Urteil der Investoren über die beste Punktzahl: 0 (zurück in die Garage) bis 3 (Einhorn). Zu zweit,
## wo beide immer gleich viele Punkte haben, ist das der eigentliche Gegner.
static func verdict(best: int, played: int) -> int:
	var share := best / float(BEST * maxi(played, 1))
	return 3 if share >= 0.75 else 2 if share >= 0.55 else 1 if share >= 0.3 else 0


func _all_done() -> bool:
	return guessers().all(func(p: int) -> bool: return solved.has(p) or is_out(p))


# --- Ablauf -------------------------------------------------------------------------------------

func step(dt: float) -> void:
	if stage == Stage.LOBBY:
		return
	if stage == Stage.DRAW:
		if game.step(dt):
			_reveal()
			changed.emit()
		return
	_clock -= dt
	if _clock > 0.0:
		return
	match stage:
		Stage.READY:
			game.time_left = DRAW_S
			_set_stage(Stage.DRAW, 0.0)
		Stage.REVEAL:
			_next()
		Stage.OVER:
			close()
	changed.emit()


## Tisch auflösen, alle gehen wieder ihrer Wege.
func close() -> void:
	game.reset()
	drawer = 0
	_set_stage(Stage.LOBBY, 0.0)
	changed.emit()


func _begin_turn() -> void:
	turns += 1
	turn_no += 1
	drawer = game.current()
	word = deck.draw_word(rng, used, known.get(drawer, PackedStringArray()))
	options = deck.options_for(rng, word, used)
	solved.clear()
	wrong.clear()
	gains.clear()
	_late.clear()
	_moved_on = false
	_set_stage(Stage.READY, READY_S)
	changed.emit()


## Auflösen und Punkte gutschreiben. Der Zeichner bekommt den Schnitt der Ratenden: Malen und Raten
## sind so gleich viel wert, egal wie viele mitspielen. Bekäme er weniger, lohnte es sich zu zweit,
## absichtlich schlecht zu malen. Zu zweit gewinnt oder verliert man deshalb gemeinsam (verdict).
func _reveal() -> void:
	var sum := 0
	var count := 0
	for p in guessers():
		if solved.has(p):
			gains[p] = solved[p]
			game.add_score(p, solved[p])
			sum += solved[p]
		if solved.has(p) or not _late.has(p):
			count += 1
	if game.has(drawer) and count > 0:
		gains[drawer] = roundi(sum / 5.0 / count) * 5
		game.add_score(drawer, gains[drawer])
	_set_stage(Stage.REVEAL, REVEAL_S)


func _next() -> void:
	if not _moved_on:
		game.next_turn()
	if game.round_no > rounds:
		game.finish(game.leaders())
		_set_stage(Stage.OVER, OVER_S)
	else:
		_begin_turn()


func _set_stage(to: Stage, seconds: float) -> void:
	stage = to
	_clock = seconds
	stage_changed.emit(to)


# --- Netz ---------------------------------------------------------------------------------------

## Was dieser Spieler sehen darf. Mitspieler und Zuschauer erfahren vor der Auflösung nur die sechs
## Antworten; ihr eigener Fehlversuch steht nur bei ihnen, sonst hülfe er den anderen.
func view(peer: int) -> Dictionary:
	var d := {"stage": stage, "players": game.players.duplicate(), "scores": game.scores.duplicate(),
		"round": game.round_no, "rounds": rounds, "turn": turn_no, "time": time_left(), "drawer": drawer}
	if stage == Stage.READY or stage == Stage.DRAW:
		if peer == drawer:
			d.word = word
	if stage == Stage.DRAW or stage == Stage.REVEAL:
		d.options = options.duplicate()
		d.solved = solved.keys()
		d.out = game.players.filter(is_out)
		if wrong.has(peer):
			d.wrong = (wrong[peer] as PackedInt32Array).duplicate()
	if stage == Stage.REVEAL:
		d.word = word
		d.gains = gains.duplicate()
	if stage == Stage.OVER:
		d.winners = game.winners.duplicate()
		d.turns = turns
	return d
