class_name CourierPath
extends RefCounted
## Fußweg des Paketboten zwischen Postvan und Tür, ohne Szene: ein Raster über das Grundstück. Mauern,
## Zäune und Deko stehen fest darin (wall), Van, Blobs und Gegenstände kommen vor jeder Suche neu dazu.
## Alle Hindernisse sind um den Boten aufgeblasen, er selbst zählt dadurch als Punkt.
## Deko ohne Kollision (Büsche, Zwerge) macht den Weg nur teuer (soften): Er geht außen herum, solange es
## irgendwo anders geht, und kommt trotzdem überall durch.

const CELL := 0.35
const MARGIN := 7.0            ## so weit um Start und Ziel darf er ausweichen (m)
const BODY := 0.5              ## halbe Breite des Boten samt Paket (m)
const LOOK := 0.1              ## Abstand der Prüfpunkte auf einer Sichtlinie (m)
const NEAR := 0.45             ## so nah am Ziel gilt ein Weg als angekommen (m)
const FEET := 0.35             ## so viel Abstand hält er zu Deko (m)
const DETOUR := 9.0            ## ein Schritt durch Deko zählt wie so viele daneben

var size := Vector2i.ZERO
var origin := Vector2.ZERO     ## Ecke des Rasters in der Welt (x, z)
var _walls := PackedByteArray()
var _movers := PackedByteArray()
var _soft := PackedByteArray()
var _grid := AStarGrid2D.new()


## Raster über alle genannten Punkte mit Platz ringsum.
func _init(points: PackedVector3Array) -> void:
	var box := Rect2(_flat(points[0]), Vector2.ZERO)
	for p in points:
		box = box.expand(_flat(p))
	box = box.grow(MARGIN)
	origin = box.position
	size = Vector2i((box.size / CELL).ceil())
	_walls.resize(size.x * size.y)
	_movers.resize(size.x * size.y)
	_soft.resize(size.x * size.y)
	_grid.region = Rect2i(Vector2i.ZERO, size)
	_grid.cell_size = Vector2.ONE * CELL
	_grid.offset = origin + Vector2.ONE * CELL * 0.5
	_grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_grid.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	_grid.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	_grid.update()


func count() -> int:
	return size.x * size.y


## Mitte einer Zelle in der Welt (x, z)
func center(i: int) -> Vector2:
	return origin + (Vector2(i % size.x, i / size.x) + Vector2.ONE * 0.5) * CELL


## Feste Umgebung: Hier steht etwas (schon mit dem Körper des Boten gemessen).
func wall(i: int, on := true) -> void:
	_walls[i] = 1 if on else 0


## Niedrige Deko: lieber außen herum. radius ohne den Boten
func soften(at: Vector2, radius: float) -> void:
	_each(at, radius + FEET, func(c: Vector2i) -> void:
		if _middle(c).distance_to(at) < radius + FEET:
			_soft[c.y * size.x + c.x] = 1
			_grid.set_point_weight_scale(c, DETOUR))


func area() -> Rect2:
	return Rect2(origin, Vector2(size) * CELL)


func clear_movers() -> void:
	_movers.fill(0)


## Gedrehter Kasten (Van, Kiste), size wie bei AABB in dessen Koordinaten.
func block_box(xf: Transform3D, box: Vector3, body := BODY) -> void:
	var half := Vector2(box.x, box.z) * 0.5
	var x_axis := _flat(xf.basis.x).normalized()
	var z_axis := _flat(xf.basis.z).normalized()
	var mid := _flat(xf.origin)
	_each(mid, half.length() + body, func(c: Vector2i) -> void:
		var rel := _middle(c) - mid
		var out := Vector2(maxf(absf(rel.dot(x_axis)) - half.x, 0.0), maxf(absf(rel.dot(z_axis)) - half.y, 0.0))
		if out.length() < body:
			_movers[c.y * size.x + c.x] = 1)


func block_disc(at: Vector3, radius: float, body := BODY) -> void:
	var mid := _flat(at)
	_each(mid, radius + body, func(c: Vector2i) -> void:
		if _middle(c).distance_to(mid) < radius + body:
			_movers[c.y * size.x + c.x] = 1)


func is_free(at: Vector3) -> bool:
	var c := _cell(_flat(at))
	return _inside(c) and not _solid(c)


## Steht hier etwas Festes (oder endet das Raster)? Bewegliches zählt nicht.
func is_wall(at: Vector3) -> bool:
	var c := _cell(_flat(at))
	return not _inside(c) or _walls[c.y * size.x + c.x] != 0


func is_soft(at: Vector3) -> bool:
	var c := _cell(_flat(at))
	return _inside(c) and _soft[c.y * size.x + c.x] != 0


## Alle Zellen, zu denen es von hier aus einen Weg gibt (1 = ja), passend zu find(): Auch schräg geht er nur, wenn
## beide Nachbarn frei sind, deshalb genügen die vier Seiten.
func reachable(from: Vector3) -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(count())
	var start := _way_out(_clamped(from))
	if start.x < 0:
		return out
	var todo := PackedInt32Array([start.y * size.x + start.x])
	out[todo[0]] = 1
	var at := 0
	while at < todo.size():
		var i := todo[at]
		at += 1
		var x := i % size.x
		for n: int in [i - 1 if x > 0 else -1, i + 1 if x < size.x - 1 else -1, i - size.x, i + size.x]:
			if n >= 0 and n < out.size() and out[n] == 0 and _walls[n] == 0 and _movers[n] == 0:
				out[n] = 1
				todo.append(n)
	return out


