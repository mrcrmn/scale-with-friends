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
const SEAT_SIZE := 1.0       ## im Van etwas zusammengedrückt, sonst stößt er ans Dach
const CENTER_Y := BODY_Y * SIZE   ## Höhe der Bauchmitte über den Füßen, in Metern
## Körperform: schmaler und etwas höher als eine Kugel (Bohne statt Ball)
const SHAPE := Vector3(0.8, 1.2, 0.8)
const GAZE_RANGE := 6.0      ## so weit schaut er anderen Blobs hinterher (m)
const GAZE_ANGLE := 1.2      ## nur, was vor ihm ist (rad)

var color := Color.WHITE
var target: Node3D
var carry_pose := 0.0        ## 0 = Ärmchen locker, 1 = nach vorn ausgestreckt
var carry_strain := 0.0      ## 0..1, zittert bei schwerer Last
var look_pitch := 0.0        ## Kopfneigung (Augen folgen ein wenig)
var seated := false          ## im Van: keine Lauf- und Hüpfanimation, nur sanftes Mitschwingen
var driving := false         ## am Steuer: Hände ans Lenkrad
var ragdoll: BlobRagdoll     ## gesetzt: Aussehen folgt den Physikkörpern
var hat: StringName          ## id aus data/hats/, leer = ohne Hut
var model: BlobModel
var face := BlobMood.new()

var _label: Label3D
var _first_person := false
var _squash := Jiggle.new(260.0, 8.0)
var _lean := Jiggle.new(110.0, 6.5)
var _bob := Jiggle.new(190.0, 5.0)       ## Antenne schwingt länger nach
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
	model.free()
	_build()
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


## Stoß von außen, z. B. Landung (negativ = quetschen) oder Sprung (positiv = strecken).
func squash(amount: float) -> void:
	_squash.kick(Vector3(0, amount, 0))


## Ragdoll an oder aus. Beim Aus springt alles in die Grundhaltung zurück, mit Boing.
func set_ragdoll(r: BlobRagdoll) -> void:
	ragdoll = r
	if r == null:
		_first = true
		for i in model.arms.size():
			model.arms[i].transform = Transform3D(Basis(), model.arm_rest[i])
		for i in model.feet.size():
			model.feet[i].transform = Transform3D(Basis(), BlobModel.foot_rest(i))
		if _label:
			_label.position = Vector3(0, _label_height(), 0)
		_squash.kick(Vector3(0, 3.5, 0))
	else:
		_squash.kick(Vector3(0, -4.0, 0))


func _process_ragdoll(delta: float) -> void:
	var torso := ragdoll.torso.get_global_transform_interpolated()
	global_transform = Transform3D(torso.basis.orthonormalized().scaled_local(Vector3.ONE * SIZE), torso.origin) * Transform3D(Basis(), Vector3(0, -BODY_Y, 0))
	_pose_body(delta, Vector3.ZERO, Vector3.ZERO, 0.0)
	for i in model.arms.size():
		var a := ragdoll.arms[i].get_global_transform_interpolated()
		model.arms[i].global_transform = Transform3D(a.basis.orthonormalized().scaled_local(Vector3.ONE * SIZE), a.origin)
	for i in model.feet.size():
		var f := ragdoll.feet[i].get_global_transform_interpolated()
		model.feet[i].global_transform = Transform3D(f.basis.orthonormalized().scaled_local(Vector3.ONE * SIZE), f.origin)
	# Benommen: Pupillen kreisen
	face.step(delta, BlobMood.Mood.DIZZY)
	model.set_face(face)
	model.look(cos(_time * 9.0) * 0.34, sin(_time * 9.0) * 0.26)
	if _label:
		_label.global_position = torso.origin + Vector3.UP * 1.0 * SIZE


## Körper quetschen (volumentreu) und scheren: Die Füße bleiben stehen, der Kopf bleibt zurück.
func _pose_body(delta: float, lean: Vector3, offset: Vector3, stretch: float) -> void:
	var s := clampf(1.0 + _squash.step(delta).y + stretch, 0.6, 1.45)
	var side := 1.0 / sqrt(s)
	model.pivot.transform = Transform3D(
		Basis(Vector3(side, 0, 0), Vector3(-lean.z, s, lean.x), Vector3(0, 0, side)) * Basis(Vector3.UP, lean.y), offset)


func _process(delta: float) -> void:
	if target == null or not is_instance_valid(target) or delta <= 0.0 or model == null:
		return
	_time += delta
	if ragdoll and is_instance_valid(ragdoll) and ragdoll.torso:
		_process_ragdoll(delta)
		return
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
	var grounded := seated or absf(vel.y) < 1.5
	_air = move_toward(_air, 0.0 if grounded else 1.0, delta * 6.0)
	if grounded and not seated:
		_phase += delta * (5.0 + flat * 2.2)
	var waddle := sin(_phase) * 0.11 * amount
	var hop := absf(sin(_phase)) * 0.07 * amount if grounded else 0.0
	var shake := sin(_time * 47.0) * 0.012 * carry_strain
	_twist = lerpf(_twist, clampf(-turn * 0.07, -0.4, 0.4) if not seated else 0.0, 1.0 - exp(-10.0 * delta))
	var body_lean := Vector3(lean.x + (0.0 if seated else local_vel.z * 0.014) + carry_pose * 0.1, _twist, lean.z + waddle)
	_pose_body(delta, body_lean, Vector3(shake, hop, 0), sin(_time * 2.3) * 0.018)
	_pose_arms(amount, lean.z)
	_pose_feet(amount, grounded)
	if model.antenna:
		var whip := _bob.step(delta, push * 1.6 + Vector3(0, 0, turn * 2.0)).clamp(-Vector3.ONE * 0.8, Vector3.ONE * 0.8)
		model.antenna.rotation = Vector3(whip.x - _squash.value.y * 0.5, 0, whip.z - sin(_phase) * 0.12 * amount)

	face.step(delta, BlobMood.mood_for(false, 0.0 if seated else fall, carry_strain, amount, face.cheering()))
	model.set_face(face)
	_update_gaze(delta, xf, turn)
	model.look(_gaze.x, _gaze.y)
	global_transform = Transform3D(xf.basis.orthonormalized().scaled_local(Vector3.ONE * (SEAT_SIZE if seated else SIZE)), pos)


## Ärmchen schwingen gegengleich, greifen nach vorn (Tragen, Lenkrad) oder rudern in der Luft.
func _pose_arms(amount: float, lean_z: float) -> void:
	var reach_amount := maxf(carry_pose, 0.85 if driving else 0.0)
	for i in model.arms.size():
		var sgn := -1.0 if i == 0 else 1.0
		var swing := sin(_phase + PI * i) * 0.7 * amount
		var idle := sin(_time * 1.7 + i) * 0.06
		var loose := Vector3(swing, 0.0, sgn * (0.2 + idle) - lean_z * 2.0)
		var flap := Vector3(sin(_time * 17.0 + i * 1.3) * 0.25, 0.0, sgn * (1.9 + sin(_time * 19.0 + i) * 0.35))
		var reach := Vector3(1.35 + look_pitch * 0.4, 0.0, sgn * (-0.12 if driving else 0.12))
		model.arms[i].rotation = loose.lerp(flap, _air).lerp(reach, reach_amount)
		model.arms[i].position = model.arm_rest[i] + Vector3(0, carry_pose * 0.08, 0)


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
