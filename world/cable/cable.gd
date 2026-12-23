class_name Cable
extends Node3D
## Ein Kabel in der Welt: rechnet das Seil, zeichnet es und schläft, wenn es liegt.
## Beide Enden sind Punkte: Der Anfang ist fest, das andere Ende liegt lose, wird
## gehalten (`hold`) oder steckt (`pin`). Wer daran hängt, weiß das Kabel nicht;
## darum taugt es für Racks ebenso wie für andere Geräte.
##
## `simulated` = dieser Rechner rechnet. Sonst gleitet es den Punkten nach, die ein
## anderer schickt (`follow`).

## Abstand der Punkte (m)
const SPACING := 0.115
## So lange muss es ruhen, und so wenig darf es sich dabei bewegen, bis es schläft
const REST_TIME := 0.5
const REST_WAY := 0.005
## So oft sieht ein schlafendes Kabel nach, ob sich um es herum etwas bewegt
const WATCH_TIME := 0.12
## Stärkster Stoß auf einen Gegenstand (N)
const MAX_PUSH := 220.0
## So schnell nähert sich ein fremdes Kabel den empfangenen Punkten (1/s)
const GLIDE := 16.0
## So schnell löst sich das Bild des Endes von der Hand (1/s)
const LET_GO := 14.0
## So lange gleitet das Ende aus der Hand in die Dose (s)
const SLIDE_TIME := 0.35
## und so schnell den Rest, falls das Kabel dabei spannt (m/s)
const SLIDE_IN := 1.5
## So dick wird es gezeichnet, und so viel höher als gerechnet: Der sichtbare Boden der
## Gebäude liegt einen Zentimeter über dem festen (siehe garage.gd)
const THICK := 0.013
const LIFT := 0.014
const SIDES := 6
const RINGS := 2

var rope := CableRope.new()
var contacts := CableContacts.new()
var simulated := true:
	set(on):
		if on and not simulated:
			_take_over()
		simulated = on
		wake()
var resting := false
## Wohin Stöße gehen: func(body: RigidBody3D, impulse: Vector3, at: Vector3). Ohne wirken sie direkt.
var push: Callable
## Rechenzeit des letzten Schritts (µs), für die Messung
var cost := 0

var _view := MeshInstance3D.new()
var _mat := ShaderMaterial.new()
var _tex: ImageTexture
var _data := PackedFloat32Array()
var _shown := PackedVector3Array()
var _before := PackedVector3Array()
var _aim := PackedVector3Array()
var _still := 0.0
var _mark := PackedVector3Array()
var _watch := 0.0
var _around := {}
var _tug := Vector3.ZERO
var _attached := false
var _slide := 1.0
var _slide_from := Vector3.ZERO
var _slide_to := Vector3.ZERO

static var _shader: Shader


func _init(color := Palette.INK) -> void:
	if _shader == null:
		_shader = load("res://world/cable/cable.gdshader")
	_mat.shader = _shader
	_mat.set_shader_parameter("color", Palette.natural(color))
	_mat.set_shader_parameter("radius", THICK)
	_mat.set_shader_parameter("lift", LIFT)
	_view.material_override = _mat
	_view.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_view)


## Andere Farbe und Dicke als das Rack-Kabel, z. B. Starkstrom oder Schlauch
func paint(color: Color, thick: float) -> void:
	_mat.set_shader_parameter("color", Palette.natural(color))
	_mat.set_shader_parameter("radius", thick)
	_mat.set_shader_parameter("lift", LIFT + thick - THICK)


## Legt das Kabel aus (Weltkoordinaten). Punkt 0 bleibt fest. pieces: feste Anzahl Stücke statt SPACING
func lay(points: PackedVector3Array, length: float, asleep := false, pieces := 0) -> void:
	if pieces <= 0:
		pieces = maxi(4, roundi(length / SPACING))
	rope.setup(points, length, pieces)
	if is_inside_tree():
		global_position = rope.pos[0]
	else:
		position = rope.pos[0]
	_view.mesh = _tube(pieces + 1)
	_tex = null
	_shown = rope.pos.duplicate()
	_before = _shown
	_aim = _shown
	wake()
	if asleep:
		_sleep()
	_draw_points()


