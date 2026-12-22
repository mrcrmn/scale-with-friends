class_name BoardScript
extends RefCounted
## Handschrift fürs Whiteboard: eine eigene Druckschrift aus einzelnen Stiftstrichen und die Bilder,
## die bei einem neuen Spiel schon auf den Boards stehen. Ergebnis sind ganz normale Striche im
## Protokoll, man kann sie also wegwischen und übermalen. Der Zufall hat einen festen Startwert.

const BLACK := 0
const BLUE := 1
const RED := 2
const GREEN := 3

## Striche je Zeichen, durch Leerzeichen getrennt; je Punkt x und y als Ziffer 0–9, a–e. Oben ist 0,
## die Grundlinie c (12). „~“ davor macht aus den Punkten eine runde Linie, ein einzelner Punkt tupft.
const GLYPHS := {
	"A": "0c408c 2868", "B": "000c ~005072745606 ~0656787a5c0c", "C": "~72503012061a3c5c7a", "D": "000c ~003062766a3c0c",
	"E": "70000c7c 0656", "F": "70000c 0656", "G": "~72503012061a3c5c7a 7c7747", "H": "000c 707c 0676", "I": "101c",
	"J": "~50584b2c0a", "K": "000c 7007 257c", "L": "000c6c", "M": "0c0047808c", "N": "0c007c70",
	"O": "~4012061a4c7a867240", "P": "000c ~005072745606", "Q": "~4012061a4c7a867240 598d", "R": "000c ~005072745606 367c",
	"S": "~725020032556795c2c0a", "T": "0080 404c", "U": "~00081b4c6b7870", "V": "004c80", "W": "002c548ca0",
	"X": "007c 700c", "Y": "004680 464c", "Z": "00700c7c",
	"0": "~3012061a3c5a665230", "1": "03303c", "2": "~03205073560c 0c7c", "3": "~012050727456 ~3656787a5c2c0a",
	"4": "6c600888", "5": "700005 ~0535577a5c2c0a", "6": "~6130060a3c6b78561608", "7": "00702c",
	"8": "~461411407174461a4c7a46", "9": "~73461411407368 683c",
	".": "1c", ",": "1c0e", "!": "1018 1c", "?": "~022050727447 4749 4c", ":": "14 1b", "-": "0656", "+": "3339 0666",
	"'": "1013", "/": "0e60", "(": "~30060c3e", ")": "~00363c0e", "=": "0555 0959", ">": "03670b", "<": "63070b",
	"$": "~725020032556795c2c0a 404c", "%": "0c70 ~1012 ~6b6c", "#": "202c 505c 0474 0878", "_": "0c7c",
}
const ACCENTS := {"Ä": "A", "Ö": "O", "Ü": "U"}
const UNIT := 12.0                 ## Zeichenhöhe in Glyphen-Einheiten
const SPACING := 3.4               ## Lücke zwischen zwei Zeichen, ebenso
const SPACE := 5.5

var log := BoardLog.new()

var _rng := RandomNumberGenerator.new()


func _init(seed_value := 7) -> void:
	_rng.seed = seed_value


## Bild, das zu Beginn auf einem Board steht. text übersetzt (normalerweise tr).
static func start_picture(id: StringName, text: Callable) -> BoardLog:
	var s := BoardScript.new(hash(String(id)))
	match id:
		&"garage": s._garage(text)
		&"hall": s._hall(text)
		&"bar": s._bar(text)
	return s.log


# --- Schreiben -----------------------------------------------------------------------------

