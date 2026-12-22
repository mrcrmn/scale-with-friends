class_name GripSolver
extends RefCounted
## Legt einen Gegenstand in die rechte Hand und schließt die Finger, bis jedes Glied seine
## Oberfläche berührt. Reine Rechnung im Handmaß (HandShape) ohne Szene, das Ergebnis merkt sich
## Grips. Der Gegenstand kommt als Punktwolke seiner Oberfläche. Ein Finger beugt sich in allen
## Gelenken gemeinsam; liegt ein Glied an, beugen sich nur noch die Glieder dahinter weiter.

const PRESS := 0.001           ## so tief drückt sich die weiche Haut an (Handmaß, m)
const TOUCH := 0.0003          ## ab diesem Abstand gilt ein Glied als angelegt
const REACH := 0.19            ## weiter weg vom Handteller ist für die Finger egal
const CELL := 0.002            ## Raster beim Ausdünnen der Punkte
const COARSE := 0.004          ## dasselbe, wo es auf den Millimeter nicht ankommt
const NONE := 100.0
const RATE := Vector3(1.0, 1.1, 0.75)          ## so schnell beugen sich die drei Gelenke
const FINGER_LIMIT := Vector3(88, 105, 75)     ## größte Beugung (Grad)
const THUMB_LIMIT := Vector3(45, 75, 65)
## Ansätze des Daumens zum Ausprobieren: Richtung und wohin er sich beugt
const THUMBS := [
	[Vector3(-0.35, -0.93, 0.10), Vector3(0.1, 0.2, -1.0)],
	[Vector3(-0.08, -0.98, 0.16), Vector3(0.0, 0.2, -1.0)],
	[Vector3(-0.10, -0.98, -0.10), Vector3(0.0, 0.3, -1.0)],
	[Vector3(-0.22, -0.94, 0.30), Vector3(0.0, 0.0, -1.0)],
	[Vector3(-0.55, -0.80, 0.05), Vector3(0.3, 0.2, -1.0)],
	[Vector3(-0.70, -0.68, -0.15), Vector3(0.5, 0.0, -0.9)],
	[Vector3(-0.42, -0.86, -0.28), Vector3(0.1, 0.3, -1.0)],
	[Vector3(-0.72, -0.45, -0.52), Vector3(0.6, -0.5, -0.3)],
	[Vector3(-0.60, -0.62, -0.50), Vector3(0.4, 0.5, -0.8)],
	[Vector3(-0.45, -0.62, -0.64), Vector3(0.3, 0.8, -0.5)],
	[Vector3(-0.30, -0.80, -0.52), Vector3(0.2, 0.7, -0.7)],
	[Vector3(-0.62, -0.20, -0.76), Vector3(0.3, -0.9, -0.1)],
	[Vector3(-0.15, -0.88, -0.45), Vector3(0.0, 0.5, -0.9)],
	[Vector3(-0.20, -0.70, -0.68), Vector3(0.0, 0.7, -0.7)],
]


## Ergebnis: Lage des Gegenstands in der Hand, Fingerhaltung und wie gut sie anliegt.
class Result:
	var item: Transform3D                  ## Gegenstand → rechte Hand (mit Maßstab)
	var fingers: FingerPose
	var gaps := PackedFloat32Array()       ## Abstand je Finger zur Oberfläche, negativ = eingedrückt
	var palm := 0.0                        ## dasselbe für den Handteller
	var style := GripData.Style.FIST


