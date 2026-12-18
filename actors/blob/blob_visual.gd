class_name BlobVisual
extends Node3D
## Aussehen eines Blobs: runder Körper, große Augen, kurze Ärmchen, Füßchen.
## Folgt dem Körper (interpoliert) und leitet das Wackeln aus der eigenen Bewegung ab,
## damit es bei lokalen und entfernten Blobs gleich aussieht.

const BODY_R := 0.52
const BODY_Y := 0.6
## Größe des ganzen Blobs. Die Maße oben gelten bei 1, alles skaliert mit:
## Kollision, Augenhöhe und Ragdoll in Blob und BlobRagdoll.
const SIZE := 1.3
const SEAT_SIZE := 1.0       ## im Kombi etwas zusammengedrückt, sonst stößt er ans Dach
const CENTER_Y := BODY_Y * SIZE   ## Höhe der Bauchmitte über den Füßen, in Metern
## Körperform: schmaler und etwas höher als eine Kugel (Bohne statt Ball)
const SHAPE := Vector3(0.8, 1.2, 0.8)
const EYE := 0.7             ## Augengröße im Verhältnis zum alten Kulleraugen-Look
const PUPIL_Z := -0.055 * EYE

var color := Color.WHITE
var target: Node3D
var carry_pose := 0.0        ## 0 = Ärmchen locker, 1 = nach vorn ausgestreckt
var carry_strain := 0.0      ## 0..1, zittert bei schwerer Last
var look_pitch := 0.0        ## Kopfneigung (Augen folgen ein wenig)
var seated := false          ## im Kombi: keine Lauf- und Hüpfanimation, nur sanftes Mitschwingen
var ragdoll: BlobRagdoll     ## gesetzt: Aussehen folgt den Physikkörpern
var hat: StringName          ## id aus data/hats/, leer = ohne Hut

const FOOT_SCALE := Vector3(1.0, 0.55, 1.35)

var _pivot: Node3D           ## Drehpunkt unten: Quetschen und Neigen
var _body: Node3D
var _eyes: Array[Node3D] = []
var _arms: Array[Node3D] = []
var _feet: Array[Node3D] = []
var _pupils: Array[Node3D] = []
var _arm_rest: Array[Vector3] = []
var _label: Label3D
var _antenna: Array[Node3D] = []
var _first_person := false
var _squash := Jiggle.new(260.0, 8.0)
var _lean := Jiggle.new(110.0, 6.5)
var _prev_pos := Vector3.ZERO
var _prev_vel := Vector3.ZERO
var _phase := 0.0
var _time := 0.0
var _blink := 2.0
var _first := true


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


## Neue Farbe oder neuer Hut: Körper neu bauen, Bewegungszustand bleibt.
func restyle(c: Color, hat_id: StringName) -> void:
	if c == color and hat_id == hat:
		return
	color = c
	hat = hat_id
	if _pivot == null:
		return   # noch nicht im Baum, _ready baut mit den neuen Werten
	_pivot.free()
	for f in _feet:
		f.free()
	_eyes.clear()
	_arms.clear()
	_feet.clear()
	_pupils.clear()
	_arm_rest.clear()
	_antenna.clear()
	_build()
	_set_shadow_mode(self, _first_person)
	if _label:
		_label.modulate = color.darkened(0.45)
	if ragdoll == null:
		_squash.kick(Vector3(0, 2.5, 0))


