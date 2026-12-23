class_name Resident
extends Node3D
## Ein Bewohner als Blob, reine Kulisse: Ort und Tätigkeit kommen aus Errands, hier wird er nur
## bewegt. Er schaut Spielern nach und winkt; wen das Brummen der Garage stört, der schüttelt den Kopf.
## Wer ihn anrempelt, bringt ihn zum Schwanken (nur auf dem eigenen Bildschirm).

const HAND := 0.36               ## Abstand der Hand von der Schulter
const LOOK := 9.0                ## bis hier schaut er einem Spieler nach
const GREET := 6.5
const NO_SHADOW: Array[String] = ["Eye", "Lid", "Pupil", "Brow", "Mouth", "Arm", "Foot"]
const TOOLS := {&"water": [HomesDecorFile, &"watering_can"], &"trim": [FacadePlan.FILE, &"tool_scissors"], &"grill": [FacadePlan.FILE, &"tool_spatula"],
	&"paint": [FacadePlan.FILE, &"tool_roller"], &"tinker": [FacadePlan.FILE, &"tool_hammer"], &"phone": [FacadePlan.FILE, &"tool_phone"],
	&"sit": [FacadePlan.FILE, &"tool_mug"], &"listen": [FacadePlan.FILE, &"tool_dish"], &"guitar": [FacadePlan.FILE, &"tool_guitar"],
	&"carry": [FacadePlan.FILE, &"tool_carton"], &"surf": [FacadePlan.FILE, &"surf_ride"]}
const HomesDecorFile := GardenPlan.FILE
const SEAT := 0.40               ## Sitzhöhe der Verandabank über den Dielen
const BOARD := 0.34              ## Standhöhe auf dem Übungsbrett

var model: BlobModel
var angry := false               ## die Garage nervt
var _mood: BlobMood
var _size := 1.0
var _t := 0.0
var _act := &""
var _tool: Node3D
var _tool_color := Color.WHITE
var _greet := 0.0
var _seen := false
var _turn := 0.0
var _spot: TalkSpot              ## über ihn spricht man ihn an
var _tilt := Vector2.ZERO
var _tilt_speed := Vector2.ZERO


func _init(person: Array, index: int, tool_color: Color) -> void:
	_size = person[2]
	_t = index * 1.9
	_tool_color = tool_color
	model = BlobModel.new(person[0])
	add_child(model)
	_dress(person[1], person[3])
	model.rotation.y = PI        # Blobs schauen nach -Z, hier zählt +Z als vorn
	model.scale = Vector3.ONE * _size
	_mood = BlobMood.new(index + 3)
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	# Gesicht, Arme und Füße liegen im Schatten des Körpers
	for mi in ModelLib.meshes(model):
		if NO_SHADOW.any(func(part: String) -> bool: return mi.name.begins_with(part)):
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Frisur, Hut, Brille statt der Antenne: Daran erkennt man, dass hier kein Mitspieler steht.
func _dress(wears: Array, hair: Color) -> void:
	model.antenna.visible = false
	for id: StringName in wears:
		var meshes := HomesDecor.baked(id, hair, FacadePlan.FILE)
		for kind: String in meshes:
			var mi := MeshInstance3D.new()
			mi.mesh = MeshSource.drawable(meshes[kind])
			mi.material_override = Kit.material("tint")
			if id in [&"wear_glasses", &"wear_moustache", &"wear_shades"]:
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			model.pivot.add_child(mi)


## house: Lage des Hauses, pose: aus Errands, player: Ort des nächsten Spielers (INF = keiner).
func step(delta: float, house: Transform3D, pose: Dictionary, player: Vector3) -> void:
	_t += delta
	var partner := _partner()
	var talks := partner.is_finite()
	if talks:
		player = partner
		pose = _listening(pose)
	var walk: float = pose.walk
	_use(pose.act if walk < 0.5 or pose.act in [&"carry", &"guitar"] else &"")
	transform = house * Transform3D(Basis(Vector3.UP, pose.yaw), pose.at)
	var near := to_local(player) if player.is_finite() else Vector3(0, 0, 99)
	var dist := Vector2(near.x, near.z).length()
	var side := atan2(near.x, near.z)
	var notices := dist < LOOK and absf(side) < 2.0
	if notices and dist < GREET and not _seen:
		_seen = true
		_greet = 2.6
	elif dist > LOOK * 1.5:
		_seen = false
	_greet = maxf(0.0, _greet - delta)
	var most := 0.75 if not talks else 1.5 if pose.act == &"sit" else PI
	_turn = lerp_angle(_turn, clampf(side, -most, most) if (notices or talks) and walk < 0.5 else 0.0, 1.0 - exp(-4.0 * delta))
	_mood.step(delta, BlobMood.Mood.ANGRY if angry and notices or pose.act == &"grump" else BlobMood.Mood.JOY if _greet > 0.0 or pose.act in [&"jump", &"guitar", &"surf"]
			else BlobMood.Mood.HAPPY)
	model.set_face(_mood)
	model.look(clampf(side - _turn, -0.5, 0.5) if notices else sin(_t * 0.4) * 0.3, clampf((player.y + 1.0 - global_position.y) * 0.2, -0.2, 0.2) if notices else 0.0)
	_wobble(delta, near, dist)
	_rest()
	if walk > 0.5:
		_stride()
	_do(pose.act, walk)
	if talks:
		_speak()
	elif _greet > 0.0 and walk < 0.5:
		_hail()
	model.rotation = Vector3(0, PI + (_turn if pose.act != &"sit" else _turn * 0.5), 0)
	model.pivot.rotation += Vector3(-_tilt.y, 0, _tilt.x)


