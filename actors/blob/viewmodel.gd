class_name Viewmodel
extends Node3D
## Blob-Arme in First-Person, hängen an der Kamera. Halten den gewählten Gegenstand (Griff aus
## Grips), greifen beim Tragen an die Last, schwingen beim Laufen und hängen Blickbewegungen nach.

## Leere Hand: Stelle und Drehung (Grad) der rechten, die linke gespiegelt und etwas tiefer
const REST := [Vector3(0.27, -0.27, -0.5), Vector3(9, 14, 6)]
## Rechte Hand mit Gegenstand, je Griffart
const HOLD := {
	GripData.Style.FIST: [Vector3(0.27, -0.215, -0.5), Vector3(8, 14, -84)],
	GripData.Style.PISTOL: [Vector3(0.26, -0.225, -0.47), Vector3(6, 10, -84)],
	GripData.Style.EDGE: [Vector3(0.25, -0.255, -0.47), Vector3(38, 20, 176)],
	GripData.Style.PINCH: [Vector3(0.25, -0.23, -0.42), Vector3(18, 18, -78)],
}
const SHOULDER := Vector3(0.44, -0.66, 0.1)   ## außerhalb des Bildes
const SWAP := 9.0                              ## so schnell schließen sich die Finger (1/s)
## Lachgas-Maske in Kamerakoordinaten: Weg von unten bis vors Gesicht
const MASK_REST := Vector3(-0.2, -0.42, -0.4)
const MASK_FACE := Vector3(0.0, -0.17, -0.26)
## Hand mit dem Glas am Mund, und so weit kippt es zum Gesicht (rad)
const SIP_AT := Vector3(0.075, -0.18, -0.31)
const SIP_TILT := 0.72

var color := Color.WHITE
var bob_amount := 0.0      ## 0..1.5 aus der Laufgeschwindigkeit
var carry_pose := 0.0      ## 0..1
var carry_strain := 0.0    ## zittern bei schwerer Last
var grounded := true
var gas: GasBoost          ## Lachgas: Maske vors Gesicht, dicke Hände
var tipsy: Tipsy           ## Glas ansetzen
var dig := DigSwing.new()  ## Schaufel: Ablauf eines Stichs
var rod := RodHold.new()   ## Angel: Haltung, Wurf und Kurbeln
## Malhand (BoardHand): 1 = rechte Hand steht bei work_pose am Board, der Arm streckt sich dahin
var work := 0.0
var work_pose := Transform3D()
var bow: BowView             ## Bogen in beiden Händen (Bogenplatz)
var body: Node3D           ## der eigene Blob; seine Schultern bestimmen den Griff an großen Lasten

var _arms: Array[BlobArm] = []
var _grip: GripSolver.Result
var _wrist := Basis()        ## zusätzliche Drehung der Hand für diesen Gegenstand
var _load: Node3D            ## große Last in beiden Händen
var _load_grip: LoadGrip
var _held: ItemInstance
var _grasp := 0.0            ## 0 offene Hand, 1 fest am Gegenstand
var _sway := Jiggle.new(140.0, 13.0)
var _poke := Jiggle.new(200.0, 14.0)
var _gear: GasGear
var _phase := 0.0
var _time := 0.0


func _init(c: Color) -> void:
	color = c
	name = "Viewmodel"
	process_priority = 2       # nach der Malhand, sonst hinge die Hand ein Bild nach


func _ready() -> void:
	_build_arms()
	Grips.plan()


func _exit_tree() -> void:
	Grips.finish()


func _build_arms() -> void:
	for a in _arms:
		a.free()
	_arms.clear()
	for side: float in [-1.0, 1.0]:
		var arm := BlobModel.arm(color, side)
		arm.position = SHOULDER * Vector3(side, 1, 1)
		arm.scale = Vector3.ONE / HandShape.get_shape().scale
		add_child(arm)
		_arms.append(arm)


## Neue Blob-Farbe für Arme und Hände.
func recolor(c: Color) -> void:
	color = c
	if _arms.is_empty():
		return
	_drop_gear()
	_build_arms()
	var it := _held
	_held = null
	show_item(it)


## Modell des Gegenstands in der rechten Hand oder null.
func held() -> Node3D:
	return _arms[1].item


## Seine Lage in der Hand.
func held_pose() -> Transform3D:
	return _grip.item if _grip else Transform3D()


