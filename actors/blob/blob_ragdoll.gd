class_name BlobRagdoll
extends Node3D
## Physischer Körper eines umgefallenen Blobs: runder Rumpf, Ärmchen und Füßchen an Kegelgelenken.
## Beim eigenen Blob echt simuliert. Beim Mitspieler (puppet) folgt der Rumpf kinematisch dem Netz,
## die Glieder schlackern trotzdem lokal mit.

const LAYER := 16
const TORSO_MASK := 1 | 2 | 4 | 8 | 16
const LIMB_MASK := 1 | 4 | 8
const TORSO_R := 0.45 * BlobVisual.SIZE
const TORSO_MASS := 45.0
const FOLLOW := 16.0

var torso: RigidBody3D
var arms: Array[RigidBody3D] = []
var feet: Array[RigidBody3D] = []
var puppet := false

var _target := Transform3D()
var _has_target := false


func _init(is_puppet := false) -> void:
	puppet = is_puppet
	top_level = true
	name = "Ragdoll"


## Rumpf-Transform: Ursprung in der Mitte der Bauchkugel.
func build(xf: Transform3D, vel: Vector3, spin: Vector3) -> void:
	global_transform = Transform3D.IDENTITY
	var S := BlobVisual.SIZE
	var mat := PhysicsMaterial.new()
	mat.friction = 0.85
	mat.bounce = 0.35
	torso = _body("Rumpf", TORSO_MASS, mat, TORSO_MASK)
	var shape := SphereShape3D.new()
	shape.radius = TORSO_R
	_shape(torso, shape, Vector3.ZERO)
	torso.global_transform = xf
	torso.linear_damp = 0.15
	torso.angular_damp = 1.2
	torso.continuous_cd = true
	if puppet:
		torso.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
		torso.freeze = true
		_target = xf
		_has_target = true
	else:
		torso.linear_velocity = vel
		torso.angular_velocity = spin
	# Ärmchen hängen an den Schultern, Drehpunkt = Schulter (wie im Aussehen)
	for side: float in [-1.0, 1.0]:
		var shoulder := Vector3(side * (BlobVisual.BODY_R * BlobVisual.SHAPE.x - 0.04), 0.02, 0.0) * S
		var arm := _body("Arm", 2.0, mat, LIMB_MASK)
		var cap := CapsuleShape3D.new()
		cap.radius = 0.085 * S
		cap.height = 0.34 * S
		_shape(arm, cap, Vector3(side * 0.04, -0.13, 0.0) * S)
		arm.global_transform = xf * Transform3D(Basis(), shoulder)
		arm.linear_velocity = vel
		_joint(arm, xf * shoulder, xf.basis * Vector3(side * 0.3, -1.0, 0.0), deg_to_rad(85.0), deg_to_rad(45.0))
		arms.append(arm)
	# Füßchen unten am Bauch
	for side: float in [-1.0, 1.0]:
		var foot_pos := Vector3(side * 0.2, 0.06 - BlobVisual.BODY_Y, -0.05) * S
		var foot := _body("Fuss", 1.5, mat, LIMB_MASK)
		var ball := SphereShape3D.new()
		ball.radius = 0.11 * S
		_shape(foot, ball, Vector3.ZERO)
		foot.global_transform = xf * Transform3D(Basis(), foot_pos)
		foot.linear_velocity = vel
		var hip := foot_pos + Vector3(0, 0.16, 0) * S
		_joint(foot, xf * hip, xf.basis * Vector3(0.0, -1.0, 0.0), deg_to_rad(55.0), deg_to_rad(25.0))
		feet.append(foot)


func _body(n: String, mass: float, mat: PhysicsMaterial, mask: int) -> RigidBody3D:
	var b := RigidBody3D.new()
	b.name = n
	b.mass = mass
	b.physics_material_override = mat
	b.collision_layer = LAYER
	b.collision_mask = mask
	b.can_sleep = false
	add_child(b)
	return b


func _shape(b: RigidBody3D, s: Shape3D, offset: Vector3) -> void:
	var c := CollisionShape3D.new()
	c.shape = s
	c.position = offset
	b.add_child(c)


## Kegelgelenk zwischen Rumpf und Glied; die Drehachse (X) zeigt in Richtung des Glieds.
func _joint(limb: RigidBody3D, at: Vector3, dir: Vector3, swing: float, twist: float) -> void:
	var j := ConeTwistJoint3D.new()
	add_child(j)
	j.global_transform = Transform3D(Basis(Quaternion(Vector3.RIGHT, dir.normalized())), at)
	j.set_param(ConeTwistJoint3D.PARAM_SWING_SPAN, swing)
	j.set_param(ConeTwistJoint3D.PARAM_TWIST_SPAN, twist)
	j.node_a = j.get_path_to(torso)
	j.node_b = j.get_path_to(limb)


## Puppet: Zieltransform aus dem Netz.
func set_target(xf: Transform3D) -> void:
	_target = xf
	_has_target = true


func torso_transform() -> Transform3D:
	return torso.global_transform


func speed() -> float:
	return torso.linear_velocity.length()


func _physics_process(delta: float) -> void:
	if not puppet or not _has_target or torso == null:
		return
	var xf := torso.global_transform
	var t := 1.0 - exp(-delta * FOLLOW)
	var pos := xf.origin.lerp(_target.origin, t)
	if xf.origin.distance_to(_target.origin) > 4.0:
		pos = _target.origin
	var rot := xf.basis.get_rotation_quaternion().slerp(_target.basis.get_rotation_quaternion(), t)
	torso.global_transform = Transform3D(Basis(rot), pos)


## Aufrichten: Drehmoment Richtung aufrecht mit Blick nach yaw, dazu etwas Auftrieb.
func upright(amount: float, yaw: float, delta: float) -> void:
	if puppet:
		return
	var want := Basis(Vector3.UP, yaw)
	var err := (want * torso.global_basis.orthonormalized().inverse()).get_rotation_quaternion()
	var angle := err.get_angle()
	if angle > PI:
		angle -= TAU
	var axis := err.get_axis() if absf(angle) > 0.001 else Vector3.ZERO
	var inertia := 0.4 * TORSO_MASS * TORSO_R * TORSO_R
	var k := inertia * 120.0 * amount
	torso.apply_torque(axis * angle * k - torso.angular_velocity * 2.0 * sqrt(k * inertia))
	torso.apply_central_force(Vector3.UP * TORSO_MASS * 9.8 * 0.6 * amount)
	torso.linear_velocity = torso.linear_velocity.move_toward(Vector3(0, torso.linear_velocity.y, 0), delta * 6.0)