## Liegt dieser Punkt in einer solchen Menge von Zellen?
func is_in(cells: PackedByteArray, at: Vector3) -> bool:
	var c := _cell(_flat(at))
	return _inside(c) and cells[c.y * size.x + c.x] != 0


## Weg von from nach to als Eckpunkte in der Welt (y bleibt 0, den Boden sucht der Bote selbst).
## Wer in etwas feststeckt, darf heraus. Ist das Ziel zugestellt, endet der Weg so nah wie möglich davor:
## reaches() sagt, ob er ankommt. Leer = er kommt gar nicht vom Fleck.
func find(from: Vector3, to: Vector3) -> PackedVector3Array:
	var out := PackedVector3Array()
	var start := _way_out(_clamped(from))
	var goal := _clamped(to)
	if start.x < 0:
		return out
	for i in count():
		_grid.set_point_solid(Vector2i(i % size.x, i / size.x), _walls[i] != 0 or _movers[i] != 0)
	var cells := _grid.get_id_path(start, goal, true)
	if cells.is_empty():
		return out
	var pts := PackedVector2Array([_flat(from)])
	for c in cells:
		pts.append(_middle(c))
	if cells[-1] == goal and is_free(to):
		pts[-1] = _flat(to)          # genau ans Ziel statt in die Mitte der Zelle
		if pts.size() == 2 and pts[0].distance_to(pts[1]) < 0.01:
			pts.resize(1)
	# Ecken weglassen, solange die Sicht frei ist
	var i := 0
	out.append(Vector3(pts[0].x, 0.0, pts[0].y))
	while i < pts.size() - 1:
		var j := pts.size() - 1
		while j > i + 1 and not _sees(pts[i], pts[j]):
			j -= 1
		out.append(Vector3(pts[j].x, 0.0, pts[j].y))
		i = j
	return out


static func reaches(path: PackedVector3Array, to: Vector3) -> bool:
	return not path.is_empty() and _flat(path[-1]).distance_to(_flat(to)) < NEAR


## Ist der Rest des Weges noch frei? Die ersten Schritte zählen nicht, sonst käme er aus einer Ecke nie heraus.
func is_clear(from: Vector3, rest: PackedVector3Array) -> bool:
	var a := _flat(from)
	var walked := 0.0
	for p in rest:
		var b := _flat(p)
		var n := maxi(1, int(ceil(a.distance_to(b) / LOOK)))
		for i in range(1, n + 1):
			walked += a.distance_to(b) / n
			var c := _cell(a.lerp(b, float(i) / n))
			if walked > CELL * 1.5 and _inside(c) and _solid(c):
				return false
		a = b
	return true


## Freie Sicht zwischen zwei Punkten, auch ohne Deko? Ein Startpunkt in einer belegten Zelle sieht nichts.
func _sees(a: Vector2, b: Vector2) -> bool:
	var n := maxi(1, int(ceil(a.distance_to(b) / LOOK)))
	for i in n + 1:
		var c := _cell(a.lerp(b, float(i) / n))
		if _solid(c) or _soft[c.y * size.x + c.x] != 0:
			return false
	return true


## Nächste freie Zelle, falls er gerade in einem Hindernis steht. (−1, −1) = ringsum alles voll.
func _way_out(c: Vector2i) -> Vector2i:
	if not _solid(c):
		return c
	var best := Vector2i(-1, -1)
	var reach := int(ceil(3.0 / CELL))
	for dy in range(-reach, reach + 1):
		for dx in range(-reach, reach + 1):
			var n := c + Vector2i(dx, dy)
			if _inside(n) and not _solid(n) and (best.x < 0 or (n - c).length_squared() < (best - c).length_squared()):
				best = n
	return best


func _each(mid: Vector2, reach: float, visit: Callable) -> void:
	var a := _cell(mid - Vector2.ONE * reach).clamp(Vector2i.ZERO, size - Vector2i.ONE)
	var b := _cell(mid + Vector2.ONE * reach).clamp(Vector2i.ZERO, size - Vector2i.ONE)
	for y in range(a.y, b.y + 1):
		for x in range(a.x, b.x + 1):
			visit.call(Vector2i(x, y))


func _solid(c: Vector2i) -> bool:
	if not _inside(c):
		return true
	var i := c.y * size.x + c.x
	return _walls[i] != 0 or _movers[i] != 0


func _inside(c: Vector2i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.x < size.x and c.y < size.y


func _cell(p: Vector2) -> Vector2i:
	return Vector2i(((p - origin) / CELL).floor())


func _clamped(p: Vector3) -> Vector2i:
	return _cell(_flat(p)).clamp(Vector2i.ZERO, size - Vector2i.ONE)


func _middle(c: Vector2i) -> Vector2:
	return origin + (Vector2(c) + Vector2.ONE * 0.5) * CELL


static func _flat(p: Vector3) -> Vector2:
	return Vector2(p.x, p.z)
