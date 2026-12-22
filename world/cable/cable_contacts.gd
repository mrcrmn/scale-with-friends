class_name CableContacts
extends RefCounted
## Sucht im Physikraum, was das Kabel berührt, und meldet es dem Seil.
## Je Stück eine Kapsel, um `CableRope.REACH` aufgeblasen: Jolt liefert damit den
## nächsten Punkt auf jedem Hindernis, lange bevor das Kabel dort ankommt.

const WORLD := 1
const BLOBS := 2
## Gegenstände, Fahrzeuge und umgefallene Blobs
const LOOSE := 4 | 8 | 16
const MAX_PAIRS := 8
## So viele Körper je Stück werden einzeln angesehen
const MAX_BODIES := 4

## Körper, die das Kabel gerade berührt; `hit_body` im Seil zählt hierin
var bodies: Array[Object] = []
var exclude: Array[RID] = []
## Ist überhaupt etwas Loses in der Nähe? Sonst spart sich das Kabel die Suche.
var loose_near := true

## Womit das Kabel zusammenstößt
var mask := WORLD | LOOSE

## Je Punkt der Körper, der auf ihm steht, sonst null
var pinched: Array[RigidBody3D] = []
## Blobs berühren das Kabel erst über dem Knöchel: Über ein liegendes steigen sie hinweg
const ANKLE := 0.25

var _floor := PackedByteArray()
var _flat: Array[Array] = []
var _press: Array[Dictionary] = []
var _q_point := PhysicsPointQueryParameters3D.new()
var _cap := CapsuleShape3D.new()
var _box := BoxShape3D.new()
var _q := PhysicsShapeQueryParameters3D.new()
var _q_box := PhysicsShapeQueryParameters3D.new()


func _init() -> void:
	_cap.radius = CableRope.RADIUS + CableRope.REACH
	_q.shape = _cap
	_q_box.shape = _box
	_q_box.collision_mask = LOOSE
	_q_point.collision_mask = LOOSE


## Alles Lose in der umschließenden Kiste des Kabels
func near(space: PhysicsDirectSpaceState3D, box: AABB, grow := 0.25) -> Array[Dictionary]:
	box = box.grow(grow)
	_box.size = box.size
	_q_box.transform = Transform3D(Basis.IDENTITY, box.get_center())
	_q_box.exclude = exclude
	return space.intersect_shape(_q_box, 24)


func collect(space: PhysicsDirectSpaceState3D, rope: CableRope) -> void:
	var n := rope.pos.size()
	_floor.resize(n)
	_floor.fill(0)
	for k in rope.hit_seg.size():
		if rope.hit_n[k].y > 0.7:
			_floor[rope.hit_seg[k]] = 1
			_floor[rope.hit_seg[k] + 1] = 1
	rope.clear_hits()
	bodies.clear()
	_cap.height = rope.seg + _cap.radius * 2.0
	_q.collision_mask = mask
	_q_box.collision_mask = mask & ~WORLD
	loose_near = mask & ~WORLD != 0 and not near(space, rope.bounds()).is_empty()
	_pinch(space, rope)
	for i in rope.pos.size() - 1:
		_piece(space, rope, i)


## Was auf dem Kabel steht, klemmt es ein: ein Punkt am Boden, der im Körper steckt.
## Er sitzt dann fest, bis der Zug größer ist als die Reibung unter dem Gewicht.
func _pinch(space: PhysicsDirectSpaceState3D, rope: CableRope) -> void:
	var n := rope.pos.size()
	pinched.resize(n)
	pinched.fill(null)
	if not loose_near:
		return
	var count := {}
	_q_point.exclude = exclude
	for i in range(1, n - (1 if rope.held or rope.pinned else 0)):
		if _floor[i] == 0:
			continue
		_q_point.position = rope.pos[i]
		for hit in space.intersect_point(_q_point, 2):
			var body := hit.collider as RigidBody3D
			if body and not body is VehicleBody3D:
				pinched[i] = body
				count[body] = int(count.get(body, 0)) + 1
				break
	for i in n:
		var body := pinched[i]
		if body == null:
			continue
		var hold: float = CableRope.GRIP * body.mass * CableRope.GRAVITY / float(count[body])
		var v := _speed_at(body, rope.pos[i])
		# Der Punkt liegt schon am Boden: mit der sinkenden Kiste käme er darunter
		v.y = maxf(0.0, v.y)
		rope.pinch(i, hold, v)


static func _speed_at(body: RigidBody3D, at: Vector3) -> Vector3:
	if body.freeze:
		return Vector3.ZERO
	return body.linear_velocity + body.angular_velocity.cross(at - body.global_position)


