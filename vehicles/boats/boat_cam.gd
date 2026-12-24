class_name BoatCam
extends RefCounted
## Kameras im Boot, aufgebaut wie beim Van (VanCam). An Bord: Der Kopf gibt Beschleunigung und Wellen nach und
## hält den Horizont zum großen Teil waagerecht, sonst wird man seekrank. Außen: läuft weich hinterher, hebt
## und senkt sich nicht mit jeder Welle und zeigt in der Kurve die Flanke.

const HEAD_LIMIT := Vector3(0.08, 0.09, 0.11)
const LEVEL := 0.72                ## so viel Rollen und Stampfen gleicht der Kopf aus
const SWAY := 0.055                ## m Kopfweg je g
const JUMP := 9.0
const RECENTER := 2.4
const FOV := 9.0                   ## Grad mehr bei voller Fahrt

var _head := Jiggle.new(110.0, 13.0)
var _boat: Boat
var _yaw := INF
var _high := 0.0
var _dist := 6.0
var _pull := 0.0
var _look := 0.0
var _last := Vector3.INF
var _up := Vector3.UP


func attach(b: Boat) -> void:
	detach()
	_boat = b
	b.feel.bumped.connect(_on_bump)
	b.feel.landed.connect(_on_land)
	snap()


func detach() -> void:
	if _boat and is_instance_valid(_boat):
		_boat.feel.bumped.disconnect(_on_bump)
		_boat.feel.landed.disconnect(_on_land)
	_boat = null


func snap() -> void:
	_yaw = INF
	_last = Vector3.INF


func _on_bump(strength: float) -> void:
	_head.kick(Vector3(0, -0.5 * strength, 0))


func _on_land(strength: float) -> void:
	_head.kick(Vector3(0, -1.1 * strength, -0.25 * strength))


func _step_head(dt: float) -> Vector3:
	var k := SWAY / 9.81 * _head.stiffness
	var a := _boat.feel.acc
	_head.step(dt, Vector3(-a.x * 0.9, -clampf(a.y, -14.0, 14.0) * 0.45, -a.z) * k)
	_head.value = _head.value.clamp(-HEAD_LIMIT, HEAD_LIMIT)
	return _head.value


## Kamera auf dem Platz. sx: Sitz (geglättet), yaw/pitch: Blick des Spielers relativ zum Sitz.
func aboard(dt: float, sx: Transform3D, eye: float, yaw: float, pitch: float, steers: bool) -> Transform3D:
	var m := VanCam.motion()
	var head := _step_head(dt) * m
	var basis := sx.basis.orthonormalized()
	var up := basis.y
	if up.y > 0.5:
		var want := up.lerp(Vector3.UP, lerpf(1.0, LEVEL, m)).normalized()
		_up = _up.slerp(want, 1.0 - exp(-14.0 * dt)).normalized() if _up.dot(want) > 0.2 else want
		basis = Basis(Quaternion(up, _up)) * basis
	var ahead := (1.0 - smoothstep(0.35, 0.9, absf(yaw))) * smoothstep(2.0, 7.0, _boat.speed) if steers else 0.0
	_look = lerpf(_look, clampf(-_boat.drive.steer, -1.0, 1.0) * ahead, 1.0 - exp(-3.0 * dt))
	var turn := Basis(Vector3.UP, yaw - _look * 0.16 * m)
	var nod := Basis(Vector3.RIGHT, pitch + head.z * 0.3 + head.y * 0.4)
	var tilt := Basis(Vector3.BACK, head.x * -0.22)
	return Transform3D(basis * turn * nod * tilt, sx.origin + basis * (Vector3(0, eye, 0.06) + head))


## Außenkamera hinter dem Boot, vom Wasser aus gesehen.
func outside(dt: float, hull: Transform3D, yaw: float, pitch: float) -> Transform3D:
	var t := _boat.tune
	var m := VanCam.motion()
	_step_head(dt)
	var forward := -hull.basis.z
	var boat_yaw := atan2(-forward.x, -forward.z)
	var focus := hull.origin + Vector3.UP * t.cam_height
	if _yaw == INF or focus.distance_to(_last) > JUMP:
		_yaw = boat_yaw
		_high = focus.y
		_dist = t.cam_distance
	_last = focus
	_yaw = lerp_angle(_yaw, boat_yaw - clampf(_boat.feel.slide, -0.8, 0.8) * 0.55 * m, 1.0 - exp(-lerpf(30.0, 3.4, m) * dt))
	_high = clampf(lerpf(_high, focus.y, 1.0 - exp(-lerpf(30.0, 2.6, m) * dt)), focus.y - 0.7, focus.y + 0.7)
	focus.y = _high
	_pull = lerpf(_pull, clampf(-_boat.feel.acc.z * 0.13, -0.6, 0.9) * m, 1.0 - exp(-2.5 * dt))
	var orbit := Basis(Vector3.UP, _yaw + yaw) * Basis(Vector3.RIGHT, clampf(pitch + t.cam_pitch, -1.2, 0.2))
	var back := orbit.z
	var reach := t.cam_distance + _pull
	var q := PhysicsRayQueryParameters3D.create(focus, focus + back * reach, 1)
	q.exclude = [_boat.get_rid()]
	var hit := _boat.get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty():
		reach = maxf(focus.distance_to(hit.position) - 0.3, 1.0)
	_dist = reach if reach < _dist else lerpf(_dist, reach, 1.0 - exp(-4.0 * dt))
	var at := focus + back * _dist
	at.y = maxf(at.y, ValleyLayout.WATER_LEVEL + Waves.height(at.x, at.z) + 0.35)      # nie unter Wasser
	return Transform3D(orbit * Basis(Vector3.BACK, _boat.feel.turn * -0.03 * m), at)


func wide() -> float:
	return pow(clampf(absf(_boat.speed) / _boat.tune.top(), 0.0, 1.1), 1.4) * FOV * lerpf(0.35, 1.0, VanCam.motion())
