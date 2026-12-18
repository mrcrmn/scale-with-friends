class_name Shop
extends Node3D
## Elektronikhändler „Blitzbyte“ auf der anderen Straßenseite (fiktive Marke).
## Bestellte Ware wartet in der gelben Abholzone vor dem Laden.

const BUILDING := Vector3(12.0, 4.6, 9.0)
const ZONE_SIZE := Vector3(5.0, 0.02, 3.0)

var zone_center := Vector3.ZERO   ## lokal, wird in _ready gesetzt


func _ready() -> void:
	name = "Haendler"
	var front_z := 4.0
	var bpos := Vector3(0, BUILDING.y * 0.5, front_z + BUILDING.z * 0.5)
	Shapes.static_box(self, BUILDING, bpos, Palette.SHOP, 0.15)
	# Flachdach mit Überstand und Vordach über dem Eingang
	Shapes.static_box(self, Vector3(BUILDING.x + 0.6, 0.25, BUILDING.z + 0.6), bpos + Vector3(0, BUILDING.y * 0.5 + 0.12, 0), Palette.WHITE, 0.1)
	add_child(Shapes.at(Shapes.box(Vector3(6.0, 0.16, 1.2), Palette.SHOP_SIGN, 0.08), Vector3(0, 2.55, front_z - 0.55)))
	# Schaufenster und Glastür
	for x: float in [-3.8, 3.8]:
		add_child(Shapes.at(Shapes.box(Vector3(3.2, 1.8, 0.08), Palette.GLASS, 0.05), Vector3(x, 1.4, front_z - 0.03)))
	add_child(Shapes.at(Shapes.box(Vector3(1.6, 2.3, 0.08), Color(0.7, 0.85, 1.0, 0.6), 0.05), Vector3(0, 1.15, front_z - 0.03)))
	# Großes Schild mit Blitz
	var sign_board := Shapes.box(Vector3(7.0, 1.0, 0.2), Palette.WHITE, 0.12)
	sign_board.position = Vector3(0, BUILDING.y - 0.45, front_z - 0.12)
	add_child(sign_board)
	var title := Shapes.label("BLITZBYTE", 150, Palette.SHOP_SIGN.darkened(0.2))
	title.position = Vector3(-0.3, BUILDING.y - 0.45, front_z - 0.24)
	title.outline_modulate = Palette.WHITE
	title.rotation.y = PI   # Laden schaut nach -Z zur Straße
	add_child(title)
	var bolt := Shapes.box(Vector3(0.18, 0.7, 0.1), Palette.TAPE, 0.05, 0.6)
	bolt.position = Vector3(3.0, BUILDING.y - 0.45, front_z - 0.26)
	bolt.rotation.z = 0.5
	add_child(bolt)
	var sub := Shapes.label(tr("Electronics · Servers · GPUs"), 56, Palette.INK)
	sub.position = Vector3(0, 3.25, front_z - 0.04)
	sub.rotation.y = PI
	add_child(sub)
	# Parkplatz zwischen Straße und Laden
	add_child(Shapes.at(Shapes.box(Vector3(BUILDING.x + 6.0, 0.02, front_z + 0.2), Palette.CONCRETE, 0.005), Vector3(0, 0.005, front_z * 0.5 - 0.1)))
	for i in 4:
		add_child(Shapes.at(Shapes.box(Vector3(0.12, 0.01, 2.6), Palette.ROAD_LINE, 0.003), Vector3(-8.0 + i * 3.0 + (8.0 if i > 1 else 0.0), 0.016, 1.6)))
	# Abholzone vor dem Eingang
	zone_center = Vector3(0, 0.0, front_z - 1.9)
	var zone := Shapes.box(ZONE_SIZE, Color(Palette.ZONE, 0.85), 0.004)
	zone.material_override = Palette.flat(Color(Palette.ZONE, 0.85))
	zone.position = zone_center + Vector3(0, 0.02, 0)
	add_child(zone)
	var zl := Shapes.label(tr("PICKUP"), 90, Palette.INK)
	zl.position = zone_center + Vector3(0, 0.035, ZONE_SIZE.z * 0.5 - 0.35)
	zl.basis = Basis(Vector3.UP, PI) * Basis(Vector3.RIGHT, -PI * 0.5)
	zl.outline_size = 0
	add_child(zl)
	# Licht am Eingang für die Nacht
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(0, 2.6, front_z - 1.2)
	lamp.light_color = Color("ffe1c4")
	lamp.light_energy = 1.2
	lamp.omni_range = 7.0
	add_child(lamp)


## Weltposition des i-ten Abholplatzes (nebeneinander in der Zone).
func pickup_transform(i: int) -> Transform3D:
	var x := -1.6 + (i % 3) * 1.6
	var z := -0.6 + (i / 3) * 1.2
	return global_transform * Transform3D(Basis(), zone_center + Vector3(x, 0.4, z))
