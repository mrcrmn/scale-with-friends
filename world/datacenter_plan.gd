class_name DatacenterPlan
extends RefCounted
## Grundriss des Rechenzentrums auf dem Bauplatz „Data Center Site“, ohne Nodes. Ursprung = Mitte des
## Gebäudebodens, das Tor zeigt nach +Z zur Zufahrt. Dieselben Maße stehen in
## tools/blender/build_datacenter.py.

const ORIGIN := Vector3(-448.0, 12.0, -529.0)   ## fünf Meter hinter der Mitte des Bauplatzes: vorn bleibt Hof
const INNER := Vector3(36.0, 7.0, 28.0)         ## lichte Maße
const WALL := 0.3
const DOOR_WIDTH := 5.0
const DOOR_HEIGHT := 4.0
const LANE := 2.9                               ## halbe Breite der Gasse in der Mitte, dort passt der Van durch

## Reihen: links und rechts der Gasse je zwei nebeneinander, sechs hintereinander, Front nach +Z
const COLS: Array[float] = [-5.8, 5.8, -11.55, 11.55]
const BACK_Z := -12.4
const PITCH := 3.9
const LINES := 6

## Anlagen im Hof (Mitte, halbe Kantenlängen in x und z)
const PARCEL_SPOT := Vector3(5.6, 0.35, 16.4)
const TRAFO := Rect2(-41.0, -9.0, 17.0, 16.0)
const CHILLERS: Array[Vector2] = [Vector2(27.5, -8.0), Vector2(27.5, 1.5)]
const CHILLER := Vector3(5.0, 3.0, 7.6)
const FENCE := Rect2(-43.0, -23.5, 86.0, 47.0)  ## Bauzaun

## Baustufen nach Fortschritt: ab wann welcher Teil des Modells steht
const SLAB := &"slab"
const STEEL := &"steel"
const WALLS := &"walls"
const ROOF := &"roof"
const YARD := &"yard"
const DONE := &"done"
const STAGES := {SLAB: 0.12, STEEL: 0.3, WALLS: 0.52, ROOF: 0.7, YARD: 0.85, DONE: 1.0}


## Platz n = 0…23: vorn an der Gasse zuerst, dann die äußeren Spalten.
static func row_place(n: int) -> Transform3D:
	var inner := n < LINES * 2
	var line := (n % (LINES * 2)) / 2
	var col := (0 if inner else 2) + n % 2
	return Transform3D(Basis(), Vector3(COLS[col], 0.0, BACK_Z + PITCH * line))


## Welche Teile bei diesem Fortschritt stehen.
static func standing(progress: float) -> Array[StringName]:
	var out: Array[StringName] = []
	for s: StringName in STAGES:
		if progress >= float(STAGES[s]):
			out.append(s)
	return out


## Wie weit ein Teil gewachsen ist, 0–1: Stahl und Wände wachsen sichtbar bis zur nächsten Stufe.
static func grown(part: StringName, progress: float) -> float:
	var keys := STAGES.keys()
	var i := keys.find(part)
	if i < 0 or i + 1 >= keys.size():
		return 1.0 if progress >= float(STAGES.get(part, 1.0)) else 0.0
	var from := float(STAGES[part])
	return clampf((progress - from) / (float(STAGES[keys[i + 1]]) - from), 0.0, 1.0)


## Liegt dieser Weltpunkt im Gebäude?
static func inside(p: Vector3) -> bool:
	var q := p - ORIGIN
	return absf(q.x) < INNER.x * 0.5 and absf(q.z) < INNER.z * 0.5 and q.y > -1.0 and q.y < INNER.y