func hold(at: Vector3) -> void:
	_slide = 1.0
	rope.goal = at
	rope.held = true
	_set_pinned(false)
	wake()


## Hand bewegt sich, während sie das Ende hält
func aim(at: Vector3) -> void:
	rope.goal = at


## Steckt das Ende bei `at` ein. Von weiter weg führt es erst eine nachgiebige Hand dorthin:
## Starr bewegt risse es an allem, worum das Kabel läuft.
func pin(at: Vector3) -> void:
	_slide_from = rope.end()
	_slide_to = at
	_slide = 0.0
	rope.goal = _slide_from
	rope.held = true
	_set_pinned(false)
	if _slide_from.distance_to(at) < 0.02:
		_sit()
	wake()


func _sit() -> void:
	_slide = 1.0
	rope.goal = _slide_to
	rope.held = false
	_set_pinned(true)


## In der Dose sitzt das Ende genau, sonst liegt es angehoben wie der Rest
func _set_pinned(on: bool) -> void:
	rope.pinned = on
	_mat.set_shader_parameter("sunk_end", 1.0 if on else 0.0)


## Wie weit das Ende auf dem Weg in die Dose ist (1 = sitzt)
func arrival() -> float:
	return smoothstep(0.0, 1.0, _slide)


func _slide_in(delta: float) -> void:
	if _slide >= 1.0:
		return
	_slide = minf(0.999, _slide + delta / SLIDE_TIME)
	if _slide < 0.999:
		rope.goal = _slide_from.lerp(_slide_to, arrival())
		return
	# Das letzte Stück schiebt es sich hinein, auch wenn das Kabel spannt
	rope.held = false
	rope.pinned = true
	rope.goal = rope.end().move_toward(_slide_to, SLIDE_IN * delta)
	if rope.goal == _slide_to:
		_sit()


func let_loose() -> void:
	_slide = 1.0
	rope.held = false
	_set_pinned(false)
	wake()


func wake() -> void:
	if resting:
		resting = false
		_mat.set_shader_parameter("between", 1.0)
	_still = 0.0
	_mark = rope.pos.duplicate()
	set_process(true)


## Stoß auf das Kabel, z. B. wenn jemand darüber stolpert
func jerk(at: Vector3, v: Vector3, reach := 0.5) -> void:
	for i in rope.pos.size():
		var near := 1.0 - rope.pos[i].distance_to(at) / reach
		if near > 0.0:
			rope.vel[i] += v * near
	wake()


## Wo das Ende gerade zu sehen ist, und in welche Richtung das Kabel dort wegläuft
func tip() -> Vector3:
	return _bare_tip() + _tug


func _bare_tip() -> Vector3:
	var n := _shown.size() - 1
	return _before[n].lerp(_shown[n], _between()) + Vector3.UP * (0.0 if rope.pinned else LIFT)


## Zeichnet das Ende genau an der Hand (je Bild aufrufen). Gerechnet wird weiter mit dem
## Seil, das der Hand ein paar Millisekunden hinterherläuft.
func attach(at: Vector3) -> void:
	_attached = true
	_tug = (at - _bare_tip()).limit_length(1.0)
	_mat.set_shader_parameter("tug", _tug)


## Bewegt sich nur noch das Bild des Endes?
func settling() -> bool:
	return _tug != Vector3.ZERO


func detach() -> void:
	_attached = false
	set_process(true)


func tip_dir() -> Vector3:
	var n := _shown.size() - 1
	var d := _shown[n - 1] - _shown[n]
	return d.normalized() if d.length_squared() > 1e-8 else Vector3.BACK


func _between() -> float:
	return 1.0 if resting else clampf(Engine.get_physics_interpolation_fraction(), 0.0, 1.0)