## Text schreiben: at links oben in Rasterpunkten, height Zeichenhöhe. Gibt die Breite zurück.
func write(text: String, at: Vector2, height: float, tool: int, wobble := 1.0) -> float:
	var s := height / UNIT
	var x := at.x
	for c in text.to_upper().replace("ß", "SS"):
		if c == " ":
			x += SPACE * s
			continue
		var key: String = ACCENTS.get(c, c)
		var strokes := glyph(key)
		var wide := 0.0
		for line in strokes:
			for p in line:
				wide = maxf(wide, p.x)
		var xf := Transform2D(_rng.randf_range(-0.035, 0.035) * wobble, Vector2.ONE * s * _rng.randf_range(0.96, 1.04), 0.0,
			Vector2(x, at.y + _rng.randf_range(-0.35, 0.35) * s * wobble))
		for line in strokes:
			stroke(xf * line, tool)
		if ACCENTS.has(c):
			for d: float in [0.3, 0.7]:
				stroke(PackedVector2Array([xf * Vector2(wide * d, -2.4)]), tool)
		x += (wide + SPACING) * s
	return x - at.x - SPACING * s


## Breite, die write() ungefähr braucht.
static func width(text: String, height: float) -> float:
	var x := 0.0
	for c in text.to_upper().replace("ß", "SS"):
		if c == " ":
			x += SPACE
			continue
		var wide := 0.0
		for line in glyph(ACCENTS.get(c, c)):
			for p in line:
				wide = maxf(wide, p.x)
		x += wide + SPACING
	return maxf(x - SPACING, 0.0) * height / UNIT


## Text so groß wie gewünscht, aber höchstens so breit wie erlaubt. Gibt die Breite zurück.
func fit(text: String, at: Vector2, height: float, room: float, tool: int) -> float:
	var h := height * minf(1.0, room / maxf(width(text, height), 1.0))
	return write(text, at + Vector2(0, (height - h) * 0.5), h, tool)


## Striche eines Zeichens in Glyphen-Einheiten; Unbekanntes wird zum Fragezeichen.
static func glyph(c: String) -> Array[PackedVector2Array]:
	var out: Array[PackedVector2Array] = []
	for part: String in String(GLYPHS.get(c, GLYPHS["?"])).split(" "):
		var line := PackedVector2Array()
		for i in range(1 if part.begins_with("~") else 0, part.length() - 1, 2):
			line.append(Vector2(part.substr(i, 1).hex_to_int(), part.substr(i + 1, 1).hex_to_int()))
		out.append(curve(line, 3) if part.begins_with("~") else line)
	return out


# --- Zeichnen ------------------------------------------------------------------------------

## Linienzug mit dem Stift nachfahren: an Ecken dicht, auf geraden Stücken nur ein paar Punkte.
func stroke(line: PackedVector2Array, tool: int, wide := 5.4) -> void:
	var p := BoardLog.Piece.new()
	p.sid = log.next_sid
	p.tool = tool
	p.flags = BoardLog.BEGIN | BoardLog.END
	_put(p, line[0], wide)
	for i in range(1, line.size()):
		var a := line[i - 1]
		var b := line[i]
		var l := a.distance_to(b)
		if l > 30.0:
			_put(p, a.lerp(b, 6.0 / l), wide)
			for k in range(1, floori(l / 70.0) + 1):
				_put(p, a.lerp(b, k / (floorf(l / 70.0) + 1.0)) + _shake(0.8), wide - 0.5)
			_put(p, a.lerp(b, 1.0 - 6.0 / l), wide)
		_put(p, b, wide)
	log.append(p)


func arrow(from: Vector2, to: Vector2, tool: int, head := 60.0) -> void:
	var dir := (to - from).normalized()
	stroke(PackedVector2Array([from, to]), tool)
	stroke(PackedVector2Array([to - dir.rotated(0.55) * head, to, to - dir.rotated(-0.55) * head]), tool)


func box(at: Vector2, side: float, tool: int) -> void:
	stroke(PackedVector2Array([at + _shake(4), at + Vector2(side, 0) + _shake(4), at + Vector2(side, side) + _shake(4),
		at + Vector2(0, side) + _shake(4), at + Vector2(0, -5)]), tool)


func tick(at: Vector2, side: float, tool: int) -> void:
	stroke(PackedVector2Array([at + Vector2(0.1, 0.45) * side, at + Vector2(0.4, 0.85) * side, at + Vector2(1.25, -0.35) * side]), tool, 6.0)


