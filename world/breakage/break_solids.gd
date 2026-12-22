class_name BreakSolids
extends RefCounted
## Nimmt einem Stück seine Kollision und gibt sie zurück. Die Körper der Welt gehören ganzen Kacheln und
## wissen nichts von einzelnen Stücken, deshalb sucht eine Abfrage im Physikraum, was dort steht. Ein Kasten,
## der eine ganze Zaunreihe deckt, bekommt nur eine Lücke.

const OVER := 0.8                ## m: Höher als sein Stück ist kein Kasten, der dazugehört (Hauswand)
const SLIM := 1.2                ## m: Nur schmale Reihen (Zaun, Hecke) bekommen Lücken
const SCRAP := 0.25              ## m: kürzere Reste einer Reihe lohnen keine Kollision
const NONE := Vector2(INF, -INF)
const ALL := Vector2(-INF, INF)

var _cuts := {}                  ## CollisionShape3D → {"gaps": {Stück: Vector2}, "rest": Array[CollisionShape3D]}


## Kollision des Stücks abschalten. Gibt zurück, wie viele Formen betroffen sind.
func take(piece: BreakPiece, space: PhysicsDirectSpaceState3D) -> int:
	var hits := 0
	for p in piece.family():
		var box := p.low_box()
		var probe := BoxShape3D.new()
		probe.size = (box.size - Vector3.ONE * 0.04).max(Vector3.ONE * 0.06)
		var q := PhysicsShapeQueryParameters3D.new()
		q.shape = probe
		q.transform = p.frame * Transform3D(Basis(), box.get_center())
		q.collision_mask = 1
		for r in space.intersect_shape(q, 24):
			var body := r.collider as StaticBody3D
			if body == null:
				continue
			var col := body.shape_owner_get_owner(body.shape_find_owner(r.shape)) as CollisionShape3D
			if col == null:
				continue
			col = col.get_meta(&"von", col)      # Rest einer Reihe: Gerechnet wird an der ganzen
			var gap := share(col.shape, p.frame.affine_inverse() * col.global_transform, box, p.box.end.y)
			if gap == NONE:
				continue
			var cut: Dictionary = _cuts.get_or_add(col, {"gaps": {}, "rest": []})
			cut.gaps[p] = gap
			_rebuild(col)
			hits += 1
	return hits


## Kollision des Stücks wieder einschalten.
func give_back(piece: BreakPiece) -> void:
	for col: CollisionShape3D in _cuts.keys():
		var gaps: Dictionary = _cuts[col].gaps
		var before := gaps.size()
		for p in piece.family():
			gaps.erase(p)
		if gaps.size() < before:
			_rebuild(col)


## Anteil einer Form, der zu einem Stück gehört: Bereich auf ihrer längeren Seite, ALL oder NONE.
## to_piece: Form → Stück; box: das Stück in Höhe des Vans; top: seine Oberkante.
static func share(shape: Shape3D, to_piece: Transform3D, box: AABB, top: float) -> Vector2:
	var size := Vector3.ZERO
	if shape is BoxShape3D:
		size = (shape as BoxShape3D).size
	elif shape is CylinderShape3D:
		var c := shape as CylinderShape3D
		size = Vector3(c.radius * 2.0, c.height, c.radius * 2.0)
	else:
		return NONE
	var upper := to_piece.origin.y + size.y * 0.5
	if upper > top + OVER or upper < 0.1:
		return NONE
	var from := to_piece.affine_inverse()
	var here := from * box.get_center()
	var x := from.basis.x.abs() * box.size.x * 0.5 + from.basis.z.abs() * box.size.z * 0.5
	var along := Vector3.AXIS_X if size.x >= size.z else Vector3.AXIS_Z
	var across := Vector3.AXIS_Z if along == Vector3.AXIS_X else Vector3.AXIS_X
	if size[along] <= x[along] * 2.5 + 0.3:
		# Ein Teil des Stücks (Pfosten der Wäscheleine) oder das ganze: Eine Mitte liegt im anderen
		var inside := true
		for axis: int in [along, across]:
			inside = inside and absf(here[axis]) <= maxf(size[axis] * 0.5, x[axis]) + 0.1
		return ALL if inside else NONE
	if size[across] > SLIM or absf(here[across]) > size[across] * 0.5 + 0.1:
		return NONE
	return Vector2(here[along] - x[along], here[along] + x[along])


## Was von einer Strecke −half … half übrig bleibt, wenn die Lücken fehlen: Array[Vector2].
static func remains(half: float, gaps: Array) -> Array[Vector2]:
	var out: Array[Vector2] = []
	var sorted := gaps.duplicate()
	sorted.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.x < b.x)
	var at := -half
	for g: Vector2 in sorted:
		if g.x - at > SCRAP:
			out.append(Vector2(at, minf(g.x, half)))
		at = maxf(at, g.y)
	if half - at > SCRAP:
		out.append(Vector2(at, half))
	return out


func _rebuild(col: CollisionShape3D) -> void:
	var cut: Dictionary = _cuts[col]
	for r: CollisionShape3D in cut.rest:
		r.queue_free()
		r.disabled = true
	cut.rest.clear()
	if (cut.gaps as Dictionary).is_empty():
		col.disabled = false
		_cuts.erase(col)
		return
	col.disabled = true
	var box := col.shape as BoxShape3D
	if box == null:
		return
	var along := Vector3.AXIS_X if box.size.x >= box.size.z else Vector3.AXIS_Z
	for part in remains(box.size[along] * 0.5, (cut.gaps as Dictionary).values()):
		var c := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = box.size
		shape.size[along] = part.y - part.x
		c.shape = shape
		var shift := Vector3.ZERO
		shift[along] = (part.x + part.y) * 0.5
		c.transform = col.transform.translated_local(shift)
		c.set_meta(&"von", col)
		col.get_parent().add_child(c)
		cut.rest.append(c)
