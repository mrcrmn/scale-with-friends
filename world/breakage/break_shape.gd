class_name BreakShape
extends RefCounted
## Rechnet am Netz: verbiegt Ecken um den Fuß eines Stücks und schneidet ein Stück in Bruchstücke.
## Ohne Nodes und ohne Netze der Grafikkarte, darf also in einem eigenen Thread laufen.

const KNEE := Vector2(0.12, 0.75)        ## Höhen, zwischen denen sich ein Mast biegt
const THIN := 0.0005
const THICK := 0.08              ## m: dünner rechnet die Physik kein Bruchstück
const TOUCH := 0.012             ## m: So nah gehören zwei Teile zusammen (Pfosten und Latte)
const MANY := 160                ## mehr Einzelteile (Laub, Blüten) zerlegt niemand weiter


## Kippt alles starr um den Fuß. lean: Richtung (x, z) mal Winkel.
static func tilt(pivot: Vector3, lean: Vector2) -> Transform3D:
	var angle := lean.length()
	if angle < 0.0001:
		return Transform3D()
	var axis := Vector3.UP.cross(Vector3(lean.x, 0, lean.y)).normalized()
	var turn := Basis(axis, angle)
	return Transform3D(turn, pivot - turn * pivot)


## Lage von allem oberhalb des Knicks (Schilder, Leuchten, Schrift).
static func lift(pivot: Vector3, lean: Vector2) -> Transform3D:
	var angle := lean.length()
	if angle < 0.0001:
		return Transform3D()
	var top := pivot + Vector3.UP * KNEE.y
	var turn := tilt(Vector3.ZERO, lean).basis
	return Transform3D(turn, _spine(pivot, lean, KNEE.y) - turn * top)


## Biegt Punkte (Welt): Unter dem Knick bleiben sie stehen, darin laufen sie auf einem Bogen, darüber
## kippen sie als Ganzes.
static func bend(points: PackedVector3Array, pivot: Vector3, lean: Vector2) -> PackedVector3Array:
	var angle := lean.length()
	if angle < 0.0001:
		return points
	var out: PackedVector3Array = lift(pivot, lean) * points
	for i in points.size():
		var h := points[i].y - pivot.y
		if h >= KNEE.y:
			continue
		if h <= KNEE.x:
			out[i] = points[i]
			continue
		var part := lean * ((h - KNEE.x) / (KNEE.y - KNEE.x))
		out[i] = _spine(pivot, lean, h) + tilt(Vector3.ZERO, part).basis * (points[i] - pivot - Vector3.UP * h)
	return out


## Punkt der Mittellinie, der vor dem Biegen in Höhe h lag (h höchstens am Ende des Knicks).
static func _spine(pivot: Vector3, lean: Vector2, h: float) -> Vector3:
	var angle := lean.length()
	var radius := (KNEE.y - KNEE.x) / angle
	var a := angle * clampf((h - KNEE.x) / (KNEE.y - KNEE.x), 0.0, 1.0)
	var way := lean / angle
	var side := radius * (1.0 - cos(a))
	return pivot + Vector3(way.x * side, KNEE.x + radius * sin(a), way.y * side)


# --- Bruchstücke ------------------------------------------------------------------------------

