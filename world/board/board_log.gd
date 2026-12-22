class_name BoardLog
extends RefCounted
## Alles, was auf einem Whiteboard steht, als Protokoll: Strichstücke in der Reihenfolge, in der
## der Host sie angenommen hat. Wischen ist auch nur ein Strich (Werkzeug WIPE), deshalb kommt bei
## allen dasselbe Bild heraus. Punkte liegen in einem Raster von 0,5 mm, (0, 0) ist links oben.
##
## Gepackt je Stück: Kopf (Werkzeug, BEGIN, END), Strichnummer, Anzahl, erster Punkt, danach nur
## noch Abstände (meist ein Byte je Achse) und je Punkt die Strichbreite in 0,1 mm (nicht beim Wischen).

const SIZE := Vector2i(3200, 2000)
const STEP := 0.0005               ## m je Rasterpunkt
const WIPE := 4                    ## Werkzeuge 0–3 sind Farben (BoardToolData.INKS)
const TOOL_MASK := 0x07
const BEGIN := 0x10                ## mit diesem Stück fängt der Strich an
const END := 0x20                  ## danach kommt nichts mehr
const MAX_INK := 64 * 1024         ## ab hier nimmt das Board keine Farbe mehr an …
const MAX_BYTES := 96 * 1024       ## … und ab hier auch kein Wischen (alles wischen geht immer)
const MAX_POINTS := 64             ## je Paket
const WIPE_WIDTH := 260.0          ## Breite des Schwamms in Rasterpunkten (130 mm)

const _CELL := 20                  ## Zellen zum Aufräumen: 10 mm
const _GRID := Vector2i(160, 100)


## Zusammenhängendes Stück eines Strichs
class Piece extends RefCounted:
	var sid := 0
	var tool := 0
	var flags := 0
	var at := PackedVector2Array()     ## ganzzahlige Rasterpunkte
	var wide := PackedByteArray()      ## je Punkt, 0,1 mm; beim Wischen leer
	var broad := 1.0                   ## nur fürs Zeichnen: breiterer Wischer der Animation, steht nicht im Protokoll
	var body := PackedByteArray()      ## Punkte gepackt (leer = noch nicht), wächst mit

	func size() -> int:
		return 1 + BoardLog.length(sid) + BoardLog.length(at.size()) + body.size()

	func begins() -> bool:
		return flags & BoardLog.BEGIN != 0

	func ends() -> bool:
		return flags & BoardLog.END != 0

	func is_wipe() -> bool:
		return tool == BoardLog.WIPE

	func bounds() -> Rect2:
		if at.is_empty():
			return Rect2()
		var lo := at[0]
		var hi := at[0]
		for p in at:
			lo = lo.min(p)
			hi = hi.max(p)
		return Rect2(lo, hi - lo).grow(BoardLog.WIPE_WIDTH * 0.5 if is_wipe() else 8.0)


var pieces: Array[Piece] = []
var bytes := 0                     ## ungefähre Größe gepackt
var next_sid := 1                  ## vergibt nur der Host

var _packed := PackedByteArray()   ## alles am Stück, leer = neu zusammensetzen


# --- Schreiben -----------------------------------------------------------------------------

## Stück anhängen. Geht der Strich ohne fremdes Stück dazwischen weiter, wächst das letzte.
func append(p: Piece) -> void:
	_packed = PackedByteArray()
	next_sid = maxi(next_sid, p.sid + 1)
	var last: Piece = pieces.back() if not pieces.is_empty() else null
	if last and last.sid == p.sid and last.tool == p.tool and not last.ends():
		bytes -= last.size()
		_encode(last.body, p, Vector2i(last.at[-1]) if not last.at.is_empty() else Vector2i.ZERO)
		last.at.append_array(p.at)
		last.wide.append_array(p.wide)
		last.flags |= p.flags
		bytes += last.size()
		return
	var own := Piece.new()
	own.sid = p.sid
	own.tool = p.tool
	own.flags = p.flags
	own.at = p.at.duplicate()
	own.wide = p.wide.duplicate()
	_encode(own.body, own, Vector2i.ZERO)
	pieces.append(own)
	bytes += own.size()


func clear() -> void:
	pieces.clear()
	bytes = 0
	_packed = PackedByteArray()


## Passt noch etwas drauf? Wischen darf länger als Malen, sonst käme man aus einem vollen Board nicht heraus.
func has_room(tool: int) -> bool:
	return bytes < (MAX_BYTES if tool == WIPE else MAX_INK)


## Stücke mit diesen Nummern (aufsteigend) entfernen, siehe spare().
func drop(indices: PackedInt32Array) -> void:
	for k in range(indices.size() - 1, -1, -1):
		var i := indices[k]
		if i >= 0 and i < pieces.size():
			bytes -= pieces[i].size()
			pieces.remove_at(i)
	_packed = PackedByteArray()