func _build() -> void:
	_pivot = Node3D.new()
	add_child(_pivot)
	_body = Node3D.new()
	_pivot.add_child(_body)
	var belly := Shapes.sphere(BODY_R, color)
	belly.position = Vector3(0, BODY_Y, 0)
	belly.scale = SHAPE
	_body.add_child(belly)
	# Bauchfleck, etwas heller
	var patch := Shapes.sphere(BODY_R * 0.62, color.lightened(0.35))
	patch.position = Vector3(0, BODY_Y - 0.14, -BODY_R * 0.62 * SHAPE.z)
	patch.scale = Vector3(SHAPE.x, 1.05, 0.45)
	_body.add_child(patch)
	# Augen mit Pupille und Glanzpunkt
	for side: float in [-1.0, 1.0]:
		var eye := Node3D.new()
		eye.position = _on_surface(side * 0.12, 0.22, -0.01)
		_body.add_child(eye)
		var white := Shapes.sphere(0.125 * EYE, Palette.WHITE)
		white.scale = Vector3(1.0, 1.1, 0.55)
		eye.add_child(white)
		var pupil := Shapes.sphere(0.07 * EYE, Palette.INK)
		pupil.position = Vector3(side * -0.012, -0.01, PUPIL_Z)
		pupil.scale = Vector3(1.0, 1.15, 0.5)
		eye.add_child(pupil)
		_pupils.append(pupil)
		var shine := Shapes.sphere(0.022 * EYE, Palette.WHITE, 1.5)
		shine.position = Vector3(side * -0.03 + 0.025, 0.035, -0.088) * EYE
		eye.add_child(shine)
		_eyes.append(eye)
		var cheek := Shapes.sphere(0.05, Color("ff8fa3").lerp(color, 0.45))
		cheek.position = _on_surface(side * 0.2, 0.07, -0.01)
		cheek.scale = Vector3(1.0, 0.6, 0.35)
		_body.add_child(cheek)
	# Lächeln aus kleinen Perlen auf einem Bogen
	for k in 7:
		var a := lerpf(PI * 1.15, PI * 1.85, k / 6.0)
		var bead := Shapes.sphere(0.016, Palette.INK)
		bead.position = _on_surface(cos(a) * 0.055, 0.1 + sin(a) * 0.04, -0.002)
		bead.scale = Vector3(1.0, 1.0, 0.5)
		_body.add_child(bead)
	# Antenne mit Leuchtkugel (Tech-Blob)
	var stem := Shapes.cylinder(0.014, 0.2, color.darkened(0.2))
	stem.position = Vector3(0.05, BODY_Y + BODY_R * SHAPE.y + 0.05, 0.04)
	stem.rotation = Vector3(0.15, 0, -0.25)
	_body.add_child(stem)
	_antenna.append(stem)
	var bulb := Shapes.sphere(0.045, color.lightened(0.5), 1.2)
	bulb.position = Vector3(0.08, BODY_Y + BODY_R * SHAPE.y + 0.15, 0.055)
	_body.add_child(bulb)
	_antenna.append(bulb)
	var h := Wardrobe.find(hat)
	if h:
		_body.add_child(HatBuilder.build(h))
		for a in _antenna:
			a.visible = false
	# Ärmchen: Drehpunkt an der Schulter, die Kapsel hängt nach unten
	for side: float in [-1.0, 1.0]:
		var shoulder := Node3D.new()
		shoulder.position = Vector3(side * (BODY_R * SHAPE.x - 0.04), BODY_Y + 0.02, 0)
		_pivot.add_child(shoulder)
		var arm := Shapes.capsule(0.085, 0.34, color.darkened(0.06))
		arm.position = Vector3(side * 0.04, -0.13, 0)
		shoulder.add_child(arm)
		_arms.append(shoulder)
		_arm_rest.append(shoulder.position)
	for side: float in [-1.0, 1.0]:
		var foot := Shapes.sphere(0.14, color.darkened(0.18))
		foot.scale = FOOT_SCALE
		foot.position = Vector3(side * 0.2, 0.06, -0.05)
		add_child(foot)
		_feet.append(foot)


## Punkt auf der Vorderseite des Bauchs (x seitlich, dy über der Bauchmitte), um `out` nach vorn versetzt.
static func _on_surface(x: float, dy: float, out: float) -> Vector3:
	var r := BODY_R * SHAPE
	var k := 1.0 - pow(x / r.x, 2.0) - pow(dy / r.y, 2.0)
	return Vector3(x, BODY_Y + dy, -r.z * sqrt(maxf(k, 0.0)) - out)


