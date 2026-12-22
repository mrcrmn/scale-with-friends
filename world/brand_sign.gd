class_name BrandSign
extends Node3D
## Firmenlogo in der Welt: Schild auf dem Garagendach oder Aufkleber auf den Bordwänden des Vans.
## Liest den Markenauftritt aus Game.sim (beim Gast der Spiegel des Hosts) und baut
## sich neu, sobald sich Name oder Farben ändern.

enum Kind { ROOF, CAR }

const CHECK_EVERY := 0.5
const ROOF_FILE := "roof_sign.glb"      ## aus tools/blender/build_garage.py
const ROOF_LAMPS: PackedVector3Array = [Vector3(-1.2, 1.41, 0.39), Vector3(0, 1.41, 0.39), Vector3(1.2, 1.41, 0.39)]

var kind := Kind.ROOF
var _sig := 0
var _t := 0.0


func _ready() -> void:
	_refresh()


func _process(delta: float) -> void:
	_t += delta
	if _t < CHECK_EVERY:
		return
	_t = 0.0
	_refresh()


func _refresh() -> void:
	var b: Brand = Game.sim.brand if Game.sim != null else Brand.new()
	var d := b.to_dict()
	d.erase("rev")
	var sig := hash(d) + 1
	if sig == _sig:
		return
	_sig = sig
	for c in get_children():
		c.queue_free()
	if kind == Kind.ROOF:
		_roof(b)
	else:
		_car(b)


## Quadratisches Logo: Rahmen in der Akzentfarbe, Fläche in der Hauptfarbe, Initialen drauf.
## Zeigt nach +Z.
static func logo(b: Brand, size: float) -> Node3D:
	var n := Node3D.new()
	n.add_child(Shapes.box(Vector3(size, size, 0.04), b.secondary_color(), size * 0.22))
	var face := Shapes.box(Vector3(size * 0.8, size * 0.8, 0.05), b.primary_color(), size * 0.17)
	face.position.z = 0.006
	n.add_child(face)
	var l := _text(b.initials(), int(size * 150), b.ink_on_primary())
	l.position.z = 0.035
	n.add_child(l)
	return n


static func _text(text: String, size: int, color: Color) -> Label3D:
	var l := Shapes.label(text, size, color)
	l.outline_size = 0
	l.double_sided = false
	# Firmennamen sind Eingaben der Spieler, nichts zum Übersetzen
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	return l


## Werbetafel auf dem Dach: Gestell und Tafel aus dem Modell (Streifen in der Akzentfarbe), Logo
## links, Name rechts.
func _roof(b: Brand) -> void:
	const W := 3.8
	const H := 0.82
	const LIFT := 0.62
	var model := ModelLib.scene(ROOF_FILE)
	add_child(model)
	for mi in ModelLib.meshes(model):
		ModelLib.paint(mi, {"yellow": Palette.mat(b.secondary_color()), "light": PorchLights.glass()})
	var board := Node3D.new()
	board.position = Vector3(0, LIFT + H * 0.5 - 0.1, 0)
	add_child(board)
	add_child(SignLamps.new(ROOF_LAMPS, LIFT + H * 0.5))
	var mark := logo(b, 0.6)
	mark.position = Vector3(-W * 0.5 + 0.44, 0.04, 0.05)
	board.add_child(mark)
	var name_l := _text(b.company, 96, Palette.INK)
	name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	name_l.position = Vector3(-W * 0.5 + 0.86, 0.04, 0.05)
	# Lange Namen schrumpfen, bis sie auf die Tafel passen (Faustregel für die Zeichenbreite)
	var room := W - 1.02
	name_l.pixel_size = minf(0.0042, room / maxf(1.0, b.company.length() * 96 * 0.56))
	board.add_child(name_l)


## Aufkleber auf einer Bordwand des Vans (zeigt nach +Z, VanBody setzt je einen auf jede Seite):
## Logo, darunter der Name.
func _car(b: Brand) -> void:
	var mark := logo(b, 0.42)
	mark.position.y = 0.06
	mark.scale.z = 0.4
	add_child(mark)
	var name_l := _text(b.company, 56, Palette.INK)
	name_l.position = Vector3(0, -0.25, 0.012)
	name_l.pixel_size = minf(0.003, 0.82 / maxf(1.0, b.company.length() * 56 * 0.56))
	add_child(name_l)
