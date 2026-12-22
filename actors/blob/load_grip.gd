class_name LoadGrip
extends RefCounted
## Wo die Hände an einer großen Last liegen: flach an den Seiten, oder unter der vorderen Kante,
## wenn die Last breiter als der Blob ist. Eine Stange umfassen sie übereinander. Gerechnet wird in den
## Koordinaten der Last, deshalb bleiben die Hände dran, wenn sie durchhängt, kippt oder
## nachschwingt, und zwei Träger greifen jeder an ihrer Seite zu. Ohne Szene, die Oberfläche kommt
## als Punktwolke; die Ichansicht und der Körper haben je ein eigenes Exemplar.

const STEP := 0.03                              ## Abstand der abgetasteten Punkte (m)
const PALM := 0.0225                            ## Hautdicke unter der Handmitte (Handmaß, m)
const HAND := 0.055                             ## halbe Handbreite (Handmaß, m)
const FOLLOW := 14.0                            ## so schnell greift eine Hand um (1/s)
const SHOULDER := Vector3(0.376, 0.62, 0.0)     ## rechte Schulter im Körpermaß
const LIFT := 0.3                               ## Finger zeigen an hohen Seiten etwas nach oben (rad)
const POLE := 0.12                              ## bis zu dieser Dicke ist es eine Stange (m)
const REACH := 0.12                             ## so weit greifen die Arme über die Schultern hinaus (m)
const GRID := 0.04                              ## Raster der Schulter; feiner muss niemand umgreifen

static var _clouds := {}

var _points: PackedVector3Array
var _box: AABB
var _now: Array[Transform3D] = [Transform3D(), Transform3D()]
var _placed := [false, false]
var _wraps := [false, false]                    ## umfasst diese Hand eine Stange?
var _known := {}                                ## schon gerechnete Griffe: [Lage, umfasst]


func _init(points: PackedVector3Array) -> void:
	_points = points
	_box = AABB(points[0], Vector3.ZERO) if points else AABB(Vector3.ONE * -0.1, Vector3.ONE * 0.2)
	for p in points:
		_box = _box.expand(p)


static func of(data: ItemData) -> LoadGrip:
	if not _clouds.has(data.id):
		var visual := ItemVisual.build(data)
		_clouds[data.id] = Grips.scan(visual, Vector3.ZERO, 5.0, STEP)
		visual.free()
	return LoadGrip.new(_clouds[data.id])


## Lage der Hand in der Welt, Basis mit Maßstab wie BlobArm.hand. side: 1 rechts, -1 links,
## body: Blob mit seinem Maßstab, hand_scale: Handmaß → Meter. delta <= 0 greift sofort.
func hand(side: float, load_at: Transform3D, body: Transform3D, hand_scale: float, delta := 0.0) -> Transform3D:
	var i := 0 if side < 0.0 else 1
	var goal := _grip(side, load_at, body, hand_scale)
	if delta <= 0.0 or not _placed[i]:
		_now[i] = goal
		_placed[i] = true
	else:
		_now[i] = _now[i].interpolate_with(goal, 1.0 - exp(-FOLLOW * delta))
	var at := load_at * _now[i]
	at.basis = at.basis.orthonormalized() * hand_scale
	return at


## Beide Hände haben losgelassen: beim nächsten Mal wieder sofort zugreifen.
func let_go() -> void:
	_placed = [false, false]


## Fingerhaltung dieser Hand an der Last.
func fingers(side: float) -> FingerPose:
	return FingerPose.wrap() if _wraps[0 if side < 0.0 else 1] else FingerPose.flat()


func _grip(side: float, load_at: Transform3D, body: Transform3D, hand_scale: float) -> Transform3D:
	var to_load := load_at.affine_inverse()
	var size := snappedf(hand_scale / load_at.basis.get_scale().x, 0.05)
	var turn := (to_load.basis * body.basis).orthonormalized()
	# Achsen der Last, wie der Träger sie sieht
	var up := _axis(turn.y, Vector3.ZERO)
	var near := _axis(turn.z, up)
	var shoulder := (to_load * (body * (SHOULDER * Vector3(side, 1, 1))) - _box.get_center()).snapped(Vector3.ONE * GRID)
	var broad := SHOULDER.x * body.basis.get_scale().x / load_at.basis.get_scale().x
	var key := [side, up, near, shoulder.dot(up.cross(near)), shoulder.dot(up), size]
	if not _known.has(key):
		_known[key] = _find(side, up, near, shoulder, broad, size)
	_wraps[0 if side < 0.0 else 1] = _known[key][1]
	return _known[key][0]


