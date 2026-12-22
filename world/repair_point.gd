class_name RepairPoint
extends StaticBody3D
## Werkzeugwagen für den Van: einer neben dem Garagentor, einer an der Tankstelle. Steht der verbeulte
## Van in der Nähe, zieht E für einen kleinen Betrag alle Beulen heraus und schraubt abgefallene Teile
## wieder an. Den Preis und ob es geht, entscheidet der Host (DamageSync).

const FILE := "industry_decor.glb"
const GROUP := &"repair_points"
const RANGE := 11.0            ## m vom Wagen zum Van
const ARM := 4.5               ## m vom Wagen zum Spieler (Prüfung auf dem Host)
## Neben dem Garagentor (Garage am Ursprung, Tor nach +Z): Lage und Drehung
const GARAGE := [Vector3(3.05, 0.0, 4.55), 0.12]
## An der Tankstelle, neben den Schaufenstern (Koordinaten der Parzelle)
const STATION := [Vector3(-5.1, 0.16, -3.2), -0.10]

var world: Node


static func set_up(w: Node) -> void:
	var here := RepairPoint.new()
	here.world = w
	here.transform = Transform3D(Basis(Vector3.UP, GARAGE[1]), GARAGE[0])
	w.add_child(here)
	for lot: Dictionary in w.town.of_kind(&"gas_station"):
		var p := RepairPoint.new()
		p.world = w
		p.transform = Transform3D(Basis(Vector3.UP, float(lot.yaw)), Vector3(lot.pos.x, float(lot.height), lot.pos.y)) \
			* Transform3D(Basis(Vector3.UP, STATION[1]), STATION[0])
		w.add_child(p)


func _ready() -> void:
	add_to_group(GROUP)
	collision_layer = 4
	collision_mask = 0
	var mi := ModelShelf.take(FILE, &"tool_trolley")
	add_child(mi)
	var c := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.80, 0.95, 0.50)
	c.shape = box
	c.position.y = 0.475
	add_child(c)
	# Pappschild auf dem Wagen
	var card := Shapes.box(Vector3(0.66, 0.32, 0.015), Palette.CREAM, 0.03)
	card.position = Vector3(0.0, 1.12, -0.08)
	card.rotation.x = -0.16
	add_child(card)
	for line: Array in [[tr("VAN REPAIR"), 0.0017, 0.055], [tr("dents out, bumpers on"), 0.00092, -0.07]]:
		var text := Shapes.label(line[0], 40, Palette.INK)
		text.outline_size = 0
		text.double_sided = false
		text.pixel_size = line[1]
		text.position = Vector3(0.0, line[2], 0.009)
		card.add_child(text)


## Kann hier jemand an der Stelle who den Van an der Stelle van reparieren?
static func serves(tree: SceneTree, who: Vector3, van: Vector3) -> bool:
	for p: Node3D in tree.get_nodes_in_group(GROUP):
		if p.global_position.distance_to(who) < ARM and p.global_position.distance_to(van) < RANGE:
			return true
	return false


func interaction_prompt(_blob: Node) -> String:
	if world == null or world.damage == null:
		return ""
	var cost: int = world.damage.price()
	if cost <= 0:
		return tr("The van is fine")
	if global_position.distance_to(world.van.global_position) > RANGE:
		return tr("Park the van closer to repair it")
	return tr("E: Repair the van (%s)") % Fmt.money(cost)


func interact(blob: Node) -> void:
	if blob.local and world.damage.price() > 0 and global_position.distance_to(world.van.global_position) <= RANGE:
		world.damage.request_repair()