## Schraffur wie beim schnellen Ausmalen.
func hatch(rect: Rect2, tool: int, gap := 14.0) -> void:
	var line := PackedVector2Array()
	var n := maxi(roundi(rect.size.y / gap), 2)
	for i in n + 1:
		var y := rect.end.y - rect.size.y * i / n
		var ends := [rect.position.x, rect.end.x]
		line.append(Vector2(ends[i % 2], y) + _shake(3))
		line.append(Vector2(ends[(i + 1) % 2], y - gap * 0.3) + _shake(3))
	stroke(line, tool, 5.8)


func circle(at: Vector2, r: float, tool: int, squash := 1.0) -> void:
	var line := PackedVector2Array()
	for k in 14:
		line.append(at + Vector2.from_angle(-PI * 0.6 + TAU * k / 12.0) * Vector2(r, r * squash) * (1.0 + 0.006 * k))
	stroke(curve(line, 3), tool)


## Glatte Linie durch die Punkte (Catmull-Rom).
static func curve(p: PackedVector2Array, steps: int) -> PackedVector2Array:
	var out := PackedVector2Array([p[0]])
	for i in p.size() - 1:
		for k in range(1, steps + 1):
			out.append(p[i].cubic_interpolate(p[i + 1], p[maxi(i - 1, 0)], p[mini(i + 2, p.size() - 1)], float(k) / steps))
	return out


func _put(p: BoardLog.Piece, at: Vector2, wide: float) -> void:
	p.at.append(at.round().clamp(Vector2.ZERO, Vector2(BoardLog.SIZE)))
	p.wide.append(roundi((wide + _rng.randf_range(-0.25, 0.25)) * 10.0))


func _shake(by: float) -> Vector2:
	return Vector2(_rng.randf_range(-by, by), _rng.randf_range(-by, by))


# --- Startbilder ---------------------------------------------------------------------------

## Garage: links die Liste, rechts die Kurve, die nur eine Richtung kennt.
func _garage(text: Callable) -> void:
	var title: String = text.call("TODO")
	var w := fit(title, Vector2(190, 170), 190, 1100, BLUE)
	stroke(curve(PackedVector2Array([Vector2(180, 412), Vector2(180 + w * 0.5, 398), Vector2(200 + w, 408)]), 4), BLUE)
	stroke(curve(PackedVector2Array([Vector2(230, 436), Vector2(200 + w * 0.6, 424), Vector2(150 + w, 432)]), 4), BLUE)
	var y := 560.0
	for line: String in ["Get a server", "Rack it", "Add GPUs", "Build AGI"]:
		box(Vector2(190, y), 105, BLUE)
		fit(text.call(line), Vector2(370, y - 5), 118, 1130, BLUE)
		y += 250.0
	# „Build AGI“ ist das große Ziel: rot eingekreist
	circle(Vector2(740, y - 250 + 54), 660, RED, 0.21)
	fit(text.call("(by Friday)"), Vector2(560, y - 40), 78, 700, RED)
	_curve_chart(Vector2(1800, 300), Vector2(1080, 1150), text.call("Compute"), text.call("Time"))
	fit(text.call("Us, soon"), Vector2(1950, 420), 100, 560, RED)
	arrow(Vector2(2380, 545), Vector2(2600, 640), RED, 50)


## Halle: der Plan in drei Schritten und was gerade ansteht.
func _hall(text: Callable) -> void:
	var title: String = text.call("The plan")
	var w := fit(title, Vector2(170, 130), 150, 1200, BLACK)
	stroke(PackedVector2Array([Vector2(160, 325), Vector2(190 + w, 312)]), BLACK)
	var x := 170.0
	var steps: Array[String] = ["1. Rent hall", "2. ???", "3. AGI"]
	var room: Array[float] = [1000.0, 520.0, 460.0]
	var ink: Array[int] = [BLUE, RED, GREEN]
	for i in 3:
		var used := fit(text.call(steps[i]), Vector2(x, 470), 140, room[i], ink[i])
		if i < 2:
			arrow(Vector2(x + used + 60, 545), Vector2(x + used + 210, 540), BLACK, 50)
			x += used + (270.0 if i == 0 else 380.0)
		else:
			circle(Vector2(x + used * 0.5, 540), used * 0.5 + 120.0, GREEN, 0.45)
	var y := 900.0
	for i in 3:
		box(Vector2(190, y), 105, BLUE)
		fit(text.call(["Ship it", "Test it", "Sleep"][i]), Vector2(370, y - 5), 118, 900, BLUE)
		if i == 0:
			tick(Vector2(190, y), 105, GREEN)
		y += 250.0
	stroke(PackedVector2Array([Vector2(350, y - 190), Vector2(1010, y - 205)]), RED)
	_curve_chart(Vector2(1800, 850), Vector2(1080, 850), text.call("Burn rate"), text.call("Time"))