# --- Packen --------------------------------------------------------------------------------

func pack() -> PackedByteArray:
	if _packed.is_empty():
		for p in pieces:
			_packed.append_array(pack_piece(p))
	return _packed


static func pack_piece(p: Piece) -> PackedByteArray:
	if p.body.is_empty():
		_encode(p.body, p, Vector2i.ZERO)
	var out := PackedByteArray([p.tool | p.flags])
	_put(out, maxi(p.sid, 0))              # vorläufige Nummern bleiben auf dem eigenen Rechner
	_put(out, p.at.size())
	out.append_array(p.body)
	return out


## Punkte als Abstände anhängen, der erste zählt ab last.
static func _encode(out: PackedByteArray, p: Piece, last: Vector2i) -> void:
	var wipe := p.is_wipe()
	for i in p.at.size():
		var at := Vector2i(p.at[i])
		_put_signed(out, at.x - last.x)
		_put_signed(out, at.y - last.y)
		if not wipe:
			out.append(p.wide[i])
		last = at


## So viele Bytes braucht eine Zahl.
static func length(n: int) -> int:
	var k := 1
	while n > 0x7f:
		n >>= 7
		k += 1
	return k


## Bytes → Stücke. null, wenn irgendetwas daran nicht stimmt (Netz und Spielstand sind fremde Daten).
static func unpack(data: PackedByteArray) -> Variant:
	var out: Array[Piece] = []
	var r := _Reader.new(data)
	while r.at < data.size():
		var head := data[r.at]
		r.at += 1
		var p := Piece.new()
		p.tool = head & TOOL_MASK
		p.flags = head & (BEGIN | END)
		if p.tool > WIPE or head & ~(TOOL_MASK | BEGIN | END):
			return null
		p.sid = r.number()
		var count := r.number()
		if r.bad or count > data.size() - r.at:
			return null
		var at := Vector2i.ZERO
		p.at.resize(count)
		if p.tool != WIPE:
			p.wide.resize(count)
		for i in count:
			at.x += r.signed()
			at.y += r.signed()
			if r.bad or at.x < 0 or at.y < 0 or at.x > SIZE.x or at.y > SIZE.y:
				return null
			p.at[i] = Vector2(at)
			if p.tool != WIPE:
				if r.at >= data.size():
					return null
				p.wide[i] = data[r.at]
				r.at += 1
		out.append(p)
	return out


## Ganzes Protokoll aus gepackten Bytes; false und leer, wenn sie nicht stimmen.
func restore(data: PackedByteArray) -> bool:
	clear()
	next_sid = 1
	var list: Variant = unpack(data)
	if list == null:
		return false
	for p: Piece in list:
		_encode(p.body, p, Vector2i.ZERO)
		bytes += p.size()
		next_sid = maxi(next_sid, p.sid + 1)
		pieces.append(p)
	return true


## Text für Spielstand und Beitritt: gepackt, komprimiert, Base64.
func to_text() -> String:
	var raw := pack()
	return Marshalls.raw_to_base64(raw.compress(FileAccess.COMPRESSION_DEFLATE)) if not raw.is_empty() else ""


func from_text(text: String) -> bool:
	if text == "":
		clear()
		return true
	# Mehr als das Doppelte der Grenze steht in keinem echten Stand
	if text.length() > MAX_BYTES * 2:
		clear()
		return false
	var small := Marshalls.base64_to_raw(text)
	if small.is_empty():
		clear()
		return false
	return restore(small.decompress_dynamic(MAX_BYTES * 2, FileAccess.COMPRESSION_DEFLATE))


## Prüfsumme zum Vergleich zwischen Rechnern.
func checksum() -> int:
	return hash(pack())


# --- Aufräumen -----------------------------------------------------------------------------

