class_name RoadSigns
extends Node3D
## Stellt die Verkehrszeichen aus dem SignPlan auf und baut die Insel im Kreisverkehr. Die Schilder
## einer Kachel sind ein Netz (MergedMesh), Aufschriften kommen als Label3D mit tr().

const FILE := "signals.glb"
const TILE := 90.0
const SIGHT := 260.0
const FADE := 30.0
const TEXT_SIGHT := 110.0
const BELOW := 2.15                ## Unterkante des untersten Schilds über der Fahrbahn
const BOARD_BELOW := {&"town": 1.55, &"town_end": 1.55, &"directions": 1.75, &"joke": 1.2}
const TOWARDS_ROAD := 0.07         ## leicht zur Fahrbahn gedreht
## Halbe Höhe je Schild: oben und unten ab seiner Mitte
const SIZE := {
	&"yield": Vector2(0.3, 0.58), &"priority": Vector2(0.45, 0.45), &"stop": Vector2(0.45, 0.45), &"roundabout": Vector2(0.4, 0.4),
	&"crosswalk": Vector2(0.38, 0.38), &"tunnel": Vector2(0.38, 0.38), &"dead_end": Vector2(0.38, 0.38),
	&"zone_30": Vector2(0.5, 0.5), &"zone_30_end": Vector2(0.5, 0.5),
}
const ROUND := Vector2(0.4, 0.4)
const WARNING := Vector2(0.53, 0.29)
const SUB := 0.13
const GAP := 0.05
## Halbe Breite und Höhe der Tafeln
const BOARDS := {&"town": Vector2(1.08, 0.46), &"town_end": Vector2(1.08, 0.46), &"directions": Vector2(1.55, 0.92), &"joke": Vector2(1.05, 0.5)}

var layout: ValleyLayout
var town: TownPlan
var plan: SignPlan
var _items := {}                   ## Kachel → Teile für MergedMesh
var _bodies := {}                  ## Kachel → StaticBody3D
var _mark: BreakPiece              ## Pfosten samt Schildern fallen zusammen um (null = hält)


func _init(valley: ValleyLayout, town_plan: TownPlan, signs: SignPlan = null) -> void:
	name = "RoadSigns"
	layout = valley
	town = town_plan
	plan = signs if signs else SignPlan.new(town)


func _ready() -> void:
	for p in plan.posts:
		if p.mast:
			continue                       # hängt an der Ampel (Signals)
		if p.is_board():
			_board(p)
		else:
			_post(p)
	for n in town.junctions.nodes:
		if n.kind == JunctionPlan.Kind.RING:
			_ring(n)
	for key: Vector2i in _items:
		var mid := Vector3((key.x + 0.5) * TILE, 0.0, (key.y + 0.5) * TILE)
		mid.y = layout.height(mid.x, mid.z)
		var mi := MeshInstance3D.new()
		mi.mesh = MergedMesh.build(_items[key], mid)
		mi.position = mid
		mi.visibility_range_end = SIGHT
		mi.visibility_range_end_margin = FADE
		add_child(mi)
	_items.clear()
	MergedMesh.forget()


## Höhe der Fahrbahn neben einem Schild; der Pfosten reicht bis ins Gelände daneben.
func _road_y(p: SignPlan.Post) -> float:
	return town.layout.roads.height_on(p.road, p.s) + RoadBuilder.LIFT


static func size_of(plate: StringName) -> Vector2:
	if plate.begins_with("limit"):
		return ROUND
	return SIZE.get(plate, WARNING)


## Lage mit der Vorderseite (+Z) zum Fahrer, der in Richtung dir fährt.
static func facing(pos: Vector3, dir: Vector2, turn := 0.0) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, atan2(-dir.x, -dir.y) - turn), pos)


