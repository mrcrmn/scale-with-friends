class_name BlobSwim
extends RefCounted
## Schwimmen: Wird das Wasser tiefer als bis zur Brust, treibt der Blob wie ein Gummiball mit dem Kopf über
## Wasser, paddelt und klettert an Stegen, Booten und Leitern wieder heraus. Bewegung rechnet nur der eigene
## Rechner; Haltung, Ringe und Platschen macht jeder für alle Blobs selbst aus ihrer Lage.

const DEEP := 0.95               ## m Wasser über den Füßen, ab hier schwimmt man …
const SHALLOW := 0.82            ## … und bis hier wieder zurück
const FLOAT := 1.07              ## so tief hängen die Füße (Augen 0,33 m über Wasser)
const PACE := 2.0                ## m/s
const FAST := 3.1
const PULL := 2.6                ## 1/s: so träge folgt er der Eingabe
const REACH := 1.05              ## m: so nah muss die Kante sein
const LIFT := 1.45               ## m über Wasser: höher kommt man ohne Leiter nicht
const LADDER := 1.5              ## m Abstand zur Leiter
const CLIMB := 0.55              ## s
const WADE := 0.45               ## Tempo, wenn das Wasser bis zum Bauch steht

static var ladders: Array[Array] = []      ## [Fuß im Wasser, Platz oben]

var blob: Blob
var swims := false
var wet := 0.0                   ## m Wasser über den Füßen, negativ = darüber
var share := 0.0                 ## 0 läuft … 1 schwimmt (Haltung)
var phase := 0.0

var _climb := -1.0
var _from := Vector3.ZERO
var _to := Vector3.ZERO
var _over: Boat                  ## in dieses Boot wird geklettert
var _drip := 0.0
var _valley: ValleyLayout


func stop() -> void:
	swims = false
	_climb = -1.0


func climbing() -> bool:
	return _climb >= 0.0


## Wasser über den Füßen an dieser Stelle; −9, wo keins ist.
func depth_at(p: Vector3) -> float:
	if _valley == null:
		var w := blob._world()
		_valley = w.get("valley") if w else null
	if _valley == null or p.y > 30.0 or _valley.water_weight(p.x, p.z) <= 0.0:
		return -9.0
	var level := _valley.water_level(p.x, p.z)
	if p.y > level + 2.0 or _valley.height(p.x, p.z) > level:
		return -9.0
	return level + (Waves.height(p.x, p.z) if is_equal_approx(level, ValleyLayout.WATER_LEVEL) else 0.0) - p.y


## Für alle Blobs, jeden Schritt: Lage im Wasser, Platschen beim Hineinfallen.
func feel(dt: float) -> void:
	if blob.vehicle or blob.aboard.active():
		wet = -9.0
		share = 0.0
		swims = false
		return
	var before := wet
	wet = depth_at(blob.global_position)
	if before < 0.05 and wet >= 0.05 and before > -3.0 and blob.velocity.y < -2.0 or before < 0.3 and wet > 0.6:
		Sfx.play("splash", blob.global_position, clampf(-blob.velocity.y * 1.6 - 14.0, -16.0, 0.0))
		SwimRings.at(blob, blob.global_position, 1.0)
	if not blob.local:
		swims = wet > DEEP * 0.93 and not blob.is_ragdoll()
	share = move_toward(share, 1.0 if swims else 0.0, dt * 4.0)
	var flat := Vector2(blob.velocity.x, blob.velocity.z).length()
	phase = fmod(phase + dt * (2.2 + flat * 2.4), TAU)
	if wet > 0.25 and flat > 0.6 or swims:
		_drip -= dt * (0.6 + flat * 0.5)
		if _drip <= 0.0:
			_drip = 1.0
			SwimRings.at(blob, blob.global_position, 0.45 if not swims else 0.7)
			if flat > 0.6:
				Sfx.play("slosh", blob.global_position, -19.0, 1.5)