## Ort des Spielers, der ihn gerade anspricht (INF: niemand)
func _partner() -> Vector3:
	if _spot == null:
		_spot = get_node_or_null(^"Ansprechen")
	return _spot.partner() if _spot else Vector3.INF


## Haltung im Gespräch: bleibt stehen und legt weg, was er gerade tut. Wer sitzt oder etwas trägt, bleibt dabei.
static func _listening(pose: Dictionary) -> Dictionary:
	var calm := pose.duplicate()
	if pose.act != &"carry" and (pose.act not in [&"sit", &"surf"] or pose.walk > 0.5):
		calm.act = &"stand"
	calm.walk = 0.0
	return calm


## Redet mit den Händen, solange sein Satz läuft; danach hört er zu.
func _speak() -> void:
	var busy := _spot.speaking()
	model.pivot.rotation.x += 0.05 * sin(_t * 5.0) * busy
	if _act not in [&"carry", &"surf"]:
		model.arms[0].rotation.z -= (0.5 + 0.3 * sin(_t * 6.3)) * busy


func _rest() -> void:
	model.pivot.transform = Transform3D(Basis.from_scale(Vector3(1, 1.0 + 0.012 * sin(_t * 2.0), 1)), Vector3.ZERO)
	model.position = Vector3.ZERO
	for i in 2:
		model.arms[i].rotation = Vector3(0, 0, -0.2 if i == 0 else 0.2)
		model.feet[i].position = BlobModel.foot_rest(i)


func _stride() -> void:
	var w := _t * 8.0
	model.pivot.position.y = absf(sin(w)) * 0.05
	model.pivot.rotation.z = sin(w) * 0.07
	for i in 2:
		var s := sin(w + PI * i)
		model.feet[i].position += Vector3(0, maxf(0.0, cos(w + PI * i)) * 0.10, -s * 0.16)
		model.arms[i].rotation.x = -s * 0.6


## Tätigkeit am Platz. Koordinaten des Blobs: vorn ist -Z, rechts +X.
func _do(act: StringName, walk: float) -> void:
	var body := model.pivot
	match act:
		&"carry":
			for i in 2:
				_reach(i, Vector3(-0.27 if i == 0 else 0.27, 0.62, -0.5))
			if _tool:
				_tool.position = Vector3(0, 0.66 + 0.02 * sin(_t * 8.0), -0.56)
		&"guitar":
			body.rotation.z += sin(_t * 3.6) * 0.06
			body.position.y += absf(sin(_t * 3.6)) * 0.04
			_reach(1, Vector3(0.10, 0.46 + sin(_t * 14.4) * 0.07, -0.52))
			_reach(0, Vector3(-0.38 + 0.07 * sin(_t * 1.7), 0.64, -0.46))
	if walk > 0.5:
		return
	match act:
		&"sit":
			model.position.y = SEAT - 0.03
			for i in 2:
				model.feet[i].position = Vector3(-0.17 if i == 0 else 0.17, 0.02 + 0.03 * sin(_t * 1.6 + i * 2.0), -0.40)
			var sip := smoothstep(0.80, 0.86, fposmod(_t * 0.07, 1.0)) * (1.0 - smoothstep(0.93, 1.0, fposmod(_t * 0.07, 1.0)))
			_reach(1, Vector3(0.30, 0.42, -0.48).lerp(Vector3(0.13, 0.80, -0.46), sip))
			_reach(0, Vector3(-0.34, 0.36, -0.42))
			body.rotation.x = 0.06 + 0.08 * sip
		&"water":
			body.rotation.x = -0.12
			body.rotation.y = sin(_t * 0.5) * 0.35
			_reach(1, Vector3(0.22, 0.58 + 0.03 * sin(_t * 1.3), -0.6))
		&"trim":
			body.rotation.x = -0.16
			_reach(1, Vector3(0.16, 0.66 + 0.04 * sin(_t * 9.0), -0.55))
			_reach(0, Vector3(-0.2, 0.62, -0.5))
			if _tool:
				_tool.rotation.z = 0.25 * sin(_t * 9.0)
		&"grill":
			var flip := smoothstep(0.7, 0.76, fposmod(_t * 0.14, 1.0)) * (1.0 - smoothstep(0.8, 0.9, fposmod(_t * 0.14, 1.0)))
			_reach(1, Vector3(0.24, 0.55 + 0.35 * flip, -0.55))
			_reach(0, Vector3(-0.42, 0.42, -0.12))
			body.rotation.x = 0.05
		&"paint":
			var up := sin(_t * 2.4)
			_reach(1, Vector3(0.18, 0.95 + 0.32 * up, -0.55))
			body.scale.y += 0.04 * up
			body.rotation.y = 0.25 * sin(_t * 0.35)
		&"tinker":
			var hit := pow(absf(sin(_t * 3.0)), 3.0)
			_reach(1, Vector3(0.18, 0.95 - 0.42 * hit, -0.5))
			_reach(0, Vector3(-0.22, 0.55, -0.5))
			body.rotation.x = -0.10 - 0.05 * hit
		&"phone":
			_reach(1, Vector3(0.46, 1.10, -0.22))
			_reach(0, Vector3(-0.42, 0.62 + 0.18 * sin(_t * 2.7), -0.45 + 0.1 * sin(_t * 1.9)))
			body.rotation.y = 0.5 * sin(_t * 0.45)
			body.rotation.z = 0.05 * sin(_t * 1.4)
		&"listen":
			body.rotation.y = 0.9 * sin(_t * 0.3)
			_reach(1, Vector3(0.22, 0.95, -0.55))
			_reach(0, Vector3(-0.48, 1.0, -0.05))
		&"jump":
			var j := absf(sin(_t * 3.4))
			model.position.y = j * 0.28 * _size
			body.scale = Vector3(1.0 - 0.05 * j, 0.95 + 0.1 * j, 1.0 - 0.05 * j)
			for i in 2:
				model.arms[i].rotation = Vector3(0, 0, (-1.0 if i == 0 else 1.0) * (0.9 + 1.4 * j))
		&"surf":
			model.position.y = BOARD
			body.rotation.z = 0.13 * sin(_t * 1.5)
			body.rotation.x = 0.08 * sin(_t * 2.1)
			for i in 2:
				model.arms[i].rotation = Vector3(0, 0, (-1.0 if i == 0 else 1.0) * (1.35 + 0.3 * sin(_t * 1.5 + PI * i)))
				model.feet[i].position = Vector3(-0.26 if i == 0 else 0.26, 0.06, -0.02)
		&"grump":
			for i in 2:
				_reach(i, Vector3(-0.46 if i == 0 else 0.46, 0.38, -0.16))
			model.feet[1].position.y += 0.05 * maxf(0.0, sin(_t * 7.0))
			body.rotation.y = 0.18 * sin(_t * 2.6) * smoothstep(0.55, 0.65, fposmod(_t * 0.1, 1.0))


