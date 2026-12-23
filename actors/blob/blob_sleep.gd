class_name BlobSleep
extends RefCounted
## Ein Blob im Bett: hopst auf die Matratze, liegt mit Decke und Zipfelmütze auf dem Rücken und atmet.
## Hält den Körper im Bett (hold), stellt die Haltung (pose, von BlobVisual) und führt beim eigenen Blob
## die Kamera, von innen oder mit V von außen. Wer wo liegen darf, entscheidet SleepSync.

const FILE := "sleep.glb"
## So liegt der Körper: Größe, Dicke, Breite, wie tief er einsinkt (m) und wie hoch der Kopf liegt (rad).
## Dieselben Zahlen stehen in tools/blender/build_sleep.py, sonst passt die Decke nicht.
const LIE := 1.02
const FLAT := 0.72
const WIDE := 1.04
const SINK := 0.05
const TILT := 0.10
const WAIST := 0.42                ## halbe Dicke des Körpers im Körpermaß
## Körpermitte längs im Bett (m, negativ = zum Kopfkissen), je Art des Betts
const ON_BELLY := Vector2(0.17, 0.42) ## hier liegen die Hände (seitlich, Höhe im Körpermaß)
const OVER_SKIN := 0.055           ## Handmitte über der Haut: Decke und halbe Hand dazwischen (m)
const ALONG := {&"sofa": 0.02, &"cot": -0.12, &"bed": -0.22}

const HOP := 0.55                  ## s für Hinlegen und Aufstehen
const HOP_HIGH := 0.42
const CLOSE_EYES := 1.1            ## s, bis im Bett die Augen zufallen
const BREATH := 4.4                ## s je Atemzug
const YAW_MAX := 1.35              ## so weit kann man sich im Liegen umschauen
const PITCH := Vector2(-0.95, 1.2)
const OUTSIDE := 2.7               ## Abstand der Außenkamera
const ZED_EVERY := 1.15            ## s zwischen zwei aufsteigenden Z
const ZEDS := 3

var blob: Blob
var bed := Transform3D()           ## Mitte der Matratze, −Z zum Kopfkissen
var kind := &""
var awake := false                 ## liegt noch, schläft aber nicht mehr
var share := 0.0                   ## 0 steht … 1 liegt
var outside := false
var _side := NAN                ## Blickseite der Außenkamera, beim ersten Blick gesucht
var yaw := 0.0
var pitch := 0.0

var _in := false
var _stand := Transform3D()        ## Stand vor dem Hinlegen
var _cam_from := Transform3D()
var _t := 0.0                      ## s im Bett
var _breaths := 0
var _pivot: Node3D                 ## an diesem Körper hängen Decke und Mütze
var _worn: Array[Node3D] = []
var _hidden: Array[Node3D] = []
var _zeds: Array[MeshInstance3D] = []


func active() -> bool:
	return _in


func asleep() -> bool:
	return _in and not awake and _t > CLOSE_EYES


# --- Hinlegen und aufstehen ---------------------------------------------------------------------

## In dieses Bett legen. snap: ohne Hopser, z. B. wenn man dazukommt und jemand schon liegt.
func lie(place: Transform3D, art: StringName, snap := false) -> void:
	if _in:
		return
	_stand = Transform3D(Basis(Vector3.UP, blob.rotation.y), blob.global_position)
	if blob.camera:
		_cam_from = blob.camera.global_transform
	if blob.carried or blob.plug:
		blob.let_go()
	if blob.is_ragdoll():
		blob._end_ragdoll(blob.global_position)
	bed = place.orthonormalized()
	kind = art
	_in = true
	awake = false
	outside = false
	_side = NAN
	yaw = 0.0
	pitch = 0.06
	_t = CLOSE_EYES if snap else 0.0
	share = 1.0 if snap else 0.0
	blob.collision_layer = 0
	blob.collision_mask = 0
	hold()
	blob.reset_physics_interpolation()
	if not snap:
		Sfx.play("whoosh", bed.origin, -14.0, 1.2)


