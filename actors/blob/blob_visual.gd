class_name BlobVisual
extends Node3D
## Bewegung eines Blobs: folgt dem Körper (interpoliert) und leitet Wackeln, Schritte, Mimik und
## Blick aus der eigenen Bewegung ab, damit es bei lokalen und entfernten Blobs gleich aussieht.
## Das Aussehen selbst (Teile, Farben, Hut) steckt in BlobModel, die Stimmung in BlobMood.

const BODY_R := 0.52
const BODY_Y := 0.6
## Größe des ganzen Blobs. Die Maße oben gelten bei 1, alles skaliert mit:
## Kollision, Augenhöhe und Ragdoll in Blob und BlobRagdoll.
const SIZE := 1.3
## Rechte Hand mit Gegenstand im Körpermaß, je Griffart: Stelle und Drehung (Grad)
const HOLD := {
	GripData.Style.FIST: [Vector3(0.44, 0.52, -0.31), Vector3(6, 8, -84)],
	GripData.Style.PISTOL: [Vector3(0.44, 0.52, -0.30), Vector3(4, 6, -84)],
	GripData.Style.EDGE: [Vector3(0.43, 0.50, -0.32), Vector3(12, 10, 172)],
	GripData.Style.PINCH: [Vector3(0.42, 0.53, -0.32), Vector3(16, 14, -50)],
}
const HOLD_MASK := Vector3(0.33, 0.46, -0.52)      ## rechte Hand mit der Flasche beim Einatmen
const HOLD_SIP := Vector3(0.13, 0.74, -0.66)       ## … und mit dem Glas am Mund
const SIP_TILT := 1.0                              ## so weit kippt das Glas zum Mund (rad)
const DRUNK_LEAN := 0.3                            ## so weit neigt sich der Körper voll betrunken
const HOLD_TURN := 0.35                           ## Schulter rutscht beim Halten so weit nach vorn (rad)
const LOAD_TURN := 0.75                           ## … und beim Tragen großer Lasten
const SEAT_SIZE := 1.0       ## im Van etwas zusammengedrückt, sonst stößt er ans Dach
const CENTER_Y := BODY_Y * SIZE   ## Höhe der Bauchmitte über den Füßen, in Metern
## Körperform: schmaler und etwas höher als eine Kugel (Bohne statt Ball)
const SHAPE := Vector3(0.8, 1.2, 0.8)
## Lachgas: ganzer Blob größer, der Bauch zusätzlich runder
const PUFF_GROW := 0.24
const PUFF_BELLY := 0.2
const GAZE_RANGE := 6.0      ## so weit schaut er anderen Blobs hinterher (m)
const GAZE_ANGLE := 1.2      ## nur, was vor ihm ist (rad)

var color := Color.WHITE
var target: Node3D
var carry_pose := 0.0        ## 0 = Ärmchen locker, 1 = Hände an der Last
var carry_strain := 0.0      ## 0..1, zittert bei schwerer Last
var look_pitch := 0.0        ## Kopfneigung (Augen folgen ein wenig)
var seated := false          ## im Van: keine Lauf- und Hüpfanimation, nur sanftes Mitschwingen
var driving := false         ## am Steuer: Hände ans Lenkrad
var ragdoll: BlobRagdoll     ## gesetzt: Aussehen folgt den Physikkörpern
var hat: StringName          ## id aus data/hats/, leer = ohne Hut
var gas: GasBoost            ## Lachgas: bläht den Blob auf
var tipsy: Tipsy             ## Rausch: schwankt, schielt und setzt das Glas an
var dig := DigSwing.new()    ## Schaufel: Ablauf eines Stichs, auch für die Ich-Ansicht
var rod := RodHold.new()     ## Angel: Haltung, Wurf und Kurbeln, auch für die Ich-Ansicht
var board_arm: BoardArm      ## streckt die rechte Hand beim Malen ans Whiteboard
var sleep: BlobSleep         ## im Bett: legt den Blob hin, statt ihn laufen zu lassen
var bow_arm: BowArm          ## hält Bogen und Sehne (Bogenplatz)
var broom_arm: BroomArm      ## hält den Besen (Curlingbahn)
var swim: BlobSwim           ## im Wasser: paddelt und strampelt
var aboard: BlobAboard       ## im Tretboot: tritt mit
var model: BlobModel
var face := BlobMood.new()

