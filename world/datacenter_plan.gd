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

## Anlagen im Hof (Rechtecke von oben, Mitten der Freikühler)
const PARCEL_SPOT := Vector3(5.6, 0.35, 16.4)
const LAPTOP := Vector3(-12.6, 0.82, 11.11)     ## Mitte des Pults im Leitstand, Bildschirm zu den Stühlen
const TRAFO := Rect2(-41.0, -9.0, 17.0, 16.0)
const CHILLERS: Array[Vector2] = [Vector2(-39.0, 15.5), Vector2(-32.5, 15.5)]
const CHILLER := Vector3(5.0, 3.0, 7.6)
const FENCE := Rect2(-43.0, -23.5, 86.0, 47.0)  ## Bauzaun
const LOT := Rect2(-44.0, -24.0, 88.0, 57.4)    ## Grundstückszaun des fertigen Hauses
const GATE_HALF := 6.5                          ## halbe Breite der Einfahrt in der Mitte der Vorderseite

## Vier Stellplätze für Turbinen-Anhänger (Etappe 3) auf der freien Ostseite. Lokal zum Gebäude,
## Ursprung am Boden in der Mitte des Anhängers, −Z ist die Fahrtrichtung beim Hineinfahren.
## Durchfahrt statt Rangieren: von vorn hinein, abkuppeln, hinter dem Haus herum wieder hinaus
## (trailer_route). Ostseite, Rückseite und Vorhof bleiben deshalb frei.
const TRAILER := Vector2(2.6, 7.0)              ## Platz je Anhänger samt Deichsel (Breite, Länge)
const TRAILER_PADS: Array[Transform3D] = [
	Transform3D(Basis.IDENTITY, Vector3(24.0, 0.0, 0.0)), Transform3D(Basis.IDENTITY, Vector3(28.6, 0.0, 0.0)),
	Transform3D(Basis.IDENTITY, Vector3(33.2, 0.0, 0.0)), Transform3D(Basis.IDENTITY, Vector3(37.8, 0.0, 0.0))]
## Vorderseite des Anschlusskastens an der Ostwand, Blick nach +X: Hier enden ihre Kabel.
const FEED_POINT := Vector3(18.9, 1.1, 0.0)
const DRIVE_Z := 23.5                           ## Mitte der Querfahrt im Vorhof
const LANE_Z := -19.0                           ## Mitte der Fahrt hinter dem Haus
const LANE_X := -21.2                           ## Mitte der Fahrt zwischen Haus und Trafo

## Baustufen nach Fortschritt: ab wann welcher Teil des Modells steht
const SLAB := &"slab"
const STEEL := &"steel"
const WALLS := &"walls"
const ROOF := &"roof"
const YARD := &"yard"
const DONE := &"done"
const STAGES := {SLAB: 0.12, STEEL: 0.3, WALLS: 0.52, ROOF: 0.7, YARD: 0.85, DONE: 1.0}

## Teile des Modells je Baustufe. Sie kommen gleichmäßig verteilt bis zur nächsten Stufe dazu.
const PARTS := {
	SLAB: ["Slab"], STEEL: ["Steel0", "Steel1", "Steel2", "Steel3"], WALLS: ["Wall0", "Wall1", "Wall2", "Wall3"],
	ROOF: ["Openings", "Roof", "RoofKit"], YARD: ["Yard", "Trafo", "Pipes", "Chillers"],
	DONE: ["Room", "Mains", "Lamps", "Screen", "Control", "Fittings", "Fence", "Extras"]}
## Was in der Halle steht und nur gezeichnet wird, wenn man hineinsehen kann
const INDOORS: Array[String] = ["Room", "Mains", "Lamps", "Screen", "Control", "Fittings"]
## Baustelle: von–bis Fortschritt; danach ist das Teil wieder weg
const SITE_PARTS := {
	"SiteGround": [0.0, 0.12], "SiteFence": [0.0, 1.0], "SiteBoard": [0.0, 1.0], "SiteCabins": [0.0, 1.0],
	"SitePile": [0.04, 0.96], "SiteDigger": [0.0, 0.4], "SiteCrane": [0.06, 0.86], "SiteStacks": [0.1, 0.84],
	"SiteScaffold": [0.38, 0.8]}