func set_name_tag(text: String) -> void:
	if _label == null:
		_label = Shapes.label(text, 40, color.darkened(0.45))
		_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_label.position = Vector3(0, 1.62, 0)
		_label.no_depth_test = false
		add_child(_label)
	_label.text = text


## Eigener Blob in First-Person: unsichtbar, wirft aber Schatten.
func set_first_person(on: bool) -> void:
	_first_person = on
	_set_shadow_mode(self, on)
	if _label:
		_label.visible = not on


func _set_shadow_mode(n: Node, only: bool) -> void:
	if n is GeometryInstance3D:
		(n as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if only else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	for c in n.get_children():
		_set_shadow_mode(c, only)


## Stoß von außen, z. B. Landung (negativ = quetschen) oder Sprung (positiv = strecken).
func squash(amount: float) -> void:
	_squash.kick(Vector3(0, amount, 0))


## Ragdoll an oder aus. Beim Aus springt alles in die Grundhaltung zurück, mit Boing.
func set_ragdoll(r: BlobRagdoll) -> void:
	ragdoll = r
	if r == null:
		_first = true
		for i in _arms.size():
			_arms[i].transform = Transform3D(Basis(), _arm_rest[i])
		for i in _feet.size():
			_feet[i].transform = Transform3D(Basis.from_scale(FOOT_SCALE), Vector3((-0.2 if i == 0 else 0.2), 0.06, -0.05))
		for i in _pupils.size():
			_pupils[i].position = Vector3((-1.0 if i == 0 else 1.0) * -0.012, -0.01, PUPIL_Z)
		if _label:
			_label.position = Vector3(0, 1.62, 0)
		_squash.kick(Vector3(0, 3.5, 0))
	else:
		_squash.kick(Vector3(0, -4.0, 0))


func _process_ragdoll(delta: float) -> void:
	var torso := ragdoll.torso.get_global_transform_interpolated()
	global_transform = Transform3D(torso.basis.orthonormalized().scaled_local(Vector3.ONE * SIZE), torso.origin) * Transform3D(Basis(), Vector3(0, -BODY_Y, 0))
	var sq := _squash.step(delta)
	var s := clampf(1.0 + sq.y, 0.6, 1.45)
	var side := 1.0 / sqrt(s)
	_pivot.scale = Vector3(side, s, side)
	_pivot.position = Vector3.ZERO
	_pivot.rotation = Vector3.ZERO
	for i in _arms.size():
		var a := ragdoll.arms[i].get_global_transform_interpolated()
		_arms[i].global_transform = Transform3D(a.basis.orthonormalized().scaled_local(Vector3.ONE * SIZE), a.origin)
	for i in _feet.size():
		var f := ragdoll.feet[i].get_global_transform_interpolated()
		_feet[i].global_transform = Transform3D(f.basis.orthonormalized() * Basis.from_scale(FOOT_SCALE * SIZE), f.origin)
	# Benommen: Pupillen kreisen
	for i in _pupils.size():
		var a := _time * 11.0 + i * PI
		_pupils[i].position = Vector3(cos(a) * 0.035, sin(a) * 0.04 - 0.01, PUPIL_Z) * Vector3(EYE, EYE, 1.0)
	for e in _eyes:
		e.scale = Vector3.ONE
	if _label:
		_label.global_position = torso.origin + Vector3.UP * 1.0 * SIZE


func _process(delta: float) -> void:
	if target == null or not is_instance_valid(target) or delta <= 0.0:
		return
	_time += delta
	if ragdoll and is_instance_valid(ragdoll) and ragdoll.torso:
		_process_ragdoll(delta)
		return
	var xf := target.get_global_transform_interpolated()
	var pos := xf.origin
	if _first:
		_prev_pos = pos
		_first = false
	var vel := (pos - _prev_pos) / delta
	if vel.length() > 40.0:
		vel = Vector3.ZERO   # Teleport, nicht wackeln
	var acc := ((vel - _prev_vel) / delta).limit_length(120.0)
	_prev_pos = pos
	var inv := xf.basis.orthonormalized().inverse()
	var local_acc := inv * acc
	var local_vel := inv * vel

	# Körper bleibt hinter Beschleunigungen zurück (Pudding-Effekt)
	var lean_gain := 0.35 if seated else 0.9
	var lean := _lean.step(delta, Vector3(-local_acc.z, 0.0, local_acc.x) * lean_gain).clamp(-Vector3.ONE * 0.35, Vector3.ONE * 0.35)
	# Landung quetscht, Absprung streckt (aus der Bewegung erkannt, klappt auch bei Mitspielern)
	if seated:
		pass
	elif _prev_vel.y < -2.5 and vel.y > _prev_vel.y + 2.5:
		_squash.kick(Vector3(0.0, clampf(_prev_vel.y * 0.6, -7.0, 0.0), 0.0))
	elif vel.y - _prev_vel.y > 4.0 and vel.y > 3.0:
		_squash.kick(Vector3(0.0, 3.2, 0.0))
	var sq := _squash.step(delta)
	_prev_vel = vel
	var flat := Vector2(vel.x, vel.z).length()
	var amount := 0.0 if seated else clampf(flat / BlobMotor.WALK_SPEED, 0.0, 1.5)
	var grounded := seated or absf(vel.y) < 1.5
	if grounded and not seated:
		_phase += delta * (5.0 + flat * 2.2)
	var waddle := sin(_phase) * 0.11 * amount
	var hop := absf(sin(_phase)) * 0.07 * amount if grounded else 0.0
	var breathe := sin(_time * 2.3) * 0.018
	var shake := sin(_time * 47.0) * 0.012 * carry_strain

	var s := clampf(1.0 + sq.y + breathe, 0.6, 1.45)
	var side := 1.0 / sqrt(s)
	_pivot.scale = Vector3(side, s, side)
	_pivot.position = Vector3(shake, hop, 0)
	_pivot.rotation = Vector3(lean.x + (0.0 if seated else local_vel.z * 0.014) + carry_pose * 0.1, 0, lean.z + waddle)

	# Ärmchen schwingen gegengleich oder greifen nach vorn
	for i in _arms.size():
		var sgn := -1.0 if i == 0 else 1.0
		var swing := sin(_phase + PI * i) * 0.7 * amount
		var idle := sin(_time * 1.7 + i) * 0.06
		var reach := Vector3(1.35 + look_pitch * 0.4, 0.0, sgn * 0.25)
		var loose := Vector3(swing, 0.0, sgn * (0.25 + idle) - lean.z * 2.0)
		_arms[i].rotation = loose.lerp(reach, carry_pose)
		_arms[i].position = _arm_rest[i] + Vector3(0, carry_pose * 0.08, 0)
	# Füßchen trippeln
	for i in _feet.size():
		var p := _phase + PI * i
		var step := sin(p) * 0.16 * minf(amount, 1.0)
		var lift := maxf(cos(p), 0.0) * 0.07 * minf(amount, 1.0) if grounded else 0.04
		_feet[i].position = Vector3((-0.2 if i == 0 else 0.2), 0.06 + lift, -0.05 - step)
	# Blinzeln und Blick
	_blink -= delta
	var lid := 1.0
	if _blink < 0.0:
		lid = 0.12
		if _blink < -0.12:
			_blink = randf_range(1.8, 4.5)
	for e in _eyes:
		e.scale = Vector3(1.0, lid, 1.0)
		e.rotation.x = clampf(look_pitch, -0.6, 0.6) * 0.35
	global_transform = Transform3D(xf.basis.orthonormalized().scaled_local(Vector3.ONE * (SEAT_SIZE if seated else SIZE)), pos)