## Aufstehen und an dieser Stelle auf die Füße kommen.
func rise(feet: Vector3) -> void:
	if not _in:
		return
	_in = false
	blob.collision_layer = Blob.LAYER
	blob.collision_mask = Blob.MASK
	blob.global_position = feet
	blob.velocity = Vector3.ZERO
	if blob.local:
		blob.look_yaw = _facing() + (0.0 if outside else yaw)
		blob.look_pitch = 0.0
		blob.rotation.y = blob.look_yaw
	else:
		blob._net_pos = feet
	blob.reset_physics_interpolation()
	Sfx.play("boing", feet, -12.0, 1.15)


## Läuft statt der Bewegung mit, solange er liegt.
func hold() -> void:
	blob.velocity = Vector3.ZERO
	blob.global_transform = Transform3D(Basis(Vector3.UP, _facing()), bed.origin)
	if blob.local:
		blob.look_yaw = _facing()
		blob.look_pitch = 0.0
		blob.focus = null
		blob.focus_point = Vector3.INF
		blob.prompt = blob.tr("E: Get up · V: Camera")


func input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and InputDevice.grabbed():
		var rel: Vector2 = (event as InputEventMouseMotion).relative
		_look(-rel.x * Blob.MOUSE_SENS, -rel.y * Blob.MOUSE_SENS)
	elif event.is_action_pressed("camera"):
		outside = not outside
		_look(0.0, 0.0)
	elif event.is_action_pressed("interact") or event.is_action_pressed("jump"):
		var w := blob._world()
		if w and w.get("sleep"):
			w.sleep.request_rise()


func _look(dx: float, dy: float) -> void:
	yaw = wrapf(yaw + dx, -PI, PI) if outside else clampf(yaw + dx, -YAW_MAX, YAW_MAX)
	pitch = clampf(pitch + dy, PITCH.x, PITCH.y)


## Blickrichtung über dem Boden: vom Kopfkissen zu den Füßen
func _facing() -> float:
	return bed.basis.get_euler().y + PI


# --- Haltung ------------------------------------------------------------------------------------

## Körpermaß → Bett: auf dem Rücken, Kopf zum Kissen, etwas platt gelegen und leicht eingesunken.
static func lying(place: Transform3D, art: StringName) -> Transform3D:
	var s := sin(TILT)
	var c := cos(TILT)
	var b := Basis(Vector3(-LIE * WIDE, 0, 0), Vector3(0, LIE * s, -LIE * c), Vector3(0, -LIE * FLAT * c, -LIE * FLAT * s))
	var middle := Vector3(0, WAIST * LIE * FLAT - SINK, ALONG.get(art, 0.0))
	return place * Transform3D(b, middle - b * Vector3(0, BlobVisual.BODY_Y, 0))


## Von BlobVisual statt der Laufhaltung. false: Er steht, alles wie sonst.
func pose(v: BlobVisual, delta: float) -> bool:
	if not _in and share <= 0.0:
		return false
	share = move_toward(share, 1.0 if _in else 0.0, delta / HOP)
	_t += delta
	if share <= 0.0:
		_undress()
		v._first = true
		if v._label:
			v._label.position = Vector3(0, v._label_height(), 0)
		return false
	_dress(v)
	var t := smoothstep(0.0, 1.0, share)
	var up := _stand if _in else blob.get_global_transform_interpolated()
	var stands := Transform3D(up.basis.orthonormalized().scaled_local(Vector3.ONE * BlobVisual.SIZE), up.origin)
	var at := stands.interpolate_with(lying(bed, kind), t)
	at.origin.y += sin(PI * share) * HOP_HIGH
	v.global_transform = at
	var deep := 1.0 if asleep() else 0.5
	var breath := sin(_t * TAU / BREATH) * deep * t
	var squash: float = v._squash.step(delta).y * 0.5
	v.model.pivot.transform = Transform3D(Basis.from_scale(Vector3(1.0 + 0.012 * breath, 1.0 - 0.008 * breath - squash * 0.4, 1.0 + 0.055 * breath + squash)), Vector3.ZERO)
	_pose_limbs(v.model, t, breath)
	v.face.step(delta, BlobMood.Mood.SLEEP if asleep() else BlobMood.Mood.HAPPY)
	v.model.set_face(v.face)
	v.model.look(0.0, 0.0)
	for n in _worn:
		n.visible = share > 0.55
	if v._label:
		v._label.position = Vector3(0, 0.95, -0.95)
	_dream(v, delta)
	_snore()
	return true


