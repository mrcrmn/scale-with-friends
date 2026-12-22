class_name YardPlan
extends RefCounted
## Was an den Außenwänden der Garage, am Haus Nr. 42 und im Garten dahinter steht. Ohne Nodes.
## Wandstücke haben ihren Ursprung am Boden auf der Wandfläche und zeigen von der Wand weg, der Rest
## steht frei im Garten. Modelle: tools/blender/build_yard.py, Beschriftung und Maße gehören zusammen.

const YARD := "yard.glb"
const HOMES := "homes_decor.glb"

## Außenmaße: Garage um den Ursprung, das Haus schließt links an (wie in Garage._build_body)
const HALF := Vector2(Garage.INNER.x * 0.5 + Garage.WALL, Garage.INNER.z * 0.5 + Garage.WALL)
const HOUSE := Rect2(-HALF.x - 9.0, -5.6, 9.0, 10.0)
## So weit steht der Haussockel vor; was am Haus auf dem Boden steht, rückt darum ab
const PLINTH := 0.06
const SILL := 0.17                     ## Fensterbank, davor steht die Bank
## Um Haus und Garage bleibt mindestens so viel Platz zum Laufen
const PATH := 1.2

const CREAM := Color("ece3d2")
const TEAL := Color("4f9a94")
const RED := Color("d9594c")
const GINGER := Color("d98a4a")

const SHED := Vector2(2.4, -11.2)
const SHED_TURN := 160.0
const SOCKET := 1.9                    ## x der Steckdose an der Garagenrückwand
const FIRE := Vector2(-9.6, -11.6)

## Grundflächen im Modell (x, z); was fehlt, hängt an der Wand und braucht keinen Boden
const FEET := {
	&"rad": Rect2(-0.31, -0.87, 0.62, 1.78), &"scrap_shelf": Rect2(-1.0, -0.68, 2.0, 0.68), &"tires_mixed": Rect2(-0.36, -0.31, 0.74, 0.68),
	&"ac_bucket": Rect2(0.02, -0.46, 0.36, 0.36), &"rain_barrel": Rect2(-0.32, -0.83, 0.64, 0.83), &"heat_house": Rect2(-0.9, -0.76, 1.8, 0.76),
	&"log_pile": Rect2(-0.94, -0.8, 1.88, 1.49), &"porch_bench": Rect2(-0.65, -0.01, 1.3, 0.56), &"rose_trellis": Rect2(-1.15, -0.6, 2.3, 0.6),
	&"cellar_window": Rect2(-0.5, -0.38, 1.0, 0.38), &"server_shed": Rect2(-1.13, -1.65, 2.26, 2.56), &"chassis_bed": Rect2(-1.15, -0.5, 2.3, 0.9),
	&"data_compost": Rect2(-0.56, -0.58, 1.12, 1.14), &"wheelbarrow": Rect2(-0.33, -0.8, 0.68, 1.65), &"watering_can": Rect2(-0.12, -0.4, 0.24, 0.66),
	&"sunflowers": Rect2(-0.54, -0.28, 1.16, 0.55), &"fire_bowl": Rect2(-0.76, -0.76, 1.52, 1.52), &"camp_chair": Rect2(-0.34, -0.3, 0.68, 0.67),
	&"OldChair": Rect2(-0.36, -0.36, 0.72, 0.72), &"pitch_box": Rect2(-0.45, -0.52, 0.9, 0.74), &"team_laundry": Rect2(-1.94, -0.45, 3.88, 0.9),
}

## Kollision: [Mitte, Maße] im Modell
const SOLIDS := {
	&"rad": [[Vector3(0, 0.48, 0), Vector3(0.34, 0.95, 1.6)]],
	&"scrap_shelf": [[Vector3(0, 0.95, -0.31), Vector3(1.95, 1.9, 0.6)]],
	&"tires_mixed": [[Vector3(0, 0.5, 0), Vector3(0.66, 1.0, 0.6)]],
	&"ac_bucket": [[Vector3(0, 1.6, -0.24), Vector3(0.94, 0.66, 0.44)]],
	&"rain_barrel": [[Vector3(0, 0.6, -0.42), Vector3(0.6, 1.2, 0.66)]],
	&"heat_house": [[Vector3(0, 0.6, -0.36), Vector3(1.8, 1.2, 0.72)]],
	&"log_pile": [[Vector3(0, 0.6, 0.29), Vector3(1.75, 1.2, 0.6)], [Vector3(0.32, 0.18, -0.52), Vector3(0.36, 0.36, 0.36)]],
	&"porch_bench": [[Vector3(0, 0.24, 0.27), Vector3(1.3, 0.48, 0.5)]],
	&"server_shed": [[Vector3(0, 1.2, 0), Vector3(2.2, 2.4, 1.78)], [Vector3(0.90, 1.0, -1.27), Vector3(0.42, 1.8, 0.7)]],
	&"chassis_bed": [[Vector3(0, 0.25, 0), Vector3(2.2, 0.5, 0.76)]],
	&"data_compost": [[Vector3(0, 0.46, 0), Vector3(1.1, 0.92, 1.1)]],
	&"wheelbarrow": [[Vector3(0, 0.33, 0), Vector3(0.6, 0.66, 1.3)]],
	&"fire_bowl": [[Vector3(0, 0.25, 0), Vector3(0.8, 0.5, 0.8)]],
	&"camp_chair": [[Vector3(0, 0.25, 0), Vector3(0.6, 0.5, 0.6)]],
	&"OldChair": [[Vector3(0, 0.25, 0), Vector3(0.5, 0.5, 0.5)]],
	&"pitch_box": [[Vector3(0, 0.2, 0), Vector3(0.58, 0.4, 0.44)]],
	&"team_laundry": [[Vector3(-1.86, 0.95, 0), Vector3(0.12, 1.9, 0.12)], [Vector3(1.86, 0.95, 0), Vector3(0.12, 1.9, 0.12)]],
}