const BOARD_SPOT := Vector3(13.5, 0.0, 25.8)    ## Bauschild an der Zufahrt
const CRANE := Vector3(0.0, 0.0, -19.6)
const POLE := Vector3(-41.0, 0.0, -46.0)        ## Mast zwischen Umspannwerk und Trafo
const STELE := Vector3(9.5, 0.0, 33.4)          ## Stein mit dem Firmenlogo am Tor
const DUCK := 3.8                               ## m Durchfahrtshöhe unter der Rohrbrücke im Westen
const BODY_HEIGHT := 1.2                       ## so hoch ist ein Blob, der Platz machen muss
## Portal des Umspannwerks, an dem die Freileitung zum Rechenzentrum beginnt (dritte Spalte in build_substation)
const PORTAL := Vector3(-47.0, 0.0, -85.5)

## Kollision je Teil: [Mitte, Größe]. SitePile nimmt sein Netz.
const SOLIDS := {
	"Steel0": [[Vector3(-17.8, 3.2, -13.75), Vector3(0.4, 6.4, 0.4)], [Vector3(17.8, 3.2, -13.75), Vector3(0.4, 6.4, 0.4)],
		[Vector3(-17.8, 3.2, -9.2), Vector3(0.4, 6.4, 0.4)], [Vector3(17.8, 3.2, -9.2), Vector3(0.4, 6.4, 0.4)]],
	"Steel1": [[Vector3(-17.8, 3.2, -4.6), Vector3(0.4, 6.4, 0.4)], [Vector3(17.8, 3.2, -4.6), Vector3(0.4, 6.4, 0.4)],
		[Vector3(-17.8, 3.2, 0.0), Vector3(0.4, 6.4, 0.4)], [Vector3(17.8, 3.2, 0.0), Vector3(0.4, 6.4, 0.4)]],
	"Steel2": [[Vector3(-17.8, 3.2, 4.6), Vector3(0.4, 6.4, 0.4)], [Vector3(17.8, 3.2, 4.6), Vector3(0.4, 6.4, 0.4)],
		[Vector3(-17.8, 3.2, 9.2), Vector3(0.4, 6.4, 0.4)], [Vector3(17.8, 3.2, 9.2), Vector3(0.4, 6.4, 0.4)]],
	"Steel3": [[Vector3(-17.8, 3.2, 13.75), Vector3(0.4, 6.4, 0.4)], [Vector3(17.8, 3.2, 13.75), Vector3(0.4, 6.4, 0.4)]],
	"Openings": [[Vector3(-3.5, 2.75, 14.8), Vector3(0.62, 5.5, 1.12)], [Vector3(3.5, 2.75, 14.8), Vector3(0.62, 5.5, 1.12)],
		[Vector3(0.0, 5.06, 14.8), Vector3(7.5, 1.4, 1.1)]],
	"Roof": [[Vector3(0.0, 7.12, 0.0), Vector3(37.2, 0.3, 29.2)]],
	"Yard": [[Vector3(18.6, 1.2, 0.0), Vector3(0.65, 2.4, 1.9)]],
	"Trafo": [[Vector3(-41.0, 1.15, -1.0), Vector3(0.12, 2.3, 16.0)], [Vector3(-24.0, 1.15, -1.0), Vector3(0.12, 2.3, 16.0)],
		[Vector3(-32.5, 1.15, -9.0), Vector3(17.0, 2.3, 0.12)], [Vector3(-32.5, 1.15, 7.0), Vector3(17.0, 2.3, 0.12)],
		[Vector3(-35.6, 1.7, -5.0), Vector3(3.6, 3.4, 3.2)], [Vector3(-35.6, 1.7, 2.6), Vector3(3.6, 3.4, 3.2)],
		[Vector3(-28.0, 1.65, -1.0), Vector3(3.6, 3.3, 8.0)], [Vector3(-18.58, 1.1, -1.0), Vector3(0.56, 2.2, 1.6)]],
	"Chillers": [[Vector3(-39.0, 1.65, 15.5), Vector3(5.2, 3.3, 7.8)], [Vector3(-32.5, 1.65, 15.5), Vector3(5.2, 3.3, 7.8)]],
	"Pipes": [[Vector3(-33.2, 0.45, 9.61), Vector3(16.8, 0.9, 1.1)], [Vector3(-24.8, 2.2, 9.61), Vector3(1.4, 4.4, 1.7)],
		[Vector3(-21.2, 4.3, 9.61), Vector3(6.0, 0.9, 1.7)]],
	"Screen": [[Vector3(0.0, 0.1, -13.15), Vector3(6.4, 0.2, 1.5)], [Vector3(1.9, 0.75, -12.9), Vector3(0.7, 1.1, 0.5)]],
	"Control": [[Vector3(-12.68, 0.025, 12.04), Vector3(10.55, 0.05, 3.9)], [Vector3(-12.68, 1.24, 10.1), Vector3(10.55, 2.48, 0.16)],
		[Vector3(-12.6, 0.435, 11.2), Vector3(6.6, 0.77, 1.3)], [Vector3(-16.2, 0.3, 13.35), Vector3(2.1, 0.6, 0.8)],
		[Vector3(-8.6, 0.6, 13.65), Vector3(2.0, 1.2, 0.64)], [Vector3(-14.0, 0.55, 12.25), Vector3(0.55, 1.1, 0.55)],
		[Vector3(-11.1, 0.55, 12.4), Vector3(0.55, 1.1, 0.55)], [Vector3(-17.35, 0.4, 11.0), Vector3(0.5, 0.8, 0.5)],
		[Vector3(-7.85, 0.3, 10.6), Vector3(0.4, 0.6, 0.4)]],
	"Fittings": [[Vector3(17.56, 1.2, 0.0), Vector3(0.88, 2.4, 5.2)], [Vector3(-16.95, 0.8, -3.4), Vector3(1.8, 1.6, 5.3)],
		[Vector3(-17.45, 1.0, -10.85), Vector3(0.8, 2.0, 5.2)], [Vector3(7.0, 0.24, 13.76), Vector3(2.2, 0.48, 0.44)],
		[Vector3(12.6, 0.6, 12.9), Vector3(1.3, 1.2, 0.9)]],
	"Fence": [[Vector3(-44.0, 1.0, 4.7), Vector3(0.12, 2.0, 57.4)], [Vector3(44.0, 1.0, 4.7), Vector3(0.12, 2.0, 57.4)],
		[Vector3(0.0, 1.0, -24.0), Vector3(88.0, 2.0, 0.12)], [Vector3(-25.25, 1.0, 33.4), Vector3(37.5, 2.0, 0.12)],
		[Vector3(27.9, 1.0, 33.4), Vector3(32.2, 2.0, 0.12)], [Vector3(9.5, 1.65, 33.4), Vector3(4.2, 3.3, 0.7)],
		[Vector3(-6.5, 1.2, 33.4), Vector3(0.62, 2.4, 0.62)], [Vector3(6.5, 1.2, 33.4), Vector3(0.62, 2.4, 0.62)]],
	"Extras": [[Vector3(-15.8, 0.35, 15.6), Vector3(3.6, 0.7, 0.9)], [Vector3(-11.4, 0.35, 15.6), Vector3(3.6, 0.7, 0.9)],
		[Vector3(-12.8, 0.4, 18.8), Vector3(2.1, 0.8, 1.9)], [Vector3(-6.6, 0.4, 16.9), Vector3(2.1, 0.8, 1.5)],
		[Vector3(29.4, 0.9, 32.9), Vector3(1.3, 1.8, 0.12)], [Vector3(15.2, 1.2, 31.2), Vector3(0.3, 2.4, 0.3)],
		[Vector3(20.2, 1.2, 31.6), Vector3(0.3, 2.4, 0.3)], [Vector3(-13.6, 1.2, 31.2), Vector3(0.3, 2.4, 0.3)],
		[Vector3(-20.0, 1.2, 30.6), Vector3(0.3, 2.4, 0.3)], [Vector3(-27.0, 1.2, 31.4), Vector3(0.3, 2.4, 0.3)],
		[Vector3(-34.0, 1.2, 30.4), Vector3(0.3, 2.4, 0.3)], [Vector3(-40.4, 1.2, 31.2), Vector3(0.3, 2.4, 0.3)],
		[Vector3(-40.0, 1.2, 25.0), Vector3(0.3, 2.4, 0.3)]],
	"SiteFence": [[Vector3(-43.0, 1.0, 0.0), Vector3(0.12, 2.0, 47.0)], [Vector3(43.0, 1.0, 0.0), Vector3(0.12, 2.0, 47.0)],
		[Vector3(0.0, 1.0, -23.5), Vector3(86.0, 2.0, 0.12)], [Vector3(-24.75, 1.0, 23.5), Vector3(36.5, 2.0, 0.12)],
		[Vector3(24.75, 1.0, 23.5), Vector3(36.5, 2.0, 0.12)], [Vector3(-6.4, 1.0, 21.75), Vector3(0.5, 2.0, 3.5)],
		[Vector3(6.4, 1.0, 21.75), Vector3(0.5, 2.0, 3.5)]],
	"SiteBoard": [[Vector3(13.5, 2.35, 25.6), Vector3(6.0, 4.7, 0.5)]],
	"SiteCabins": [[Vector3(31.0, 2.7, 17.6), Vector3(6.1, 5.4, 2.6)], [Vector3(31.4, 1.2, 19.5), Vector3(3.4, 2.4, 1.2)],
		[Vector3(38.75, 1.15, 16.6), Vector3(2.8, 2.3, 1.3)]],
	"SiteCrane": [[Vector3(0.0, 0.6, -19.6), Vector3(3.4, 1.2, 3.4)], [Vector3(0.0, 11.0, -19.6), Vector3(1.4, 20.0, 1.4)]],
	"SiteDigger": [[Vector3(-13.2, 1.3, 18.4), Vector3(3.8, 2.6, 2.6)]],
	"SiteStacks": [[Vector3(11.7, 0.45, 19.0), Vector3(1.9, 0.9, 6.0)], [Vector3(17.3, 0.45, 18.75), Vector3(5.9, 0.9, 2.9)],
		[Vector3(17.6, 0.8, 21.6), Vector3(1.0, 1.6, 1.6)], [Vector3(21.8, 0.7, 20.4), Vector3(1.0, 1.4, 1.0)],
		[Vector3(22.0, 0.4, 17.8), Vector3(1.7, 0.8, 0.7)]],
}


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


