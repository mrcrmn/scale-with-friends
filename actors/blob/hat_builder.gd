class_name HatBuilder
extends RefCounted
## Baut Hüte aus Primitiven. Koordinaten im Körperraum des Blobs (vor SIZE):
## Scheitel bei TOP, vorn ist -z.

const SHAPES: Array[StringName] = [&"cap", &"beanie", &"party", &"crown", &"headset", &"propeller"]
const TOP := BlobVisual.BODY_Y + BlobVisual.BODY_R * 1.2   ## Scheitel (SHAPE.y = 1.2)

static var _cones := {}


static func build(hat: HatData) -> Node3D:
	var root := Node3D.new()
	root.name = "Hut_%s" % hat.id
	match hat.shape:
		&"cap":
			_cap(root, hat.color, hat.accent)
		&"beanie":
			_beanie(root, hat)
		&"party":
			_party(root, hat)
		&"crown":
			_crown(root, hat)
		&"headset":
			_headset(root, hat)
		&"propeller":
			_cap(root, hat.color, hat.color.lightened(0.3))
			var spin := Spinner.new()
			spin.position = Vector3(0, TOP + 0.13, 0.02)
			root.add_child(spin)
			spin.add_child(Shapes.cylinder(0.012, 0.08, Palette.RACK_RAIL))
			for s: float in [-1.0, 1.0]:
				var blade := Shapes.box(Vector3(0.2, 0.012, 0.06), hat.accent if s > 0 else Color("ff6b6b"), 0.01)
				blade.position = Vector3(s * 0.1, 0.04, 0)
				blade.rotation.x = s * 0.25
				spin.add_child(blade)
			spin.add_child(Shapes.at(Shapes.sphere(0.025, hat.accent), Vector3(0, 0.045, 0)))
	return root


## Baseballkappe: Kuppel, Schirm nach vorn, Knopf oben.
static func _cap(root: Node3D, c: Color, button: Color) -> void:
	var dome := Shapes.sphere(0.27, c)
	dome.scale = Vector3(1.05, 0.62, 1.05)
	dome.position = Vector3(0, TOP - 0.07, 0.01)
	root.add_child(dome)
	var brim := Shapes.box(Vector3(0.34, 0.022, 0.2), c.darkened(0.12), 0.01)
	brim.position = Vector3(0, TOP - 0.09, -0.3)
	brim.rotation.x = 0.18
	root.add_child(brim)
	root.add_child(Shapes.at(Shapes.sphere(0.03, button), Vector3(0, TOP + 0.1, 0.01)))


## Strickmütze mit Umschlag und Bommel.
static func _beanie(root: Node3D, hat: HatData) -> void:
	var dome := Shapes.sphere(0.28, hat.color)
	dome.scale = Vector3(1.0, 0.8, 1.0)
	dome.position = Vector3(0, TOP - 0.06, 0)
	root.add_child(dome)
	var cuff := Shapes.cylinder(0.255, 0.08, hat.color.darkened(0.15))
	cuff.position = Vector3(0, TOP - 0.11, 0)
	root.add_child(cuff)
	for i in 5:
		var rib := Shapes.box(Vector3(0.012, 0.075, 0.012), hat.color.darkened(0.25), 0.004)
		var a := -PI * 0.5 + (i - 2) * 0.32
		rib.position = Vector3(cos(a) * 0.258, TOP - 0.11, sin(a) * 0.258)
		root.add_child(rib)
	root.add_child(Shapes.at(Shapes.sphere(0.085, hat.accent), Vector3(0, TOP + 0.19, 0)))


## Partyhütchen, leicht schief, mit Ringeln und Bommel.
static func _party(root: Node3D, hat: HatData) -> void:
	var tilt := Node3D.new()
	tilt.position = Vector3(0.05, TOP - 0.05, 0)
	tilt.rotation.z = -0.18
	root.add_child(tilt)
	var cone := _cone(0.17, 0.44, hat.color)
	cone.position.y = 0.22
	tilt.add_child(cone)
	for k in 3:
		var y := 0.06 + k * 0.12
		var r := 0.17 * (1.0 - y / 0.44)
		tilt.add_child(Shapes.at(Shapes.torus(r - 0.008, r + 0.012, hat.accent), Vector3(0, y, 0)))
	tilt.add_child(Shapes.at(Shapes.sphere(0.055, hat.accent), Vector3(0, 0.45, 0)))


