class_name WallsPlan
extends RefCounted
## Was an den Stützmauern der Altstadt und an der Staumauer hängt, ohne Szene berechnet. Die Mauern
## kommen aus RoadStructures.WALLS; zwischen zwei Pfeilern liegt ein Feld, und jedes Feld bekommt aus
## PROGRAM ein Motiv oder bleibt leer. Ein Stück entfällt, wo die Mauer zu niedrig ist, das Feld zu
## schmal oder etwas im Weg steht. Maße in „Betrachterkoordinaten“: x nach rechts, wenn man davorsteht.

const FILE := "walls.glb"
const SEED := 58116
const FACE := 0.1                      ## Mauerfläche vor der unteren Linie der Mauer
const CROWN := 0.24                    ## Oberkante der Abdeckung über dem oberen Gelände
const PILLAR_EVERY := 5                ## siehe RoadStructures: jeder fünfte Punkt trägt einen Pfeiler
const PILLAR_AT := 2
const PILLAR_MIN := 1.6
const PILLAR_HALF := 0.55
const PILLAR_FRONT := 0.405

## Stück → halbe Breite, nötige Mauerhöhe, hängt an der Krone, y über dem Anker, Tiefe des Kreises, der
## vor der Mauer frei sein muss (0 = nichts zu prüfen)
const PIECES := {
	&"ivy_a": {"half": 1.8, "rise": 3.3, "crown": true},
	&"ivy_b": {"half": 1.1, "rise": 2.1, "crown": true},
	&"ivy_c": {"half": 2.45, "rise": 2.4, "crown": true},
	&"ivy_d": {"half": 0.75, "rise": 3.5, "crown": true},
	&"wine": {"half": 1.6, "rise": 2.5, "crown": true},
	&"planter": {"half": 0.72, "rise": 1.4, "crown": true},
	&"climber": {"half": 1.4, "rise": 3.2, "room": 0.3},
	&"rose_trellis": {"half": 1.15, "rise": 3.4, "room": 0.4},
	&"fountain": {"half": 1.0, "rise": 3.2, "room": 0.9, "level": true, "solid": Vector3(1.9, 0.62, 0.8)},
	&"wall_bench": {"half": 0.95, "rise": 1.4, "room": 0.7, "level": true, "solid": Vector3(1.8, 0.46, 0.5)},
	&"grate": {"half": 1.2, "rise": 2.8, "room": 0.3, "level": true},
	&"stones_a": {"half": 0.85, "rise": 2.6},
	&"stones_b": {"half": 1.05, "rise": 2.0},
	&"stones_c": {"half": 0.7, "rise": 2.6},
	&"drain": {"half": 0.3, "rise": 2.6},
	&"birdhouse": {"half": 0.4, "rise": 3.0},
	&"chalk_a": {"half": 1.65, "rise": 2.3},
	&"chalk_b": {"half": 1.85, "rise": 2.3},
	&"mural_rack": {"half": 1.62, "rise": 3.7},
	&"mural_blobs": {"half": 1.62, "rise": 3.5},
	&"mural_words": {"half": 4.35, "rise": 2.0},
	&"tuft": {"half": 0.3, "rise": 0.5, "room": 0.25},
}
const PAINTED: Array[StringName] = [&"mural_rack", &"mural_blobs", &"mural_words"]