## Weg des Vans (Mitte, x und z) mit Anhänger auf den Platz n und ohne ihn ums Haus wieder hinaus.
## Ecken, die man mit rund 8 m Radius (hinein) und 6 m (hinaus) ausfährt.
static func trailer_route(n: int) -> PackedVector2Array:
	var x := TRAILER_PADS[n].origin.x
	return PackedVector2Array([Vector2(0.0, 45.0), Vector2(0.0, DRIVE_Z), Vector2(x, DRIVE_Z), Vector2(x, LANE_Z),
		Vector2(LANE_X, LANE_Z), Vector2(LANE_X, DRIVE_Z), Vector2(0.0, DRIVE_Z), Vector2(0.0, 45.0)])


## Ab diesem Fortschritt steht ein Teil; Teile einer Stufe verteilen sich bis zur nächsten.
static func starts(part: String) -> float:
	if SITE_PARTS.has(part):
		return SITE_PARTS[part][0]
	var keys := STAGES.keys()
	for i in keys.size():
		var list: Array = PARTS[keys[i]]
		var k := list.find(part)
		if k >= 0:
			var from := float(STAGES[keys[i]])
			var to := float(STAGES[keys[i + 1]]) if i + 1 < keys.size() else from
			return lerpf(from, to, float(k) / list.size())
	return INF


