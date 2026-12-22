class_name BoardGate
extends RefCounted
## Der Host prüft, was ein Spieler auf ein Board malen will: Stimmen Menge, Farbe und Reichweite, und
## gehört das Stück zu einem Strich, der wirklich angefangen hat? Vergibt auch die Strichnummern.

enum Verdict { OK, REFUSED, FULL }

const RATE := 260.0                ## Punkte je Sekunde und Spieler; ein Mensch schafft gut hundert
const BURST := 520.0
const REACH := 3.4                 ## m vom Auge des Blobs bis zum gemalten Punkt (Blob.REACH + Netzverzug)

var _tokens := {}                  ## Peer → übrige Punkte
var _open := {}                    ## Peer → {"board", "sid", "tool"}


func tick(delta: float) -> void:
	for peer: int in _tokens:
		_tokens[peer] = minf(_tokens[peer] + RATE * delta, BURST)


## Stück prüfen und mit seiner Strichnummer versehen. held: Werkzeug, das der Spieler laut Host hat
## (−1 = keins); eye: seine Augen in Metern im System des Boards (x rechts, y unten, z davor).
func admit(peer: int, board: int, log: BoardLog, p: BoardLog.Piece, held: Array, eye: Vector3) -> Verdict:
	if p.at.size() > BoardLog.MAX_POINTS or (p.at.is_empty() and not p.ends()):
		return Verdict.REFUSED
	if not (p.tool in held) or eye.z < 0.0:
		return Verdict.REFUSED
	for at in p.at:
		if eye.distance_to(Vector3(at.x * BoardLog.STEP, at.y * BoardLog.STEP, 0.0)) > REACH:
			return Verdict.REFUSED
	var left: float = _tokens.get(peer, BURST)
	if left < p.at.size():
		return Verdict.REFUSED
	if not p.begins():
		var o: Dictionary = _open.get(peer, {})
		if o.is_empty() or o.board != board or o.tool != p.tool:
			return Verdict.REFUSED
	if not log.has_room(p.tool):
		return Verdict.FULL
	_tokens[peer] = left - p.at.size()
	if p.begins():
		p.sid = log.next_sid
		log.next_sid += 1
		_open[peer] = {"board": board, "sid": p.sid, "tool": p.tool}
	else:
		p.sid = _open[peer].sid
	if p.ends():
		_open.erase(peer)
	return Verdict.OK


## Offener Strich eines Spielers, der nicht mehr weitergeht (neuer Strich, Abgang, Ablehnung):
## [Board, Endstück] oder leer.
func close(peer: int) -> Array:
	var o: Dictionary = _open.get(peer, {})
	_open.erase(peer)
	if o.is_empty():
		return []
	var p := BoardLog.Piece.new()
	p.sid = o.sid
	p.tool = o.tool
	p.flags = BoardLog.END
	return [o.board, p]


func forget(peer: int) -> void:
	_tokens.erase(peer)
	_open.erase(peer)


## Board wurde ganz gewischt: angefangene Striche darauf gibt es nicht mehr.
func board_cleared(board: int) -> void:
	for peer: int in _open.keys():
		if _open[peer].board == board:
			_open.erase(peer)