## Welche Stücke sieht man nicht mehr? Ein Strich fällt weg, wenn er überall mindestens zweimal
## überwischt wurde; ein Wischer, unter dem keine Farbe mehr liegt, ebenso. Läuft beim Host in
## einem eigenen Thread, die anderen bekommen nur die Nummern.
static func spare(data: PackedByteArray) -> PackedInt32Array:
	var out := PackedInt32Array()
	var list: Variant = unpack(data)
	if list == null or (list as Array).is_empty():
		return out
	var all: Array[Piece] = list
	var cells: Array[PackedInt32Array] = []
	var parts := {}                    # Strichnummer → Stücke
	for i in all.size():
		if not parts.has(all[i].sid):
			parts[all[i].sid] = PackedInt32Array()
		parts[all[i].sid].append(i)
		cells.append(_touched(all[i]))
	# Von hinten: wie oft wird jede Zelle später noch ganz überwischt?
	var wiped := PackedByteArray()
	wiped.resize(_GRID.x * _GRID.y)
	var hidden := PackedByteArray()
	hidden.resize(all.size())
	for i in range(all.size() - 1, -1, -1):
		var gone := i < all.size() - 1
		for c in cells[i]:
			if wiped[c] < 2:
				gone = false
				break
		hidden[i] = int(gone)
		if all[i].is_wipe():
			for c in _covered(all[i]):
				if wiped[c] < 2:
					wiped[c] += 1
	var keep := PackedByteArray()
	keep.resize(all.size())
	for sid: int in parts:
		var mine: PackedInt32Array = parts[sid]
		var gone := all[mine[mine.size() - 1]].ends()
		for i in mine:
			gone = gone and hidden[i] == 1
		for i in mine:
			keep[i] = int(not gone)
	# Von vorn: Wischer ohne Farbe darunter
	var inked := PackedByteArray()
	inked.resize(_GRID.x * _GRID.y)
	var useful := {}
	for i in all.size():
		if keep[i] == 0:
			continue
		for c in cells[i]:
			if all[i].is_wipe():
				if inked[c]:
					useful[all[i].sid] = true
					break
			else:
				inked[c] = 1
	for i in all.size():
		var idle := all[i].is_wipe() and not useful.has(all[i].sid) and _closed(all, parts[all[i].sid])
		if keep[i] == 0 or (idle and i < all.size() - 1):
			out.append(i)
	return out


static func _closed(all: Array[Piece], mine: PackedInt32Array) -> bool:
	return all[mine[mine.size() - 1]].ends()


## Zellen, die ein Stück berührt (Wischer großzügig, Stifte mit ihrer Breite).
static func _touched(p: Piece) -> PackedInt32Array:
	var seen := {}
	var r := WIPE_WIDTH * 0.5 if p.is_wipe() else 8.0
	var step := r if p.is_wipe() else 12.0
	for i in p.at.size():
		var a := p.at[maxi(i - 1, 0)]
		var b := p.at[i]
		var n := maxi(ceili(a.distance_to(b) / step), 1)
		for k in range(1, n + 1):
			var c := a.lerp(b, float(k) / n)
			var lo := (Vector2i(c - Vector2(r, r)) / _CELL).clamp(Vector2i.ZERO, _GRID - Vector2i.ONE)
			var hi := (Vector2i(c + Vector2(r, r)) / _CELL).clamp(Vector2i.ZERO, _GRID - Vector2i.ONE)
			for y in range(lo.y, hi.y + 1):
				for x in range(lo.x, hi.x + 1):
					seen[y * _GRID.x + x] = true
	return PackedInt32Array(seen.keys())


## Zellen, die ein Wischer sicher ganz erwischt.
static func _covered(p: Piece) -> PackedInt32Array:
	var seen := {}
	var r := WIPE_WIDTH * 0.5 - 12.0 - _CELL * 0.71      # Zelle bis zur Ecke, Kurve schneidet etwas ab
	for i in p.at.size():
		var a := p.at[maxi(i - 1, 0)]
		var b := p.at[i]
		var n := maxi(ceili(a.distance_to(b) / 40.0), 1)
		for k in range(1, n + 1):
			var c := a.lerp(b, float(k) / n)
			var lo := (Vector2i(c - Vector2(r, r)) / _CELL).clamp(Vector2i.ZERO, _GRID - Vector2i.ONE)
			var hi := (Vector2i(c + Vector2(r, r)) / _CELL).clamp(Vector2i.ZERO, _GRID - Vector2i.ONE)
			for y in range(lo.y, hi.y + 1):
				for x in range(lo.x, hi.x + 1):
					if Vector2((x + 0.5) * _CELL, (y + 0.5) * _CELL).distance_squared_to(c) <= r * r:
						seen[y * _GRID.x + x] = true
	return PackedInt32Array(seen.keys())


# --- Zahlen mit variabler Länge --------------------------------------------------------------

static func _put(out: PackedByteArray, n: int) -> void:
	while n > 0x7f:
		out.append((n & 0x7f) | 0x80)
		n >>= 7
	out.append(n)


static func _put_signed(out: PackedByteArray, n: int) -> void:
	_put(out, n * 2 if n >= 0 else -n * 2 - 1)


class _Reader:
	var data: PackedByteArray
	var at := 0
	var bad := false

	func _init(d: PackedByteArray) -> void:
		data = d

	func number() -> int:
		var n := 0
		for shift in range(0, 35, 7):
			if at >= data.size():
				bad = true
				return 0
			var b := data[at]
			at += 1
			n |= (b & 0x7f) << shift
			if b < 0x80:
				return n
		bad = true
		return 0

	func signed() -> int:
		var n := number()
		return n >> 1 if n & 1 == 0 else -((n + 1) >> 1)