## Steht das Teil bei diesem Fortschritt? Vor dem ersten Spatenstich und nach der Eröffnung gibt es keine Baustelle.
static func stands(part: String, progress: float) -> bool:
	if progress < starts(part):
		return false
	return not SITE_PARTS.has(part) or progress < float(SITE_PARTS[part][1])


static func all_parts() -> Array[String]:
	var out: Array[String] = []
	for list: Array in PARTS.values():
		out.append_array(list)
	out.append_array(SITE_PARTS.keys())
	return out


## Kollision eines Teils: [Mitte, Größe]. Die Wände folgen aus den Maßen: vier Lagen, vorn mit dem Tor.
static func solids(part: String) -> Array:
	if not part.begins_with("Wall"):
		return SOLIDS.get(part, [])
	var h := INNER.y / 4.0
	var low := h * int(part.right(1))
	var hx := INNER.x * 0.5
	var hz := INNER.z * 0.5
	var y := low + h * 0.5
	var out := [[Vector3(0, y, -hz - WALL * 0.5), Vector3(INNER.x + WALL * 2.0, h, WALL)],
		[Vector3(-hx - WALL * 0.5, y, 0), Vector3(WALL, h, INNER.z)], [Vector3(hx + WALL * 0.5, y, 0), Vector3(WALL, h, INNER.z)]]
	var z := hz + WALL * 0.5
	var side := hx + WALL - DOOR_WIDTH * 0.5
	if low < DOOR_HEIGHT:
		for s: float in [-1.0, 1.0]:
			out.append([Vector3(s * (DOOR_WIDTH * 0.5 + side * 0.5), y, z), Vector3(side, h, WALL)])
		if low + h > DOOR_HEIGHT:
			out.append([Vector3(0, (low + h + DOOR_HEIGHT) * 0.5, z), Vector3(DOOR_WIDTH, low + h - DOOR_HEIGHT, WALL)])
	else:
		out.append([Vector3(0, y, z), Vector3(INNER.x + WALL * 2.0, h, WALL)])
	return out


