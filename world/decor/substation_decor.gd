class_name SubstationDecor
extends DecorSet
## Umspannwerk: Stabgitterzaun mit Stacheldraht und offenem Tor, Warntafeln, Leitungen vom Portal zu den
## Transformatoren und die Pausenecke des Wartungstrupps. Die großen Teile (Transformatoren, Portale,
## Schalthaus) und die Kollision des Zauns stellt world/scenery.gd auf; alle Maße hier hängen an der Parzelle.

const FIELD := 3.0                ## Breite eines Zaunfelds
const GATE := 3.0                 ## halbe Breite der Einfahrt
const OPEN := 1.75                ## so weit stehen die Torflügel nach innen auf (Bogenmaß)
const COLUMNS := 3
const STEP := 12.0                ## Abstand der Spalten
const FLOOR := 0.1                ## Oberkante des Kieses
## Füße des Gerüsts und Klappstühle der Pausenecke, Maße aus tools/blender/build_substation.py
const GANTRY_FEET: Array[Vector3] = [Vector3(-2.7, 0, 1.2), Vector3(-2.7, 0, 2.8), Vector3(2.7, 0, 1.2), Vector3(2.7, 0, 2.8)]
const LUNCH_CHAIRS: Array[float] = [-0.28, 0.42]
const TEXT_SIGHT := 60.0

var spots: DecorSpots


func _init(free_spots: DecorSpots) -> void:
	name = "SubstationDecor"
	spots = free_spots
	file = "substation.glb"
	sight = 220.0


func _ready() -> void:
	for lot in spots.town.lots:
		if lot.kind == &"substation":
			_yard(lot, TownLife.house_transform(lot))
	commit()


## Mitten der Zaunfelder (Koordinaten der Parzelle, außen ist -Z des Felds); vorn bleibt die Einfahrt frei.
static func fields(size: Vector2) -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	for side in 4:
		var length := size.x if side % 2 == 0 else size.y
		var far := (size.y if side % 2 == 0 else size.x) * 0.5
		var turn := Basis(Vector3.UP, side * PI * 0.5)
		for i in int(length / FIELD):
			var x := -length * 0.5 + FIELD * (i + 0.5)
			if side == 0 and absf(x) < GATE:
				continue
			out.append(Transform3D(turn * Basis(Vector3.UP, PI), turn * Vector3(x, 0.0, far)))
	return out


## Mitte einer Spalte aus Portal und zwei Transformatoren.
static func column(size: Vector2, i: int) -> Vector3:
	return Vector3(-size.x * 0.5 + 10.0 + i * STEP, FLOOR, 0.0)


func _yard(lot: Dictionary, b: Transform3D) -> void:
	var front: float = lot.size.y * 0.5
	for xf in fields(lot.size):
		put(&"sub_fence", b * xf)
	put(&"sub_post", b * Transform3D(Basis(Vector3.UP, PI), Vector3(GATE, 0.0, front)))
	for side: float in [-1.0, 1.0]:
		var leaf := Transform3D(Basis(Vector3.UP, OPEN if side < 0.0 else PI - OPEN), Vector3(side * (GATE - 0.04), 0.04, front - 0.08))
		put(&"sub_gate", b * leaf)
		block(b * leaf * Transform3D(Basis(), Vector3(1.5, 1.1, 0.0)), Vector3(2.8, 2.2, 0.08))
		_warning(b * Transform3D(Basis(Vector3.UP, PI), Vector3(side * (GATE + FIELD * 0.5), 1.25, front + 0.03)))
		_warning(b * Transform3D(Basis(Vector3.UP, side * PI * -0.5), Vector3(side * (float(lot.size.x) * 0.5 + 0.03), 1.25, 0.0)))
	var board := b * Transform3D(Basis(Vector3.UP, PI), Vector3(-GATE - FIELD * 2.5, 0.0, front + 0.25))
	put(&"sub_board", board)
	_text(board * Transform3D(Basis(), Vector3(0.0, 1.715, -0.0215)), "VALLEY GRID CO.", 0.20, Palette.WHITE, 1.6)
	_text(board * Transform3D(Basis(), Vector3(0.0, 1.29, -0.0215)), "Substation 1\nIf it hums, it works.\nIf it stops, call us.", 0.105, Palette.INK, 1.6)
	for i in COLUMNS:
		var lines := b * Transform3D(Basis(), column(lot.size, i))
		put(&"sub_lines", lines)
		for foot in GANTRY_FEET:
			block(lines * Transform3D(Basis(), foot + Vector3.UP), Vector3(0.3, 2.0, 0.3))
	# Nest auf dem Obergurt des Gerüsts, Pause neben dem Transformator am rechten Zaun
	put(&"sub_nest", b * Transform3D(Basis(), column(lot.size, 0) + Vector3(1.75, 7.44, 2.0)))
	var lunch := b * Transform3D(Basis(), column(lot.size, 2) + Vector3(3.87, 0.0, 8.0))
	put(&"sub_lunch", lunch)
	block(lunch * Transform3D(Basis(), Vector3(0.0, 0.37, 0.0)), Vector3(1.2, 0.74, 0.62))
	for x: float in LUNCH_CHAIRS:
		block(lunch * Transform3D(Basis(), Vector3(x, 0.45, -0.85)), Vector3(0.44, 0.9, 0.46))
	_text(lunch * Transform3D(Basis(Vector3.UP, PI * -0.5), Vector3(-2.064, 1.36, 0.36)), "DO NOT\nUNPLUG\n(lunch)", 0.058, Palette.INK, 0.26)


## Tafel am Zaun samt Schrift.
func _warning(xf: Transform3D) -> void:
	put(&"sub_warning", xf)
	_text(xf * Transform3D(Basis(), Vector3(0.0, -0.2475, -0.0235)), "DANGER\nHIGH VOLTAGE", 0.115, Palette.INK, 0.56)


## Schrift, die nach -Z zeigt; tall = Zeilenhöhe in Metern, wide = verfügbare Breite.
func _text(xf: Transform3D, text: String, tall: float, color: Color, wide: float) -> void:
	var l := Shapes.label(tr(text), 64, color)
	l.outline_size = 0
	l.double_sided = false
	l.shaded = true
	l.line_spacing = -8.0
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.visibility_range_end = TEXT_SIGHT
	var font := l.font if l.font else ThemeDB.fallback_font
	l.pixel_size = tall / font.get_height(l.font_size)
	var width := font.get_multiline_string_size(l.text, HORIZONTAL_ALIGNMENT_CENTER, -1, l.font_size).x * l.pixel_size
	if width > wide:
		l.pixel_size *= wide / width
	l.transform = xf * Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO)
	add_child(l)
