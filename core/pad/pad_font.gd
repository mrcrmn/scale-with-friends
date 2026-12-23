class_name PadFont
extends RefCounted
## Schrift aus den Icons der Pad-Tasten, damit sie mitten in jedem Text stehen können: Labels, Knöpfe
## und draw_string brauchen dafür nichts Besonderes. Jedes Icon liegt als farbige SVG-Glyphe auf einem
## Zeichen des privaten Bereichs. Gebaut wird sie beim ersten Gebrauch aus den SVG-Dateien selbst
## (OpenType mit der Tabelle „SVG “), deshalb gibt es nichts, was veralten könnte.

const FIRST := 0xE100            ## erstes Zeichen im privaten Bereich
const ON_DARK := 0x100           ## so viel weiter liegt dasselbe Icon mit hellem Rand (KeyText.on_dark)
const RIM := 3.4                 ## Strichbreite des hellen Rands unter dem Umriss
const EM := 1000
const BOX := 24.0                ## Kantenlänge der SVG-Zeichnungen
const TALL := 1420               ## Höhe eines Icons (EM = Schriftgröße)
const MIDDLE := 350              ## Mitte über der Grundlinie: halbe Höhe der Großbuchstaben
const GAP := 40                  ## Luft links und rechts
const ASCENT := 900              ## wie hoch sie die Zeile macht: nicht höher als die Schriften daneben
const DESCENT := 200


## sources[i] steht danach auf dem Zeichen FIRST + i, mit hellem Rand auf FIRST + ON_DARK + i.
static func build(sources: Array[String]) -> FontFile:
	var f := FontFile.new()
	var all := sources.duplicate()
	for source in sources:
		all.append(rimmed(source))
	f.data = bytes(all, sources.size())
	return f


## Dasselbe Icon mit einem hellen Rand um die Taste, für dunklen Grund. Die Taste ist in jeder
## Zeichnung das erste Element; ihr Umriss kommt noch einmal breiter und hell darunter.
static func rimmed(source: String) -> String:
	var at := source.find(">", source.find("<g ")) + 1
	var face := source.substr(at, source.find("/>", at) + 2 - at)
	var under := face.trim_suffix("/>") + " stroke=\"#fffaf2\" stroke-width=\"%s\"/>" % RIM
	return source.insert(at, under)


## count = Zeichen je Gruppe; die zweite beginnt bei FIRST + ON_DARK.
static func bytes(sources: Array[String], count: int) -> PackedByteArray:
	var n := sources.size() + 1   # Glyphe 0 = fehlt
	var wide := TALL + 2 * GAP
	var head := _pack([[4, 0x00010000], [4, 0x00010000], [4, 0], [4, 0x5F0F3CF5], [2, 3], [2, EM], [4, 0], [4, 0], [4, 0], [4, 0],
		[2, 0], [2, -DESCENT], [2, wide], [2, ASCENT], [2, 0], [2, 8], [2, 2], [2, 1], [2, 0]])
	var hhea := _pack([[4, 0x00010000], [2, ASCENT], [2, -DESCENT], [2, 0], [2, wide], [2, 0], [2, 0], [2, wide], [2, 1], [2, 0], [2, 0],
		[2, 0], [2, 0], [2, 0], [2, 0], [2, 0], [2, 1]])
	var maxp := _pack([[4, 0x00010000], [2, n], [2, 0], [2, 0], [2, 0], [2, 0], [2, 2], [2, 0], [2, 0], [2, 0], [2, 0], [2, 0], [2, 0], [2, 0], [2, 0]])
	var hmtx := _pack([[2, wide], [2, 0]])
	for i in n - 1:
		hmtx.append_array(_pack([[2, 0]]))
	# Zeichentabelle im Format 12, zwei Gruppen: FIRST… → Glyphe 1…, FIRST + ON_DARK… → Glyphe count + 1…
	var dark := FIRST + ON_DARK
	var cmap := _pack([[2, 0], [2, 1], [2, 3], [2, 10], [4, 12], [2, 12], [2, 0], [4, 40], [4, 0], [4, 2],
		[4, FIRST], [4, FIRST + count - 1], [4, 1], [4, dark], [4, dark + count - 1], [4, count + 1]])
	var loca := PackedByteArray()
	loca.resize((n + 1) * 4)
	# Tabelle „SVG “: Kopf, Verzeichnis, dann ein Dokument je Glyphe
	var svg := _pack([[2, 0], [4, 10], [4, 0], [2, n - 1]])
	var docs := PackedByteArray()
	for i in n - 1:
		var doc := _document(sources[i], i + 1).to_utf8_buffer()
		svg.append_array(_pack([[2, i + 1], [2, i + 1], [4, 2 + (n - 1) * 12 + docs.size()], [4, doc.size()]]))
		docs.append_array(doc)
	svg.append_array(docs)
	return _file({"SVG ": svg, "cmap": cmap, "glyf": PackedByteArray([0, 0, 0, 0]), "head": head, "hhea": hhea, "hmtx": hmtx, "loca": loca, "maxp": maxp})


## Zeichnung einer Glyphe: y zeigt nach unten, die Grundlinie liegt bei 0.
static func _document(source: String, glyph: int) -> String:
	var from := source.find(">", source.find("<svg")) + 1
	var body := source.substr(from, source.rfind("</svg>") - from)
	return "<svg xmlns=\"http://www.w3.org/2000/svg\"><g id=\"glyph%d\" transform=\"translate(%d %d) scale(%.4f)\">%s</g></svg>" \
		% [glyph, GAP, -MIDDLE - TALL / 2, TALL / BOX, body]


static func _file(tables: Dictionary) -> PackedByteArray:
	var n := tables.size()
	var power := 1
	var log2 := 0
	while power * 2 <= n:
		power *= 2
		log2 += 1
	var out := _pack([[4, 0x00010000], [2, n], [2, power * 16], [2, log2], [2, (n - power) * 16]])
	var at := 12 + n * 16
	var body := PackedByteArray()
	for tag: String in tables:
		var t: PackedByteArray = tables[tag]
		out.append_array(tag.to_ascii_buffer())
		out.append_array(_pack([[4, 0], [4, at + body.size()], [4, t.size()]]))
		body.append_array(t)
		while body.size() % 4 != 0:
			body.append(0)
	out.append_array(body)
	return out


## Zahlen hintereinander, höchstes Byte zuerst: [[Bytes, Wert], …]
static func _pack(items: Array) -> PackedByteArray:
	var out := PackedByteArray()
	for it: Array in items:
		for i in int(it[0]):
			out.append((int(it[1]) >> (8 * (int(it[0]) - 1 - i))) & 0xFF)
	return out