## Bar: das Kanban der Stammgäste, wie immer staut es sich in der Mitte.
func _bar(text: Callable) -> void:
	var heads: Array[String] = ["To drink", "Drinking", "Drunk"]
	var cards: Array = [["Water", "One more"], ["Beer 1", "Beer 2", "Beer 3", "Beer 4"], ["The budget"]]
	var ink: Array[int] = [BLUE, RED, GREEN]
	for i in 3:
		var x := 190.0 + 960.0 * i
		fit(text.call(heads[i]), Vector2(x, 170), 150, 800, BLACK)
		if i > 0:
			stroke(PackedVector2Array([Vector2(x - 90, 150), Vector2(x - 84, 1000), Vector2(x - 94, 1840)]), BLACK)
		var y := 520.0
		for card: String in cards[i]:
			stroke(PackedVector2Array([Vector2(x, y) + _shake(6), Vector2(x + 720, y) + _shake(6), Vector2(x + 720, y + 230) + _shake(6),
				Vector2(x, y + 230) + _shake(6), Vector2(x, y - 6)]), ink[i])
			fit(text.call(card), Vector2(x + 60, y + 60), 110, 600, ink[i])
			y += 310.0
	stroke(PackedVector2Array([Vector2(150, 390), Vector2(1500, 376), Vector2(3040, 392)]), BLACK)
	arrow(Vector2(930, 1500), Vector2(1080, 1360), RED, 50)
	fit(text.call("Blocker: legs"), Vector2(190, 1540), 110, 720, RED)


## Achsen, vier Balken und eine Kurve steil nach oben; at links oben, size des ganzen Bilds.
func _curve_chart(at: Vector2, size: Vector2, up: String, right: String) -> void:
	var zero := at + Vector2(0, size.y)
	stroke(PackedVector2Array([at + Vector2(-32, 52), at, at + Vector2(32, 52)]), BLACK)
	stroke(PackedVector2Array([at, zero, zero + Vector2(size.x, -6)]), BLACK)
	stroke(PackedVector2Array([zero + Vector2(size.x - 52, -38), zero + Vector2(size.x, -6), zero + Vector2(size.x - 52, 28)]), BLACK)
	for i in 4:
		var h := size.y * (0.05 + 0.045 * i * i)
		var bar := Rect2(zero + Vector2(size.x * (0.1 + 0.2 * i), -h - 12), Vector2(size.x * 0.11, h))
		stroke(PackedVector2Array([Vector2(bar.position.x, bar.end.y), bar.position, Vector2(bar.end.x, bar.position.y), bar.end]), BLUE)
		hatch(bar.grow(-14), BLUE, 20.0)
	var rise := PackedVector2Array()
	for k in 9:
		var t := k / 8.0
		rise.append(zero + Vector2(size.x * (0.05 + 0.86 * t), -size.y * (0.07 + 0.87 * pow(t, 3.2))))
	stroke(curve(rise, 3), RED, 6.2)
	var tip := rise[8]
	var dir := (rise[8] - rise[7]).normalized()
	stroke(PackedVector2Array([tip - dir.rotated(0.5) * 85, tip, tip - dir.rotated(-0.5) * 85]), RED, 6.2)
	fit(up, at + Vector2(-60, -115), 74, 520, BLACK)
	fit(right, zero + Vector2(size.x - 330, 55), 74, 420, BLACK)