## Punkte eines anderen Rechners
func follow(points: PackedVector3Array, at_once := false) -> void:
	if points.size() != rope.pos.size():
		return
	_aim = points
	if at_once:
		rope.pos = points.duplicate()
		_shown = rope.pos.duplicate()
		_before = _shown
		_draw_points()
	wake()


func _physics_process(delta: float) -> void:
	if rope.pos.is_empty():
		return
	_slide_in(delta)
	if not simulated:
		if not resting:
			_glide(delta)
		return
	if resting:
		_watch += delta
		if _watch >= WATCH_TIME:
			_watch = 0.0
			if _stirred():
				wake()
		return
	var t := Time.get_ticks_usec()
	contacts.collect(get_world_3d().direct_space_state, rope)
	rope.step(delta)
	_push_bodies()
	_before = _shown
	# Mittel zweier Schritte: Ein straffes Kabel vibriert sonst sichtbar
	var old := rope.before()
	var next := rope.pos.duplicate()
	for i in next.size():
		next[i] = (next[i] + old[i]) * 0.5
	_shown = next
	_draw_points()
	_settle(delta)
	cost = Time.get_ticks_usec() - t


func _process(delta: float) -> void:
	if not _attached and _tug != Vector3.ZERO:
		_tug = _tug * exp(-LET_GO * delta) if _tug.length() > 0.002 else Vector3.ZERO
		_mat.set_shader_parameter("tug", _tug)
	if resting and _tug == Vector3.ZERO:
		set_process(false)
	_mat.set_shader_parameter("between", _between())


func _glide(delta: float) -> void:
	var k := 1.0 - exp(-GLIDE * delta)
	var far := 0.0
	_before = _shown
	var next := _shown.duplicate()
	for i in next.size():
		var way := _aim[i] - next[i]
		far = maxf(far, way.length_squared())
		next[i] += way * k
	_shown = next
	rope.pos = next
	_draw_points()
	if far < 1e-7:
		_sleep()


func _take_over() -> void:
	if _aim.size() == rope.pos.size() and not _aim.is_empty():
		rope.pos = _shown.duplicate()
		rope.vel.fill(Vector3.ZERO)


## Kräfte des Kabels auf alles Lose, je Körper zusammengefasst und begrenzt
func _push_bodies() -> void:
	if contacts.bodies.is_empty() and not contacts.loose_near:
		return
	var sum := {}
	for k in rope.hit_seg.size():
		var b := rope.hit_body[k]
		if b >= 0 and contacts.bodies[b] is RigidBody3D:
			_add_push(sum, contacts.bodies[b], rope.push_on(k), rope.hit_point(k))
	for i in contacts.pinched.size():
		if contacts.pinched[i]:
			_add_push(sum, contacts.pinched[i], rope.pull_at(i).limit_length(rope.clamp_hold[i]), rope.pos[i])
	var dt := get_physics_process_delta_time()
	for body: RigidBody3D in sum:
		var s: Array = sum[body]
		var f: Vector3 = s[0]
		# Ein bloß angelehntes Kabel darf nichts wach halten
		if f.length() < 0.4 or s[2] <= 0.0:
			continue
		var at: Vector3 = s[1] / s[2]
		f = f.limit_length(MAX_PUSH) * dt
		if push.is_valid():
			push.call(body, f, at)
		elif not body.freeze:
			body.apply_impulse(f, at - body.global_position)


func _add_push(sum: Dictionary, body: RigidBody3D, f: Vector3, at: Vector3) -> void:
	var s: Array = sum.get(body, [Vector3.ZERO, Vector3.ZERO, 0.0])
	var w := f.length()
	s[0] += f
	s[1] += at * w
	s[2] += w
	sum[body] = s


func _settle(delta: float) -> void:
	if rope.held:
		_still = 0.0
		return
	_still += delta
	if _still < REST_TIME:
		return
	_still = 0.0
	var far := 0.0
	for i in rope.pos.size():
		far = maxf(far, rope.pos[i].distance_squared_to(_mark[i]))
	_mark = rope.pos.duplicate()
	if far < REST_WAY * REST_WAY:
		_sleep()