## Motiv → Stücke: [Name, Abstand von der Feldmitte, Höhe über dem Anker]
const MOTIFS := {
	&"rack": [[&"mural_rack", 0.0, 0.0]],
	&"blobs": [[&"mural_blobs", 0.0, 0.0]],
	&"words": [[&"mural_words", 0.0, 0.0]],
	&"roses": [[&"rose_trellis", -2.55, 0.0], [&"wall_bench", 0.05, 0.0], [&"rose_trellis", 2.6, 0.0], [&"planter", 0.05, 0.0]],
	&"rose": [[&"rose_trellis", 1.7, 0.0], [&"planter", -1.4, 0.0]],
	&"fountain": [[&"fountain", 0.3, 0.0], [&"ivy_b", -2.7, 0.0], [&"climber", 2.9, 0.0]],
	&"grate": [[&"grate", -1.3, 0.0], [&"stones_b", 2.2, 0.7], [&"drain", 0.95, 2.3]],
	&"chalk": [[&"chalk_a", 1.2, 0.0], [&"planter", -2.4, 0.0], [&"planter", -0.6, 0.0]],
	&"games": [[&"chalk_b", -1.4, 0.0], [&"ivy_b", 2.6, 0.0]],
	&"wine": [[&"wine", -1.5, 0.0], [&"stones_a", 2.3, 1.1]],
	&"curtain": [[&"ivy_a", 1.6, 0.0], [&"stones_c", -2.3, 0.8]],
	&"fringe": [[&"ivy_c", 1.0, 0.0], [&"drain", -2.8, 2.4]],
	&"strand": [[&"ivy_d", -2.4, 0.0], [&"stones_a", 1.6, 0.9]],
	&"drains": [[&"drain", -2.0, 2.4], [&"drain", 2.2, 2.4], [&"stones_b", 0.4, 0.5]],
	&"bird": [[&"birdhouse", 0.9, 2.5], [&"ivy_b", -2.5, 0.0]],
	&"climb": [[&"climber", -1.6, 0.0], [&"drain", 2.4, 2.4]],
	&"shoot": [[&"ivy_d", 0.2, 0.0]],
	&"tail": [[&"ivy_b", 0.1, 0.0]],
	&"patch": [[&"stones_c", 0.3, 0.9]],
}

## Je Mauer die Läufe von Westen nach Osten, je Lauf die Felder, ebenfalls von Westen nach Osten.
## Am meisten steht an der untersten Mauer um die Treppe; nach außen und oben wird es ruhiger.
const PROGRAM := [
	[[&"", &"tail", &"", &"drains", &"wine", &"grate", &"fountain", &"roses", &"blobs"],
		[&"rack", &"words"],
		[&"patch", &"curtain", &"chalk", &"", &"climb", &"fringe", &"", &"tail", &""]],
	[[&"", &"", &"drains", &"", &"curtain", &"", &"games", &"rose", &"shoot"],
		[&"patch", &"fringe"],
		[&"", &"wine", &"", &"grate", &"strand", &"", &"tail", &"", &""]],
	[[&"", &"", &"", &"fringe", &"", &"bird", &"", &"curtain", &"patch"],
		[&"tail", &""],
		[&"", &"strand", &"", &"", &"wine", &"", &"", &"tail", &"", &""]],
	[[&"", &"", &"fringe", &"", &"", &"strand", &"", &"wine", &"", &"", &"curtain", &"", &"", &"climb", &"", &""],
		[&"", &"tail", &"", &"", &""]],
]
const LAMPS := [[-6.0, 10.0], [-6.0, 10.0], [-8.0, 10.0], []]   ## Pfeiler mit Lampe, x je Mauer
const LAMP_Y := 3.42
const RULER := [0, 10.0]               ## Mauer und Pfeiler der Messlatte
const FLAGS := [["US", 1.05], ["OUTAGES", 2.0], ["USERS", 2.85]]
const PAINT_Z := 0.045                 ## Schrift liegt vor allen Farblagen

const JOINT := Color("b9a78f")
const PANELS: Array[Color] = [Color("d6c5ac"), Color("ead9c2"), Color("d9cbb8")]
const FLOWERS: Array[Color] = [Color("f08fa8"), Color("f2c04b"), Color("ffffff"), Color("d9574a"), Color("b79be0")]
const ROSES: Array[Color] = [Color("e0567c"), Color("ffd9c9"), Color("d9574a")]
const CELL := Vector2(2.2, 1.3)        ## Fugenraster

## --- Staumauer: Talseite neigt sich, slope m je m Höhe (siehe RoadStructures._dam)
const SLOPE := 0.42
const DAM_JOINT := Color("a3a1af")
const DAM_WET := Color("b3b2bb")
const DAM_PAINT := Color("47548f")
const LETTERS := -238.0                ## Feld zwischen dem ersten und zweiten Wasserfall
const WORKS := -222.0                  ## Feld zwischen dem zweiten und dritten
const LEAK := Vector2(-222.7, 9.4)     ## hier tropft es (x, y)
const WALK_Y := 6.0                    ## Höhe des Wartungsstegs