## Hände auf der Decke über dem Bauch, die Füße schauen unten heraus.
func _pose_limbs(m: BlobModel, t: float, breath: float) -> void:
	for i in m.arms.size():
		var sgn := -1.0 if i == 0 else 1.0
		var arm := m.arms[i]
		var flap := Vector3(sin(_t * 17.0 + i) * 0.3, 0.0, sgn * 1.5)
		var calm := smoothstep(0.5, 1.0, t)
		arm.position = m.arm_rest[i]
		arm.swing(flap.lerp(Vector3(0.62 + breath * 0.05, 0.0, sgn * 0.3), calm))
		arm.reach_blend(arm.transform.affine_inverse() * on_belly(sgn), calm, arm.basis.inverse() * Vector3(sgn * 0.75, -0.3, -0.6))
		arm.pose_fingers(FingerPose.relaxed().toward(FingerPose.flat(), calm * 0.6))
	for i in m.feet.size():
		m.feet[i].position = BlobModel.foot_rest(i)
		m.feet[i].rotation = Vector3(-0.28 * t, (0.26 if i == 0 else -0.26) * (0.45 + t * 0.55), 0)


## Hand flach auf der Decke, Finger schräg zur Mitte (Körpermaß, Handmaß). side: 1 rechts, -1 links.
static func on_belly(side: float) -> Transform3D:
	var far := BlobOutline.radius(ON_BELLY.y, 0.9) + OVER_SKIN
	var at := Vector3(ON_BELLY.x, ON_BELLY.y, -sqrt(far * far - ON_BELLY.x * ON_BELLY.x))
	var up := Vector3(at.x, 0.0, at.z).normalized()
	var back := -Vector3(-0.85, -0.45, 0.0).slide(up).normalized()
	var hand := Transform3D(Basis(up.cross(back), up, back).scaled(Vector3.ONE * HandShape.get_shape().scale), at)
	return hand if side > 0.0 else HandShape.mirrored(hand)


## Decke und Zipfelmütze anlegen; Antenne oder Hut bleiben solange weg.
func _dress(v: BlobVisual) -> void:
	if is_instance_valid(_pivot) and _pivot == v.model.pivot:
		return
	_pivot = v.model.pivot
	_worn.clear()
	_hidden.clear()
	for n: Node in _pivot.get_children():
		if n == v.model.antenna or n.name.begins_with("Hut_"):
			_hidden.append(n)
			(n as Node3D).visible = false
	var swap := {"tint": Palette.mat(blob.color.lerp(Color("6f8fc8"), 0.35).darkened(0.12))}
	for part: StringName in [&"decke", &"schlafmuetze"]:
		var n := ModelShelf.take(FILE, part)
		if n:
			ModelLib.paint(n, swap)
			_pivot.add_child(n)
			_worn.append(n)


func _undress() -> void:
	for n in _worn:
		if is_instance_valid(n):
			n.free()
	for n in _hidden:
		if is_instance_valid(n):
			n.visible = true
	for z in _zeds:
		if is_instance_valid(z):
			z.queue_free()
	_worn.clear()
	_hidden.clear()
	_zeds.clear()
	_pivot = null


