class_name BreakIndex
extends RefCounted
## Verzeichnis aller Stücke, die brechen oder sich biegen können, in einem Raster über der Karte. Es füllt
## sich, während die Welt ihre Netze verschmilzt (BreakMark), und findet Stücke wieder: nach Ort und Modell,
## denn die sind auf allen Rechnern gleich.

const CELL := 8.0
const SAME := 0.3                ## m: so genau muss ein gemeldeter Ort passen
const RAISED := 0.25             ## m über dem Boden: steht vermutlich auf etwas anderem

var pieces: Array[BreakPiece] = []
var props: Array[BreakPiece] = []         ## die davon, die ein eigener Knoten sind (BreakMark.prop)
var unknown := {}                ## aufgestellte Modelle, die in data/breakage/ fehlen: "Datei/Modell"
var _cells := {}                 ## Vector2i → Array[BreakPiece]
var baked := {}                  ## verschmolzene Netze: ihre Knoten sind keine einzelnen Dinge
var _arrays := {}                ## Vorbild (Netz, Fläche) → [Felder, Maße]


func open(model: StringName, kind: BreakKind, xf: Transform3D) -> BreakPiece:
	var p := BreakPiece.new(model, kind, xf)
	pieces.append(p)
	(_cells.get_or_add(_cell(p.foot()), []) as Array).append(p)
	return p


static func _cell(at: Vector3) -> Vector2i:
	return Vector2i(floori(at.x / CELL), floori(at.z / CELL))


## Alle Stücke, deren Fuß höchstens reach vom Punkt entfernt ist (auch die auf anderen stehen).
func around(at: Vector3, reach: float) -> Array[BreakPiece]:
	var out: Array[BreakPiece] = []
	var from := _cell(at - Vector3(reach, 0, reach))
	var to := _cell(at + Vector3(reach, 0, reach))
	for x in range(from.x, to.x + 1):
		for z in range(from.y, to.y + 1):
			for p: BreakPiece in _cells.get(Vector2i(x, z), []):
				if Vector2(p.foot().x - at.x, p.foot().z - at.z).length() <= reach:
					out.append(p)
	return out


func find(model: StringName, foot: Vector3) -> BreakPiece:
	var best: BreakPiece = null
	var gap := SAME
	for p in around(foot, SAME):
		var d := p.foot().distance_to(foot)
		if p.id == model and p.host == null and d < gap:
			best = p
			gap = d
	return best


## Gehört dieser Knoten schon zu einem Stück mit eigenem Knoten?
func owns(n: Node) -> bool:
	return props.any(func(p: BreakPiece) -> bool: return p.prop.is_ancestor_of(n))


## Felder und Maße eines Vorbilds, je Netz nur einmal geholt.
func source(mesh: Mesh, surface: int) -> Array:
	var key := [mesh.get_instance_id(), surface]
	if not _arrays.has(key):
		var a := MeshSource.of(mesh).arrays(surface)
		_arrays[key] = [a, BreakPiece._bounds(a), mesh]     # Netz festhalten, sonst könnte die Nummer wiederkehren
	return _arrays[key]


# --- Nach dem Aufbau --------------------------------------------------------------------------

## Stellt fest, was auf etwas anderem steht, und hängt Schrift, Licht und Kleinteile an ihr Stück.
## ground: Höhe des Geländes; loose: Knoten mit eigener Lage (Schrift, Lichter, einzelne Netze).
func settle(ground: Callable, loose: Array[VisualInstance3D] = []) -> void:
	pieces = pieces.filter(func(p: BreakPiece) -> bool: return not p.bits.is_empty())
	for key: Vector2i in _cells:
		_cells[key] = (_cells[key] as Array).filter(func(p: BreakPiece) -> bool: return not p.bits.is_empty())
	for p in pieces:
		if p.foot().y - float(ground.call(p.foot().x, p.foot().z)) > RAISED:
			_seat(p)
	for n in loose:
		_attach(n)


func _seat(p: BreakPiece) -> void:
	var best: BreakPiece = null
	for q in around(p.foot(), 3.0):
		if q == p or q.host == p or q.foot().y > p.foot().y - 0.1:
			continue
		var at := q.frame.affine_inverse() * p.foot()
		if at.y < q.box.end.y + 0.3 and at.x > q.box.position.x and at.x < q.box.end.x and at.z > q.box.position.z and at.z < q.box.end.z:
			if best == null or q.foot().y > best.foot().y:
				best = q
	if best:
		p.host = best
		best.riders.append(p)


func _attach(n: VisualInstance3D) -> void:
	var at := n.global_position
	var room := 0.65 if n is Light3D else BreakPiece.TRIM
	var best: BreakPiece = null
	var least := INF
	for p in around(at, 5.0):
		var size := p.box.size.length()
		if size >= least or not p.box.grow(room).has_point(p.frame.affine_inverse() * at):
			continue
		if n is MeshInstance3D and not p.box.grow(0.4).encloses(p.frame.affine_inverse() * n.global_transform * n.get_aabb()):
			continue
		best = p
		least = size
	if best:
		best.trim.append(n)