var _item: ItemInstance      ## Gegenstand in der rechten Hand
var _grip: GripSolver.Result
var _wrist := Basis()        ## zusätzliche Drehung der Hand für diesen Gegenstand
var _hold := 0.0             ## 0..1: hält ihn vor dem Körper
var _load: Node3D            ## große Last in beiden Händen
var _load_grip: LoadGrip
var _label: Label3D
var _first_person := false
var _squash := Jiggle.new(260.0, 8.0)
var _lean := Jiggle.new(110.0, 6.5)
var _bob := Jiggle.new(190.0, 5.0)       ## Antenne schwingt länger nach
var _puff := Jiggle.new(95.0, 7.0)       ## Aufblasen schwingt über wie ein Ballon
var _gear: GasGear
var _giggle_t := 0.0
var _prev_pos := Vector3.ZERO
var _prev_vel := Vector3.ZERO
var _prev_yaw := 0.0
var _twist := 0.0            ## Körper dreht den Füßen etwas hinterher
var _phase := 0.0
var _time := 0.0
var _air := 0.0              ## 0..1: in der Luft (Arme hoch, Füße baumeln)
var _first := true
var _gaze := Vector2.ZERO    ## Blick (yaw, pitch), gleitet zum Ziel
var _gaze_goal := Vector2.ZERO
var _gaze_t := 0.0


func _init(c: Color, follow: Node3D) -> void:
	color = c
	target = follow
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	name = "Visual"


func _ready() -> void:
	_build()
	_show_item()
	if target:
		_prev_pos = target.global_position
		global_transform = target.global_transform


## Neue Farbe oder neuer Hut: Teile neu aufbauen, Bewegungszustand bleibt.
func restyle(c: Color, hat_id: StringName) -> void:
	if c == color and hat_id == hat:
		return
	color = c
	hat = hat_id
	if model == null:
		return   # noch nicht im Baum, _ready baut mit den neuen Werten
	_drop_gear()
	model.free()
	_build()
	_show_item()
	if _label:
		_label.modulate = color.darkened(0.45)
	if ragdoll == null:
		_squash.kick(Vector3(0, 2.5, 0))
		face.cheer(1.6)


func _build() -> void:
	model = BlobModel.new(color, hat)
	add_child(model)
	model.set_shadow_only(_first_person)
	if _label:
		_label.position.y = _label_height()


func _label_height() -> float:
	return model.top + 0.2


func set_name_tag(text: String) -> void:
	if _label == null:
		_label = Shapes.label(text, 40, color.darkened(0.45))
		_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_label.position = Vector3(0, _label_height() if model else 1.66, 0)
		_label.no_depth_test = false
		add_child(_label)
	_label.text = text


## Eigener Blob in First-Person: unsichtbar, wirft aber Schatten.
func set_first_person(on: bool) -> void:
	if _label:
		_label.visible = not on
	if on == _first_person and model:
		return
	_first_person = on
	if model:
		model.set_shadow_only(on)


## Gegenstand in der rechten Hand zeigen (null = leer). Bei Mitspielern kommt er aus dem Netz.
func hold_item(it: ItemInstance) -> void:
	if it and (it.data == null or not it.data.is_small()):
		it = null
	var same := (it.data if it else null) == (_item.data if _item else null)
	_item = it
	if model == null:
		return   # _ready zeigt ihn dann
	if not same:
		_show_item()
	elif it and model.arms[1].item:
		ItemVisual.show_fill(model.arms[1].item, it)


func held() -> ItemInstance:
	return _item


func _show_item() -> void:
	var arm := model.arms[1]
	arm.hold(null)
	_grip = null
	if _item == null:
		return
	_grip = Grips.of(_item.data)
	_wrist = GripData.of(_item.data).turned()
	var visual := ItemVisual.build(_item.data)
	ItemVisual.show_fill(visual, _item)
	arm.hold(visual, _grip.item)
	model.set_shadow_only(_first_person)


## Große Last in beide Hände nehmen; carry_pose steuert, wie fest sie zugreifen.
func hold_load(node: Node3D, grip: LoadGrip) -> void:
	if node == _load:
		return
	_load = node
	_load_grip = grip


## Stoß von außen, z. B. Landung (negativ = quetschen) oder Sprung (positiv = strecken).
func squash(amount: float) -> void:
	_squash.kick(Vector3(0, amount, 0))


