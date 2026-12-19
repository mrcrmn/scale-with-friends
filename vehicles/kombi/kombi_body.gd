class_name KombiBody
extends RefCounted
## Baut Karosserie, Kollision und Räder des Kombis aus Primitiven („Soft Toy Tech“).
## Lokal: -Z ist vorne, Y = 0 ist der Boden in Ruhelage. Der Laderaum hinten ist hohl
## und hat eine Heckklappe (Kombi.set_trunk), damit Ladung physikalisch drin liegt.

const LENGTH := 4.5
const WIDTH := 1.8
const WHEEL_RADIUS := 0.36
const WHEEL_X := 0.8
const WHEEL_FRONT_Z := -1.45
const WHEEL_REAR_Z := 1.4
const CARGO_FLOOR := 0.5
## Innenmaße des Laderaums (lokal)
const CARGO_MIN := Vector3(-0.76, 0.5, 0.42)
const CARGO_MAX := Vector3(0.76, 1.72, 2.12)
## Heckklappe: Scharnier an der Dachkante, Höhe bis knapp über die Ladekante, Winkel offen
const GATE_HINGE := Vector3(0, 1.82, 2.2)
const GATE_HEIGHT := 1.22
const GATE_OPEN := -1.9

const DARK := Color("5b5870")
const LIGHT_FRONT := Color("fff3c4")


static func build(k: Kombi) -> void:
	_collision(k)
	var body := Node3D.new()
	body.name = "Body"
	k.add_child(body)
	_shell(body)
	var sign := BrandSign.new()
	sign.name = "BrandSign"
	sign.kind = BrandSign.Kind.CAR
	body.add_child(sign)
	_cabin(k, body)
	_wheels(k)


static func _col(k: Kombi, size: Vector3, pos: Vector3) -> void:
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	col.shape = shape
	col.position = pos
	k.add_child(col)


static func _collision(k: Kombi) -> void:
	_col(k, Vector3(WIDTH, 0.62, 2.6), Vector3(0, 0.68, -0.95))         # Motorraum + Fahrgastzelle unten
	_col(k, Vector3(1.76, 0.8, 1.6), Vector3(0, 1.39, -0.4))            # Fahrgastzelle oben
	_col(k, Vector3(WIDTH, 0.14, 1.95), Vector3(0, 0.43, 1.27))         # Ladeboden
	for s: float in [-1.0, 1.0]:
		_col(k, Vector3(0.12, 1.45, 1.95), Vector3(s * 0.84, 1.1, 1.27))  # Seitenwände Laderaum
	_col(k, Vector3(WIDTH, 0.12, 1.95), Vector3(0, 1.8, 1.27))          # Dach über dem Laderaum
	_col(k, Vector3(WIDTH, 0.14, 0.12), Vector3(0, 0.43, 2.19))         # Ladekante hinten, bündig mit dem Boden: schwere Kisten rutschen heraus statt festzuhaken
	# Geschlossene Heckklappe (Kombi.set_trunk schaltet sie ab, wenn sie offen ist)
	k.gate_col = CollisionShape3D.new()
	var gate_shape := BoxShape3D.new()
	gate_shape.size = Vector3(WIDTH - 0.1, GATE_HEIGHT, 0.1)
	k.gate_col.shape = gate_shape
	k.gate_col.position = GATE_HINGE + Vector3(0, -GATE_HEIGHT * 0.5, 0)
	k.add_child(k.gate_col)


static func _add(parent: Node3D, mi: Node3D, pos: Vector3, rot := Vector3.ZERO) -> Node3D:
	parent.add_child(Shapes.at(mi, pos, rot))
	return mi