## Z Z Z: steigen über dem Kopf auf, werden größer und lösen sich auf.
func _dream(v: BlobVisual, _delta: float) -> void:
	if _zeds.is_empty():
		for i in ZEDS:
			var z := ModelShelf.take(FILE, &"zett")
			if z == null:
				return
			z.top_level = true
			z.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			v.add_child(z)
			_zeds.append(z)
	var head := v.global_transform * Vector3(0.0, 1.05, -0.34)
	for i in _zeds.size():
		var z := _zeds[i]
		var age := fposmod(_t - i * ZED_EVERY, ZED_EVERY * ZEDS) / (ZED_EVERY * ZEDS)
		z.visible = asleep() and share >= 1.0 and _t > CLOSE_EYES + i * ZED_EVERY
		if not z.visible:
			continue
		var size := smoothstep(0.0, 0.25, age) * (1.0 - smoothstep(0.8, 1.0, age)) * (0.45 + 0.75 * age)
		var side := sin(age * 7.0 + i) * 0.07
		var turn := bed.basis * Basis(Vector3.UP, PI * 0.5 + 0.5 * sin(_t * 0.6 + i)) * Basis(Vector3.BACK, 0.2 * sin(_t * 1.7 + i * 2.0))
		z.global_transform = Transform3D(turn.scaled(Vector3.ONE * maxf(size, 0.001)), head + bed.basis * Vector3(side + age * 0.16, 0, 0) + Vector3.UP * (0.12 + age * 0.75))


## Schnarchen, ein Zug je Atemzug beim Einatmen. Das eigene hört man nur mit der Außenkamera.
func _snore() -> void:
	var breaths := floori(_t / BREATH + 0.25)
	if breaths == _breaths:
		return
	_breaths = breaths
	if asleep() and share >= 1.0 and _t > CLOSE_EYES + BREATH and (outside or not blob.local):
		Sfx.play(SleepSounds.SNORE, blob.global_position, -14.0, 0.86 + 0.09 * (blob.peer_id % 4))


# --- Kamera -------------------------------------------------------------------------------------

## Kamera im Bett. false: wieder auf den Beinen, die normale Ich-Kamera übernimmt.
func camera(delta: float) -> bool:
	if not _in and share <= 0.0:
		return false
	if _in and blob.input_enabled and InputDevice.grabbed():
		var turn := blob.pad_turn.turn(InputDevice.shared().right_stick(), delta, FxSettings.amount(&"pad_look"))
		if turn != Vector2.ZERO:
			_look(-turn.x, -turn.y)
	var cam := blob.camera
	var t := smoothstep(0.0, 1.0, share)
	blob.visual.set_first_person(t < 0.3)
	blob.viewmodel.visible = false
	var from := _cam_from if _in else blob._first_person_transform(delta)
	cam.global_transform = from.interpolate_with(_outside_view() if outside else _inside_view(), t)
	cam.fov = lerpf(cam.fov, Blob.FOV, 1.0 - exp(-delta * 6.0))
	return true


## Ich-Ansicht: knapp über der Brust, Blick über Decke und Füße hinweg.
func _inside_view() -> Transform3D:
	var eye := lying(bed, kind) * Vector3(0, 0.74, -WAIST) + Vector3.UP * (0.20 + 0.012 * sin(_t * TAU / BREATH))
	return Transform3D(Basis(Vector3.UP, _facing() + yaw) * Basis(Vector3.RIGHT, pitch), eye)


## Von außen: dreht sich um das Bett, Wände schieben sie heran.
func _outside_view() -> Transform3D:
	if is_nan(_side):
		_side = _roomy_side()
	return _orbit(_side + yaw)


## Seite, von der aus man am meisten sieht: Steht das Kopfende an der Wand, schaut die Kamera vom Fußende her.
func _roomy_side() -> float:
	var mid := bed.origin + Vector3.UP * 0.35
	var best := 0.75
	var far := 0.0
	for side: float in [0.75, -0.75, PI - 0.75, PI + 0.75, PI]:
		var d := _orbit(side).origin.distance_to(mid)
		if d > far + 0.2:
			far = d
			best = side
	return best


func _orbit(side: float) -> Transform3D:
	var mid := bed.origin + Vector3.UP * 0.35
	var orbit := Basis(Vector3.UP, _facing() + side) * Basis(Vector3.RIGHT, clampf(pitch - 0.5, -1.35, -0.05))
	var back := orbit * Vector3.BACK
	var pos := mid + back * OUTSIDE
	var q := PhysicsRayQueryParameters3D.create(mid + Vector3.UP * 0.3, pos, 1)
	var hit := blob.get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty():
		pos = mid + back * maxf(mid.distance_to(hit.position) - 0.25, 0.7)
	return Transform3D(orbit, pos)