## Schluckauf: kleiner Hüpfer durch den ganzen Körper.
func hiccup() -> void:
	_squash.kick(Vector3(0, 3.4, 0))
	_lean.kick(Vector3(-1.2, 0, 0))
	face.pop = 1.5


## Ragdoll an oder aus. Beim Aus springt alles in die Grundhaltung zurück, mit Boing.
func set_ragdoll(r: BlobRagdoll) -> void:
	ragdoll = r
	if r == null:
		_first = true
		for i in model.arms.size():
			model.arms[i].transform = Transform3D(Basis(), model.arm_rest[i])
			model.arms[i].relax()
		for i in model.feet.size():
			model.feet[i].transform = Transform3D(Basis(), BlobModel.foot_rest(i))
		if _label:
			_label.position = Vector3(0, _label_height(), 0)
		_squash.kick(Vector3(0, 3.5, 0))
	else:
		_squash.kick(Vector3(0, -4.0, 0))


func _process_ragdoll(delta: float) -> void:
	var torso := ragdoll.torso.get_global_transform_interpolated()
	_update_gas(delta)
	_drop_gear()
	var grow := size_factor()
	var size := Vector3.ONE * SIZE * grow
	global_transform = Transform3D(torso.basis.orthonormalized().scaled_local(size), torso.origin) * Transform3D(Basis(), Vector3(0, -BODY_Y, 0))
	_pose_body(delta, Vector3.ZERO, Vector3.ZERO, 0.0)
	for i in model.arms.size():
		var a := ragdoll.arms[i].get_global_transform_interpolated()
		model.arms[i].relax()
		# Aufgeblasen rücken die Glieder nach außen, sonst verschwinden sie im Bauch
		model.arms[i].global_transform = Transform3D(a.basis.orthonormalized().scaled_local(size), torso.origin + (a.origin - torso.origin) * grow)
	for i in model.feet.size():
		var f := ragdoll.feet[i].get_global_transform_interpolated()
		model.feet[i].global_transform = Transform3D(f.basis.orthonormalized().scaled_local(size), torso.origin + (f.origin - torso.origin) * grow)
	# Benommen: Pupillen kreisen
	face.step(delta, BlobMood.Mood.DIZZY)
	model.set_face(face)
	model.look(cos(_time * 9.0) * 0.34, sin(_time * 9.0) * 0.26)
	if _label:
		_label.global_position = torso.origin + Vector3.UP * 1.0 * SIZE


## Körper quetschen (volumentreu) und scheren: Die Füße bleiben stehen, der Kopf bleibt zurück.
func _pose_body(delta: float, lean: Vector3, offset: Vector3, stretch: float) -> void:
	var s := clampf(1.0 + _squash.step(delta).y + stretch, 0.6, 1.45)
	var side := (1.0 + PUFF_BELLY * _puff.value.x) / sqrt(s)
	model.pivot.transform = Transform3D(
		Basis(Vector3(side, 0, 0), Vector3(-lean.z, s, lean.x), Vector3(0, 0, side)) * Basis(Vector3.UP, lean.y), offset)