var spots: DecorSpots
var layout: ValleyLayout
var runs: Array[Dictionary] = []       ## {"wall", "out", "face", "points": Array[Vector3] (x, unten, oben)}
var bays: Array[Dictionary] = []       ## {"run", "x0", "x1", "motif", "items"}
var items: Array[Dictionary] = []      ## {"file", "model", "xf", "tint", "bay"}
var texts: Array[Dictionary] = []      ## {"text", "xf", "size", "color", "sight"}
var solids: Array[Dictionary] = []     ## {"xf", "size"}
var lamps: Array[Dictionary] = []      ## {"at", "out"}
var leak := {}                         ## {"from", "to"} Wasserstrahl aus dem Riss

var _rnd := RandomNumberGenerator.new()
var _on_dam := false


func _init(free_spots: DecorSpots) -> void:
	spots = free_spots
	layout = spots.layout
	_rnd.seed = SEED
	for i in RoadStructures.WALLS.size():
		_find_runs(i)
	var seen := {}
	for r in runs:
		var wall: int = r.wall
		var nth: int = seen.get(wall, 0)
		seen[wall] = nth + 1
		if wall < PROGRAM.size():       # die Flügel an der Straße bleiben glatt
			_dress(r, PROGRAM[wall][nth] if nth < PROGRAM[wall].size() else [])
	_on_dam = true
	_dam()


# --- Mauern -------------------------------------------------------------------------------------

func _find_runs(i: int) -> void:
	var w: Dictionary = RoadStructures.WALLS[i]
	var out := signf(float(w.low) - float(w.high))
	var points: Array[Vector3] = []
	var x: float = w.x0
	while x <= float(w.x1) + 0.01:
		var p := Vector3(x, layout.height(x, w.low), layout.height(x, w.high))
		if p.z - p.y >= RoadStructures.WALL_MIN and not RoadStructures._in_gap(x, w.gaps):
			points.append(p)
		else:
			_keep(i, out, points)
			points = []
		x += ValleyLayout.SPACING
	_keep(i, out, points)


func _keep(wall: int, out: float, points: Array[Vector3]) -> void:
	if points.size() >= 2:
		runs.append({"wall": wall, "out": out, "face": float(RoadStructures.WALLS[wall].low) + out * FACE, "points": points})


static func foot(r: Dictionary, x: float) -> float:
	return _along(r, x).y


static func crown(r: Dictionary, x: float) -> float:
	return _along(r, x).z + CROWN


static func rise(r: Dictionary, x: float) -> float:
	var p := _along(r, x)
	return p.z - p.y


static func _along(r: Dictionary, x: float) -> Vector3:
	var pts: Array[Vector3] = r.points
	var t := clampf((x - pts[0].x) / ValleyLayout.SPACING, 0.0, pts.size() - 1.0)
	var i := mini(floori(t), pts.size() - 2)
	return pts[i].lerp(pts[i + 1], t - i)


static func pillars(r: Dictionary) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var pts: Array[Vector3] = r.points
	for i in pts.size():
		if i % PILLAR_EVERY == PILLAR_AT and pts[i].z - pts[i].y > PILLAR_MIN:
			out.append(pts[i].x)
	return out


func _dress(r: Dictionary, motifs: Array) -> void:
	var posts := pillars(r)
	var edges := PackedFloat32Array([r.points[0].x])
	for x in posts:
		edges.append(x - PILLAR_HALF)
		edges.append(x + PILLAR_HALF)
	edges.append(r.points[-1].x)
	for i in edges.size() / 2:
		var bay := {"run": r, "x0": edges[i * 2], "x1": edges[i * 2 + 1], "motif": motifs[i] if i < motifs.size() else &"", "items": []}
		if bay.x1 - bay.x0 < 0.5:
			continue
		bays.append(bay)
		var painted := false
		for row: Array in MOTIFS.get(bay.motif, []):
			if _hang(bay, row[0], (bay.x0 + bay.x1) * 0.5 + float(row[1]) * float(r.out), row[2]) and row[0] in PAINTED:
				painted = true
		if not painted:
			_joints(bay)
		_tufts(bay)
	_posts(r, posts)


