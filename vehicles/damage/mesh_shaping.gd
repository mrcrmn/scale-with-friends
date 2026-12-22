class_name MeshShaping
extends RefCounted
## Netze für Dellen vorbereiten. Die Bleche aus Blender haben Flächen von einem Meter ohne einen
## einzigen Punkt darin: Dort kann der Shader nichts eindrücken. refine() teilt die Kanten rund um die
## Treffer (das ganze Netz fein zu machen, ergäbe beim Bus 225 000 Dreiecke), split() löst ein Anbauteil (Spiegel, Kennzeichen) aus dem Netz seines Trägers.
## Beides rechnet nur mit Zahlen und darf in einem Nebenfaden laufen.

const EDGE := 0.12             ## m: längere Kanten werden geteilt
const PASSES := 8


## Alle Flächen eines Netzes auslesen (Hauptfaden: die Daten kommen von der Grafikkarte).
static func read(mesh: Mesh) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for s in mesh.get_surface_count():
		var a := mesh.surface_get_arrays(s)
		var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV] if a[Mesh.ARRAY_TEX_UV] != null else PackedVector2Array()
		var index: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(a[Mesh.ARRAY_VERTEX].size()))
		out.append({"at": a[Mesh.ARRAY_VERTEX], "normal": a[Mesh.ARRAY_NORMAL], "uv": uv, "index": index, "material": mesh.surface_get_material(s)})
	return out


static func build(parts: Array[Dictionary]) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	for p in parts:
		if (p.index as PackedInt32Array).is_empty():
			continue
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = p.at
		a[Mesh.ARRAY_NORMAL] = p.normal
		if not (p.uv as PackedVector2Array).is_empty():
			a[Mesh.ARRAY_TEX_UV] = p.uv
		a[Mesh.ARRAY_INDEX] = p.index
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		mesh.surface_set_material(mesh.get_surface_count() - 1, p.material)
	return mesh


## Kanten über max_edge halbieren, solange ihr Dreieck eine der Kugeln (xyz Mitte im Netz, w Radius)
## berührt. Vor jedem Durchgang steht fest, welche Kanten geteilt werden, auch für das Nachbardreieck mit
## eigenen Punkten an derselben Stelle: So entstehen keine Risse.
static func refine(parts: Array[Dictionary], balls: PackedVector4Array, max_edge := EDGE) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var weld := {}                 # Stelle → Nummer; Kantenmitten stehen unter ihrer Kante
	for p in parts:
		out.append({"at": p.at.duplicate(), "normal": p.normal.duplicate(), "uv": p.uv.duplicate(), "index": PackedInt32Array(),
			"todo": p.index, "material": p.material, "id": _ids(p.at, weld)})
	var limit := max_edge * max_edge
	for _pass in PASSES:
		var marked := {}               # Kante (nach Stelle) → Nummer der neuen Stelle in der Mitte
		for p in out:
			_mark(p, balls, limit, marked, weld)
		if marked.is_empty():
			break
		for p in out:
			_split_marked(p, marked)
	for p in out:
		p.index.append_array(p.todo)
		p.erase("todo")
		p.erase("id")
	return out


## Gleiche Stelle, gleiche Nummer, auch über die Flächen eines Netzes hinweg.
static func _ids(at: PackedVector3Array, weld: Dictionary) -> PackedInt32Array:
	var id := PackedInt32Array()
	id.resize(at.size())
	for i in at.size():
		id[i] = weld.get_or_add((at[i] * 5000.0).round(), weld.size())
	return id


static func _key(a: int, b: int) -> int:
	return (mini(a, b) << 32) | maxi(a, b)


static func _mark(p: Dictionary, balls: PackedVector4Array, limit: float, marked: Dictionary, weld: Dictionary) -> void:
	var at: PackedVector3Array = p.at
	var id: PackedInt32Array = p.id
	var todo: PackedInt32Array = p.todo
	for i in range(0, todo.size(), 3):
		var a := at[todo[i]]
		var b := at[todo[i + 1]]
		var c := at[todo[i + 2]]
		var ab := a.distance_squared_to(b) > limit
		var bc := b.distance_squared_to(c) > limit
		var ca := c.distance_squared_to(a) > limit
		if not (ab or bc or ca) or not _touches(a, b, c, balls):
			continue
		for e: Array in [[ab, i, i + 1], [bc, i + 1, i + 2], [ca, i + 2, i]]:
			if e[0]:
				var key := _key(id[todo[e[1]]], id[todo[e[2]]])
				if not marked.has(key):
					# Eigene Nummer für die Mitte; die Stelle selbst braucht dafür niemand nachzuschlagen
					marked[key] = weld.size()
					weld[key] = true


static func _touches(a: Vector3, b: Vector3, c: Vector3, balls: PackedVector4Array) -> bool:
	var n := (b - a).cross(c - a)
	var nn := n.length_squared()
	for s in balls:
		var o := Vector3(s.x, s.y, s.z)
		var r := s.w * s.w
		if nn > 1e-12:
			var off := (o - a).dot(n)
			if off * off > r * nn:
				continue                   # die Ebene des Dreiecks liegt schon zu weit weg
			var q := o - n * (off / nn)
			if (b - a).cross(q - a).dot(n) >= 0.0 and (c - b).cross(q - b).dot(n) >= 0.0 and (a - c).cross(q - c).dot(n) >= 0.0:
				return true
		for e: Array in [[a, b], [b, c], [c, a]]:
			if Geometry3D.get_closest_point_to_segment(o, e[0], e[1]).distance_squared_to(o) < r:
				return true
	return false