static func _shell(b: Node3D) -> void:
	# Unterboden und vorderer Block (Motorraum, Türen)
	_add(b, Shapes.box(Vector3(1.6, 0.16, 4.2), Palette.TIRE, 0.05), Vector3(0, 0.36, 0))
	_add(b, Shapes.box(Vector3(WIDTH, 0.62, 2.6), Palette.KOMBI, 0.16), Vector3(0, 0.68, -0.95))
	# Laderaum: Boden, Seitenwände, Ladekante
	_add(b, Shapes.box(Vector3(1.58, 0.06, 1.9), DARK, 0.02), Vector3(0, CARGO_FLOOR - 0.02, 1.27))
	for s: float in [-1.0, 1.0]:
		_add(b, Shapes.box(Vector3(0.1, 0.62, 1.95), Palette.KOMBI, 0.04), Vector3(s * 0.85, 0.68, 1.27))
		# Holzdekor wie beim Oldtimer-Kombi
		_add(b, Shapes.box(Vector3(0.02, 0.12, 3.9), Palette.WOOD, 0.01), Vector3(s * 0.905, 0.78, 0.1))
		# Rücklichter und Scheinwerfer
		_add(b, Shapes.box(Vector3(0.12, 0.3, 0.05), Palette.LED_RED, 0.02, 0.6), Vector3(s * 0.82, 0.82, 2.245))
		_add(b, Shapes.box(Vector3(0.34, 0.16, 0.05), LIGHT_FRONT, 0.03, 0.8), Vector3(s * 0.58, 0.8, -2.255))
		# Spiegel
		_add(b, Shapes.box(Vector3(0.18, 0.12, 0.08), Palette.KOMBI_TRIM, 0.03), Vector3(s * 0.99, 1.12, -1.0))
	_add(b, Shapes.box(Vector3(1.7, 0.1, 0.08), Palette.KOMBI, 0.03), Vector3(0, 0.56, 2.17))
	# Stoßstangen, Kühlergrill, Nummernschild
	_add(b, Shapes.box(Vector3(1.86, 0.2, 0.22), Palette.KOMBI_TRIM, 0.08), Vector3(0, 0.42, 2.22))
	_add(b, Shapes.box(Vector3(1.86, 0.2, 0.22), Palette.KOMBI_TRIM, 0.08), Vector3(0, 0.42, -2.22))
	_add(b, Shapes.box(Vector3(0.7, 0.14, 0.04), Palette.INK, 0.03), Vector3(0, 0.64, -2.26))
	_add(b, Shapes.box(Vector3(0.52, 0.13, 0.02), Palette.WHITE, 0.01), Vector3(0, 0.42, 2.34))
	var plate := Shapes.label("SWF 42", 40, Palette.INK)
	plate.outline_size = 0
	plate.position = Vector3(0, 0.42, 2.36)
	b.add_child(plate)
	# Dach mit Dachreling
	_add(b, Shapes.box(Vector3(1.76, 0.09, 3.3), Palette.KOMBI_TRIM, 0.04), Vector3(0, 1.8, 0.55))
	for s: float in [-1.0, 1.0]:
		_add(b, Shapes.box(Vector3(0.05, 0.05, 2.6), Palette.INK, 0.02), Vector3(s * 0.7, 1.87, 0.6))
		# Säulen B, C, D und Seitenscheiben
		for z: float in [-0.05, 0.9, 2.15]:
			_add(b, Shapes.box(Vector3(0.08, 0.8, 0.12), Palette.KOMBI, 0.03), Vector3(s * 0.86, 1.38, z))
		_add(b, Shapes.box(Vector3(0.04, 0.74, 3.2), Palette.GLASS, 0.02), Vector3(s * 0.86, 1.38, 0.55))
		# A-Säule, schräg wie die Frontscheibe
		_add(b, Shapes.box(Vector3(0.08, 0.88, 0.1), Palette.KOMBI, 0.03), Vector3(s * 0.85, 1.375, -1.25), Vector3(0.48, 0, 0))
	# Frontscheibe, nach hinten geneigt
	_add(b, Shapes.box(Vector3(1.66, 0.87, 0.04), Palette.GLASS, 0.02), Vector3(0, 1.375, -1.25), Vector3(0.48, 0, 0))
	# Heckklappe: hängt an der Dachkante, geschlossen bis zur Ladekante, offen steht sie hoch
	var gate := Node3D.new()
	gate.name = "Tailgate"
	gate.position = GATE_HINGE
	b.add_child(gate)
	_add(gate, Shapes.box(Vector3(1.7, GATE_HEIGHT, 0.07), Palette.KOMBI, 0.05), Vector3(0, -GATE_HEIGHT * 0.5, 0))
	_add(gate, Shapes.box(Vector3(1.4, 0.5, 0.02), Palette.GLASS, 0.02), Vector3(0, -0.36, 0.045))
	_add(gate, Shapes.box(Vector3(0.3, 0.05, 0.05), Palette.KOMBI_TRIM, 0.02), Vector3(0, -GATE_HEIGHT + 0.12, 0.05))


