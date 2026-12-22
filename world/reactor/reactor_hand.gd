class_name ReactorHand
extends Node
## Ich-Ansicht am Ventil: beide Hände am Handrad. Sie laufen beim Drehen ein Stück am Kranz mit,
## lösen sich, greifen um, und rucken am Rad, wenn es klemmt. Den Griff um den Kranz rechnet
## GripSolver wie bei den Gegenständen.

const RIM := 0.34                 ## Radius des Handrads (tools/blender/power_station_inside.py)
const TUBE := 0.036               ## halbe Dicke des Kranzes
const TURNS := 3.0                ## so viele Umdrehungen von zu bis offen
const ARC := TAU / 5.0            ## so weit läuft eine Hand mit: ein Speichenfeld, so greift sie nie auf eine Speiche
const SPREAD := 0.62              ## Hände stehen links und rechts etwas über der Mitte (rad)
const LIFT := 0.07                ## so weit löst sich die Hand beim Umgreifen (m)

static var _grip: GripSolver.Result

var sync: ReactorSync
var _in := 0.0
var _at: Array[float] = [0.0, 0.0]
var _tug := 0.0
var _job := -1


func _init(owner_sync: ReactorSync) -> void:
	sync = owner_sync
	name = "ReactorHand"
	process_priority = 3          # nach dem Viewmodel, das die Hände in Ruhelage bringt


func _exit_tree() -> void:
	if _job >= 0:
		WorkerThreadPool.wait_for_task_completion(_job)
		_job = -1


## Ruck am klemmenden Rad
func tug() -> void:
	_tug = 1.0


## Griff um den Kranz, gerechnet an einem Stück davon ganz rechts am Rad (x nach außen, z zum Spieler).
static func grip() -> GripSolver.Result:
	if _grip == null:
		var g := GripData.new()
		g.thumb = Vector3(0.0, 1.0, 0.3)          # Handgelenk etwas tiefer, so bleibt die Faust im Bild
		g.palm = Vector3.RIGHT
		_grip = GripSolver.solve(rim_piece(), g, HandShape.get_shape())
	return _grip


## Oberfläche des Kranzes um den Griff herum, der Griff liegt im Ursprung.
static func rim_piece() -> PackedVector3Array:
	var out := PackedVector3Array()
	for i in range(-24, 25):
		var a := i * 0.0135
		var axis := Vector3(cos(a), sin(a), 0.0)
		for j in 48:
			var b := TAU * j / 48.0
			out.append(axis * RIM + (axis * cos(b) + Vector3.BACK * sin(b)) * TUBE - Vector3(RIM, 0, 0))
	return out


## Lage einer Hand im Handrad. angle: Stelle am Kranz (0 = rechts, linksherum), side: −1 links, 1 rechts,
## off: so weit löst sie sich nach außen und zum Spieler.
static func grasp(angle: float, side: float, off := 0.0) -> Transform3D:
	var a := angle if side > 0.0 else PI - angle
	var at := Transform3D(Basis(Vector3.BACK, a), Vector3.ZERO) * Transform3D(Basis(), Vector3(RIM + off, 0, off))
	var hand := at * grip().item.affine_inverse()
	return hand if side > 0.0 else HandShape.mirrored(hand)


func _process(delta: float) -> void:
	var b: Blob = sync.world.local_blob
	var there := sync.my_seat > 0 and is_instance_valid(b) and b.camera.current
	if there and not _ready_to_grip():
		return
	_in = move_toward(_in, 1.0 if there else 0.0, delta / 0.22)
	_tug = move_toward(_tug, 0.0, delta / 0.16)
	if _in <= 0.0 or not is_instance_valid(b) or sync.my_seat <= 0:
		_in = 0.0 if sync.my_seat <= 0 else _in
		return
	var valve := sync.my_seat - 1
	var vm := b.viewmodel
	var wheel := vm.global_transform.affine_inverse() * sync.wheel_frame(valve)
	var turned := sync.view.valves[valve] * TURNS * TAU
	var close := smoothstep(0.0, 1.0, _in)
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		# Beide Hände laufen mit dem Rad; die linke greift um, wenn die rechte zieht
		var goal := (fposmod(turned / ARC + 0.5 * i, 1.0) - 0.5) * ARC          # auf geht linksherum wie bei jedem Ventil
		_at[i] = lerpf(_at[i], goal, 1.0 - exp(-18.0 * delta))
		var loose := smoothstep(0.12, 0.5, absf(goal - _at[i]) / ARC)
		var angle := (SPREAD if side > 0.0 else PI - SPREAD) + _at[i] - _tug * 0.22
		var arm: BlobArm = vm._arms[i]
		vm._put(i, (arm.transform * arm.hand).interpolate_with(wheel * grasp(angle, side, loose * LIFT), close))
		arm.pose_fingers(FingerPose.relaxed().toward(grip().fingers, close * (1.0 - loose)))


## Den Griff rechnet einmal ein Hintergrundfaden, damit das Zupacken nicht ruckelt.
func _ready_to_grip() -> bool:
	if _grip != null and _job < 0:
		return true
	if _job < 0:
		HandShape.get_shape()          # liest eine Szene, das gehört in den Hauptfaden
		_job = WorkerThreadPool.add_task(func() -> void: grip())
	elif WorkerThreadPool.is_task_completed(_job):
		WorkerThreadPool.wait_for_task_completion(_job)
		_job = -1
		return true
	return false