static func _split_marked(p: Dictionary, marked: Dictionary) -> void:
	var at: PackedVector3Array = p.at
	var normal: PackedVector3Array = p.normal
	var uv: PackedVector2Array = p.uv
	var id: PackedInt32Array = p.id
	var done: PackedInt32Array = p.index
	var todo: PackedInt32Array = p.todo
	var next := PackedInt32Array()
	var mids := {}
	var m: Array[int] = [-1, -1, -1]
	for i in range(0, todo.size(), 3):
		var t: Array[int] = [todo[i], todo[i + 1], todo[i + 2]]
		var any := false
		for e in 3:
			var u := t[e]
			var v := t[(e + 1) % 3]
			var place: int = marked.get(_key(id[u], id[v]), -1)
			m[e] = -1
			if place < 0:
				continue
			any = true
			var key := _key(u, v)
			var got: int = mids.get(key, -1)
			if got < 0:
				got = at.size()
				mids[key] = got
				at.append((at[u] + at[v]) * 0.5)
				var n := normal[u] + normal[v]
				normal.append(n.normalized() if n.length_squared() > 0.0001 else normal[u])
				id.append(place)
				if not uv.is_empty():
					uv.append((uv[u] + uv[v]) * 0.5)
			m[e] = got
		var a := t[0]
		var b := t[1]
		var c := t[2]
		# Ein, zwei oder drei neue Punkte → zwei, drei oder vier Dreiecke mit demselben Umlauf. Wen jetzt
		# niemand teilt, den teilt auch später keiner mehr: Teile eines Dreiecks ragen nie über es hinaus.
		if not any:
			done.append_array(t)
		elif m[0] >= 0 and m[1] >= 0 and m[2] >= 0:
			next.append_array([a, m[0], m[2], m[0], b, m[1], m[2], m[1], c, m[0], m[1], m[2]])
		elif m[0] >= 0 and m[1] >= 0:
			next.append_array([m[0], b, m[1], a, m[0], m[1], a, m[1], c])
		elif m[1] >= 0 and m[2] >= 0:
			next.append_array([m[1], c, m[2], b, m[1], m[2], b, m[2], a])
		elif m[2] >= 0 and m[0] >= 0:
			next.append_array([m[2], a, m[0], c, m[2], m[0], c, m[0], b])
		elif m[0] >= 0:
			next.append_array([a, m[0], c, m[0], b, c])
		elif m[1] >= 0:
			next.append_array([b, m[1], a, m[1], c, a])
		else:
			next.append_array([c, m[2], b, m[2], a, b])
	p.at = at
	p.normal = normal
	p.uv = uv
	p.id = id
	p.index = done
	p.todo = next


## Zusammenhängende Stücke herauslösen: pick(Mitte des Stücks, Materialname) entscheidet.
## Ergebnis: [Rest, Herausgelöstes].
static func split(parts: Array[Dictionary], pick: Callable) -> Array:
	var rest: Array[Dictionary] = []
	var taken: Array[Dictionary] = []
	for p in parts:
		var at: PackedVector3Array = p.at
		var index: PackedInt32Array = p.index
		var root := _pieces(at, index)
		var boxes := {}
		for i in at.size():
			var r := root[i]
			boxes[r] = (boxes[r] as AABB).expand(at[i]) if boxes.has(r) else AABB(at[i], Vector3.ZERO)
		var label: String = p.material.resource_name if p.material else ""
		var chosen := {}
		for r: int in boxes:
			chosen[r] = pick.call((boxes[r] as AABB).get_center(), label)
		var keep := PackedInt32Array()
		var take := PackedInt32Array()
		for i in range(0, index.size(), 3):
			var goal := take if chosen[root[index[i]]] else keep
			goal.append(index[i])
			goal.append(index[i + 1])
			goal.append(index[i + 2])
		for e: Array in [[keep, rest], [take, taken]]:
			if not (e[0] as PackedInt32Array).is_empty():
				var q := p.duplicate()
				q.index = e[0]
				(e[1] as Array).append(_compact(q))
	return [rest, taken]


## Zu jedem Punkt die Nummer seines Stücks; Punkte an derselben Stelle gehören zusammen.
static func _pieces(at: PackedVector3Array, index: PackedInt32Array) -> PackedInt32Array:
	var root := PackedInt32Array()
	root.resize(at.size())
	var same := {}
	for i in at.size():
		var key := (at[i] * 2000.0).round()
		root[i] = same.get_or_add(key, i)
	for i in range(0, index.size(), 3):
		var a := _find(root, index[i])
		for k in 2:
			var b := _find(root, index[i + 1 + k])
			if a != b:
				root[maxi(a, b)] = mini(a, b)
				a = mini(a, b)
	for i in at.size():
		root[i] = _find(root, i)
	return root


static func _find(root: PackedInt32Array, i: int) -> int:
	while root[i] != i:
		i = root[i]
	return i


## Punkte weglassen, die kein Dreieck mehr benutzt.
static func _compact(p: Dictionary) -> Dictionary:
	var used := {}
	var at := PackedVector3Array()
	var normal := PackedVector3Array()
	var uv := PackedVector2Array()
	var index := PackedInt32Array()
	for i: int in p.index:
		if not used.has(i):
			used[i] = at.size()
			at.append(p.at[i])
			normal.append(p.normal[i])
			if not (p.uv as PackedVector2Array).is_empty():
				uv.append(p.uv[i])
		index.append(used[i])
	return {"at": at, "normal": normal, "uv": uv, "index": index, "material": p.material}