func _process(delta: float) -> void:
	if target == null or not is_instance_valid(target) or delta <= 0.0 or model == null:
		return
	_time += delta
	if ragdoll and is_instance_valid(ragdoll) and ragdoll.torso:
		_process_ragdoll(delta)
		return
	if sleep and sleep.pose(self, delta):
		return
	_update_gas(delta)
	var xf := target.get_global_transform_interpolated()
	var pos := xf.origin
	var yaw := xf.basis.get_euler().y
	if _first:
		_prev_pos = pos
		_prev_yaw = yaw
		_first = false
	var vel := (pos - _prev_pos) / delta
	if vel.length() > 40.0:
		vel = Vector3.ZERO   # Teleport, nicht wackeln
	var acc := ((vel - _prev_vel) / delta).limit_length(120.0)
	_prev_pos = pos
	var turn := angle_difference(_prev_yaw, yaw) / delta
	_prev_yaw = yaw
	var inv := xf.basis.orthonormalized().inverse()
	var local_acc := inv * acc
	var local_vel := inv * vel

	# Körper bleibt hinter Beschleunigungen zurück (Pudding-Effekt)
	var push := Vector3(-local_acc.z, 0.0, local_acc.x)
	var lean := _lean.step(delta, push * (0.35 if seated else 0.9)).clamp(-Vector3.ONE * 0.35, Vector3.ONE * 0.35)
	var fall := maxf(-vel.y, 0.0)
	# Landung quetscht, Absprung streckt (aus der Bewegung erkannt, klappt auch bei Mitspielern)
	if not seated:
		if _prev_vel.y < -2.5 and vel.y > _prev_vel.y + 2.5:
			_squash.kick(Vector3(0.0, clampf(_prev_vel.y * 0.6, -7.0, 0.0), 0.0))
		elif vel.y - _prev_vel.y > 4.0 and vel.y > 3.0:
			_squash.kick(Vector3(0.0, 3.2, 0.0))
			face.cheer(0.5)
	_prev_vel = vel
	var flat := Vector2(vel.x, vel.z).length()
	var amount := 0.0 if seated else clampf(flat / BlobMotor.WALK_SPEED, 0.0, 1.5)
	var water := swim.share if swim and not seated else 0.0
	var grounded := seated or absf(vel.y) < 1.5 or water > 0.5
	_air = move_toward(_air, 0.0 if grounded else 1.0, delta * 6.0)
	if grounded and not seated:
		_phase += delta * (5.0 + flat * 2.2)
	var waddle := sin(_phase) * 0.11 * amount
	var hop := absf(sin(_phase)) * 0.07 * amount if grounded else 0.0
	if water > 0.0:                          # treibt mit wippendem Bauch, beim Schwimmen vornüber
		waddle = lerpf(waddle, sin(swim.phase) * 0.10, water)
		hop = lerpf(hop, sin(swim.phase * 0.5) * 0.03, water)
	var shake := sin(_time * 47.0) * 0.012 * carry_strain
	_twist = lerpf(_twist, clampf(-turn * 0.07, -0.4, 0.4) if not seated else 0.0, 1.0 - exp(-10.0 * delta))
	var body_lean := Vector3(lean.x + (0.0 if seated else local_vel.z * 0.014) + carry_pose * 0.1 + water * amount * 0.22, _twist, lean.z + waddle)
	var drunk := tipsy.power / Tipsy.Stage.WASTED if tipsy else 0.0
	if drunk > 0.0:   # torkelt um die eigene Mitte, im Sitz weniger
		var tilt := tipsy.lean() * (0.12 if seated else DRUNK_LEAN)
		body_lean += Vector3(tilt.x, 0.0, tilt.y)
	_pose_body(delta, body_lean, Vector3(shake, hop, 0), sin(_time * 2.3) * 0.018)
	# Schon hier, die Hände suchen ihre Stelle an der Last in der Welt
	global_transform = Transform3D(xf.basis.orthonormalized().scaled_local(Vector3.ONE * (SEAT_SIZE if seated else SIZE) * size_factor()), pos)
	_pose_arms(delta, amount, lean.z)
	_hold_shaft()
	_hold_mask()
	if board_arm:
		board_arm.pose(delta)
	if bow_arm:
		bow_arm.pose(delta)
	if broom_arm:
		broom_arm.pose(delta)
	_pose_feet(amount, grounded)
	if model.antenna:
		var whip := _bob.step(delta, push * 1.6 + Vector3(0, 0, turn * 2.0)).clamp(-Vector3.ONE * 0.8, Vector3.ONE * 0.8)
		model.antenna.rotation = Vector3(whip.x - _squash.value.y * 0.5, 0, whip.z - sin(_phase) * 0.12 * amount)

	face.step(delta, BlobMood.mood_for(false, 0.0 if seated else fall, carry_strain, amount, face.cheering(), tipsy != null and tipsy.dizzy()))
	model.set_face(face)
	_update_gaze(delta, xf, turn)
	model.look(_gaze.x + sin(_time * 2.4) * 0.45 * drunk, _gaze.y + cos(_time * 2.4) * 0.3 * drunk)   # Augen kreisen


## Um so viel größer als sonst. Im Van bleibt er schlank, sonst stößt er ans Dach.
func size_factor() -> float:
	return 1.0 + PUFF_GROW * _puff.value.x * (0.25 if seated else 1.0)


