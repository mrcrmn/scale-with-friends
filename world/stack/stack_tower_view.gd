class_name StackTowerView
extends Node3D
## Der Turm zum Anschauen: Lagen auf dem Teller, wie sie gerade schwanken, der Greifer mit der nächsten
## Lage, die fallende Lage und der Einsturz. Gerechnet wird in StackMatch; was hier fällt und rollt, ist
## auf jedem Rechner nur Bild. Ursprung ist die Oberseite des Tellers.

signal landed(result: Dictionary)

const FILE := "stack.glb"
const ROPE := 1.5                              ## Drehpunkt bis Greifer
const LIFT := 0.62                             ## so hoch hängt die Lage über dem Turm (senkrecht)
const HUNG := 0.052                            ## Unterseite der Lage unter dem Ende des Seils
const KEEP_S := 9.0                            ## so lange liegen Trümmer herum

var place: GamePlace
var crane: Node3D
var _claw: Node3D
var _fingers: Array[Node3D] = []
var _layers: Array[Node3D] = []
var _squash: Array[Jiggle] = []
var _hung: Node3D                              ## nächste Lage im Greifer
var _hung_id := &""
var _ring: MeshInstance3D
var _lift := 0.0                               ## Höhe des Krans, folgt dem Turm
var _swing := Vector2.ZERO                     ## wo der Greifer gerade gezeigt wird
var _open := 0.0
var _fall := {}                                ## {"node", "from": Vector3, "t", "number", "result"}
var _shown := 0                                ## Nummer der letzten Lage, die gefallen ist
var _game_no := -1
var _loose: Array[Dictionary] = []
var _gone_from := -1                           ## ab dieser Lage ist der Turm eingestürzt


func _init(p: GamePlace) -> void:
	place = p
	name = "Turm"


func _ready() -> void:
	crane = place.take(&"Crane")
	add_child(crane)
	_claw = crane.get_node("Claw")
	for i in 3:
		_fingers.append(_claw.get_node("Finger%d" % i))
	_ring = MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.93
	torus.outer_radius = 1.0
	torus.rings = 48
	torus.ring_segments = 4
	_ring.mesh = torus
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(UiKit.CORAL, 0.9)
	_ring.material_override = m
	add_child(_ring)
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF      # läuft in _process


func busy() -> bool:
	return not _fall.is_empty()


## Höhe der obersten Fläche, wie sie gerade zu sehen ist.
func top_y(game: StackMatch) -> float:
	var h := game.tower.height()
	if not _fall.is_empty() and not game.tower.layers.is_empty() and _counts(_fall.get("result", {})):
		h -= (game.tower.layers.back() as StackTower.Layer).kind.height
	return h


static func _counts(result: Dictionary) -> bool:
	return result.get("kind", &"") in [&"perfect", &"ok", &"fall"]


# --- Fallen lassen --------------------------------------------------------------------------------

## Lage n loslassen; der eigene Rechner wartet damit nicht auf den Host.
func release(n: int, from: Vector2, kind: StackLayer, turn: float, height: float) -> void:
	if n <= _shown or not _fall.is_empty() and int(_fall.number) == n:
		return
	if not _fall.is_empty():
		_land()
	_shown = n
	var node := place.take(kind.id)
	add_child(node)
	node.rotation.y = turn
	var y := height + LIFT + _rise(from)
	_fall = {"node": node, "from": Vector3(from.x, y, from.y), "t": 0.0, "number": n, "result": {}, "to": height}
	node.position = _fall.from
	_open = 1.0
	if _hung:
		_hung.queue_free()
		_hung = null
		_hung_id = &""
	Sfx.play("stack_claw", global_position + Vector3.UP * y, -8.0)


static func _rise(at: Vector2) -> float:
	return ROPE * (1.0 - cos(asin(clampf(at.length() / ROPE, 0.0, 0.95))))


func _land() -> void:
	var f := _fall
	_fall = {}
	var node: Node3D = f.node
	var result: Dictionary = f.result
	if result.get("kind", &"") == &"miss":
		# Streift den Rand und purzelt daneben hinunter
		var way: Vector2 = result.get("way", Vector2.RIGHT)
		_throw(node, StackLayer.of(result.layer), Vector3(way.x, 0.4, way.y).normalized() * 1.4)
	else:
		node.queue_free()
	landed.emit(result)


# --- Bild für Bild --------------------------------------------------------------------------------