## Griffart: Richtungen von Daumenseite und Handteller, Stelle in der Hand, Anlegerichtungen und
## Fingerhaltung vor dem Schließen.
static func style_of(style: GripData.Style) -> Dictionary:
	match style:
		GripData.Style.EDGE:
			var a := deg_to_rad(33.0)
			var along := Vector3(0, -sin(a), -cos(a))
			var off := Vector3(0, -cos(a), sin(a))
			return {
				"palm": -along, "at": Vector3(0, 0.004, -0.040) + off * 0.040 + along * 0.03,
				"seat": [-along], "start": [Vector3(8, 6, 6)], "spread": 3.0,
			}
		GripData.Style.PINCH:
			return {
				"palm": Vector3(0, 0.9, -0.42), "at": Vector3(-0.016, -0.038, -0.072),
				"seat": [], "start": [Vector3(4, 4, 4), Vector3(4, 4, 4), Vector3(58, 74, 40)], "spread": 0.0, "used": 2,
			}
		GripData.Style.PISTOL:
			return {
				"palm": Vector3(0, 1, 0), "at": Vector3(0, -0.05, -0.036),
				"seat": [Vector3(0, 1, 0), Vector3(0, 0, 1), Vector3(0, 1, 0)],
				"start": [Vector3(0, 12, 4), Vector3(0, 4, 4), Vector3(0, 4, 4)], "spread": -1.5,
			}
	return {
		"palm": Vector3(0, 1, 0), "at": Vector3(0, -0.05, -0.036),
		"seat": [Vector3(0, 1, 0), Vector3(0, 0, 1), Vector3(0, 1, 0)],
		"start": [Vector3(0, 4, 4)], "spread": -1.5,
	}


## Gegenstand (Oberflächenpunkte in seinen Koordinaten) nach den Griffdaten fassen.
static func solve(surface: PackedVector3Array, grip: GripData, shape: HandShape) -> Result:
	var style := style_of(grip.style)
	var r := Result.new()
	r.style = grip.style
	var turn := frame(Vector3.LEFT, style.palm) * frame(grip.thumb, grip.palm).transposed()
	r.item = Transform3D(turn.scaled(Vector3.ONE * grip.scale), style.at) * Transform3D(Basis(), -grip.at)
	var points := r.item * surface
	var pads: Array[Array] = shape.palm.duplicate()
	var web := shape.roots[HandShape.THUMB]              # Daumenballen
	pads.append([web, web + Vector3(-0.004, -0.014, 0.001), shape.radii[HandShape.THUMB][0], shape.radii[HandShape.THUMB][0]])
	for dir: Vector3 in style.seat:
		var way := dir * (slide(points, pads, dir) + PRESS)
		points = Transform3D(Basis(), way) * points
		r.item.origin += way
	r.fingers = FingerPose.make(style.spread, style.start, THUMBS[0][0], THUMBS[0][1], Vector3.ZERO)
	if grip.gap != 0.0:
		var off: Vector3 = -(style.seat.back() as Vector3) * grip.gap if style.seat else Vector3.ZERO
		points = Transform3D(Basis(), off) * points
		r.item.origin += off
	for k: int in style.get("used", HandShape.THUMB):     # die übrigen bleiben eingerollt
		r.fingers.angles[k] += RATE * deg_to_rad(grip.curl[k])
		close(points, r.fingers, k, FINGER_LIMIT, shape)
	_place_thumb(points, r.fingers, shape)
	measure(points, r, shape)
	return r


## Rechtwinklige Achsen: x zur Daumenseite, y zum Handteller.
static func frame(thumb: Vector3, palm: Vector3) -> Basis:
	var x := thumb.normalized()
	var y := (palm - x * palm.dot(x)).normalized()
	return Basis(x, y, x.cross(y))


## Wie weit sich die Punkte in Richtung dir schieben lassen, bis einer eine Kapsel berührt
## (negativ: so weit müssen sie zurück). Kapsel: [von, bis, Radius, Radius].
static func slide(points: PackedVector3Array, capsules: Array[Array], dir: Vector3) -> float:
	# Von allen Punkten in einer Spalte entlang dir zählt nur der vorderste
	var u := dir.cross(Vector3.RIGHT if absf(dir.x) < 0.7 else Vector3.UP).normalized()
	var v := dir.cross(u)
	var front := {}
	for p in points:
		var cell := Vector2i(roundi(p.dot(u) / COARSE), roundi(p.dot(v) / COARSE))
		var last = front.get(cell)
		if last == null or p.dot(dir) > (last as Vector3).dot(dir):
			front[cell] = p
	var best := NONE
	for c in capsules:
		for step in 9:                                    # Kapsel als Reihe von Kugeln
			var t := step / 8.0
			var at: Vector3 = (c[0] as Vector3).lerp(c[1], t)
			var r: float = lerpf(c[2], c[3], t)
			for p: Vector3 in front.values():
				var q := p - at
				var b := q.dot(dir)
				var d := b * b - q.length_squared() + r * r
				if d > 0.0:
					best = minf(best, -b - sqrt(d))
	return 0.0 if best == NONE else best