## Ein Stück aufhängen, wenn es passt. x = Weltkoordinate der Mitte, up = Höhe über dem Anker.
func _hang(bay: Dictionary, model: StringName, x: float, up: float) -> bool:
	var r: Dictionary = bay.run
	var spec: Dictionary = PIECES[model]
	var half: float = spec.half
	if x - half < bay.x0 or x + half > bay.x1:
		return false
	for at: float in [x - half * 0.7, x, x + half * 0.7]:
		if rise(r, at) < float(spec.rise):
			return false
	var low := minf(foot(r, x - half), foot(r, x + half))
	if spec.has("level") and absf(foot(r, x - half) - foot(r, x + half)) > 0.2:
		return false
	var room: float = spec.get("room", 0.0)
	if room > 0.0:
		var ground := Vector2(x, r.face + r.out * room)
		if spots.is_taken(ground, room) or layout.roads.on_road(ground.x, ground.y, room + 0.6):
			return false
		if spec.has("solid"):
			spots.claim(ground, maxf(room, half))
			spots.cover(Vector2(x, r.face + r.out * float(spec.solid.z) * 0.5), Vector2(spec.solid.x, spec.solid.z) * 0.5)
	var hangs: bool = spec.get("crown", false)
	var lean := 0.0
	if hangs:                           # Hängendes folgt der Neigung der Abdeckung
		lean = (crown(r, x + half * 0.8) - crown(r, x - half * 0.8)) / (half * 1.6)
	var y := crown(r, x) if hangs else (low if spec.has("level") else foot(r, x))
	var xf := on_wall(r, x, y + up, lean)
	bay.items.append(_add(model, xf, _tint(model), bays.size() - 1))
	if spec.has("solid"):
		var size: Vector3 = spec.solid
		solids.append({"xf": xf * Transform3D(Basis(), Vector3(0, size.y * 0.5, -size.z * 0.5)), "size": size})
	if model == &"fountain":
		_write("STREAMING SERVICE", xf, Vector3(0, 2.86, 0.056), Vector2(1.2, 0.13), Color("ffe9b0"), 40.0)
	elif model == &"mural_words":
		_write("SCALE", xf * _turned(0.035), Vector3(0.35, 2.42, PAINT_Z), Vector2(4.4, 1.08), Color.WHITE, 0.0)
		_write("GENTLY", xf * _turned(0.035), Vector3(0.45, 1.2, PAINT_Z), Vector2(5.2, 1.08), Color("f7d564"), 0.0)
	return true


static func _turned(a: float) -> Transform3D:
	return Transform3D(Basis(Vector3.FORWARD, a), Vector3.ZERO)


## Lage an der Mauerfläche; Modelle ragen nach -Z. lean schert das Stück entlang der Mauer.
static func on_wall(r: Dictionary, x: float, y: float, lean := 0.0) -> Transform3D:
	var side := -float(r.out)           # +1: Blick nach -z, das Modell steht richtig herum
	return Transform3D(Basis(Vector3(side, lean * side, 0), Vector3.UP, Vector3(0, 0, side)), Vector3(x, y, r.face))


## Fugenraster und einzelne Putzfelder in anderem Ton. Schräge Kronen schneiden das Raster ab.
func _joints(bay: Dictionary) -> void:
	var r: Dictionary = bay.run
	var wide: float = bay.x1 - bay.x0
	var n := maxi(1, roundi(wide / CELL.x))
	var step := wide / n
	var base := foot(r, (bay.x0 + bay.x1) * 0.5)
	for i in n:
		var x: float = bay.x0 + step * (i + 0.5)
		var top := minf(crown(r, x - step * 0.5), crown(r, x + step * 0.5)) - 0.36
		var bottom := minf(foot(r, x - step * 0.5), foot(r, x + step * 0.5)) - 0.15
		if i > 0:
			_quad(bay, &"joint", r, x - step * 0.5, (bottom + crown(r, x - step * 0.5) - 0.36) * 0.5, Vector2(0.045, crown(r, x - step * 0.5) - 0.36 - bottom), JOINT)
		for k in range(0, 5):
			var y := base + CELL.y * k
			if k > 0 and y > bottom + 0.2 and y < top - 0.35:
				_quad(bay, &"joint", r, x, y, Vector2(step, 0.045), JOINT)
			var y0 := maxf(y, bottom)
			var y1 := minf(y + CELL.y, top)
			if y1 - y0 > 0.6 and _rnd.randf() < 0.2:
				_quad(bay, &"panel", r, x, (y0 + y1) * 0.5, Vector2(step, y1 - y0), PANELS[_rnd.randi() % PANELS.size()])