## Schneidet ein Stück quer zu seiner längsten Seite in count Teile. bits: {"arrays", "xf" (→ Stück),
## "mat", "tint"}. Was danach lose in der Luft hinge, wird ein eigenes Teil; übrig bleiben die count
## größten, der Rest geht in den Splittern unter. Jedes Teil: {"box": AABB, "faces": {Material → Mesh-Felder}}, die Ecken ab der Mitte
## seiner Box.
static func shatter(bits: Array, count: int, seed_value := 0) -> Array[Dictionary]:
	var parts := [{}]                    ## je Teil: Material → {"v", "n", "c", "u"}
	var whole := AABB()
	var first := true
	for b: Dictionary in bits:
		var soup := _soup(b)
		var to: Dictionary = parts[0]
		if not to.has(b.mat):
			to[b.mat] = soup
		else:
			for key: String in soup:
				to[b.mat][key].append_array(soup[key])
		for v: Vector3 in soup.v:
			whole = AABB(v, Vector3.ZERO) if first else whole.expand(v)
			first = false
	var axis := whole.size.max_axis_index()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	for i in range(1, count):
		var at := whole.position[axis] + whole.size[axis] * (float(i) / count + rng.randf_range(-0.1, 0.1))
		var low := {}
		var high := {}
		for mat: Variant in parts[-1]:
			var cut := _cut(parts[-1][mat], axis, at)
			if not (cut[0].v as PackedVector3Array).is_empty():
				low[mat] = cut[0]
			if not (cut[1].v as PackedVector3Array).is_empty():
				high[mat] = cut[1]
		parts.pop_back()
		parts.append(low)
		parts.append(high)
	var out: Array[Dictionary] = []
	for faces: Dictionary in parts:
		for island: Dictionary in _islands(faces):
			out.append(_centred(island))
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return _bulk(a.box) > _bulk(b.box))
	return out.slice(0, count)


static func _bulk(box: AABB) -> float:
	var s := box.size.max(Vector3.ONE * 0.02)
	return s.x * s.y * s.z