## Hülle der Halle als wenige Kästen in der Mitte der Wände, mit offenem Tor. Sie hält das Licht der
## Hallenlampen drinnen; die echten Wände bestehen dafür aus zu vielen Teilen.
static func shell() -> Array[AABB]:
	const THICK := 0.1
	var x := INNER.x * 0.5 + (WALL - THICK) * 0.5
	var z := INNER.z * 0.5 + (WALL - THICK) * 0.5
	var full := Vector3(x + THICK, INNER.y + THICK, z + THICK)
	var side := full.x - DOOR_WIDTH * 0.5
	return [AABB(Vector3(-full.x, INNER.y + 0.05, -full.z), Vector3(full.x * 2.0, THICK, full.z * 2.0)),
		AABB(Vector3(-full.x, 0, -full.z), Vector3(full.x * 2.0, full.y, THICK)),
		AABB(Vector3(-full.x, 0, -full.z), Vector3(THICK, full.y, full.z * 2.0)),
		AABB(Vector3(x, 0, -full.z), Vector3(THICK, full.y, full.z * 2.0)),
		AABB(Vector3(-full.x, 0, z), Vector3(side, full.y, THICK)),
		AABB(Vector3(DOOR_WIDTH * 0.5, 0, z), Vector3(side, full.y, THICK)),
		AABB(Vector3(-DOOR_WIDTH * 0.5, DOOR_HEIGHT, z), Vector3(DOOR_WIDTH, full.y - DOOR_HEIGHT, THICK))]


## Wohin jemand rückt, der dort steht, wo gerade ein Teil entsteht: zum nächsten Fleck, an dem von diesem
## Teil nichts steht. Vom Trafo aus geht es bis vor den Zaun, der ist rundherum zu.
static func push_out(part: String, p: Vector3, radius: float) -> Vector3:
	var boxes := solids(part)
	if part == "Trafo":
		var mid := TRAFO.get_center()
		boxes = boxes + [[Vector3(mid.x, 1.2, mid.y), Vector3(TRAFO.size.x, 2.4, TRAFO.size.y)]]
	if not blocked(boxes, p, radius):
		return p
	for ring in range(1, 61):
		for i in 16:
			var q := p + Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 16.0) * ring * 0.25
			if not blocked(boxes, q, radius + 0.05):
				return q
	return p


## Steckt jemand mit den Füßen auf p in einem dieser Kästen [Mitte, Größe]?
static func blocked(boxes: Array, p: Vector3, radius: float) -> bool:
	return boxes.any(func(b: Array) -> bool:
		var half: Vector3 = (b[1] as Vector3) * 0.5
		var d: Vector3 = p - (b[0] as Vector3)
		return absf(d.x) < half.x + radius and absf(d.z) < half.z + radius and d.y < half.y and d.y + BODY_HEIGHT > -half.y)


## Sieht man von hier (Raum des Gebäudes) in die Halle? Sonst zeichnet niemand ihr Inneres.
static func sees_inside(cam: Vector3, door_open: bool, reach := 95.0) -> bool:
	if absf(cam.x) < INNER.x * 0.5 + WALL and absf(cam.z) < INNER.z * 0.5 + WALL and cam.y < INNER.y:
		return true
	return door_open and cam.z > INNER.z * 0.5 and cam.length() < reach


## Belag auf dem Gelände (Raum des Gebäudes) bei diesem Baufortschritt; leer, wo das Gelände bleibt, wie es ist.
static func ground(q: Vector3, progress: float) -> StringName:
	var at := Vector2(q.x, q.z)
	if progress < 0.0 or not LOT.has_point(at):
		return &""
	if absf(q.x) < INNER.x * 0.5 + WALL and absf(q.z) < INNER.z * 0.5 + WALL:
		return &"concrete" if stands("Slab", progress) else &"earth"
	if not stands("Yard", progress):
		return &"earth" if FENCE.has_point(at) else &""
	if TRAFO.has_point(at):
		return &"gravel"
	var front := INNER.z * 0.5 + 1.0
	if q.x > -24.0 and q.z > front:
		return &"concrete"
	if q.x > INNER.x * 0.5 or q.x > -23.8 and (q.x < -INNER.x * 0.5 or q.z < -INNER.z * 0.5):
		return &"asphalt_new"
	return &""