## Erster Blickkontakt: winken, oder bei schlechter Stimmung den Kopf schütteln.
func _hail() -> void:
	var on := smoothstep(0.0, 0.3, _greet) * (1.0 - smoothstep(2.3, 2.6, _greet))
	if angry:
		model.pivot.rotation.y += 0.42 * sin(_t * 9.0) * on
	else:
		model.arms[0].rotation = model.arms[0].rotation.lerp(Vector3(0, 0, -2.5 + 0.35 * sin(_t * 11.0)), on)


func _reach(arm: int, to: Vector3) -> void:
	model.arms[arm].quaternion = Quaternion(Vector3.DOWN, (to - model.arm_rest[arm]).normalized())


## Angerempelt: kippt von dem weg, der ihn berührt, und schwingt wie ein Stehaufmännchen zurück.
func _wobble(delta: float, near: Vector3, dist: float) -> void:
	if dist < 0.75 and absf(near.y) < 1.5:
		var away := -Vector2(near.x, near.z).normalized()
		_tilt_speed += Vector2(-away.x, away.y) * (0.75 - dist) * 60.0 * delta
	var h := minf(delta, 0.05)
	_tilt_speed += (-_tilt * 70.0 - _tilt_speed * 5.0) * h
	_tilt = (_tilt + _tilt_speed * h).limit_length(0.75)


func _use(act: StringName) -> void:
	if act == _act:
		return
	_act = act
	if _tool:
		_tool.queue_free()
		_tool = null
	if not TOOLS.has(act):
		return
	_tool = Node3D.new()
	var meshes := HomesDecor.baked(TOOLS[act][1], _tool_color, TOOLS[act][0])
	for kind: String in meshes:
		var mi := MeshInstance3D.new()
		mi.mesh = MeshSource.drawable(meshes[kind])
		mi.material_override = Kit.material("tint")
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_tool.add_child(mi)
	match act:
		&"carry":
			model.pivot.add_child(_tool)
		&"guitar":
			model.pivot.add_child(_tool)
			_tool.position = Vector3(0.02, 0.48, -0.47)
		&"surf":
			add_child(_tool)
		_:
			# Im Arm zeigt -Y zur Hand; ausgestreckt nach vorn steht das Werkzeug damit aufrecht
			model.arms[1].add_child(_tool)
			_tool.transform = Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(0, -HAND, 0))
			if act == &"water":
				_tool.transform = Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(0, -HAND - 0.05, 0)) * Transform3D(Basis(Vector3.RIGHT, -0.5), Vector3(0, -0.34, 0))