func _post(p: SignPlan.Post) -> void:
	var foot := Vector3(p.pos.x, layout.height(p.pos.x, p.pos.y), p.pos.y)
	var y := maxf(_road_y(p), foot.y) + BELOW
	var xf := facing(foot, p.dir, TOWARDS_ROAD)
	_mark = BreakMark.piece(FILE, &"post", xf)
	if p.text != "":
		_put(&"sign_sub", xf, Vector3(0, y + SUB - foot.y, 0.035))
		_text(xf.translated_local(Vector3(0, y + SUB - foot.y, 0.062)), p.text, 46, Palette.INK, 0.5)
		y += SUB * 2.0 + GAP
	for i in range(p.plates.size() - 1, -1, -1):
		var size := size_of(p.plates[i])
		_put(StringName("sign_%s" % p.plates[i]), xf, Vector3(0, y + size.y - foot.y, 0.035))
		y += size.x + size.y + GAP
	var top := y - foot.y - 0.12
	_pole(xf, 0.0, top)
	_solid(xf.translated_local(Vector3(0, top * 0.5, 0)), 0.045, top)


func _pole(xf: Transform3D, x: float, top: float) -> void:
	_add(&"post", xf.translated_local(Vector3(x, -0.25, 0)).scaled_local(Vector3(1.0, top + 0.25, 1.0)))
	_put(&"post_cap", xf, Vector3(x, top, 0))


func _board(p: SignPlan.Post) -> void:
	var kind := p.plates[0]
	var half: Vector2 = BOARDS[kind]
	var mid := p.pos + Vector2(-p.dir.y, p.dir.x) * (half.x - 0.5)      # wächst vom Fahrbahnrand weg
	var foot := Vector3(mid.x, layout.height(mid.x, mid.y), mid.y)
	var xf := facing(foot, p.dir, TOWARDS_ROAD)
	_mark = BreakMark.piece(FILE, StringName("board_%s" % kind), xf)
	var y: float = maxf(_road_y(p), foot.y) + float(BOARD_BELOW[kind]) + half.y - foot.y
	_put(StringName("board_%s" % kind), xf, Vector3(0, y, 0.06))
	for sgn: float in [-1.0, 1.0]:
		var at := xf * Vector3(sgn * half.x * 0.62, 0, 0)
		var drop := foot.y - layout.height(at.x, at.z)
		_add(&"post", Transform3D(xf.basis, at + Vector3.DOWN * (drop + 0.25)).scaled_local(Vector3(1.25, y + half.y * 0.8 + drop + 0.25, 1.25)))
		_put(&"post_cap", xf.scaled_local(Vector3.ONE), Vector3(sgn * half.x * 0.62, y + half.y * 0.8, 0))
		_solid(Transform3D(Basis(), at + Vector3.UP * (y * 0.5)), 0.05, y)
	if p.plates.size() > 1:
		var size := size_of(p.plates[1])
		var top := y + half.y + size.y + 0.06
		_put(StringName("sign_%s" % p.plates[1]), xf, Vector3(0, top, 0.035))
		_add(&"post", xf.translated_local(Vector3(0, y, 0)).scaled_local(Vector3(1.0, half.y + size.y * 2.0, 1.0)))
	var front := xf.translated_local(Vector3(0, y, 0.102))
	match kind:
		&"directions":
			_ways(front, p, half)
		&"joke":
			_text(front, tr(p.text), 48, Color("f6ead2"), half.x * 1.75)
		_:
			var lines := p.text.split("\n")
			_text(front.translated_local(Vector3(0, 0.11 if lines.size() > 1 else 0.0, 0)), tr(lines[0]), 72, Palette.INK, half.x * 1.75)
			if lines.size() > 1:
				_text(front.translated_local(Vector3(0, -0.2, 0)), tr(lines[1]), 34, Palette.INK, half.x * 1.7)


## Vorwegweiser: je Richtung eine Zeile mit Pfeil und bis zu zwei Zielen.
func _ways(front: Transform3D, p: SignPlan.Post, half: Vector2) -> void:
	const TURN := {&"left": 90.0, &"ahead": 0.0, &"right": -90.0}
	# Geradeaus steht oben, darunter links und rechts
	var rows := p.exits.duplicate()
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.turn == &"ahead" and b.turn != &"ahead")
	var row := (half.y * 2.0 - 0.14) / rows.size()
	for i in rows.size():
		var y := half.y - 0.07 - row * (i + 0.5)
		var right: bool = rows[i].turn == &"right"
		var x := (half.x - 0.32) * (1.0 if right else -1.0)
		_add(&"arrow", front.translated_local(Vector3(x, y, -0.002)) * Transform3D(Basis(Vector3.BACK, deg_to_rad(TURN[rows[i].turn])), Vector3.ZERO))
		var names := PackedStringArray()
		for n: String in rows[i].names:
			names.append(tr(n))
		_text(front.translated_local(Vector3(-0.28 if right else 0.28, y, 0)), "\n".join(names), 54, Color.WHITE, half.x * 2.0 - 0.95, minf(row - 0.06, 0.62))
		if i > 0:
			_add(&"board_line", front.translated_local(Vector3(0, y + row * 0.5, -0.003)).scaled_local(Vector3(half.x * 1.86, 1, 1)))