## Blickbewegung (Maus-Delta in Radiant) lässt die Arme nachschwingen.
func look_kick(dx: float, dy: float) -> void:
	_sway.kick(Vector3(dx, dy, 0.0) * 6.0)


## Kurzes Vorstoßen, z. B. beim Benutzen oder Aufheben.
func poke(strength := 1.0) -> void:
	_poke.kick(Vector3(0, 0, -3.0 * strength))


## Gegenstand in der rechten Hand anzeigen (null = leere Hand).
func show_item(item: ItemInstance) -> void:
	var arm := _arms[1]
	if item == _held or (item and _held and item.uid == _held.uid):
		if arm.item:
			ItemVisual.show_fill(arm.item, item)
		return
	_held = item
	_grasp = 0.0
	if item == null or item.data == null:
		_grip = null
		arm.hold(null)
		return
	_grip = Grips.of(item.data)
	_wrist = GripData.of(item.data).turned()
	var visual := ItemVisual.build(item.data)
	ItemVisual.show_fill(visual, item)
	_disable_shadows(visual)
	arm.hold(visual, _grip.item)
	_poke.kick(Vector3(0, -2.0, 0))


## Große Last in beide Hände nehmen (null = loslassen).
func hold_load(node: Node3D, grip: LoadGrip) -> void:
	if node == _load:
		return
	_load = node
	_load_grip = grip


func _disable_shadows(n: Node3D) -> void:
	for mi in ModelLib.meshes(n):
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _process(delta: float) -> void:
	_time += delta
	Grips.warm_up()
	if grounded:
		_phase += delta * (4.0 + bob_amount * 7.5)
	var sway := _sway.step(delta)
	var bob := Vector3(sin(_phase) * 0.018, -absf(cos(_phase)) * 0.022, 0) * minf(bob_amount, 1.3)
	var drift := Vector3(-sway.x * 0.04, sway.y * 0.04 + sin(_time * 2.1) * 0.004 + (0.0 if grounded else 0.03), 0)
	drift += Vector3(sin(_time * 53.0), cos(_time * 41.0), 0) * 0.006 * carry_strain
	var holds := _grip != null and carry_pose < 0.5   # beide Hände an der Last: Gegenstand steckt weg
	if _arms[1].item:
		_arms[1].item.visible = holds
	_grasp = move_toward(_grasp, 1.0 if holds else 0.0, delta * SWAP)
	var size := 1.0 + (0.22 * gas.level if gas else 0.0)
	if _load and not is_instance_valid(_load):
		_load = null
	var poke := _poke.step(delta) * 0.04
	if carry_pose < 1.0 or _load == null:
		_pose_hand(0, REST, 0.0, Vector3(0, -0.04, 0) - bob + drift, size)
		_pose_hand(1, _dig_hold(_sip_hold(HOLD[_grip.style])) if _grip else REST, _grasp, bob + drift + poke, size)
	if carry_pose > 0.0 and _load:
		_hold_load(delta)
	elif _load_grip:
		_load_grip.let_go()
	_hold_shaft()
	_hold_mask(gas.mask_pose() if gas else 0.0)
	if work > 0.0:
		_put(1, (_arms[1].transform * _arms[1].hand).interpolate_with(work_pose, work))
	if bow:
		bow.pose(delta, bob + drift)


## Handhaltung beim Trinken: Das Glas kommt vor den Mund und kippt zum Gesicht.
func _sip_hold(hold: Array) -> Array:
	var sip := tipsy.sip_pose() if tipsy else 0.0
	if sip <= 0.0:
		return hold
	var turned := Basis(Vector3.RIGHT, SIP_TILT * sip) * Basis.from_euler((hold[1] as Vector3) * (PI / 180.0))
	return [(hold[0] as Vector3).lerp(SIP_AT, sip), turned.get_euler() * (180.0 / PI)]


## Schaufel: beide Hände vor dem Bauch, das Blatt schaut nach vorn; beim Stich holt sie aus.
func _dig_hold(hold: Array) -> Array:
	if RodHold.holds(_held):
		var at := rod.in_view(_grip)
		return [at.origin, at.basis.get_euler() * (180.0 / PI)]
	if not DigSwing.holds(_held):
		return hold
	var swing := dig.in_view()
	var turned := swing.basis * Basis.from_euler((hold[1] as Vector3) * (PI / 180.0))
	return [swing.origin, turned.get_euler() * (180.0 / PI)]