## Aufblasen, Kichern und beim Ablassen flattern wie ein Luftballon.
func _update_gas(delta: float) -> void:
	if gas == null:
		return
	_puff.step(delta, Vector3.RIGHT * gas.level * _puff.stiffness)
	if gas.phase == GasBoost.Phase.DEFLATE:
		_squash.kick(Vector3(0, sin(_time * 55.0) * 1.6 * gas.level, 0))
		_lean.kick(Vector3(sin(_time * 31.0), 0, cos(_time * 27.0)) * 0.5 * gas.level)
	if not gas.active() or ragdoll:
		return
	face.cheer(0.3)
	_giggle_t -= delta
	if _giggle_t <= 0.0:
		_giggle_t = randf_range(3.5, 7.0)
		_squash.kick(Vector3(0, 2.4, 0))
		Sfx.play("giggle", global_position, -9.0, randf_range(0.8, 1.05))


## Beim Inhalieren: Die linke Hand drückt die Maske ans Gesicht, rechts die Flasche ohne
## aufgerollten Schlauch, dazwischen der Schlauch.
func _hold_mask() -> void:
	var pose := gas.mask_pose() if gas else 0.0
	var arm := model.arms[1]
	if pose <= 0.0 or arm.item == null:
		_drop_gear()
		return
	if _gear == null:
		if not ModelShelf.has(GasGear.FILE, &"lachgas_maske"):
			return
		_gear = GasGear.new(&"lachgas_maske", true)
		add_child(_gear)
		model.pivot.add_child(_gear.mask)
		arm.holder.add_child(_gear.bottle)
		_gear.bottle.transform = arm.item.transform
		ItemVisual.show_fill(_gear.bottle, _item)
		model.set_shadow_only(_first_person)
		_gear.hose_visible(not _first_person)
	arm.item.visible = false
	# Die Maske kommt von unten vors Gesicht
	_gear.mask.position = Vector3(0, -0.35, -0.12) * (1.0 - pose)
	var grip := Grips.of_model(GasGear.FILE, GasGear.HAND_MASK)
	var left := model.arms[0]
	var at := _gear.mask.transform * Transform3D(Basis(), GasGear.extra(_gear.mask, "hose")) * HandShape.mirrored(grip.item).affine_inverse()
	left.position = _shoulder(0, HOLD_TURN * pose)
	left.reach_blend(left.transform.affine_inverse() * at, pose, left.basis.inverse() * Vector3(-0.8, -0.3, -0.6))
	left.pose_fingers(FingerPose.relaxed().toward(grip.fingers, pose))
	_gear.stretch()


## Schaufel: Die linke Hand greift unten an den Stiel.
func _hold_shaft() -> void:
	var right := model.arms[1]
	var angling := RodHold.holds(_item)
	if angling:
		rod.pose(right.item)
	if _hold <= 0.0 or right.item == null or not (angling or DigSwing.holds(_item)) or ragdoll or carry_pose > 0.3:
		return
	var left := model.arms[0]
	var shaft := right.transform * right.holder.transform * right.item.transform
	var at := rod.left_hand(shaft) if angling else DigSwing.left_hand(shaft)
	left.position = _shoulder(0, HOLD_TURN * _hold)
	left.reach_blend(left.transform.affine_inverse() * at, _hold, left.basis.inverse() * Vector3(-0.5, -0.4, -0.75))
	left.pose_fingers(FingerPose.relaxed().toward((RodHold.left_grip() if angling else DigSwing.left_grip()).fingers, _hold))


func _drop_gear() -> void:
	if _gear == null:
		return
	_gear.mask.free()
	_gear.bottle.free()
	_gear.free()
	_gear = null


func held_load() -> Node3D:
	return _load if is_instance_valid(_load) else null


## Lage des Gegenstands in der rechten Hand.
func held_pose() -> Transform3D:
	return _grip.item if _grip else Transform3D()


## Schulter, um turn (rad) auf dem Bauch nach vorn gerutscht.
func _shoulder(i: int, turn: float) -> Vector3:
	return model.arm_rest[i].rotated(Vector3.UP, turn if i == 1 else -turn)


