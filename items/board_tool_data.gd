class_name BoardToolData
extends ItemData
## Stift oder Schwamm fürs Whiteboard (data/items/stift_*.tres, schwamm.tres). Kein ToolData: Er zählt
## nicht als Werkzeug fürs Tutorial und steht nicht im Laptop-Shop (price 0).

## Tinte der vier Stifte, Index wie die Werkzeugnummer im Protokoll (BoardLog)
const INKS: Array[Color] = [Color("26252e"), Color("2456c4"), Color("d3322e"), Color("1f8f4d")]

## Stelle, die das Board berührt, im Modell
const PEN_TIP := Vector3(0, 0, -0.0735)
const FELT := Vector3(0, -0.0287, 0)
## Kappe hinten aufgesteckt
const CAP_POST := Vector3(0, 0, 0.066)

## 0 Schwarz, 1 Blau, 2 Rot, 3 Grün, BoardLog.WIPE (4) = Schwamm
@export_range(0, 4) var ink := 0


## Alle Stifte teilen sich einen Griff (data/grips/marker.tres), der Schwamm hat seinen eigenen.
func kind() -> StringName:
	return &"sponge" if is_wipe() else &"marker"


func is_wipe() -> bool:
	return ink == BoardLog.WIPE


## Stift oder Schwamm, den ein Blob gerade in der Hand hat, sonst null.
static func in_hand(blob: Blob) -> BoardToolData:
	var it := blob.inventory.selected_item()
	return it.data as BoardToolData if it and blob.carried == null else null


## Farbe für Zielpunkt und Oberfläche; der Schwamm hat keine eigene Tinte.
static func ink_color(tool: int) -> Color:
	return INKS[tool] if tool >= 0 and tool < INKS.size() else Color("f2e9d8")


func contact() -> Vector3:
	return FELT if is_wipe() else PEN_TIP


## So dreht sich die Hand (Handmaß: Finger −z, Handfläche −y) beim Malen und Wischen. held: Lage des
## Gegenstands darin, normal: aus dem Board heraus, forearm: dorthin zeigt der Unterarm.
func hand_basis(held: Transform3D, normal: Vector3, forearm: Vector3) -> Basis:
	if is_wipe():
		# Finger nach oben, dann so kippen, dass der Filz flach anliegt
		var up := forearm.slide(normal).normalized()
		var flat := Basis(normal.cross(up), normal, up)
		return Basis(Quaternion((flat * held.basis.y).normalized(), normal)) * flat
	# Schreibhand: Der Unterarm liegt flacher am Board als der Stift, so sieht man Spitze und Strich
	var along := forearm.slide(normal)
	return GripSolver.frame(normal * 0.55 + along * 0.5, normal * 0.15 + along) * GripSolver.frame(held.basis.z, Vector3.BACK).transposed()


## Kappe eines Stiftmodells: 0 auf der Spitze, 1 hinten aufgesteckt.
static func place_cap(pen: Node3D, off: float) -> void:
	if pen == null:
		return
	for c in pen.get_children():
		if not c.name.begins_with("Cap"):
			continue
		var cap := c as Node3D
		if not cap.has_meta("rest"):
			cap.set_meta("rest", cap.position)
		var rest: Vector3 = cap.get_meta("rest")
		var arc := sin(PI * off)
		cap.position = rest.lerp(CAP_POST, off) + Vector3(0, 0.05 * arc, -0.025 * arc)
		cap.rotation.y = PI * off
