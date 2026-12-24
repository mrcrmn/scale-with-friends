class_name PowerStripVisual
extends Node3D
## Steckdosenleiste mit vier Plätzen, Schalter, Leuchte und Nummer des Stromkreises. Das eigene Kabel
## sucht sich die nächste Wand hinter der Leiste (lokal −Z) und steckt dort in einer Wandsteckdose.
## Modell: assets/models/power.glb (tools/blender/build_power.py). Der Ursprung liegt 3 cm über dem Boden.

const MODELS := "power.glb"
const GROUP := "power_strips"
const SOCKETS: Array[float] = [-0.100, -0.035, 0.030, 0.095]   ## Steckplätze entlang der Leiste (x)
const SOCKET_Y := 0.0195
const FLOOR_Y := -0.02
const CORD := Vector3(0.222, -0.006, 0.0)                      ## hier verlässt das Kabel die Leiste
const PLUG_CORD := Vector3(0.0, 0.0125, 0.040)                 ## hier verlässt es einen Stecker
const WALL_REACH := 1.2
const WALL_Y := 0.27

var led: MeshInstance3D
var circuit := 0
var _wait := 2                   ## Physik-Schritte, bis die Wände im Raum stehen


## Leiste aufstellen; gibt die Leuchte zurück (Garage.update_strips färbt sie).
static func build(parent: Node3D, pos: Vector3, circuit: int, yaw: float) -> MeshInstance3D:
	var strip := PowerStripVisual.new(circuit)
	strip.position = pos
	strip.rotation.y = yaw
	parent.add_child(strip)
	return strip.led


## Die Leiste an einer Stelle der Welt; null, wenn dort keine steht.
static func at(tree: SceneTree, pos: Vector3) -> PowerStripVisual:
	for strip: PowerStripVisual in tree.get_nodes_in_group(GROUP):
		if strip.global_position.distance_to(pos) < 0.05:
			return strip
	return null


func _init(circuit_index := 0) -> void:
	circuit = circuit_index
	add_to_group(GROUP)
	add_child(ModelShelf.take(MODELS, &"PowerStrip"))
	ShadeNet.fuse(self)
	led = ModelShelf.take(MODELS, &"StripLed")
	led.position = Vector3(-0.156, 0.021, 0.0145)
	led.material_override = Palette.mat(Palette.LED_GREEN, 3.0)
	add_child(led)
	var number := Shapes.label(str(circuit + 1), 40, Palette.INK)
	number.pixel_size = 0.003
	number.position = Vector3(-0.22, 0.1, 0)
	number.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	add_child(number)


## Lage eines Steckers in Weltkoordinaten: +Y aus der Dose heraus, +Z (sein Kabel) quer zur Leiste
## auf der Seite, auf der das Gerät steht.
func plug_at(index: int, device: Vector3) -> Transform3D:
	var side := 1.0 if to_local(device).z >= 0.0 else -1.0
	var local := Transform3D(Basis(Vector3.UP, 0.0 if side > 0.0 else PI), Vector3(SOCKETS[posmod(index, SOCKETS.size())], SOCKET_Y, 0))
	return global_transform * local


## Dose, die einer Stelle entlang der Leiste (lokal x) am nächsten ist.
func socket_near(x: float) -> int:
	var best := 0
	for i in SOCKETS.size():
		if absf(SOCKETS[i] - x) < absf(SOCKETS[best] - x):
			best = i
	return best


func _physics_process(_delta: float) -> void:
	_wait -= 1
	if _wait <= 0:
		set_physics_process(false)
		_lay_cord()


## Kabel der Leiste zur Wand; ohne Wand in Reichweite endet es hinter der Leiste auf dem Boden.
func _lay_cord() -> void:
	var from := to_global(Vector3(0, WALL_Y, 0))
	var query := PhysicsRayQueryParameters3D.create(from, from - global_basis.z * WALL_REACH, 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	var end := Vector3(CORD.x, FLOOR_Y + CableShape.RADIUS, -0.5)
	var end_dir := Vector3.BACK
	if not hit.is_empty():
		var wall := ModelShelf.take(MODELS, &"WallSocket")
		wall.position = to_local(hit.position)
		add_child(wall)
		var plug := ModelShelf.take(MODELS, &"Plug")
		# +Y des Steckers zeigt von der Wand weg (lokal +Z), sein Kabel (+Z) nach unten
		plug.transform = Transform3D(Basis(Vector3.RIGHT, Vector3.BACK, Vector3.DOWN), wall.position + Vector3(0, 0, 0.012))
		add_child(plug)
		end = plug.transform * PLUG_CORD
		end_dir = Vector3.DOWN
	var cord := MeshInstance3D.new()
	cord.mesh = CableShape.mesh(CableShape.path(CORD, Vector3.RIGHT, end, end_dir, FLOOR_Y))
	cord.material_override = Palette.mat(Palette.INK)
	add_child(cord)