## Ärmchen schwingen gegengleich, greifen ans Lenkrad oder rudern in der Luft. Die rechte Hand hält
## den Gegenstand vor dem Körper, an einer großen Last liegen beide Hände an.
func _pose_arms(delta: float, amount: float, lean_z: float) -> void:
	var water := swim.share if swim and not seated else 0.0
	var wheel_hands := driving and not RodHold.holds(_item)       # angeln geht auch am Steuer
	var holds := _grip != null and carry_pose < 0.3 and not wheel_hands and water < 0.5
	_hold = move_toward(_hold, 1.0 if holds else 0.0, delta * 6.0)
	if model.arms[1].item:
		model.arms[1].item.visible = _hold > 0.4
	if _load and not is_instance_valid(_load):
		_load = null
	if _load_grip and carry_pose <= 0.0:
		_load_grip.let_go()
	for i in model.arms.size():
		var arm := model.arms[i]
		var sgn := -1.0 if i == 0 else 1.0
		var still := _hold if i == 1 else 0.0
		var free := 1.0 - still
		var swing := sin(_phase + PI * i) * 0.7 * amount * free
		var idle := sin(_time * 1.7 + i) * 0.06 * free
		var loose := Vector3(swing, 0.0, sgn * (0.3 + idle) - lean_z * 2.0 * free)
		var flap := Vector3(sin(_time * 17.0 + i * 1.3) * 0.25, 0.0, sgn * (1.9 + sin(_time * 19.0 + i) * 0.35))
		var wheel := Vector3(1.35 + look_pitch * 0.4, 0.0, sgn * -0.12)
		var pose := loose.lerp(flap, _air * free).lerp(wheel, 0.85 if wheel_hands else 0.0)
		if water > 0.0:                      # Hundepaddeln, im Stehen rudern die Arme seitlich
			var beat := swim.phase + PI * i
			var tread := Vector3(sin(swim.phase) * 0.35, 0.0, sgn * (1.15 + cos(swim.phase) * 0.35))
			var paddle := Vector3(1.25 + sin(beat) * 0.75, 0.0, sgn * (0.35 + cos(beat) * 0.25))
			pose = pose.lerp(tread.lerp(paddle, clampf(amount * 1.6, 0.0, 1.0)), water)
		arm.position = model.arm_rest[i]
		arm.swing(pose)
		var fingers := FingerPose.fist() if wheel_hands else FingerPose.relaxed()
		if carry_pose > 0.0 and _load:
			arm.position = _shoulder(i, LOAD_TURN * carry_pose)
			var body := global_transform * model.transform
			var scale_now := body.basis.get_scale().x * HandShape.get_shape().scale
			var to := _load_grip.hand(sgn, _load.get_global_transform_interpolated(), body, scale_now, delta)
			arm.reach_blend(arm.global_transform.affine_inverse() * to, carry_pose, arm.basis.inverse() * Vector3(sgn * 0.7, -0.2, -0.7))
			fingers = fingers.toward(_load_grip.fingers(sgn), carry_pose)
		elif still > 0.0 and _grip:
			# Nicken und Wippen drehen den ganzen Arm, seine Knochen bleiben dabei in Ruhe
			var out := arm.basis.inverse() * Vector3(0.75, -0.55, -0.35)
			arm.position = _shoulder(i, HOLD_TURN * still) + _hold_bob(amount) * still
			arm.basis = Basis(Vector3.RIGHT, _hold_nod(amount) * still) * arm.basis
			arm.reach_blend(arm.transform.affine_inverse() * _hold_at(amount), still, out)
			fingers = fingers.toward(_grip.fingers, still)
		else:
			arm.relax()
		arm.pose_fingers(fingers)


## Rechte Hand mit Gegenstand im Körpermaß: folgt dem Blick, wippt beim Laufen, geht im Sprung hoch.
func _hold_at(amount: float) -> Transform3D:
	var pose: Array = HOLD[_grip.style]
	var turn: Vector3 = pose[1] * (PI / 180.0)
	var at: Vector3 = pose[0]
	var mask := gas.mask_pose() if gas else 0.0
	if mask > 0.0:   # Flasche vor den Bauch, sonst läuft der Schlauch hindurch
		at = at.lerp(HOLD_MASK, mask)
		turn.y += 0.5 * mask
	var sip := tipsy.sip_pose() if tipsy else 0.0
	at = at.lerp(HOLD_SIP, sip)
	var swing := Transform3D()
	if DigSwing.holds(_item):
		swing = dig.at_body()
		at = swing.origin
	elif RodHold.holds(_item):
		swing = rod.at_body(_grip)
		at = swing.origin
		turn = Vector3.ZERO
	at += Vector3(0.03, 0.10, 0.0) * _air
	var shoulder := _shoulder(1, HOLD_TURN)
	var nod := Basis(Vector3.RIGHT, _hold_nod(amount) * (1.0 - sip))
	var tip := Basis(Vector3.RIGHT, SIP_TILT * sip)
	return Transform3D((nod * tip * swing.basis * Basis.from_euler(turn) * _wrist).scaled(Vector3.ONE * HandShape.get_shape().scale), shoulder + _hold_bob(amount) + nod * (at - shoulder))


