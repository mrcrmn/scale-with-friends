class_name FingerPose
extends RefCounted
## Haltung der drei Finger und des Daumens: je Finger Richtung am Ansatz, Beugeachse und drei
## Winkel (rad). Maße und Reihenfolge wie HandShape, gerechnet für die rechte Hand.

static var _relaxed: FingerPose
static var _flat: FingerPose
static var _fist: FingerPose
static var _wrap: FingerPose

var dirs := PackedVector3Array()
var bends := PackedVector3Array()      ## um diese Achse beugt sich der Finger zu
var angles := PackedVector3Array()


## spread: Spreizung von Zeige- und drittem Finger (Grad, negativ = zusammengedrückt),
## fingers: Winkel je Finger in Grad, thumb: Richtung, thumb_to: dorthin beugt er sich.
static func make(spread: float, fingers: Array, thumb: Vector3, thumb_to: Vector3, thumb_bend: Vector3) -> FingerPose:
	var p := FingerPose.new()
	for k in 3:
		p.add(Vector3.FORWARD.rotated(Vector3.UP, deg_to_rad(spread) * (1 - k)), Vector3.DOWN, fingers[k % fingers.size()])
	p.add(thumb, thumb_to, thumb_bend)
	return p


func add(dir: Vector3, toward: Vector3, degrees: Vector3) -> void:
	dirs.append(dir.normalized())
	bends.append(dir.cross(toward).normalized())
	angles.append(degrees * (PI / 180.0))


func duplicate() -> FingerPose:
	var p := FingerPose.new()
	p.dirs = dirs.duplicate()
	p.bends = bends.duplicate()
	p.angles = angles.duplicate()
	return p


## Übergang zu einer anderen Haltung, t von 0 bis 1.
func toward(to: FingerPose, t: float) -> FingerPose:
	if t <= 0.0:
		return self
	if t >= 1.0:
		return to
	var p := FingerPose.new()
	for k in dirs.size():
		p.dirs.append(dirs[k].slerp(to.dirs[k], t))
		p.bends.append(bends[k].slerp(to.bends[k], t))
		p.angles.append(angles[k].lerp(to.angles[k], t))
	return p


## Leere Hand: Finger locker gekrümmt.
static func relaxed() -> FingerPose:
	if _relaxed == null:
		_relaxed = make(4.0, [Vector3(14, 20, 14), Vector3(18, 24, 16), Vector3(24, 28, 18)], Vector3(-0.62, -0.42, -0.66), Vector3(0.6, -0.3, -0.5), Vector3(4, 14, 12))
	return _relaxed


## Flache Hand an einer Last.
static func flat() -> FingerPose:
	if _flat == null:
		_flat = make(7.0, [Vector3(2, 4, 4)], Vector3(-0.72, -0.1, -0.68), Vector3(0.2, -1.0, 0.0), Vector3(0, 4, 6))
	return _flat


## Geschlossene Faust (Lenkrad, Stiel eines Schilds).
static func fist() -> FingerPose:
	if _fist == null:
		_fist = make(-1.0, [Vector3(66, 80, 45)], Vector3(-0.4, -0.72, -0.55), Vector3(0.75, 0.0, -0.6), Vector3(10, 45, 40))
	return _fist


## Hand um eine Stange.
static func wrap() -> FingerPose:
	if _wrap == null:
		_wrap = make(-1.0, [Vector3(36, 46, 32)], Vector3(-0.35, -0.93, 0.10), Vector3(0.1, 0.2, -1.0), Vector3(14, 20, 18))
	return _wrap
