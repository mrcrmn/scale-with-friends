class_name Shop
extends Node3D
## Elektronikhändler „Blitzbyte“ im Gewerbegebiet an der Main Street (fiktive Marke).
## Bezahlte Ware wartet in der gelben Abholzone vor dem Laden; kaufen kann man auch gleich hier, am
## Terminal unter dem Vordach (Laptop mit site = ShipTo.SHOP). Das Aussehen samt Schriftzug
## (Eigenname) kommt aus tools/blender/build_shop.py.

const FILE := "shop.glb"
const BUILDING := Vector3(12.0, 4.6, 9.0)
const ZONE_SIZE := Vector3(13.0, 0.02, 2.8)
const FRAME_SHIFT := 0.2                         ## so weit liegt der gemalte Rahmen vor der Mitte der Zone
const SLOT_COLUMNS := [3, 4, 2, 5, 1, 6, 0, 7]   ## von der Mitte nach außen
const SLOTS := 16                                ## danach beginnt es wieder vorn
const KIOSK := Vector3(1.46, 0.0, 3.62)          ## Terminal zwischen Tür und Auslage
const KIOSK_TOP := 1.02                          ## Höhe der Ablage, wie die Werkbank

var zone_center := Vector3.ZERO   ## lokal, wird in _ready gesetzt
var kiosk: Laptop


func _ready() -> void:
	name = "Haendler"
	var front_z := 4.0
	var bpos := Vector3(0, BUILDING.y * 0.5, front_z + BUILDING.z * 0.5)
	var model := ModelLib.scene(FILE)
	PlantWind.plant(model.find_child("Shell", true, false), "grass", 0.47)        # Buchs im Kübel
	add_child(model)
	Garage.solid(self, BUILDING, bpos)
	Garage.solid(self, Vector3(BUILDING.x + 0.6, 0.25, BUILDING.z + 0.6), bpos + Vector3(0, BUILDING.y * 0.5 + 0.12, 0))
	var sub := Shapes.label(tr("Electronics · Servers · GPUs"), 56, Palette.INK)
	sub.position = Vector3(0, 3.25, front_z - 0.04)
	sub.outline_size = 0
	sub.double_sided = false
	sub.rotation.y = PI   # Laden schaut nach -Z zur Straße
	add_child(sub)
	# Abholzone vor dem Eingang, über die ganze Breite des Ladens
	zone_center = Vector3(0, 0.0, front_z - 1.9)
	add_child(_zone_paint())
	var zl := Shapes.label(tr("PICKUP"), 90, Palette.INK)
	zl.position = zone_center + Vector3(0, WayPlan.WALK_LIFT + WayPlan.OVER + 0.017, ZONE_SIZE.z * 0.5 - FRAME_SHIFT - 0.36)
	zl.basis = Basis(Vector3.UP, PI) * Basis(Vector3.RIGHT, -PI * 0.5)
	zl.outline_size = 0
	zl.pixel_size *= 1.5
	zl.alpha_cut = Label3D.ALPHA_CUT_DISABLED
	zl.render_priority = 1   # sonst liegt die durchscheinende Fläche darüber
	add_child(zl)
	_build_kiosk()
	# Licht am Eingang für die Nacht
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(0, 2.6, front_z - 1.2)
	lamp.light_color = Color("ffe1c4")
	lamp.light_energy = 1.2
	lamp.omni_range = 7.0
	add_child(lamp)


## Aufgemalte Fläche der Abholzone: abgenutzte gelbe Farbe, durch die das Pflaster schaut. Sie füllt
## genau den weißen Rahmen, den GroundPlan.YARD_MARKS auf den Hof malt.
func _zone_paint() -> MeshInstance3D:
	var g := GroundMesh.new()
	var half := Vector2(ZONE_SIZE.x, ZONE_SIZE.z) * 0.5
	var corners := PackedVector3Array([Vector3(-half.x, 0, -half.y), Vector3(half.x, 0, -half.y), Vector3(half.x, 0, half.y), Vector3(-half.x, 0, half.y)])
	g.mark(RoadWear.LINE_YELLOW, corners, half, Vector3(1.0, 0.37, 0.46), Vector3.RIGHT)
	var mi := g.instance(GroundLook.new().marks, "Abholzone")
	mi.position = zone_center + Vector3(0, WayPlan.WALK_LIFT + WayPlan.OVER + 0.010, -FRAME_SHIFT)   # knapp über dem Pflaster
	return mi


## Terminal zum Kaufen vor Ort: Säule mit Ablage, darüber ein Schild. Der Bildschirm schaut zur Straße.
func _build_kiosk() -> void:
	var stand := Node3D.new()
	stand.name = "Terminal"
	stand.position = KIOSK
	stand.rotation.y = PI
	add_child(stand)
	for part: Array in [[Vector3(0.44, 0.05, 0.36), Vector3(0, 0.025, 0), Palette.INK], [Vector3(0.16, 0.92, 0.12), Vector3(0, 0.5, 0), Palette.SHOP_SIGN],
			[Vector3(0.5, 0.06, 0.34), Vector3(0, KIOSK_TOP - 0.03, 0), Palette.INK], [Vector3(0.05, 0.62, 0.05), Vector3(0, 1.3, -0.2), Palette.INK],
			[Vector3(0.54, 0.32, 0.05), Vector3(0, 1.68, -0.2), Palette.ZONE]]:
		stand.add_child(Shapes.at(Shapes.box(part[0], part[2], 0.02), part[1]))
	var sign := Shapes.label(tr("BUY HERE\n%d%% OFF") % roundi(SelfPickup.SHARE * 100.0), 64, Palette.INK)
	sign.pixel_size = 0.0014
	sign.position = Vector3(0, 1.68, -0.17)
	sign.outline_size = 0
	sign.double_sided = false
	stand.add_child(sign)
	Garage.solid(stand, Vector3(0.5, KIOSK_TOP, 0.36), Vector3(0, KIOSK_TOP * 0.5, 0))
	kiosk = Laptop.new()
	kiosk.site = ShipTo.SHOP
	kiosk.position = Vector3(0, KIOSK_TOP, 0.03)
	stand.add_child(kiosk)


## Ort des i-ten Abholplatzes am Boden: zwei Reihen à acht Plätze, von der Mitte nach außen.
static func slot(i: int) -> Vector3:
	i = posmod(i, SLOTS)
	var col: int = SLOT_COLUMNS[i % SLOT_COLUMNS.size()]
	return Vector3((col - 3.5) * 1.6, 0.0, -0.6 + (i / SLOT_COLUMNS.size()) * 1.2)


## Mitte der Abholzone am Boden, und dort der i-te Platz für ein Stück dieser Höhe
func zone_transform() -> Transform3D:
	return global_transform * Transform3D(Basis(), zone_center)


func in_zone(at: Vector3) -> bool:
	var p := to_local(at) - zone_center
	return absf(p.x) < ZONE_SIZE.x * 0.5 + 0.3 and absf(p.z) < ZONE_SIZE.z * 0.5 + 0.3


func pickup_transform(i: int, height := 0.6) -> Transform3D:
	return zone_transform() * Transform3D(Basis(), slot(i) + Vector3.UP * (height * 0.5 + 0.1))