## Neigung der haltenden Hand (rad): folgt dem Blick und nickt beim Laufen.
func _hold_nod(amount: float) -> float:
	return clampf(look_pitch, -0.7, 0.7) * 0.5 - sin(_phase * 2.0) * 0.05 * amount


func _hold_bob(amount: float) -> Vector3:
	return Vector3(0, absf(sin(_phase)) * 0.03, cos(_phase) * 0.03) * amount


## Füßchen trippeln und rollen ab; in der Luft baumeln sie.
func _pose_feet(amount: float, grounded: bool) -> void:
	var stride := minf(amount, 1.0)
	for i in model.feet.size():
		var p := _phase + PI * i
		var lift := maxf(cos(p), 0.0) * 0.07 * stride if grounded else 0.03
		var rest := BlobModel.foot_rest(i)
		model.feet[i].position = rest + Vector3(0, lift, -sin(p) * 0.16 * stride)
		var roll := (0.45 * maxf(cos(p), 0.0) - 0.3 * maxf(-sin(p), 0.0)) * stride
		model.feet[i].rotation = Vector3(lerpf(roll, -0.5 + sin(_time * 14.0 + i * PI) * 0.3, _air), (0.12 if i == 0 else -0.12), 0)
		if swim and swim.share > 0.0 and not seated:      # strampelt
			var kick := sin(swim.phase * 1.7 + PI * i)
			model.feet[i].position = model.feet[i].position.lerp(rest + Vector3(0, -0.03, 0.10 + kick * 0.15), swim.share)
			model.feet[i].rotation.x = lerpf(model.feet[i].rotation.x, 0.6 + kick * 0.5, swim.share)
	if aboard and aboard.active() and aboard.seat < aboard.boat.tune.pedals:
		for i in model.feet.size():          # Füße auf den Pedalen
			var a := aboard.boat.drive.crank + PI * i
			model.feet[i].position = BlobModel.foot_rest(i) + Vector3(0, 0.09 + sin(a) * 0.09, -0.30 + cos(a) * 0.10)
			model.feet[i].rotation = Vector3(sin(a) * 0.25, 0, 0)


## Blick: beim Drehen voraus, sonst zu Blobs in der Nähe, ab und zu irgendwohin.
func _update_gaze(delta: float, xf: Transform3D, turn: float) -> void:
	_gaze_t -= delta
	if _gaze_t <= 0.0:
		_gaze_t = randf_range(0.5, 1.8)
		var other := _nearest_blob(xf)
		if other:
			_gaze_goal = gaze_to(xf, other.global_position)
		elif randf() < 0.55:
			_gaze_goal = Vector2.ZERO
		else:
			_gaze_goal = Vector2(randf_range(-0.4, 0.4), randf_range(-0.12, 0.16))
	var goal := _gaze_goal + Vector2(clampf(turn * 0.12, -0.4, 0.4), clampf(look_pitch, -0.6, 0.6) * 0.6)
	_gaze = _gaze.lerp(goal, 1.0 - exp(-16.0 * delta))


## Blickwinkel (yaw, pitch) zu einem anderen Blob; auf Augenhöhe also (0, 0).
static func gaze_to(xf: Transform3D, point: Vector3) -> Vector2:
	var d := xf.basis.orthonormalized().inverse() * (point - xf.origin)
	return Vector2(atan2(-d.x, -d.z), atan2(d.y, Vector2(d.x, d.z).length()))


func _nearest_blob(xf: Transform3D) -> Node3D:
	var best: Node3D = null
	var best_d := GAZE_RANGE
	for b: Node3D in get_tree().get_nodes_in_group("blobs"):
		if b == target or not b.is_inside_tree():
			continue
		var d := b.global_position.distance_to(xf.origin)
		if d < best_d and d > 0.3 and absf(gaze_to(xf, b.global_position).x) < GAZE_ANGLE:
			best = b
			best_d = d
	return best