func show_game(game: StackMatch, delta: float) -> void:
	if game.game_no != _game_no:
		_game_no = game.game_no
		_shown = game.number
		_gone_from = -1 if game.fallen.is_empty() else int(game.fallen.index)
		if not _fall.is_empty():
			(_fall.node as Node3D).queue_free()
			_fall = {}
		_sweep_up()
	var result := game.last
	if int(result.get("number", 0)) > _shown and result.has("from"):
		var before := game.tower.height() - (StackLayer.of(result.layer).height if _counts(result) else 0.0)
		release(int(result.number), result.from, StackLayer.of(result.layer), float(result.get("turn", 0.0)), before)
	if not _fall.is_empty():
		if int(result.get("number", 0)) == int(_fall.number) and (_fall.result as Dictionary).is_empty():
			_fall.result = result.duplicate()
		_drop_on(delta)
	elif not game.fallen.is_empty() and _gone_from < 0:
		_collapse(game)
	_show_layers(game, delta)
	_show_crane(game, delta)
	_tidy(delta)


func _drop_on(delta: float) -> void:
	_fall.t += delta
	var k := minf(float(_fall.t) / StackMatch.FALL_S, 1.0)
	var from: Vector3 = _fall.from
	(_fall.node as Node3D).position = Vector3(from.x, lerpf(from.y, float(_fall.to), k * k), from.z)
	if k >= 1.0 and not (_fall.result as Dictionary).is_empty():
		_land()


func _show_layers(game: StackMatch, delta: float) -> void:
	var tower := game.tower
	var many := tower.size()
	if not _fall.is_empty() and _counts(_fall.result):
		many -= 1                              # die oberste ist noch in der Luft
	if _gone_from >= 0:
		many = mini(many, _gone_from)
	while _layers.size() > many:
		_layers.pop_back().queue_free()
		_squash.pop_back()
	var y := 0.0
	var lean := tower.sway_at(tower.time)
	for i in many:
		var l := tower.layers[i]
		if i >= _layers.size():
			var node := place.take(l.kind.id)
			node.set_meta("id", l.kind.id)
			add_child(node)
			_layers.append(node)
			_squash.append(Jiggle.new(260.0, 9.0))
		elif _layers[i].get_meta("id") != l.kind.id:       # anderer Turm aus dem Spielstand
			_layers[i].queue_free()
			var node := place.take(l.kind.id)
			node.set_meta("id", l.kind.id)
			add_child(node)
			_layers[i] = node
		var press := clampf(_squash[i].step(delta).y, -0.35, 0.35)
		var fat := 1.0 / sqrt(1.0 + press)
		var bend := lean * (0.35 + 0.65 * y / maxf(tower.height(), 0.01))    # oben neigt er sich mehr
		var tilt := Basis.from_euler(Vector3(bend.y, 0.0, -bend.x)) * Basis(Vector3.UP, l.turn)
		_layers[i].transform = Transform3D(tilt * Basis.from_scale(Vector3(fat, 1.0 + press, fat)), Vector3(l.at.x + lean.x * y, y, l.at.y + lean.y * y))
		y += l.kind.height * (1.0 + press * 0.5)


## Druckwelle durch den Turm, wenn etwas landet oder jemand rüttelt.
func bounce(much: float) -> void:
	for i in _squash.size():
		var near_top := pow(0.86, _squash.size() - 1 - i)
		_squash[i].kick(Vector3(0, -much * near_top, 0))


