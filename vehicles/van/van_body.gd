class_name VanBody
extends RefCounted
## Maße, Kollision und Zusammenbau des Vans. Das Aussehen liefert VanModel (Bauteile aus Blender).
## Lokal: -Z ist vorne, Y = 0 ist der Boden in Ruhelage. Der Laderaum hinten ist hohl und hat
## eine Heckklappe und rechts eine Schiebetür (Van.set_panel), damit Ladung physikalisch drin liegt.
## Dieselben Maße stehen in tools/blender/build_van.py.

const LENGTH := 4.8
const WIDTH := 1.96
const WHEEL_RADIUS := 0.36
const WHEEL_X := 0.84
const WHEEL_FRONT_Z := -1.62
const WHEEL_REAR_Z := 1.5
const CARGO_FLOOR := 0.6
## Innenmaße des Laderaums (lokal)
const CARGO_MIN := Vector3(-0.9, 0.6, 0.12)
const CARGO_MAX := Vector3(0.9, 2.02, 2.26)
## Heckklappe: Scharnier an der Dachkante, Höhe bis zur Ladekante
const GATE_HINGE := Vector3(0, 1.94, 2.3)
const GATE_HEIGHT := 1.36
## Öffnung der Schiebetür rechts (von, bis entlang z)
const SLIDE_FROM := 0.03
const SLIDE_TO := 0.99


static func build(k: Van) -> void:
	_collision(k)
	k.model = VanModel.new()
	k.add_child(k.model)
	_signs(k.model)
	_wheels(k)


static func _col(k: Van, size: Vector3, pos: Vector3) -> CollisionShape3D:
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	col.shape = shape
	col.position = pos
	k.add_child(col)
	return col


static func _collision(k: Van) -> void:
	_col(k, Vector3(WIDTH, 0.62, 2.38), Vector3(0, 0.75, -1.19))          # Motorraum + Fahrerhaus unten
	_col(k, Vector3(1.86, 1.04, 1.12), Vector3(0, 1.58, -0.5))            # Fahrerhaus oben
	# Ladeboden, hinten bündig mit der Kante: schwere Kisten rutschen heraus statt festzuhaken
	_col(k, Vector3(WIDTH, 0.14, 2.3), Vector3(0, CARGO_FLOOR - 0.07, 1.18))
	_col(k, Vector3(0.08, 1.5, 2.28), Vector3(-0.93, 1.33, 1.17))         # Seitenwand links
	_col(k, Vector3(0.08, 1.5, 2.31 - SLIDE_TO), Vector3(0.93, 1.33, (SLIDE_TO + 2.31) * 0.5))   # rechts hinter der Tür
	for s: float in [-1.0, 1.0]:
		_col(k, Vector3(0.22, 0.24, 0.94), Vector3(s * 0.81, 0.70, WHEEL_REAR_Z))   # Radkästen
	_col(k, Vector3(1.86, 0.1, 2.28), Vector3(0, 2.07, 1.17))             # Dach über dem Laderaum
	# Geschlossene Heckklappe und Schiebetür; Van.set_panel schaltet sie ab, wenn sie offen sind
	k.panel_cols[Van.Flap.TRUNK] = _col(k, Vector3(WIDTH - 0.1, GATE_HEIGHT, 0.1), GATE_HINGE + Vector3(0, -GATE_HEIGHT * 0.5, 0))
	k.panel_cols[Van.Flap.SLIDE] = _col(k, Vector3(0.08, 1.5, SLIDE_TO - SLIDE_FROM),
		Vector3(0.93, 1.33, (SLIDE_FROM + SLIDE_TO) * 0.5))


## Firmenlogo auf der linken Bordwand und der Schiebetür, Kennzeichen an Klappe und Stoßstange.
static func _signs(m: VanModel) -> void:
	for e: Array in [[&"Body", -1.0, 0.92], [&"SlideDoor", 1.0, 0.51]]:
		var sign := BrandSign.new()
		sign.name = "BrandSign"
		sign.kind = BrandSign.Kind.CAR
		var xf := Transform3D(Basis(Vector3.UP, e[1] * PI * 0.5) * Basis(Vector3.RIGHT, -0.055), Vector3(e[1] * 0.972, 1.5, e[2]))
		sign.transform = m.rest(e[0]).affine_inverse() * xf
		m.part(e[0]).add_child(sign)
	for e: Array in [[&"Tailgate", Vector3(0, 0.76, 2.374), 0.0], [&"BumperFront", Vector3(0, 0.475, -2.504), PI]]:
		var plate := Shapes.label("SWF 42", 40, Palette.INK)
		plate.outline_size = 0
		plate.pixel_size = 0.003   # passt mit Rand auf das 54 cm breite Schild
		plate.double_sided = false
		plate.transform = m.rest(e[0]).affine_inverse() * Transform3D(Basis(Vector3.UP, e[2]), e[1])
		m.part(e[0]).add_child(plate)


## Reihenfolge der Räder: vorn links, vorn rechts, hinten links, hinten rechts (SuspensionModel).
static func _wheels(k: Van) -> void:
	for front: bool in [true, false]:
		for left: bool in [true, false]:
			var w := Van.Wheel.new()
			w.front = front
			w.left = left
			w.radius = WHEEL_RADIUS
			w.tag = ("F" if front else "R") + ("L" if left else "R")
			w.center = Vector3(-WHEEL_X if left else WHEEL_X, WHEEL_RADIUS, WHEEL_FRONT_Z if front else WHEEL_REAR_Z)
			w.mount = w.center + Vector3.UP * k.tune.travel_up
			w.length = k.tune.travel_up
			k.wheels.append(w)