## Krone: Reif mit Zacken und Steinchen.
static func _crown(root: Node3D, hat: HatData) -> void:
	var band := Shapes.cylinder(0.235, 0.13, hat.color)
	band.position = Vector3(0, TOP - 0.06, 0)
	root.add_child(band)
	for i in 6:
		var a := i * TAU / 6.0 + PI / 6.0
		var spike := _cone(0.055, 0.13, hat.color)
		spike.position = Vector3(cos(a) * 0.2, TOP + 0.06, sin(a) * 0.2)
		root.add_child(spike)
		root.add_child(Shapes.at(Shapes.sphere(0.022, hat.color.lightened(0.3)), spike.position + Vector3(0, 0.07, 0)))
	for x: float in [-0.09, 0.0, 0.09]:
		var gem := Shapes.sphere(0.03, hat.accent, 0.6)
		gem.scale = Vector3(1, 1, 0.5)
		gem.position = Vector3(x, TOP - 0.06, -0.235)
		root.add_child(gem)


## Headset: Bügel über den Kopf, Muscheln an der Seite, Mikro vor dem Mund.
static func _headset(root: Node3D, hat: HatData) -> void:
	var cy := BlobVisual.BODY_Y + 0.33
	var rx := 0.35
	var ry := TOP + 0.03 - cy
	var segs := 9
	for i in segs:
		var a0 := PI * i / segs
		var a1 := PI * (i + 1) / segs
		var p0 := Vector3(cos(a0) * rx, cy + sin(a0) * ry, 0.02)
		var p1 := Vector3(cos(a1) * rx, cy + sin(a1) * ry, 0.02)
		_rod(root, p0, p1, 0.018, hat.color)
	for s: float in [-1.0, 1.0]:
		var cup := Shapes.cylinder(0.1, 0.07, hat.color)
		cup.rotation.z = PI * 0.5
		cup.position = Vector3(s * (rx + 0.01), cy - 0.02, 0.02)
		root.add_child(cup)
		var pad := Shapes.cylinder(0.075, 0.03, hat.accent, 0.4)
		pad.rotation.z = PI * 0.5
		pad.position = Vector3(s * (rx + 0.055), cy - 0.02, 0.02)
		root.add_child(pad)
	var mic := Vector3(-0.12, cy - 0.24, -0.33)
	_rod(root, Vector3(-rx - 0.03, cy - 0.04, -0.02), mic, 0.012, hat.color)
	root.add_child(Shapes.at(Shapes.sphere(0.035, hat.accent, 0.8), mic))


## Kapsel von p0 nach p1.
static func _rod(root: Node3D, p0: Vector3, p1: Vector3, r: float, c: Color) -> void:
	var rod := Shapes.capsule(r, p0.distance_to(p1) + r * 2.0, c)
	var y := (p1 - p0).normalized()
	var x := y.cross(Vector3.BACK if absf(y.z) < 0.9 else Vector3.RIGHT).normalized()
	rod.basis = Basis(x, y, x.cross(y))
	rod.position = (p0 + p1) * 0.5
	root.add_child(rod)


static func _cone(radius: float, height: float, c: Color) -> MeshInstance3D:
	var key := "%.3f|%.3f" % [radius, height]
	if not _cones.has(key):
		var m := CylinderMesh.new()
		m.top_radius = 0.004
		m.bottom_radius = radius
		m.height = height
		m.radial_segments = 20
		_cones[key] = m
	var mi := MeshInstance3D.new()
	mi.mesh = _cones[key]
	mi.material_override = Palette.mat(c)
	return mi


## Dreht den Propeller.
class Spinner extends Node3D:
	func _process(delta: float) -> void:
		rotation.y += delta * 9.0