func _hold_shaft() -> void:
	var arm := _arms[1]
	var angling := RodHold.holds(_held)
	if angling:
		rod.pose(arm.item)
	if _grasp <= 0.0 or arm.item == null or not (angling or DigSwing.holds(_held)):
		return
	var at := arm.transform * arm.holder.transform * arm.item.transform
	var hand := rod.left_hand(at) if angling else DigSwing.left_hand(at)
	_put(0, (_arms[0].transform * _arms[0].hand).interpolate_with(hand, _grasp))
	_arms[0].pose_fingers(FingerPose.relaxed().toward((RodHold.left_grip() if angling else DigSwing.left_grip()).fingers, _grasp))


## Hand frei vor der Kamera: leer oder um den Gegenstand geschlossen (grasp 0..1).
func _pose_hand(i: int, hold: Array, grasp: float, off: Vector3, size: float) -> void:
	var mirror := Vector3(-1.0 if i == 0 else 1.0, 1, 1)
	var at := (REST[0] as Vector3).lerp(hold[0], grasp)
	var turn := (REST[1] as Vector3).lerp(hold[1], grasp) * (PI / 180.0)
	var basis := Basis.from_euler(turn * Vector3(1, mirror.x, mirror.x)) * Basis().slerp(_wrist, grasp)
	_put(i, Transform3D(basis.scaled(Vector3.ONE * size), at * mirror), off)
	var fingers := FingerPose.relaxed()
	_arms[i].pose_fingers(fingers.toward(_grip.fingers, grasp) if grasp > 0.0 and _grip else fingers)


## Hand an eine Stelle in Kamerakoordinaten setzen, der Arm kommt von unten aus dem Bild. off
## (Wippen, Nachschwingen) schiebt den ganzen Arm: So bleiben seine Knochen meist in Ruhe, und die
## Grafikkarte muss das Netz nicht in jedem Bild neu verformen.
func _put(i: int, hand: Transform3D, off := Vector3.ZERO) -> void:
	var arm := _arms[i]
	var shoulder := SHOULDER * Vector3(arm.side, 1, 1)
	var to := Transform3D(arm.basis, shoulder).affine_inverse() * hand
	arm.reach(to, to.origin)
	arm.position = shoulder + off


## Beide Hände an die Last legen, an derselben Stelle wie in der Außenansicht.
func _hold_load(delta: float) -> void:
	var to_me := global_transform.affine_inverse()
	var at := body.get_global_transform_interpolated()
	at.basis = at.basis.orthonormalized().scaled(Vector3.ONE * BlobVisual.SIZE)
	for i in 2:
		var hand := to_me * _load_grip.hand(-1.0 if i == 0 else 1.0, _load.get_global_transform_interpolated(), at, 1.0, delta)
		_put(i, (_arms[i].transform * _arms[i].hand).interpolate_with(hand, carry_pose))
		_arms[i].pose_fingers(_arms[i].fingers().toward(_load_grip.fingers(-1.0 if i == 0 else 1.0), carry_pose))


## Maske in der linken Hand, Schlauch zur Flasche in der rechten.
func _hold_mask(pose: float) -> void:
	var item := _arms[1].item
	if pose <= 0.0 or item == null:
		_drop_gear()
		return
	if _gear == null:
		if not ModelShelf.has(GasGear.FILE, GasGear.HAND_MASK):
			return
		_gear = GasGear.new(GasGear.HAND_MASK, true)
		add_child(_gear)
		_gear.add_child(_gear.mask)
		_arms[1].holder.add_child(_gear.bottle)
		_gear.bottle.transform = item.transform
		ItemVisual.show_fill(_gear.bottle, _held)
		_disable_shadows(_gear)
		_disable_shadows(_gear.bottle)
	item.visible = false   # solange die Flasche ohne aufgerollten Schlauch zeigen
	var grip := Grips.of_model(GasGear.FILE, GasGear.HAND_MASK)
	var in_hand := HandShape.mirrored(grip.item)
	_gear.mask.transform = Transform3D(Basis().scaled(in_hand.basis.get_scale()), MASK_REST.lerp(MASK_FACE, pose))
	_put(0, (_arms[0].transform * _arms[0].hand).interpolate_with(_gear.mask.transform * in_hand.affine_inverse(), pose))
	_arms[0].pose_fingers(FingerPose.relaxed().toward(grip.fingers, pose))
	_gear.stretch()


func _drop_gear() -> void:
	if _gear == null:
		return
	if is_instance_valid(_gear.bottle):
		_gear.bottle.free()
	_gear.free()
	_gear = null