## Zusammenhängende Teile: Dreiecke mit gemeinsamen Ecken, dazu alles, was sich berührt.
static func _islands(faces: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if faces.is_empty():
		return out
	var up := PackedInt32Array()             ## je Ecke ein Vertreter
	var known := {}                          ## Punkt (gerastert) → Nummer
	var root := func(i: int) -> int:
		while up[i] != i:
			i = up[i]
		return i
	var corner := {}                         ## Material → Nummer der ersten Ecke je Dreieck
	for mat: Variant in faces:
		var v: PackedVector3Array = faces[mat].v
		var first := PackedInt32Array()
		for t in range(0, v.size(), 3):
			var one := -1
			for k in 3:
				var key := Vector3i((v[t + k] * 1000.0).round())
				if not known.has(key):
					known[key] = up.size()
					up.append(up.size())
				var r: int = root.call(known[key])
				if one < 0:
					one = r
				elif r != one:
					up[r] = one
			first.append(one)
		corner[mat] = first
	var boxes := {}
	for mat: Variant in faces:
		var v: PackedVector3Array = faces[mat].v
		for i in v.size():
			var r: int = root.call(corner[mat][i / 3])
			boxes[r] = (boxes[r] as AABB).expand(v[i]) if boxes.has(r) else AABB(v[i], Vector3.ZERO)
	var ids := boxes.keys()
	if ids.size() > MANY:
		out.append(faces)
		return out
	for a in ids.size():
		for b in range(a + 1, ids.size()):
			if (boxes[ids[a]] as AABB).grow(TOUCH).intersects(boxes[ids[b]]):
				up[root.call(ids[b])] = root.call(ids[a])
	var by := {}
	for mat: Variant in faces:
		var from: Dictionary = faces[mat]
		for t in range(0, (from.v as PackedVector3Array).size(), 3):
			var island: Dictionary = by.get_or_add(root.call(corner[mat][t / 3]), {})
			if not island.has(mat):
				island[mat] = {"v": PackedVector3Array(), "n": PackedVector3Array(), "c": PackedColorArray(), "u": PackedVector2Array()}
			for k in 3:
				_push(island[mat], from.v[t + k], from.n[t + k], from.c[t + k], from.u[t + k])
	for island: Dictionary in by.values():
		out.append(island)
	return out


static func _centred(faces: Dictionary) -> Dictionary:
	var hull := AABB()
	var first := true
	for mat: Variant in faces:
		for v: Vector3 in faces[mat].v:
			hull = AABB(v, Vector3.ZERO) if first else hull.expand(v)
			first = false
	var ready := {}
	for mat: Variant in faces:
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = Transform3D(Basis(), -hull.get_center()) * (faces[mat].v as PackedVector3Array)
		arrays[Mesh.ARRAY_NORMAL] = faces[mat].n
		arrays[Mesh.ARRAY_COLOR] = faces[mat].c
		arrays[Mesh.ARRAY_TEX_UV] = faces[mat].u
		ready[mat] = arrays
	return {"box": hull, "faces": ready, "hull": _outline(ready, hull.size)}


## Die äußersten Ecken in 26 Richtungen (um die Mitte): Damit kippt ein Pfosten mit Leine um, statt wie ein
## Kasten stehen zu bleiben. Flaches bekommt etwas Dicke, sonst hat es keinen Rauminhalt.
static func _outline(faces: Dictionary, size: Vector3) -> PackedVector3Array:
	var points := {}
	for mat: Variant in faces:
		for v: Vector3 in faces[mat][Mesh.ARRAY_VERTEX]:
			points[v.snappedf(0.01)] = true
	var found := {}
	for x in range(-1, 2):
		for y in range(-1, 2):
			for z in range(-1, 2):
				var way := Vector3(x, y, z)
				if way == Vector3.ZERO:
					continue
				var far := -INF
				var best := Vector3.ZERO
				for v: Vector3 in points:
					var d := way.dot(v)
					if d > far:
						far = d
						best = v
				found[best] = true
	for axis in 3:
		if size[axis] < THICK:
			var wide := {}
			for v: Vector3 in found:
				for side: float in [-0.5, 0.5]:
					var w := v
					w[axis] = side * THICK
					wide[w] = true
			found = wide
	return PackedVector3Array(found.keys())


## Einzelne Dreiecke ohne Index, Ecken in den Koordinaten des Stücks.
static func _soup(b: Dictionary) -> Dictionary:
	var from: Array = b.arrays
	var xf: Transform3D = b.xf
	var points: PackedVector3Array = xf * (from[Mesh.ARRAY_VERTEX] as PackedVector3Array)
	var normals: PackedVector3Array = Transform3D(xf.basis.inverse().transposed(), Vector3.ZERO) * (from[Mesh.ARRAY_NORMAL] as PackedVector3Array)
	var has_colors: bool = from[Mesh.ARRAY_COLOR] != null and not (from[Mesh.ARRAY_COLOR] as PackedColorArray).is_empty()
	var has_uv: bool = from[Mesh.ARRAY_TEX_UV] != null and not (from[Mesh.ARRAY_TEX_UV] as PackedVector2Array).is_empty()
	var index := PackedInt32Array()
	if from[Mesh.ARRAY_INDEX] != null and not (from[Mesh.ARRAY_INDEX] as PackedInt32Array).is_empty():
		index = from[Mesh.ARRAY_INDEX]
	else:
		index = PackedInt32Array(range(points.size()))
	var n := index.size()
	var v := PackedVector3Array()
	var turned := PackedVector3Array()
	var c := PackedColorArray()
	var u := PackedVector2Array()
	v.resize(n)
	turned.resize(n)
	c.resize(n)
	u.resize(n)
	c.fill(b.tint)
	var colors: PackedColorArray = from[Mesh.ARRAY_COLOR] if has_colors else PackedColorArray()
	var uvs: PackedVector2Array = from[Mesh.ARRAY_TEX_UV] if has_uv else PackedVector2Array()
	for i in n:
		var k := index[i]
		v[i] = points[k]
		turned[i] = normals[k].normalized()
		if has_colors:
			c[i] = colors[k] * (b.tint as Color)
		if has_uv:
			u[i] = uvs[k]
	return {"v": v, "n": turned, "c": c, "u": u}


## Schnitt quer zu einer Achse: [darunter, darüber], die Schnittflächen sind geschlossen.
static func _cut(soup: Dictionary, axis: int, at: float) -> Array:
	var sides := []
	for s in 2:
		sides.append({"v": PackedVector3Array(), "n": PackedVector3Array(), "c": PackedColorArray(), "u": PackedVector2Array()})
	var seam: Array[Vector3] = []             ## je zwei Punkte: eine Kante der Schnittfläche
	var seam_look := []                       ## [Farbe, UV] je Kante
	var v: PackedVector3Array = soup.v
	var n: PackedVector3Array = soup.n
	var c: PackedColorArray = soup.c
	var u: PackedVector2Array = soup.u
	for t in range(0, v.size(), 3):
		var over := 0
		for k in 3:
			if v[t + k][axis] > at:
				over += 1
		if over == 0 or over == 3:
			var to: Dictionary = sides[1 if over == 3 else 0]
			for k in 3:
				_push(to, v[t + k], n[t + k], c[t + k], u[t + k])
			continue
		var polys := [[], []]
		var cross: Array[Vector3] = []
		for k in 3:
			var a := t + k
			var b := t + (k + 1) % 3
			var up := v[a][axis] > at
			polys[1 if up else 0].append([v[a], n[a], c[a], u[a]])
			if up != (v[b][axis] > at):
				var f := (at - v[a][axis]) / (v[b][axis] - v[a][axis])
				var mid := [v[a].lerp(v[b], f), n[a].lerp(n[b], f), c[a].lerp(c[b], f), u[a]]
				polys[0].append(mid)
				polys[1].append(mid)
				cross.append(mid[0])
		for s in 2:
			for k in range(1, polys[s].size() - 1):
				for e: Array in [polys[s][0], polys[s][k], polys[s][k + 1]]:
					_push(sides[s], e[0], e[1], e[2], e[3])
		if cross.size() == 2 and cross[0].distance_squared_to(cross[1]) > THIN * THIN:
			seam.append_array(cross)
			seam_look.append([c[t], u[t]])
	_close(sides, seam, seam_look, axis)
	return sides


static func _push(to: Dictionary, p: Vector3, normal: Vector3, color: Color, uv: Vector2) -> void:
	to.v.append(p)
	to.n.append(normal)
	to.c.append(color)
	to.u.append(uv)


## Deckel auf die Schnittflächen: zusammenhängende Kanten bilden einen Ring, gefüllt ab seiner Mitte.
static func _close(sides: Array, seam: Array[Vector3], look: Array, axis: int) -> void:
	var ring := {}                            ## Punkt (gerastert) → Vertreter seines Rings
	var root := func(key: Vector3i) -> Vector3i:
		while ring[key] != key:
			key = ring[key]
		return key
	for i in range(0, seam.size(), 2):
		var a := Vector3i((seam[i] * 1000.0).round())
		var b := Vector3i((seam[i + 1] * 1000.0).round())
		for key: Vector3i in [a, b]:
			if not ring.has(key):
				ring[key] = key
		ring[root.call(a)] = root.call(b)
	var middle := {}                          ## Vertreter → (Summe, Zahl)
	for i in seam.size():
		var key: Vector3i = root.call(Vector3i((seam[i] * 1000.0).round()))
		var sum: Array = middle.get_or_add(key, [Vector3.ZERO, 0])
		sum[0] += seam[i]
		sum[1] += 1
	var out := Vector3.ZERO
	out[axis] = 1.0
	for i in range(0, seam.size(), 2):
		var sum: Array = middle[root.call(Vector3i((seam[i] * 1000.0).round()))]
		var mid: Vector3 = sum[0] / float(sum[1])
		var tri := [mid, seam[i], seam[i + 1]]
		# Godot zeichnet Dreiecke im Uhrzeigersinn von vorn
		if (tri[1] - mid).cross(tri[2] - mid).dot(out) > 0.0:
			tri = [mid, seam[i + 1], seam[i]]
		for k in 3:
			_push(sides[0], tri[k], out, look[i / 2][0], look[i / 2][1])
			_push(sides[1], tri[2 - k], -out, look[i / 2][0], look[i / 2][1])