## broad: halbe Schulterbreite. Passt die Last dazwischen, greifen beide Hände an die Seiten.
func _find(side: float, up: Vector3, near: Vector3, shoulder: Vector3, broad: float, size: float) -> Array:
	var out := up.cross(near) * side
	var middle := _box.get_center()
	var half := _box.size * 0.5
	var half_out := absf(half.dot(out))
	var half_up := absf(half.dot(up))
	var half_near := absf(half.dot(near))
	var width := HAND * size
	var from := middle + near * maxf(half_near - 1.35 * width, 0.0)
	if half_up > width * 0.3 and half_out < broad + REACH:
		# Seite: Handfläche nach innen, Finger nach vorn
		var room := maxf(half_up - width, 0.0)
		from += up * clampf(shoulder.dot(up) + 0.06, -room, room * 0.5)
		var inside := Basis(out.cross(near), out, near)
		var pole := _pole(from, up, width)
		if pole.size != Vector3.ZERO:
			var at := pole.get_center() + near * 0.036 * size + up * side * width
			return [Transform3D(inside, at + out * (absf(pole.size.dot(out)) * 0.5 + PALM * size)), true]
		var lift := LIFT * clampf(room / 0.08, 0.0, 1.0)
		return [Transform3D(Basis(out, lift * side) * inside, _touch(from, out, near, half_out, half_near, width) + out * PALM * size), false]
	# Unterkante: Handfläche nach oben
	from += out * clampf(shoulder.dot(out) * 0.8, 0.0, maxf(half_out - width, 0.0))
	var under := Basis((-up).cross(near), -up, near)
	return [Transform3D(under, _touch(from, -up, near, half_up, half_near, width) - up * PALM * size), false]


## Nächstes Stück der Last bei at, das nur eine Stange ist und Platz für beide Hände hat
## (leer: keines in der Nähe).
func _pole(at: Vector3, up: Vector3, width: float) -> AABB:
	for step in 13:                                       # abwechselnd darüber und darunter
		var part := AABB()
		var found := false
		var height := at.dot(up) + ceili(step / 2.0) * 0.05 * (1.0 if step % 2 else -1.0)
		for p in _points:
			if absf(p.dot(up) - height) < width * 2.0:
				part = part.expand(p) if found else AABB(p, Vector3.ZERO)
				found = true
		var across := part.size - up.abs() * part.size.dot(up.abs())
		if found and part.size.dot(up.abs()) > width * 3.0 and maxf(across.x, maxf(across.y, across.z)) < POLE:
			return part
	return AABB()


## Achse der Last, die am ehesten in Richtung dir zeigt; not_this scheidet aus.
static func _axis(dir: Vector3, not_this: Vector3) -> Vector3:
	var best := Vector3.ZERO
	var most := -1.0
	for a: Vector3 in [Vector3.RIGHT, Vector3.UP, Vector3.BACK]:
		var d := dir.dot(a)
		if absf(d) > most and absf(a.dot(not_this)) < 0.5:
			most = absf(d)
			best = a * signf(d) if d != 0.0 else a
	return best


## Von from nach außen bis zur Oberfläche. Ist dort nichts (runder oder schmaler Gegenstand),
## rückt die Hand nach innen, bis sie etwas findet.
func _touch(from: Vector3, out: Vector3, near: Vector3, half_out: float, half_near: float, width: float) -> Vector3:
	var middle := _box.get_center().dot(out)
	for step in 12:
		var at := from - near * half_near * step / 11.0
		var most := -INF
		for p in _points:
			var d := p - at
			var h := d.dot(out)
			if h > most and (d - out * h).length_squared() < width * width:
				most = h
		if most > -INF:
			return at + out * most
	return from + out * (middle + half_out - from.dot(out))