## Einen Finger beugen, bis er anliegt oder seine Grenze erreicht.
static func close(points: PackedVector3Array, pose: FingerPose, k: int, limit: Vector3, shape: HandShape) -> void:
	var long := shape.lengths[k]
	var thick := shape.radii[k]
	var flat := _flatten(points, pose, k, shape)
	var angles := pose.angles[k]
	var most := limit * (PI / 180.0)
	var first := 0                                        # Gelenke davor stehen fest
	for turn in 60:
		var nearest := NONE
		var touching := -1
		var at := Vector2.ZERO
		var angle := 0.0
		for l in HandShape.JOINTS:
			angle += angles[l]
			var e := Vector2(cos(angle), sin(angle))
			if l >= first:
				var clear := _clearance(flat, at, e, long[l], l == first) - thick[l] + PRESS
				nearest = minf(nearest, clear)
				if clear < TOUCH:
					touching = l
			at += e * long[l]
		if touching >= 0:
			first = touching + 1
			if first >= HandShape.JOINTS:
				break
			continue
		# So weit kann sich kein Punkt des Fingers bewegen, ohne dass er etwas berührt
		var speed := 0.0
		var arm := thick[0]
		var moving := false
		for l in range(HandShape.JOINTS - 1, first - 1, -1):
			arm += long[l]
			if angles[l] < most[l]:
				speed += RATE[l] * arm
				moving = true
		if not moving:
			break
		var way := minf(nearest / speed, 0.6)
		for l in range(first, HandShape.JOINTS):
			angles[l] = minf(angles[l] + RATE[l] * way, maxf(most[l], angles[l]))
	pose.angles[k] = angles


## Punkte in die Ebene des Fingers legen: entlang, Beugerichtung, z = Quadrat des seitlichen Abstands.
static func _flatten(points: PackedVector3Array, pose: FingerPose, k: int, shape: HandShape) -> PackedVector3Array:
	var u := pose.dirs[k]
	var axis := pose.bends[k]
	var v := axis.cross(u)
	var root := shape.roots[k]
	var widest := shape.radii[k][0]
	var far := shape.lengths[k][0] + shape.lengths[k][1] + shape.lengths[k][2] + widest
	var cells := {}
	for p in points:
		var q := p - root
		var w := q.dot(axis)
		if absf(w) > widest or q.length_squared() > far * far:
			continue
		var x := q.dot(u)
		var y := q.dot(v)
		var cell := Vector2i(roundi(x / CELL), roundi(y / CELL))
		var last = cells.get(cell)
		if last == null or w * w < (last as Vector3).z:
			cells[cell] = Vector3(x, y, w * w)
	return PackedVector3Array(cells.values())


## Kleinster Abstand der Punkte zur Mittellinie eines Glieds. Zählt nur, worauf es sich zubewegt;
## was am eigenen Gelenk liegt (own), erreicht es durch Beugen nicht.
static func _clearance(flat: PackedVector3Array, at: Vector2, e: Vector2, long: float, own: bool) -> float:
	var best := NONE
	for q in flat:
		var dx := q.x - at.x
		var dy := q.y - at.y
		var side := dy * e.x - dx * e.y
		if side <= 0.0:
			continue
		var t := dx * e.x + dy * e.y
		if t < 0.0:
			if own:
				continue
			best = minf(best, t * t + side * side + q.z)
		elif t > long:
			best = minf(best, (t - long) * (t - long) + side * side + q.z)
		else:
			best = minf(best, side * side + q.z)
	return sqrt(best)


