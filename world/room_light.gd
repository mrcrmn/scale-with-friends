class_name RoomLight
extends RefCounted
## Umgebungslicht für Innenräume: Ohne eigene Zone leuchtet der Himmel durch die Wände, und
## alles wirkt gleichmäßig hell. Eine ReflectionProbe ersetzt ihn im Raum durch ein ruhiges,
## warmes Grundlicht; den Rest machen die Lampen und das Tor.

const COLOR := Color("fff0dc")
const GROUP := &"room_lights"


## size und center: lichte Maße des Raums (lokal). energy: Grundhelligkeit.
static func add(room: Node3D, size: Vector3, center: Vector3, energy := 0.3) -> ReflectionProbe:
	var p := ReflectionProbe.new()
	p.name = "Raumlicht"
	p.size = size
	p.position = center
	p.interior = true
	p.ambient_mode = ReflectionProbe.AMBIENT_COLOR
	p.ambient_color = COLOR
	p.ambient_color_energy = energy
	p.blend_distance = 0.4
	p.intensity = 0.4
	p.max_distance = 30.0
	p.update_mode = ReflectionProbe.UPDATE_ONCE
	p.add_to_group(GROUP)
	room.add_child(p)
	return p


## Alle Räume neu aufnehmen. Entsteht die Welt hinter dem Ladebildschirm, während die Bühne des Menüs gerade
## verschwindet, können in der ersten Aufnahme Reste davon stehen: Dann war die ganze Garage blau oder rosa.
static func refresh(tree: SceneTree) -> void:
	for p: ReflectionProbe in tree.get_nodes_in_group(GROUP):
		p.max_distance += 0.01      # nur eine Änderung löst eine neue Aufnahme aus