## Schilder: Mitte der Tafelvorderseite im Modell, Neigung (Grad), Breite, Text, Schriftgröße, Farbe
const SIGNS := {
	&"ac_bucket": [Vector3(0.335, 1.575, -0.455), 4.0, 0.21, "DO NOT\nUNPLUG", 12, Color("2b2a33")],
	&"rain_barrel": [Vector3(0, 0.76, -0.789), -3.0, 0.42, "LIQUID\nCOOLING v0.1", 18, Color("2f6fb0")],
	&"heat_house": [Vector3(-0.30, 0.36, -0.739), 2.0, 0.62, "HEATED BY INFERENCE", 16, Color("43301f")],
	&"server_shed": [Vector3(0.24, 2.13, -0.929), 5.0, 0.92, "SERVER ROOM B", 32, Color("2b2a33")],
	&"outage_board": [Vector3(0, 0, -0.040), 0.0, 0.66, "DAYS WITHOUT\nOUTAGE: 0", 32, Color("2b2a33")],
	&"chassis_bed": [Vector3(-0.37, 0.80, -0.495), -4.0, 0.46, "ROOT SERVER", 20, Color("43301f")],
	&"data_compost": [Vector3(0.02, 0.60, -0.564), -3.0, 0.62, "TRAINING DATA", 24, Color("3c7a46")],
	&"pitch_box": [Vector3(0, 0.19, -0.219), 0.0, 0.36, "OLD PITCH\nDECKS", 14, Color("b8352c")],
}

## Lampengläser: Stück → Ort im Modell
const LAMPS := {&"server_shed": Vector3(-0.62, 1.93, -1.08), &"yard_lamp": Vector3(0, -0.05, -0.24)}

var pieces: Array[Dictionary] = []     ## {"model", "file", "xf", "tint", "corner"}
var embers: Transform3D                ## Glut in der Feuerschale

var _spots: DecorSpots


func _init(spots: DecorSpots) -> void:
	_spots = spots
	_right_wall()
	_garage_back()
	_house_back()
	_house_left()
	_shed_corner()
	_fire_corner()


## Rechte Garagenwand (+X), Modell +X zeigt zur Straße.
func _right_wall() -> void:
	const C := &"workshop"
	_wall(C, &"ladder_hooks", Vector2(HALF.x, 2.45), -90)
	_free(C, &"rad", Vector2(HALF.x + 0.40, 1.80), 3, TEAL, "city_decor.glb")
	_wall(C, &"ac_bucket", Vector2(HALF.x, 0.05), -90, CREAM)
	_wall(C, &"scrap_shelf", Vector2(HALF.x + PLINTH, -1.95), -90)
	_free(C, &"tires_mixed", Vector2(HALF.x + 0.44, -3.55), 70, Color.WHITE, "variants_props.glb")


## Garagenrückwand (-Z); das Fenster liegt bei x 0 bis 1,25.
func _garage_back() -> void:
	const C := &"greenhouse"
	_wall(C, &"rain_barrel", Vector2(3.0, -HALF.y), 0)
	_wall(C, &"power_cord", Vector2(SOCKET, -HALF.y), 0)
	_wall(C, &"heat_house", Vector2(-1.75, -HALF.y - PLINTH), 0)


func _house_back() -> void:
	const C := &"porch"
	var z := HOUSE.position.y
	_wall(C, &"cellar_window", Vector2(-10.6, z - PLINTH), 0)
	_free(C, &"log_pile", Vector2(-8.2, z - PLINTH - 0.70), 0, Color.WHITE, HOMES)
	_wall(C, &"wok_dish", Vector2(-8.2, z), 0, Color.WHITE, 3.45)
	_free(C, &"porch_bench", Vector2(-5.8, z - SILL), 180, TEAL, "stories.glb")
	var seat := pieces[-1].xf as Transform3D
	_on(C, &"cat_loaf", seat * Transform3D(Basis(Vector3.UP, 0.5).scaled(Vector3.ONE * 1.25), Vector3(0.28, 0.46, 0.27)), GINGER, "stories.glb")
	_on(C, &"mug", seat * Transform3D(Basis(Vector3.UP, 2.2), Vector3(-0.42, 0.46, 0.30)), RED, "garage_decor.glb")
	_wall(C, &"yard_lamp", Vector2(-4.35, z), 0, Color.WHITE, 2.2)


