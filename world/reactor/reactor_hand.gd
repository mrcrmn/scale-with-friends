class_name ReactorHand
extends Node
## Ich-Ansicht am Ventil: beide Hände am Handrad. Sie laufen beim Drehen ein Stück am Kranz mit,
## greifen dann um, und rucken am Rad, wenn es klemmt.

const RIM := 0.34                 ## Radius des Handrads (tools/blender/power_station_inside.py)
const TURNS := 3.0                ## so viele Umdrehungen von zu bis offen
const ARC := 1.1                  ## so weit läuft eine Hand mit, bevor sie umgreift (rad)
const SPREAD := 0.62              ## Hände stehen links und rechts etwas über der Mitte (rad)
## Faust um den Kranz: Stelle in der Hand, an der er durchläuft, und Drehung am rechten Rand
const PALM := Vector3(0.0, -0.045, -0.055)
const TURN := Vector3(10, 16, -88)

var sync: ReactorSync
var _in := 0.0
var _at: Array[float] = [0.0, 0.0]
var _tug := 0.0


func _init(owner_sync: ReactorSync) -> void:
	sync = owner_sync
	name = "ReactorHand"
	process_priority = 3          # nach dem Viewmodel, das die Hände in Ruhelage bringt


## Ruck am klemmenden Rad
func tug() -> void:
	_tug = 1.0


func _process(delta: float) -> void:
	var b: Blob = sync.world.local_blob
	var there := sync.my_seat > 0 and is_instance_valid(b) and b.camera.current
	_in = move_toward(_in, 1.0 if there else 0.0, delta / 0.22)
	_tug = move_toward(_tug, 0.0, delta / 0.16)
	if _in <= 0.0 or not is_instance_valid(b) or sync.my_seat <= 0:
		_in = 0.0 if sync.my_seat <= 0 else _in
		return
	var valve := sync.my_seat - 1
	var vm := b.viewmodel
	var to_me := vm.global_transform.affine_inverse()
	var wheel := to_me * sync.wheel_frame(valve)
	var turned := sync.view.valves[valve] * TURNS * TAU
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		# Beide Hände laufen mit dem Rad; die linke greift um, wenn die rechte zieht
		var cycle := fposmod(turned / ARC + 0.5 * i, 1.0) - 0.5
		var goal := cycle * ARC          # auf geht linksherum wie bei jedem Ventil
		_at[i] = lerpf(_at[i], goal, 1.0 - exp(-22.0 * delta))
		var angle := (SPREAD if side > 0.0 else PI - SPREAD) + _at[i] - _tug * 0.22
		var out := Vector3(cos(angle), sin(angle), 0.0)
		var rim := wheel * (out * RIM)
		var turn := Basis.from_euler(TURN * Vector3(1, side, side) * (PI / 180.0))
		var roll := angle if side > 0.0 else angle - PI
		var basis := wheel.basis.orthonormalized() * Basis(Vector3.BACK, roll) * turn
		var hand := Transform3D(basis, rim - basis * (PALM * Vector3(side, 1, 1)))
		var arm: BlobArm = vm._arms[i]
		vm._put(i, (arm.transform * arm.hand).interpolate_with(hand, smoothstep(0.0, 1.0, _in)))
		arm.pose_fingers(FingerPose.fist())