## Ein Stück: Flächen meldet `collide_shape` genau und mit zwei Punkten (so liegt das
## Stück ruhig), an Ecken liegen seine Punkte aber daneben. Dort zählt der nächste
## Punkt aus `get_rest_info`, Körper für Körper.
func _piece(space: PhysicsDirectSpaceState3D, rope: CableRope, i: int) -> void:
	var a := rope.pos[i]
	var d := rope.pos[i + 1] - a
	var l := d.length()
	if l < 1e-5:
		return
	d /= l
	_q.transform = Transform3D(_along(d), a + d * (l * 0.5))
	var skip := exclude
	if loose_near and (pinched[i] or pinched[i + 1]):
		skip = exclude.duplicate()
		for body: RigidBody3D in [pinched[i], pinched[i + 1]]:
			if body:
				skip.append(body.get_rid())
	_q.exclude = skip
	var pairs := space.collide_shape(_q, MAX_PAIRS)
	if pairs.is_empty():
		return
	_flat.clear()
	var corner := false
	var k := 0
	while k < pairs.size():
		var out := pairs[k + 1] - pairs[k]
		var deep := out.length()
		if deep < 1e-4:
			k += 2
			continue
		out /= deep
		if k + 3 < pairs.size():
			var other := pairs[k + 3] - pairs[k + 2]
			if other.normalized().dot(out) > 0.9999 and absf(out.dot(pairs[k + 3] - pairs[k + 1])) < 3e-4:
				_flat.append([out, pairs[k + 1], pairs[k + 3], -1, Vector3.ZERO])
				k += 4
				continue
		corner = true
		k += 2
	if corner or loose_near:
		_press.clear()
		for r in MAX_BODIES:
			var info := space.get_rest_info(_q)
			if info.is_empty():
				break
			_one(rope, i, a, d, l, info)
			if r < MAX_BODIES - 1:
				skip = skip.duplicate()
				skip.append(info.rid)
				_q.exclude = skip
		_press_down(rope, i, a, d, l)
	var last := i == rope.pos.size() - 2
	var ground := _on_ground(rope, i)
	for f in _flat:
		var n: Vector3 = f[0]
		if n.y < -0.2 and n.dot(a - f[1]) < 0.0:
			# In einer Platte gelandet: nicht nach unten durch sie hindurch drücken
			continue
		if ground and n.y < -0.7:
			continue
		for at: Vector3 in [f[1], f[2]]:
			var t := clampf((at - a).dot(d) / l, 0.0, 1.0)
			# Den gemeinsamen Punkt meldet das nächste Stück
			if t < 0.98 or last:
				rope.touch(i, t, at, n, f[4], f[3])
	if ground:
		_sideways(rope, i)


## Liegt Stück i auf etwas? Flächen aus `_flat`, Ecken stehen schon im Seil.
func _on_ground(rope: CableRope, i: int) -> bool:
	for f in _flat:
		if (f[0] as Vector3).y > 0.7:
			return true
	for k in range(rope.hit_seg.size() - 1, -1, -1):
		if rope.hit_seg[k] != i:
			break
		if rope.hit_n[k].y > 0.7:
			return true
	return false


## Kanten, die schräg von oben kommen, schieben ein liegendes Stück nur zur Seite.
## Nach unten gäbe der Boden nicht nach, und beide zerrten am Kabel.
func _sideways(rope: CableRope, i: int) -> void:
	for k in range(rope.hit_seg.size() - 1, -1, -1):
		if rope.hit_seg[k] != i:
			return
		var n := rope.hit_n[k]
		if n.y >= -0.05:
			continue
		var at := n * (rope.hit_d[k] - CableRope.RADIUS)
		var c := rope.hit_point(k)
		# Punkt der Ebene auf Höhe des Kabels: dort muss die senkrechte Ebene hindurch
		at = c - n * (n.dot(c) - n.dot(at))
		var flat := Vector3(n.x, 0.0, n.z).normalized()
		rope.hit_n[k] = flat
		rope.hit_d[k] = flat.dot(at) + CableRope.RADIUS


func _one(rope: CableRope, i: int, a: Vector3, d: Vector3, l: float, info: Dictionary) -> void:
	var n: Vector3 = info.normal
	var at: Vector3 = info.point
	var idx := -1
	var v: Vector3 = info.linear_velocity
	if loose_near:
		var body := instance_from_id(info.collider_id)
		if body is CharacterBody3D and at.y < (body as Node3D).global_position.y + ANKLE:
			return
		if body is RigidBody3D and n.y < -0.7 and not info.has("late"):
			info["late"] = true
			_press.append(info)
			return
		if body is RigidBody3D or body is CharacterBody3D:
			idx = bodies.find(body)
			if idx < 0:
				idx = bodies.size()
				bodies.append(body)
	for f in _flat:
		if n.dot(f[0]) > 0.999 and absf(n.dot(at - f[1])) < 2e-3:
			f[3] = idx
			f[4] = v
			return
	rope.touch(i, clampf((at - a).dot(d) / l, 0.0, 1.0), at, n, v, idx)


## Was von oben kommt, drückt das Kabel nur, solange darunter Luft ist. Am Boden gäbe
## es kein Entrinnen; dort senkt sich der Körper darüber und klemmt es ein (`_pinch`).
func _press_down(rope: CableRope, i: int, a: Vector3, d: Vector3, l: float) -> void:
	if _press.is_empty():
		return
	if _on_ground(rope, i):
		return
	for info in _press:
		_one(rope, i, a, d, l, info)


## Kapselachse Y entlang d
static func _along(d: Vector3) -> Basis:
	var x := d.cross(Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT).normalized()
	return Basis(x, d, x.cross(d))
