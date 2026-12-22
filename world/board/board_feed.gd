class_name BoardFeed
extends RefCounted
## Was ein Rechner über ein Board weiß: das bestätigte Protokoll und die eigenen Stücke, die noch auf
## die Antwort des Hosts warten. Eigenes erscheint sofort, Fremdes in der Reihenfolge des Hosts.
## Kommt Fremdes dazwischen, das sich mit Unbestätigtem überlappt, stimmt das Bild kurz nicht:
## stale, dann wird es aus dem Protokoll neu gezeichnet.

var log := BoardLog.new()
var stale := false

## Vorläufige Nummer → Nummer des Hosts für den eigenen, noch offenen Strich (Neuzeichnen knüpft daran an)
var known := {}

## Was der eigene Stift gerade malt und noch nicht unterwegs ist: schon zu sehen, wird alle paar Bilder
## gebündelt verschickt
var sketch: BoardLog.Piece

var _pending: Array[BoardLog.Piece] = []
var _numbers := PackedInt32Array()     ## laufende Nummer je wartendem Stück
var _local := 0                        ## eigene Striche tragen bis zur Bestätigung negative Nummern
var _next := 0


func waiting() -> int:
	return _pending.size()


## Alles Eigene, was noch nicht im Protokoll steht (als Kopie, falls gerade weitergemalt wird).
func pending() -> Array[BoardLog.Piece]:
	var out: Array[BoardLog.Piece] = _pending.duplicate()
	if sketch:
		out.append(_copy(sketch))
	return out


## Neue Punkte des eigenen Stifts vormerken; q bekommt die vorläufige Nummer zum Zeichnen.
func draft(q: BoardLog.Piece) -> void:
	if q.begins():
		_local -= 1
	q.sid = _local
	if sketch == null:
		sketch = _copy(q)
		return
	sketch.flags |= q.flags
	sketch.at.append_array(q.at)
	sketch.wide.append_array(q.wide)


## Vorgemerktes auf den Weg bringen: gibt seine laufende Nummer zurück.
func post() -> int:
	_next += 1
	_pending.append(sketch)
	_numbers.append(_next)
	sketch = null
	return _next


## Eigenes Stück vormerken und gleich abschicken. p.sid ist danach die vorläufige Nummer.
func predict(p: BoardLog.Piece) -> int:
	draft(p)
	return post()


## Bestätigte Stücke in der Reihenfolge des Hosts. number > 0: Antwort auf ein eigenes Stück.
## Gibt zurück, was davon noch gezeichnet werden muss.
func accept(pieces: Array[BoardLog.Piece], number := 0) -> Array[BoardLog.Piece]:
	var draw: Array[BoardLog.Piece] = []
	var mine := _take_pending(number)
	for p in pieces:
		log.append(p)
		if mine:
			if p.ends():
				known.erase(mine.sid)
			elif p.begins():
				known[mine.sid] = p.sid
			continue
		draw.append(p)
		if not stale:
			stale = _disturbs(p)
	return draw


## Der Host hat ein eigenes Stück abgelehnt: Es war zu sehen, gehört aber nicht aufs Board.
func refuse(number: int) -> void:
	if _take_pending(number):
		stale = true


## Ganz gewischt: Auch was noch unterwegs ist, kommt erst danach wieder dazu.
func clear() -> void:
	log.clear()
	known.clear()
	sketch = null
	stale = false


func _take_pending(number: int) -> BoardLog.Piece:
	var i := _numbers.find(number) if number > 0 else -1
	if i < 0:
		return null
	_numbers.remove_at(i)
	return _pending.pop_at(i)


## Hätte dieses fremde Stück unter eines der eigenen gehört?
func _disturbs(p: BoardLog.Piece) -> bool:
	if (_pending.is_empty() and sketch == null) or p.at.is_empty():
		return false
	var area := p.bounds()
	for own in pending():
		if (own.tool != p.tool) and not own.at.is_empty() and own.bounds().intersects(area):
			return true
	return false


static func _copy(p: BoardLog.Piece) -> BoardLog.Piece:
	var c := BoardLog.Piece.new()
	c.sid = p.sid
	c.tool = p.tool
	c.flags = p.flags
	c.at = p.at.duplicate()
	c.wide = p.wide.duplicate()
	return c