static func _cabin(k: Kombi, b: Node3D) -> void:
	# Armaturenbrett mit Tacho-Leuchte
	_add(b, Shapes.box(Vector3(1.6, 0.25, 0.35), DARK, 0.06), Vector3(0, 1.0, -1.15))
	_add(b, Shapes.box(Vector3(0.3, 0.1, 0.03), Palette.LED_GREEN, 0.02, 0.5), Vector3(-0.42, 1.1, -0.97), Vector3(-0.4, 0, 0))
	# Sitze
	for s: float in [-1.0, 1.0]:
		_add(b, Shapes.box(Vector3(0.52, 0.12, 0.5), Palette.CREAM, 0.05), Vector3(s * 0.42, 0.54, -0.16))
		_add(b, Shapes.box(Vector3(0.5, 0.72, 0.14), Palette.CREAM, 0.06), Vector3(s * 0.42, 0.96, 0.14), Vector3(-0.12, 0, 0))
		_add(b, Shapes.box(Vector3(0.26, 0.16, 0.1), Palette.CREAM, 0.04), Vector3(s * 0.42, 1.44, 0.2))
	# Lenkrad: geneigter Halter, darin dreht sich der Kranz
	var holder := Node3D.new()
	holder.position = Vector3(-0.42, 1.2, -0.82)
	holder.rotation.x = 1.15
	b.add_child(holder)
	k.steering_wheel = Node3D.new()
	holder.add_child(k.steering_wheel)
	k.steering_wheel.add_child(Shapes.torus(0.15, 0.19, Palette.INK))
	_add(k.steering_wheel, Shapes.box(Vector3(0.32, 0.03, 0.04), Palette.INK, 0.01), Vector3.ZERO)
	_add(holder, Shapes.cylinder(0.03, 0.3, DARK), Vector3(0, -0.15, 0))


static func _wheels(k: Kombi) -> void:
	for front: bool in [true, false]:
		for left: bool in [true, false]:
			var w := Kombi.Wheel.new()
			w.front = front
			w.left = left
			w.radius = WHEEL_RADIUS
			var center := Vector3(-WHEEL_X if left else WHEEL_X, WHEEL_RADIUS, WHEEL_FRONT_Z if front else WHEEL_REAR_Z)
			w.mount = center + Vector3.UP * k.travel_up
			w.length = k.travel_up
			w.pivot = Node3D.new()
			w.pivot.position = center
			k.add_child(w.pivot)
			w.spin = Node3D.new()
			w.pivot.add_child(w.spin)
			var side := -1.0 if left else 1.0
			_add(w.spin, Shapes.cylinder(WHEEL_RADIUS, 0.26, Palette.TIRE), Vector3.ZERO, Vector3(0, 0, PI * 0.5))
			_add(w.spin, Shapes.cylinder(0.19, 0.27, Palette.WHITE), Vector3(side * 0.005, 0, 0), Vector3(0, 0, PI * 0.5))
			_add(w.spin, Shapes.box(Vector3(0.28, 0.05, 0.3), Palette.KOMBI, 0.02), Vector3(side * 0.01, 0, 0))
			k.wheels.append(w)