## Bewegung des eigenen Blobs. true: Das Laufen fällt in diesem Schritt aus.
func step(dt: float, wish: Vector3, sprint: bool, jump: bool) -> bool:
	if _climb >= 0.0:
		_climb_step(dt)
		return true
	if wet > DEEP and not swims:
		swims = true
		if blob.carried and blob.carried.data.weight_kg > 4.0:
			blob.let_go()                        # Schwimmend trägt man nichts; es treibt daneben
	elif wet < SHALLOW:
		swims = false
	if not swims:
		if wet > 0.35:
			var slow := lerpf(1.0, WADE, clampf(wet / DEEP, 0.0, 1.0))
			blob.motor.speed_factor *= slow
		return false
	var pace := (FAST if sprint else PACE) * blob.gas.speed()
	var flow := Boat.stream.at(blob.global_position.x, blob.global_position.z) if Boat.stream else Vector2.ZERO
	var goal := wish * pace + Vector3(flow.x, 0, flow.y)
	var v := blob.velocity
	var flat := Vector3(v.x, 0, v.z).lerp(goal, 1.0 - exp(-PULL * dt))
	# Auftrieb wie eine weiche Feder; wer hineinspringt, taucht kurz unter
	var up := (wet - FLOAT) * 26.0 - v.y * 5.2
	v = Vector3(flat.x, v.y + clampf(up, -9.0, 16.0) * dt, flat.z)
	blob.velocity = v
	blob.motor.velocity = v
	blob.rotation.y = blob.look_yaw
	blob.move_and_slide()
	blob._was_on_floor = true
	blob._fall_speed = 0.0
	var way := way_out(wish)
	blob._update_carry(dt, false)
	blob._update_focus()
	if not way.is_empty():
		if blob.prompt == "":
			blob.prompt = blob.tr("Space: Climb out")
		if jump:
			_start(way)
	return true


## Kante, an der man sich gerade hochziehen kann: {at, boat} oder leer.
func way_out(wish: Vector3) -> Dictionary:
	var p := blob.global_position
	for l: Array in ladders:
		var foot: Vector3 = l[0]
		if Vector2(foot.x - p.x, foot.z - p.z).length() < LADDER:
			return {"at": l[1]}
	var level := p.y + wet
	var dir := wish if wish.length() > 0.3 else Basis(Vector3.UP, blob.look_yaw) * Vector3.FORWARD
	dir = Vector3(dir.x, 0, dir.z).normalized()
	var space := blob.get_world_3d().direct_space_state
	for ahead: float in [Blob.RADIUS + 0.25, REACH]:
		var top := Vector3(p.x, level + LIFT + 0.9, p.z) + dir * ahead
		var q := PhysicsRayQueryParameters3D.create(top, Vector3(top.x, level + 0.05, top.z), 1 | 8)
		q.exclude = [blob.get_rid()]
		var hit := space.intersect_ray(q)
		if hit.is_empty() or hit.normal.y < 0.6 or hit.position.y > level + LIFT:
			continue
		if hit.collider is Boat:
			return {"at": hit.position, "boat": hit.collider}
		# Oben muss Platz zum Stehen sein
		var at: Vector3 = hit.position + dir * 0.3
		var room := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.2, at + Vector3.UP * (Blob.HEIGHT + 0.1), 1)
		if space.intersect_ray(room).is_empty():
			return {"at": hit.position + dir * 0.25}
	return {}


func _start(way: Dictionary) -> void:
	_over = way.get("boat")
	if _over:
		var w := blob._world()
		var s := _over.preferred_seat(blob)
		if w and s >= 0 and not _over.trouble.over:
			w.boats.request_seat(_over.index, s)     # gleich auf den nächsten freien Platz
			return
	_climb = 0.0
	_from = blob.global_position
	_to = way.at + Vector3.UP * 0.04
	Sfx.play("slosh", _from, -8.0, 1.2)


func _climb_step(dt: float) -> void:
	_climb += dt / CLIMB
	var t := clampf(_climb, 0.0, 1.0)
	var up := smoothstep(0.0, 0.7, t)
	var over := smoothstep(0.35, 1.0, t)
	blob.global_position = Vector3(lerpf(_from.x, _to.x, over), lerpf(_from.y, _to.y, up) + sin(t * PI) * 0.12, lerpf(_from.z, _to.z, over))
	blob.velocity = Vector3.ZERO
	blob.motor.velocity = Vector3.ZERO
	blob.prompt = ""
	if t >= 1.0:
		_climb = -1.0
		swims = false
		Sfx.play("boing", _to, -12.0, 1.1)


## Liegt man als Ragdoll im Wasser, trägt es Rumpf, Arme und Beine.
func float_ragdoll(dt: float) -> void:
	var r := blob.ragdoll_body
	if r == null or r.torso == null:
		return
	var parts: Array = [r.torso]
	parts.append_array(r.arms)
	parts.append_array(r.feet)
	for body: RigidBody3D in parts:
		var under := depth_at(body.global_position)
		if under < -0.3:
			continue
		var lift := clampf(under / 0.35 + 0.6, 0.0, 1.8)
		body.apply_central_force(Vector3.UP * body.mass * 9.81 * lift)
		var keep := exp(-dt * (3.2 if under > 0.0 else 0.5))
		body.linear_velocity *= keep
		body.angular_velocity *= keep
