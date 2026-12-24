class_name Shop
extends Node3D
## Elektronikhändler „Blitzbyte“ im Gewerbegebiet an der Main Street (fiktive Marke).
## Drinnen ist er begehbar (Store): Karten aus dem Regal nehmen und an der Kasse bezahlen. Ware, die im Laden
## bestellt und nicht mitgenommen wurde, wartet in der gelben Abholzone davor. Haus und Schriftzug (Eigenname)
## kommen aus tools/blender/build_shop.py, der Verkaufsraum aus store_blitzbyte.py.

const FILE := "shop.glb"
const BUILDING := Vector3(12.0, 4.6, 9.0)
const ZONE_SIZE := Vector3(13.0, 0.02, 2.8)
const FRAME_SHIFT := 0.2                         ## so weit liegt der gemalte Rahmen vor der Mitte der Zone
const SLOT_COLUMNS := [3, 4, 2, 5, 1, 6, 0, 7]   ## von der Mitte nach außen
const SLOTS := 16                                ## danach beginnt es wieder vorn

var zone_center := Vector3.ZERO   ## lokal, wird in _ready gesetzt
var store: Store                  ## Verkaufsraum


func _ready() -> void:
	name = "Haendler"
	var front_z := 4.0
	var roof := Vector3(0, BUILDING.y + 0.12, front_z + BUILDING.z * 0.5)
	var model := ModelLib.scene(FILE)
	PlantWind.plant(model.find_child("Shell", true, false), "grass", 0.47)        # Buchs im Kübel
	add_child(model)
	Garage.solid(self, Vector3(BUILDING.x + 0.6, 0.25, BUILDING.z + 0.6), roof)
	store = Store.new(StoreShelf.BLITZBYTE)
	store.transform = Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0, front_z))
	var glow := model.find_child("Glow", true, false) as MeshInstance3D
	if glow:
		store.far.append(Store.shadeless(glow))
	add_child(store)
	var sub := Shapes.label(tr("Graphics cards · Walk right in"), 56, Palette.INK)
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