## Den Daumen aus mehreren Ansätzen schließen und den nehmen, der am besten anliegt. Die Finger
## sind dabei im Weg.
static func _place_thumb(points: PackedVector3Array, pose: FingerPose, shape: HandShape) -> void:
	var k := HandShape.THUMB
	var cells := {}
	for p in points:
		if p.distance_squared_to(shape.roots[k]) < 0.0144:
			cells[Vector3i((p / COARSE).round())] = p
	var near := PackedVector3Array(cells.values())
	var others := _finger_points(pose, shape)
	var all := near + others
	var best := -NONE
	var chosen := pose
	for way: Array in THUMBS:
		var p := pose.duplicate()
		p.dirs[k] = (way[0] as Vector3).normalized()
		p.bends[k] = p.dirs[k].cross(way[1]).normalized()
		p.angles[k] = Vector3.ZERO
		var free := _thumb_gaps(all, p, shape)
		var blocked := minf(0.0, minf(free.x, minf(free.y, free.z)) + PRESS)
		if blocked < -0.004:
			if blocked * 1000.0 > best:
				best = blocked * 1000.0
				chosen = p
			continue
		close(all, p, k, THUMB_LIMIT, shape)
		var gaps := _thumb_gaps(near, p, shape)
		var score := blocked * 1000.0 - maxf(0.0, minf(gaps.x, minf(gaps.y, gaps.z))) * 300.0
		score += (1.0 if gaps.y < 0.002 else 0.0) + (2.0 if gaps.z < 0.002 else 0.0)
		# Ein seitlich abstehender Daumen greift schlechter
		score -= maxf(shape.roots[k].x - shape.points(p, k)[3].x - 0.02, 0.0) * 60.0
		score -= (p.angles[k].x + p.angles[k].y + p.angles[k].z) * 0.2
		if score > best:
			best = score
			chosen = p
	pose.dirs = chosen.dirs
	pose.bends = chosen.bends
	pose.angles = chosen.angles
	close(points + others, pose, k, THUMB_LIMIT, shape)


static func _thumb_gaps(points: PackedVector3Array, pose: FingerPose, shape: HandShape) -> Vector3:
	var at := shape.points(pose, HandShape.THUMB)
	var out := Vector3.ZERO
	for j in HandShape.JOINTS:
		var r := shape.radii[HandShape.THUMB][j]
		out[j] = distance(points, at[j], at[j + 1], r, r)
	return out


## Oberfläche der gebeugten Finger als Punkte.
static func _finger_points(pose: FingerPose, shape: HandShape) -> PackedVector3Array:
	var out := PackedVector3Array()
	for k in HandShape.THUMB:
		var at := shape.points(pose, k)
		for j in HandShape.JOINTS:
			var e := (at[j + 1] - at[j]).normalized()
			var side := pose.bends[k]
			for s in 5:
				for a in 10:
					out.append(at[j].lerp(at[j + 1], s / 4.0) + side.rotated(e, a * TAU / 10.0) * shape.radii[k][j])
		out.append(at[3] + (at[3] - at[2]).normalized() * shape.radii[k][2])
	return out


## Abstand der Finger und des Handtellers zur Oberfläche nachmessen.
static func measure(points: PackedVector3Array, r: Result, shape: HandShape) -> void:
	r.gaps.clear()
	for k in HandShape.CHAINS.size():
		var at := shape.points(r.fingers, k)
		var gap := NONE
		for j in HandShape.JOINTS:
			gap = minf(gap, distance(points, at[j], at[j + 1], shape.radii[k][j], shape.radii[k][j]))
		r.gaps.append(gap)
	r.palm = NONE
	for c in shape.palm:
		r.palm = minf(r.palm, distance(points, c[0], c[1], c[2], c[3]))


## Kleinster Abstand der Punkte zu einer Kapsel, negativ = darin.
static func distance(points: PackedVector3Array, a: Vector3, b: Vector3, ra: float, rb: float) -> float:
	var axis := b - a
	var k := 1.0 / axis.length_squared()
	var best := NONE
	for p in points:
		var t := clampf((p - a).dot(axis) * k, 0.0, 1.0)
		best = minf(best, p.distance_to(a + axis * t) - lerpf(ra, rb, t))
	return best