func _quad(bay: Dictionary, model: StringName, r: Dictionary, x: float, y: float, size: Vector2, tint: Color) -> void:
	var xf := on_wall(r, x, y)
	xf.basis = xf.basis * Basis.from_scale(Vector3(size.x, size.y, 1.0))
	bay.items.append(_add(model, xf, tint, bays.size() - 1))


## Kräuter am Mauerfuß, wo sonst nichts steht.
func _tufts(bay: Dictionary) -> void:
	for k in (0 if bay.run.wall > 1 else 1 + _rnd.randi() % 2):
		var x := _rnd.randf_range(bay.x0 + 0.4, bay.x1 - 0.4)
		if bay.items.all(func(it: Dictionary) -> bool: return it.model in [&"joint", &"panel"] or absf(it.xf.origin.x - x) > float(PIECES[it.model].half) + 0.3 or it.model in PAINTED):
			_hang(bay, &"tuft", x, 0.0)


## Lampen und Messlatte an den Pfeilern.
func _posts(r: Dictionary, posts: PackedFloat32Array) -> void:
	var front := r.duplicate()
	front.face = float(r.face) + float(r.out) * PILLAR_FRONT
	for x in posts:
		if x == RULER[1] and r.wall == RULER[0]:
			var xf := on_wall(front, x, foot(r, x))
			_add(&"ruler", xf, Color.WHITE, bays.size() - 1)
			for f: Array in FLAGS:
				_write(f[0], xf, Vector3(0.21, f[1], 0.043), Vector2(0.52, 0.15), Palette.INK, 45.0)
		if x in LAMPS[r.wall] and rise(r, x) > LAMP_Y + 0.35:
			var xf := on_wall(front, x, foot(r, x) + LAMP_Y)
			_add(&"wall_lamp", xf, Color.WHITE, bays.size() - 1)
			lamps.append({"at": xf * Vector3(0, -0.02, -0.5), "out": Vector3(0, 0, r.out)})


func _tint(model: StringName) -> Color:
	match model:
		&"rose_trellis":
			return ROSES[_rnd.randi() % ROSES.size()]
		&"planter", &"tuft":
			return FLOWERS[_rnd.randi() % FLOWERS.size()]
	return Color.WHITE


func _add(model: StringName, xf: Transform3D, tint: Color, bay: int) -> Dictionary:
	var it := {"file": FILE, "model": model, "xf": xf, "tint": tint, "bay": bay}
	items.append(it)
	return it


## Schrift auf einem Stück: at in Betrachterkoordinaten, size = größte Breite und Höhe,
## sight = Sichtweite (0 = so weit wie die Mauer selbst).
func _write(text: String, xf: Transform3D, at: Vector3, size: Vector2, color: Color, sight: float) -> void:
	var face := Transform3D(Basis(Vector3.UP, PI), Vector3(-at.x, at.y, -at.z))
	texts.append({"text": text, "xf": xf * face, "size": size, "color": color, "sight": sight, "dam": _on_dam})


# --- Staumauer ------------------------------------------------------------------------------------

## z der Talseite auf der Höhe y.
static func dam_z(y: float) -> float:
	var d: Dictionary = ValleyLayout.DAM
	return float(d.from.y) + float(d.width) * 0.5 + (float(d.crest) - y) * SLOPE


## Lage auf der schrägen Talseite: Modelle ragen senkrecht aus der Fläche, oben zeigt den Hang hinauf.
static func on_dam(x: float, y: float) -> Transform3D:
	var up := Vector3(0, 1, -SLOPE).normalized()
	var normal := Vector3(0, SLOPE, 1).normalized()
	return Transform3D(Basis(Vector3.LEFT, up, -normal), Vector3(x, y, dam_z(y)))