func _show_crane(game: StackMatch, delta: float) -> void:
	var idle := not game.playing()
	var high := top_y(game) if game.fallen.is_empty() else 0.4
	_lift = lerpf(_lift, high, 1.0 - exp(-delta * 5.0))
	var want := game.hook_at(game.clock) if not idle else Vector2(0.18 * sin(Time.get_ticks_msec() * 0.0007), 0.0)
	var paused := game.pause > 0.0 or idle or not _fall.is_empty()
	_swing = _swing.lerp(want, 1.0 - exp(-delta * 7.0)) if paused else want
	crane.position = Vector3(0, _lift + LIFT + ROPE, 0)
	var off := (_swing / ROPE).limit_length(0.95)
	_claw.basis = Basis(Quaternion(Vector3.DOWN, Vector3(off.x, -sqrt(1.0 - off.length_squared()), off.y)))
	_open = move_toward(_open, 1.0 if paused and _hung == null else 0.0, delta * 6.0)
	for f in _fingers:
		var way: Array = GamePlace.extras(f).way
		f.basis = Basis(Vector3(way[2], 0, -way[0]).normalized(), -0.75 * smoothstep(0.0, 1.0, _open))
	var next := game.layer_next()
	var wanted := game.playing() and _fall.is_empty() and game.pause < 0.45
	if wanted and _hung == null:
		_hung = place.take(next.id)
		_hung_id = next.id
		_claw.add_child(_hung)
		_hung.position = Vector3(0, -ROPE - HUNG, 0)
		_hung.rotation.y = fposmod(float(hash(Vector2i(game.salt, game.number))) * 0.001, TAU)
	elif _hung and (not wanted or _hung_id != next.id):
		_hung.queue_free()
		_hung = null
	_ring.visible = wanted and game.pause <= 0.0
	if _ring.visible:
		var r := next.radius
		_ring.position = Vector3(_swing.x, high + 0.012, _swing.y)
		_ring.scale = Vector3(r, 0.12, r)
		var off_by := _swing.distance_to(game.tower.top() + game.tower.drift_at(game.tower.time))
		(_ring.material_override as StandardMaterial3D).albedo_color = Color(UiKit.MINT if off_by < 0.09 else UiKit.CORAL, 0.95 if off_by < game.tower.top_radius() else 0.35)


## Hängende Lage (Welt), für Klang und Kamera.
func claw_at() -> Vector3:
	return _claw.to_global(Vector3(0, -ROPE, 0))


# --- Einsturz -------------------------------------------------------------------------------------

func _collapse(game: StackMatch) -> void:
	var from := clampi(int(game.fallen.index), 0, game.tower.size())
	_gone_from = from
	var way: Vector2 = game.fallen.get("way", Vector2.RIGHT)
	way = way.normalized() if way.length() > 0.001 else Vector2.RIGHT
	var y := 0.0
	for i in game.tower.size():
		var l := game.tower.layers[i]
		if i >= from:
			var node := place.take(l.kind.id)
			add_child(node)
			var lean := game.tower.sway_at(game.tower.time)
			node.transform = Transform3D(Basis(Vector3.UP, l.turn), Vector3(l.at.x + lean.x * y, y, l.at.y + lean.y * y))
			var up := float(i - from + 1) / maxf(game.tower.size() - from, 1.0)
			_throw(node, l.kind, Vector3(way.x, 0.15, way.y) * (0.35 + 1.9 * up))
		y += l.kind.height
	Sfx.play("stack_crash", global_position + Vector3.UP * 0.5, 0.0)


## Lage wird ein echter Körper und purzelt.
func _throw(node: Node3D, kind: StackLayer, speed: Vector3) -> void:
	var body := RigidBody3D.new()
	body.collision_layer = 0
	body.collision_mask = SolidBuilder.LAYER
	body.mass = maxf(kind.mass * 0.4, 0.1)
	body.angular_damp = 1.2
	var mat := PhysicsMaterial.new()
	mat.friction = 0.9
	mat.bounce = 0.12
	body.physics_material_override = mat
	var col := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = kind.radius * 0.92
	shape.height = maxf(kind.height, 0.06)
	col.shape = shape
	col.position.y = kind.height * 0.5
	body.add_child(col)
	var at := node.global_transform
	place.add_child(body)
	body.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
	body.global_transform = at
	node.reparent(body, false)
	node.transform = Transform3D()
	body.linear_velocity = place.global_basis * speed
	body.angular_velocity = place.global_basis * Vector3(speed.z, randf_range(-0.5, 0.5), -speed.x) * randf_range(1.2, 2.4)
	_loose.append({"body": body, "t": KEEP_S + randf() * 2.0, "splat": false})


func _tidy(delta: float) -> void:
	for i in range(_loose.size() - 1, -1, -1):
		var l := _loose[i]
		var body: RigidBody3D = l.body
		l.t -= delta
		if not l.splat and l.t < KEEP_S + 1.5 and body.global_position.y < global_position.y - 0.5 and body.linear_velocity.length() < 1.2:
			l.splat = true
			Sfx.play("stack_pat", body.global_position, -9.0, randf_range(0.7, 0.95))
			(place as StackPlace).stain(body.global_position)
		if l.t < 0.5:
			body.get_child(1).scale = Vector3.ONE * maxf(l.t * 2.0, 0.01)
		if l.t <= 0.0:
			body.queue_free()
			_loose.remove_at(i)


## Neue Partie: Reste weg.
func _sweep_up() -> void:
	for l in _loose:
		l.t = minf(l.t, 0.5)
