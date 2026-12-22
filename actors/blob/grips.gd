class_name Grips
## Griffe aller Gegenstände, je Gegenstand einmal gerechnet und gemerkt: tastet das Modell ab und
## gibt die Punkte an GripSolver weiter. Die Ichansicht rechnet sie beim Start nebenher vor
## (warm_up), damit das erste Zücken nicht ruckelt.

const STEP := 0.0045           ## Abstand der Punkte auf der Oberfläche (Handmaß, m)

static var _known := {}
static var _queue: Array[ItemData] = []
static var _job := -1                  ## laufende Rechnung im Hintergrund
static var _job_for := &""
static var _job_out: Array = []


static func of(data: ItemData) -> GripSolver.Result:
	if not _known.has(data.id):
		var grip := GripData.of(data)
		_known[data.id] = GripSolver.solve(surface(data, grip), grip, HandShape.get_shape())
	return _known[data.id]


## Die Griffe aller kleinen Gegenstände stehen an.
static func plan() -> void:
	for data: ItemData in ItemDB.all():
		if data.is_small() and not _known.has(data.id) and data not in _queue:
			_queue.append(data)


## Ein Schritt je Bild: Netze liest der Hauptfaden, gerechnet wird im Hintergrund.
static func warm_up() -> void:
	if _job >= 0:
		if WorkerThreadPool.is_task_completed(_job):
			finish()
		return
	while _queue and _known.has(_queue[0].id):
		_queue.pop_front()
	if _queue.is_empty():
		return
	var data: ItemData = _queue.pop_front()
	var grip := GripData.of(data)
	var shape := HandShape.get_shape()
	var visual := ItemVisual.build(data)
	var mesh := faces(visual)
	visual.free()
	var out := []
	_job_for = data.id
	_job_out = out
	_job = WorkerThreadPool.add_task(func() -> void:
		out.append(GripSolver.solve(sample(mesh, grip.at, GripSolver.REACH / grip.scale, STEP / grip.scale), grip, shape)))


## Auf die laufende Rechnung warten und ihr Ergebnis übernehmen.
static func finish() -> void:
	if _job < 0:
		return
	WorkerThreadPool.wait_for_task_completion(_job)
	_job = -1
	if not _known.has(_job_for):
		_known[_job_for] = _job_out[0]


## Griff an einem Modell, das kein eigener Gegenstand ist (data/grips/<name>.tres).
static func of_model(file: String, id: StringName) -> GripSolver.Result:
	if not _known.has(id):
		var grip: GripData = load("%s%s.tres" % [GripData.DIR, id])
		var model := ModelShelf.take(file, id)
		_known[id] = GripSolver.solve(scan(model, grip.at, GripSolver.REACH / grip.scale, STEP / grip.scale), grip, HandShape.get_shape())
		model.free()
	return _known[id]


## Punkte auf der Oberfläche des Modells rund um die Griffstelle, in Koordinaten des Gegenstands.
static func surface(data: ItemData, grip: GripData) -> PackedVector3Array:
	var visual := ItemVisual.build(data)
	var out := scan(visual, grip.at, GripSolver.REACH / grip.scale, STEP / grip.scale)
	visual.free()
	return out


## Alle Netze unter root abtasten, im Umkreis reach um at, ungefähr alle step Meter ein Punkt.
static func scan(root: Node3D, at: Vector3, reach: float, step: float) -> PackedVector3Array:
	return sample(faces(root), at, reach, step)


## Dreiecke aller Netze unter root in dessen Koordinaten.
static func faces(root: Node3D) -> PackedVector3Array:
	var out := PackedVector3Array()
	for mi in ModelLib.meshes(root):
		if mi.mesh:
			out.append_array(to_root(mi, root) * mi.mesh.get_faces())
	return out


static func sample(triangles: PackedVector3Array, at: Vector3, reach: float, step: float) -> PackedVector3Array:
	var seen := {}
	for i in range(0, triangles.size(), 3):
		var a := triangles[i]
		var ab := triangles[i + 1] - a
		var ac := triangles[i + 2] - a
		var lab := ab.length()
		var lac := ac.length()
		if a.distance_to(at) > reach + maxf(lab, lac):
			continue
		var n := maxi(ceili(maxf(maxf(lab, lac), (ac - ab).length()) / step), 1)
		for u in n + 1:
			for v in n + 1 - u:
				var p := a + ab * (float(u) / n) + ac * (float(v) / n)
				var cell := Vector3i((p / step).round())
				if not seen.has(cell) and p.distance_to(at) < reach:
					seen[cell] = p
	return PackedVector3Array(seen.values())


static func to_root(n: Node3D, root: Node3D) -> Transform3D:
	var xf := Transform3D()
	while n != root:
		xf = n.transform * xf
		n = n.get_parent() as Node3D
	return xf