func _dam() -> void:
	var d: Dictionary = ValleyLayout.DAM
	var crest: float = d.crest
	var tilt := sqrt(1.0 + SLOPE * SLOPE)
	var bay := bays.size()
	# Betonierfugen: waagerecht über die ganze Breite, senkrecht dort, wo kein Wasser fällt
	for k in 7:
		var y := crest - 2.4 - 2.9 * k
		_flat(on_dam((float(d.from.x) + float(d.to.x)) * 0.5, y), Vector2(absf(float(d.to.x) - float(d.from.x)), 0.07), DAM_JOINT, bay)
	for x: float in [-268.0, -264.0, -256.5, -252.5, LETTERS - 3.1, LETTERS + 3.1, WORKS - 3.1, WORKS + 3.1, -207.0, -201.5, -196.0]:
		_flat(on_dam(x, crest * 0.5 - 1.2), Vector2(0.07, (crest + 2.2) * tilt), DAM_JOINT, bay)
	for row: Array in [[&"streak_c", LETTERS - 1.6, 8.4], [&"streak_b", LETTERS + 2.2, 6.9], [&"streak_a", WORKS + 1.2, 5.2], [&"streak_b", WORKS - 2.4, 13.4],
			[&"streak_b", -198.6, 19.6], [&"streak_a", -206.8, 18.6], [&"streak_b", -254.4, 19.0], [&"streak_a", -262.4, 19.8]]:
		_add(row[0], on_dam(row[1], row[2]), DAM_WET, bay)
	for at: Vector2 in [Vector2(-203.8, 16.2), Vector2(-257.6, 16.6)]:
		_add(&"outlet", on_dam(at.x, at.y), Color.WHITE, bay)
		_add(&"streak_c", on_dam(at.x, at.y - 0.55), DAM_WET, bay)
	# Schrift und Pegel
	for row: Array in [["MEMORY", 16.1, 1.3], ["LEAK", 13.95, 1.9], ["DAM", 11.55, 1.9]]:
		_write(row[0], on_dam(LETTERS, row[1]), Vector3(0, 0, 0.03), Vector2(5.4, row[2]), DAM_PAINT, 0.0)
	var gauge := on_dam(LETTERS, ValleyLayout.WATER_LEVEL)
	_add(&"gauge", gauge, Color.WHITE, bay)
	for k in range(1, 6):
		_write(str(k), gauge, Vector3(0.19, k + 0.28, 0.072), Vector2(0.2, 0.3), Palette.INK, 70.0)
	# Tafel mit Zähler
	var board := on_dam(WORKS - 1.45, 15.9)
	_add(&"dam_board", board, Color.WHITE, bay)
	_write("DAYS SINCE", board, Vector3(-0.62, 0.36, 0.146), Vector2(2.5, 0.42), Color.WHITE, 0.0)
	_write("LAST LEAK", board, Vector3(-0.62, -0.32, 0.146), Vector2(2.5, 0.42), Color.WHITE, 0.0)
	_write("0", board, Vector3(1.42, 0.0, 0.196), Vector2(0.8, 1.02), Color("d9574a"), 0.0)
	# Leiter, Steg, Riss, Strahl, Eimer
	# neben dem Pfosten der Brüstung, der bei WORKS + 2 steht
	_add(&"dam_ladder", on_dam(WORKS + 1.1, WALK_Y - 0.02), Color.WHITE, bay)
	var level := Basis(Vector3.UP, PI)
	_add(&"catwalk", Transform3D(level, Vector3(WORKS, WALK_Y, dam_z(WALK_Y))), Color.WHITE, bay)
	var crack := on_dam(LEAK.x, LEAK.y)
	_add(&"leak_crack", crack, DAM_WET, bay)
	var bucket := Vector3(LEAK.x - 0.06, WALK_Y, dam_z(WALK_Y) + 0.62)
	_add(&"bucket", Transform3D(level, bucket), Color.WHITE, bay)
	leak = {"from": crack * Vector3(-0.06, 0.0, -0.05), "to": bucket + Vector3(0, 0.36, 0)}
	var lamp := on_dam(WORKS - 1.45, 17.35)
	_add(&"wall_lamp", lamp * Transform3D(Basis.from_scale(Vector3.ONE * 1.6), Vector3.ZERO), Color.WHITE, bay)
	lamps.append({"at": lamp * Vector3(0, -0.03, -0.8), "out": Vector3.BACK})


func _flat(xf: Transform3D, size: Vector2, tint: Color, bay: int) -> void:
	xf.basis = xf.basis * Basis.from_scale(Vector3(size.x, size.y, 1.0))
	_add(&"joint", xf, tint, bay)
