class_name BowView
extends RefCounted
## Bogen in der Ich-Ansicht: locker vor dem Bauch, beim Spannen vor dem Auge. Der Pfeil zeigt dann genau
## auf das wandernde Visier (ArcherHand.offset). Wird vom Viewmodel nach den Armen gerufen.

const LOW := [Vector3(-0.14, -0.32, -0.62), Vector3(0.10, 0.10, -0.75)]     ## Stelle, Drehung (rad) ohne Zug
const LINE := Vector2(0.052, -0.115)           ## hier läuft der gespannte Pfeil am Auge vorbei; Mitte und Visiermarken bleiben frei
const GRIP_Z := -0.60
const CANT := -0.24                            ## so weit neigt sich der Bogen nach rechts
const FETCH := Vector3(0.36, -0.52, -0.18)     ## Hand holt einen Pfeil aus dem Köcher
const RAISE := 7.0

var rig := BowRig.new()
var hand: ArcherHand
var _up := 0.0
var _on := 1.0                                 ## 1 = Pfeil liegt auf der Sehne
var _view: Viewmodel


func _init(of: ArcherHand, view: Viewmodel) -> void:
	hand = of
	_view = view
	view.add_child(rig)
	view._disable_shadows(rig)


func drop() -> void:
	if is_instance_valid(rig):
		rig.queue_free()


## Lage des Bogens in Kamerakoordinaten bei diesem Zug.
static func place(up: float, aim: Vector2, pull: float) -> Transform3D:
	var size := BowRig.size()
	var dir := Vector3(tan(aim.x), tan(aim.y), -1.0).normalized()
	var turned := Basis.looking_at(dir, Vector3.UP) * Basis(Vector3.BACK, CANT)
	var along := (BowRig.REST - BowRig.nock_at(pull)).normalized()
	turned = turned * Basis(Quaternion(along, Vector3.FORWARD))
	var high := Transform3D(turned.scaled(Vector3.ONE * size), Vector3.ZERO)
	var rest := high * BowRig.REST
	high.origin = Vector3(LINE.x - rest.x, LINE.y - rest.y, GRIP_Z)
	var low := Transform3D(Basis.from_euler(LOW[1]).scaled(Vector3.ONE * size), LOW[0])
	return low.interpolate_with(high, up)


func pose(dt: float, drift: Vector3) -> void:
	var d := hand.bow
	_up = move_toward(_up, 1.0 if d.draw > 0.0 else 0.0, dt * RAISE * (1.0 if d.draw > 0.0 else 0.35))
	var up := smoothstep(0.0, 1.0, _up)
	_on = move_toward(_on, 1.0 if d.nocked else 0.0, dt * (4.5 if d.nocked else 9.0))
	var at := place(up, hand.offset, d.draw)
	at.origin += drift * (1.0 - 0.8 * up)
	rig.transform = at
	rig.fine = 1.0 - 0.75 * up * d.draw         # dicht vor dem Auge verdeckt die Sehne sonst die Ziele
	rig.set_draw(d.draw)
	var arms := _view._arms
	_view._put(0, BowRig.left_hand(at))
	arms[0].pose_fingers(Grips.of_model(BowRig.FILE, &"Bow").fingers)
	var string := BowRig.right_hand(at, d.draw)
	var fetch := Transform3D(Basis.from_euler(Vector3(-0.9, 0.5, -0.4)), FETCH + drift)
	var on := smoothstep(0.0, 1.0, _on)
	var right := fetch.interpolate_with(string, on)
	_view._put(1, right)
	arms[1].pose_fingers(FingerPose.relaxed().toward(Grips.of_model(BowRig.FILE, &"Arrow").fingers, 1.0 if d.nocked else on))
	rig.hold_arrow(right, smoothstep(0.6, 1.0, _on), d.nocked)
	if arms[1].item:
		arms[1].item.visible = false       # was sonst in der Hand läge, steckt weg


## Spitze des Pfeils in der Welt: Von hier aus fliegt er sichtbar los.
func muzzle() -> Vector3:
	return rig.arrow.global_position
