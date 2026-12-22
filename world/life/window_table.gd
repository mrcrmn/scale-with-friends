class_name WindowTable
extends RefCounted
## Tabelle aller Fenster für die Shader in world/life: je Fenster acht Zeilen mit Zimmer, Vorhang,
## Lichtzeiten und Bewohnern (Aufbau: room_window.gdshader). Fenster 0 ist der Standard für alles,
## was keine Geschichte hat: ein unbeleuchtetes Wohnzimmer.

const WIDTH := 1024
const ROWS := 8
## Scheibe je Bauteil: links, unten, rechts, oben
const PANES := {
	&"wall_window": Vector4(-0.6, 1.0, 0.6, 2.3), &"wall_shutter": Vector4(-0.5, 1.0, 0.5, 2.3), &"wall_double": Vector4(-0.9, 0.85, 0.9, 2.25),
	&"wall_small": Vector4(-0.31, 1.4, 0.31, 2.15), &"wall_tall": Vector4(-0.57, 0.1, 0.57, 2.27), &"wall_office": Vector4(-1.13, 0.97, 1.13, 2.38),
	&"wall_shop": Vector4(-1.25, 0.5, 1.25, 2.6), &"wall_door": Vector4(-0.4, 1.2, 0.4, 2.1), &"wall_door_porch": Vector4(-0.4, 1.2, 0.4, 2.1),
	&"gable_end": Vector4(-0.34, 0.71, 0.34, 1.39), &"gable_square": Vector4(-0.42, 0.5, 0.42, 1.4), &"dormer": Vector4(-0.4, 1.08, 0.4, 1.8),
	&"hall_window": Vector4(-1.3, 3.8, 1.3, 4.9), &"hall_door": Vector4(-1.3, 0.0, 1.3, 4.0), &"signboard": Vector4(-1.0, 0.0, 1.0, 1.0),
}

var count := 0
var _cells := PackedVector4Array()        ## ROWS Einträge je Fenster


func _init() -> void:
	add({})


## Fenster eintragen, liefert seine Nummer. Fehlende Angaben sind harmlos: dunkel, leer, offen.
func add(w: Dictionary) -> int:
	var lamp: Vector4 = w.get("lamp", Vector4.ZERO)
	var tv: Vector2 = w.get("tv", Vector2.ZERO)
	var shut: Vector2 = w.get("shut", Vector2.ZERO)
	var seen: Vector2 = w.get("seen", Vector2.ZERO)
	var cat: Vector2 = w.get("cat", Vector2(0.0, 24.0))
	var porch: Vector2 = w.get("porch", Vector2.ZERO)
	_cells.append_array([
		Vector4(w.get("room", 0), 1.0 if w.get("mirror", false) else 0.0, w.get("ground", 0.0), w.get("scale", 1.0)),
		w.get("pane", PANES[&"wall_window"]),
		Vector4(w.get("drape", 0), pack(w.get("cloth", Color.WHITE)), w.get("sill", -1), w.get("sill_x", 0.0)),
		lamp,
		Vector4(tv.x, tv.y, shut.x, shut.y),
		Vector4(w.get("cast", -1), pack(w.get("skin", Color.WHITE)), pack(w.get("hat", Color.WHITE)), float(w.get("move", 0)) + clampf(w.get("place", 0.5), 0.0, 0.99)),
		Vector4(seen.x, seen.y, cat.x, cat.y),
		Vector4(porch.x, porch.y, w.get("seed", 0.0), 1.0 if w.get("upset", false) else 0.0),
	])
	count += 1
	return count - 1


func cell(index: int, row: int) -> Vector4:
	return _cells[index * ROWS + row]


func texture() -> ImageTexture:
	var blocks := ceili(float(count) / WIDTH)
	var data := PackedFloat32Array()
	data.resize(WIDTH * ROWS * blocks * 4)
	for i in count:
		for row in ROWS:
			var v := _cells[i * ROWS + row]
			var at := ((i / WIDTH * ROWS + row) * WIDTH + i % WIDTH) * 4
			for k in 4:
				data[at + k] = v[k]
	return ImageTexture.create_from_image(Image.create_from_data(WIDTH, ROWS * blocks, false, Image.FORMAT_RGBAF, data.to_byte_array()))


## Farbe (Palettenton) als ganze Zahl für den Shader, schon in der natürlichen Fassung. Nie 0: Das
## heißt im Shader „keine Farbe“.
static func pack(c: Color) -> float:
	var n := Palette.natural(c)
	return maxf(1.0, float((n.r8 << 16) | (n.g8 << 8) | n.b8))


## Zusatzdaten eines Bauteils für die MultiMesh (INSTANCE_CUSTOM).
static func custom(index: int, door := Color.TRANSPARENT, fresh := Color.TRANSPARENT, style := 0, edge := 0.0) -> Color:
	return Color(index, pack(door) if door.a > 0.0 else 0.0, pack(fresh) if fresh.a > 0.0 else 0.0, float(style) + clampf(edge, 0.0, 0.999))