## Linke Hauswand (-X), zwischen den beiden Fenstern.
func _house_left() -> void:
	const C := &"roses"
	_wall(C, &"rose_trellis", Vector2(HOUSE.position.x - PLINTH, -0.6), 90)
	_wall(C, &"cellar_window", Vector2(HOUSE.position.x - PLINTH, 2.0), 90)


## Hinten rechts: Schuppen, Kompost und Hochbeete.
func _shed_corner() -> void:
	const C := &"shed"
	_free(C, &"server_shed", SHED, SHED_TURN, TEAL)
	_on(C, &"outage_board", (pieces[-1].xf as Transform3D) * Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(-1.104, 1.34, -0.05)), Color.WHITE, YARD)
	_free(C, &"data_compost", Vector2(0.05, -12.1), 172)
	_free(C, &"chassis_bed", Vector2(-2.1, -12.0), 183)
	_free(C, &"sunflowers", Vector2(-2.3, -12.95), 180, Color.WHITE, HOMES)
	_free(C, &"wheelbarrow", Vector2(-4.2, -11.7), 145, RED, HOMES)
	_free(C, &"watering_can", Vector2(-0.75, -11.25), 200, TEAL, HOMES)


## Hinten links: Feuerschale mit zwei Stühlen, daneben die Wäsche.
func _fire_corner() -> void:
	const C := &"fire"
	_free(C, &"fire_bowl", FIRE, 0)
	embers = _spots.ground(FIRE).translated_local(Vector3(0, 0.26, 0)).scaled_local(Vector3.ONE * 0.8)
	_facing(C, &"camp_chair", FIRE + Vector2(-1.22, -0.72), FIRE, RED, "outdoor_decor.glb")
	_facing(C, &"OldChair", FIRE + Vector2(0.92, -1.14), FIRE, Color.WHITE, "hall_decor.glb")
	_free(C, &"pitch_box", FIRE + Vector2(1.65, 0.05), 168)
	_free(C, &"team_laundry", Vector2(-14.6, -9.2), 212)


## Orte der Lampengläser und Richtung von der Wand weg.
func lamps() -> Array[Array]:
	var out: Array[Array] = []
	for p in pieces:
		if LAMPS.has(p.model):
			var xf: Transform3D = p.xf
			out.append([xf * (LAMPS[p.model] as Vector3), -xf.basis.z])
	return out


## Schilder als {"text", "xf", "width", "size", "color"}, die Schrift zeigt von der Tafel weg.
func signs() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for p in pieces:
		if not SIGNS.has(p.model):
			continue
		var s: Array = SIGNS[p.model]
		var face := Transform3D(Basis(Vector3.BACK, deg_to_rad(s[1])) * Basis(Vector3.UP, PI), s[0]).translated_local(Vector3(0, 0, 0.006))
		out.append({"text": s[3], "xf": (p.xf as Transform3D) * face, "width": s[2], "size": s[4], "color": s[5]})
	return out


## Grundfläche als gedrehtes Rechteck {"c", "h", "u"} (wie GardenPlan.overlap); leer, wenn das Stück hängt.
static func footprint(p: Dictionary) -> Dictionary:
	if not FEET.has(p.model):
		return {}
	var r: Rect2 = FEET[p.model]
	var xf: Transform3D = p.xf
	var c := xf * Vector3(r.get_center().x, 0, r.get_center().y)
	return {"c": Vector2(c.x, c.z), "h": r.size * 0.5, "u": Vector2(xf.basis.x.x, xf.basis.x.z).normalized()}


## An eine Wand: at auf der Wandfläche, Drehung in Grad, up = Höhe über dem Boden.
func _wall(corner: StringName, model: StringName, at: Vector2, turn: float, tint := Color.WHITE, up := 0.0) -> void:
	_on(corner, model, _spots.ground(at, deg_to_rad(turn)).translated(Vector3.UP * up), tint, YARD)


func _free(corner: StringName, model: StringName, at: Vector2, turn: float, tint := Color.WHITE, file := YARD) -> void:
	_on(corner, model, _spots.ground(at, deg_to_rad(turn)), tint, file)


## Vorderseite (-Z) zum Ziel.
func _facing(corner: StringName, model: StringName, at: Vector2, to: Vector2, tint: Color, file: String) -> void:
	var d := to - at
	_free(corner, model, at, rad_to_deg(atan2(-d.x, -d.y)), tint, file)


func _on(corner: StringName, model: StringName, xf: Transform3D, tint: Color, file: String) -> void:
	pieces.append({"model": model, "file": file, "xf": xf, "tint": tint, "corner": corner})