func _text(xf: Transform3D, text: String, size: int, color: Color, width: float, height := INF) -> void:
	var l := Shapes.label(text, size, color)
	l.outline_size = 0
	l.double_sided = false
	l.shaded = true
	l.line_spacing = -6.0
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.visibility_range_end = TEXT_SIGHT
	l.transform = xf
	var font := l.font if l.font else ThemeDB.fallback_font
	var need := font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, -1, size) * l.pixel_size
	l.pixel_size *= minf(1.0, minf(width / need.x, height / need.y))
	add_child(l)


# --- Kreisverkehr -----------------------------------------------------------------------------------------

func _ring(n: JunctionPlan.Crossing) -> void:
	var at := Vector3(n.pos.x, n.height + RoadBuilder.LIFT - 0.02, n.pos.y)
	var turn := n.arms[0].dir
	var xf := Transform3D(Basis(Vector3.UP, atan2(turn.x, turn.y)), at)
	_mark = null
	_add(&"ring_island", xf)
	_add(&"ring_cloud", xf)
	_mesh_solid(&"ring_island", xf)
	_solid(xf.translated_local(Vector3(0, 0.75, 0)), 1.25, 1.5)
	for a in n.arms:
		var arm := Transform3D(Basis(Vector3.UP, atan2(a.dir.x, a.dir.y)), at)
		_mark = null
		_add(&"ring_splitter", arm)
		_mesh_solid(&"ring_splitter", arm)
		# „Rechts vorbei“ für den, der auf den Kreisel zufährt
		var tip := town.junctions.place(a, 18.4, 0.0)
		var foot := Vector3(tip.x, at.y + 0.13, tip.y)
		var sign := facing(foot, -a.dir)
		_mark = BreakMark.piece(FILE, &"bollard", sign)
		_add(&"bollard", sign)
		_put(&"sign_keep_right", sign, Vector3(0, 1.0, 0.035))
		_add(&"post", sign.scaled_local(Vector3(1.0, 1.25, 1.0)))
		_solid(sign.translated_local(Vector3(0, 0.6, 0)), 0.12, 1.2)


# --- Bausteine --------------------------------------------------------------------------------------------------

func _put(model: StringName, xf: Transform3D, at: Vector3) -> void:
	_add(model, xf.translated_local(at))


func _add(model: StringName, xf: Transform3D) -> void:
	var key := _tile(xf.origin)
	if not _items.has(key):
		_items[key] = []
	_items[key].append({"file": FILE, "model": model, "xf": xf, "tint": Color.WHITE, "mark": _mark})


static func _tile(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x / TILE), floori(p.z / TILE))


func _body(p: Vector3) -> StaticBody3D:
	var key := _tile(p)
	if not _bodies.has(key):
		var b := StaticBody3D.new()
		b.collision_layer = 1
		b.collision_mask = 0
		_bodies[key] = b
		add_child(b)
	return _bodies[key]


func _solid(xf: Transform3D, radius: float, height: float) -> void:
	var c := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = radius
	shape.height = height
	c.shape = shape
	c.transform = xf.orthonormalized()
	_body(xf.origin).add_child(c)


func _mesh_solid(model: StringName, xf: Transform3D) -> void:
	var mi := ModelShelf.take(FILE, model)
	if mi == null:
		return
	var c := CollisionShape3D.new()
	c.shape = mi.mesh.create_trimesh_shape()
	c.transform = xf
	_body(xf.origin).add_child(c)
	mi.free()