## Bewegt sich auch im Bild nichts mehr? (Raytracing baut das Netz dann nicht neu)
func lies_still() -> bool:
	return resting and _tug == Vector3.ZERO


func _sleep() -> void:
	resting = true
	_watch = randf() * WATCH_TIME
	rope.vel.fill(Vector3.ZERO)
	_before = _shown
	_mat.set_shader_parameter("between", 1.0)
	_around.clear()
	if simulated and is_inside_tree():
		_around = _surroundings()


## Hat sich etwas Loses am Kabel bewegt, ist dazugekommen oder verschwunden?
func _stirred() -> bool:
	var now := _surroundings()
	if now.size() != _around.size():
		return true
	for id: int in now:
		if not _around.has(id) or not (now[id] as Transform3D).is_equal_approx(_around[id]):
			var was: Transform3D = _around.get(id, Transform3D())
			var is_: Transform3D = now[id]
			if was.origin.distance_to(is_.origin) > 0.004 or was.basis.y.distance_to(is_.basis.y) > 0.01 \
					or was.basis.x.distance_to(is_.basis.x) > 0.01:
				return true
	return false


func _surroundings() -> Dictionary:
	var out := {}
	var box := rope.bounds()
	var hangs := box.size.y > CableContacts.ANKLE   # über ein liegendes Kabel steigt man hinweg
	for hit in contacts.near(get_world_3d().direct_space_state, box, 0.12):
		var body := hit.collider as Node3D
		if body is RigidBody3D or (hangs and body is CharacterBody3D):
			out[body.get_instance_id()] = body.global_transform
	return out


func _draw_points() -> void:
	var n := _shown.size()
	if n == 0:
		return
	_data.resize(n * 8)
	var o := global_position if is_inside_tree() else position
	var box := AABB(_shown[0] - o, Vector3.ZERO)
	for i in n:
		var a := _before[i] - o
		var b := _shown[i] - o
		var k := i * 4
		_data[k] = a.x
		_data[k + 1] = a.y
		_data[k + 2] = a.z
		k += n * 4
		_data[k] = b.x
		_data[k + 1] = b.y
		_data[k + 2] = b.z
		box = box.expand(b)
	var img := Image.create_from_data(n, 2, false, Image.FORMAT_RGBAF, _data.to_byte_array())
	if _tex == null:
		_tex = ImageTexture.create_from_image(img)
		_mat.set_shader_parameter("points", _tex)
		_mat.set_shader_parameter("count", n)
	else:
		_tex.update(img)
	_view.custom_aabb = box.grow(0.6)


## Rohr, dessen Ecken nur sagen, wo am Kabel (UV) und wo im Querschnitt (Normale) sie liegen. Ohne den
## Shader ist es ein Ring am Anfang des Kabels: Wer die Ecken roh liest, etwa eine Raytracing-Szene
## oder eine Prüfung, soll keine 59 m lange Röhre quer durch die Nachbarschaft finden.
static func _tube(n: int) -> ArrayMesh:
	var rings := (n - 1) * RINGS + 1
	var v := PackedVector3Array()
	var out := PackedVector3Array()
	var along := PackedVector2Array()
	var idx := PackedInt32Array()
	for r in rings:
		for s in SIDES:
			var w := TAU * s / SIDES
			var side := Vector3(0.0, cos(w), sin(w))
			v.append(side * THICK)
			out.append(side)
			along.append(Vector2(float(r) / RINGS, 0.0))
	for r in rings - 1:
		for s in SIDES:
			var a := r * SIDES + s
			var b := r * SIDES + (s + 1) % SIDES
			idx.append_array([a, a + SIDES, b, b, a + SIDES, b + SIDES])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_NORMAL] = out
	arrays[Mesh.ARRAY_TEX_UV] = along
	arrays[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return m
