class_name ItemVisual
## Aussehen der Gegenstände: Modelle aus assets/models/items.glb (tools/blender/build_items.py).
## Jedes Modell heißt wie die id des Gegenstands. Die Vorderseite zeigt nach −Z, alles passt in die
## Box data.size um den Ursprung. Bewegliche Teile und Leuchten sind eigene Knoten:
## „Blades…“ an Ventilatoren, „Led…“ an Klimageräten (siehe GarageDevices).

const FILE := "items.glb"
## Weitere Dateien mit Gegenständen; ein Modell heißt überall wie die id seines Gegenstands
const FILES: Array[String] = [FILE, "gpus.glb", "servers.glb", "cooling.glb", "tools.glb", "boost.glb", "whiteboard.glb", "power.glb", "drinks.glb", "finds.glb", "turbines.glb", "treats.glb", "bar.glb", "mop.glb", "lost_finds.glb", "pizza.glb", "fish.glb", "fishing.glb", "taxi.glb"]
## Höhe der Schrift auf Kartons in m (kleiner, wenn der Name sonst nicht passt)
const NAME_HEIGHT := 0.05
## Drehung des Manometerzeigers von voll auf leer (rad)
const NEEDLE_EMPTY := TAU * 240.0 / 360.0


static func build(data: ItemData) -> Node3D:
	var root := ModelShelf.take(file_of(data.id), data.id)
	if root == null:
		# Noch kein Modell in Blender: schlichter Quader in den richtigen Maßen
		root = Shapes.box(data.size, data.color)
	else:
		tint(root, data.color)
		_print_name(root, String(TranslationServer.translate(data.display_name)))
	root.name = "Visual"
	return root


## Datei, in der das Modell liegt (FILE, wenn es noch keines gibt).
static func file_of(id: StringName) -> String:
	for file in FILES:
		if ModelShelf.has(file, id):
			return file
	return FILE


## Flächen „tint“, „tint_dark“ und „tint_light“ in der Farbe des Gegenstands.
static func tint(model: Node3D, color: Color) -> void:
	var swap := {
		"tint": Palette.mat(color),
		"tint_dark": Palette.mat(color.darkened(0.15)),
		"tint_light": Palette.mat(color.lightened(0.35)),
	}
	for mi in ModelLib.meshes(model):
		ModelLib.paint(mi, swap)


## Füllstand am Manometer (Unterteil „Needle…“; die Neigung um x gehört zum Modell und bleibt), z. B. an der Lachgasflasche,
## oder im Glas (Unterteile „Fill…<n>“ für n Schlucke, höchstens eines ist zu sehen).
static func show_fill(visual: Node3D, item: ItemInstance) -> void:
	if item and item.data is DrinkData:
		var left := (item.data as DrinkData).sips_left(item)
		for part: Node3D in visual.find_children("Fill*", "Node3D", true, false):
			part.visible = String(part.name).ends_with(str(left))
		return
	if item == null or not (item.data is BoostData):
		return
	var needle := visual.find_child("Needle*", true, false) as Node3D
	if needle:
		needle.rotation.z = NEEDLE_EMPTY * (1.0 - (item.data as BoostData).fill(item))


## Drehzahl eines Rotors in rad/s (steht als „spin“ im Modell).
static func spin(blades: Node3D, standard: float) -> float:
	return float((blades.get_meta("extras", {}) as Dictionary).get("spin", standard))


## Wo das Stromkabel aus dem Gerät kommt (steht als „cord“ im Modell), in dessen Koordinaten.
static func cord(visual: Node3D) -> Vector3:
	var at: Array = (visual.get_meta("extras", {}) as Dictionary).get("cord", [0.0, 0.0, 0.0])
	return Vector3(at[0], at[1], at[2])


## Stellen der GPU-Leuchten an der Blende eines Servers (stehen als „leds“ im Modell), je Platz eine,
## in dessen Koordinaten. Leer, wenn das Modell keine eigenen Stellen nennt.
static func leds(visual: Node3D) -> PackedVector3Array:
	var at: Array = (visual.get_meta("extras", {}) as Dictionary).get("leds", [])
	var out := PackedVector3Array()
	for i in range(0, at.size() - 2, 3):
		out.append(Vector3(at[i], at[i + 1], at[i + 2]))
	return out


## Name auf Kartons drucken. Die Stellen stehen als „labels“ im Modell: x, y, z, Drehung, Breite.
static func _print_name(root: Node3D, text: String) -> void:
	var places: Array = (root.get_meta("extras", {}) as Dictionary).get("labels", [])
	for i in range(0, places.size(), 5):
		var label := Shapes.label(text, 48)
		label.outline_size = 0
		label.double_sided = false
		var font := ThemeDB.fallback_font
		var size := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, label.font_size)
		label.pixel_size = minf(NAME_HEIGHT / size.y, float(places[i + 4]) / size.x)
		label.position = Vector3(places[i], places[i + 1], places[i + 2])
		label.rotation.y = places[i + 3]
		root.add_child(label)
