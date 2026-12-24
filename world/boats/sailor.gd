class_name Sailor
extends RefCounted
## Leute auf Booten und im Büro der Marina (nur Optik): steuern, angeln, rudern, durchs Megafon rufen, winken.
## Das Modell entsteht erst, wenn jemand in der Nähe ist. Vorn ist −Z wie bei den Booten.
##
## Rollen: helm (am Steuer), pole (Angler), row (rudert), shout (Megafon), ride (Fahrgast), stand (Stehbrett),
## trim (hält die Schot), keeper (Büro).

const SIZE := 1.06
const HAND := 0.36
const GREET := 16.0              ## m: so nah winken sie einem Spieler
const NO_SHADOW: Array[String] = ["Eye", "Lid", "Pupil", "Brow", "Mouth", "Arm", "Foot"]
const SEATED: Array[StringName] = [&"helm", &"pole", &"row", &"shout", &"ride", &"trim"]

var role: StringName
var model: BlobModel
var spot: TalkSpot
var color: Color
var wears: Array                 ## Kleidung aus facades (wear_…)
var hair: Color
var size := SIZE
var _mood: BlobMood
var _t := 0.0
var _greet := 0.0
var _seen := false
var _look := 0.0
var _rest := Transform3D()


func _init(what: StringName, tint: Color, outfit: Variant = [], index := 0, hair_color := Color("4a3526"), scale := SIZE) -> void:
	role = what
	color = tint
	wears = [&"wear_captain", &"wear_beard"] if outfit is StringName and outfit == &"captain" else (outfit if outfit is Array else [])
	hair = hair_color
	size = scale
	_t = index * 1.73


func enter(parent: Node3D, at: Transform3D) -> void:
	if model:
		return
	_rest = at
	model = BlobModel.new(color)
	model.name = "Blob_" + role
	model.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	if model.antenna and not wears.is_empty():
		model.antenna.visible = false
	for id: StringName in wears:
		var meshes := HomesDecor.baked(id, hair, FacadePlan.FILE)
		for kind: String in meshes:
			var mi := MeshInstance3D.new()
			mi.mesh = MeshSource.drawable(meshes[kind])
			mi.material_override = Kit.material("tint")
			model.pivot.add_child(mi)
	parent.add_child(model)
	model.transform = at.scaled_local(Vector3.ONE * size)
	_mood = BlobMood.new(int(_t * 100.0) + 5)
	match role:
		&"pole": _hold(_rod(), 1)
		&"shout": _hold(_horn(), 1)
		&"helm", &"trim", &"row", &"ride", &"stand", &"keeper": pass
	# Gesicht, Arme und Füße liegen im Schatten des Körpers
	for mi: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		if NO_SHADOW.any(func(part: String) -> bool: return mi.name.begins_with(part)):
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func leave() -> void:
	if model:
		model.queue_free()
		model = null


func _hold(thing: Node3D, arm: int) -> void:
	model.arms[arm].add_child(thing)
	thing.transform = Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(0, -HAND, 0))


## Angelrute mit Schnur, die ins Wasser hängt.
static func _rod() -> Node3D:
	var root := Node3D.new()
	var rod := _cone(0.012, 0.005, 1.9, Color("8a5a34"))
	rod.transform = Transform3D(Basis(Vector3.RIGHT, -0.95), Vector3(0, 0.55, -0.72))
	root.add_child(rod)
	var line := _cone(0.003, 0.003, 1.9, Color("e9edf0"))
	line.position = Vector3(0, 0.15, -1.50)
	root.add_child(line)
	var bob := Shapes.sphere(0.045, Color("ef6b4c"))
	bob.position = Vector3(0, -0.80, -1.50)
	root.add_child(bob)
	return root


## Rundstab entlang Y, unten und oben verschieden dick.
static func _cone(low: float, high: float, long: float, tint: Color) -> MeshInstance3D:
	var m := CylinderMesh.new()
	m.bottom_radius = low
	m.top_radius = high
	m.height = long
	m.radial_segments = 10
	m.rings = 0
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = Palette.mat(tint)
	return mi


static func _horn() -> Node3D:
	var root := Node3D.new()
	var cone := _cone(0.035, 0.10, 0.24, Color("f2ede2"))
	cone.transform = Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 0.10, -0.14))
	root.add_child(cone)
	var rim := _cone(0.105, 0.105, 0.02, Color("ef6b4c"))
	rim.transform = Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 0.10, -0.27))
	root.add_child(rim)
	return root


## info: helm −1…1 (1 = links), beat (rad, Ruderschlag oder Paddel), roll (Krängung), player (Weltort des
## nächsten Spielers, INF = keiner), scared (weicht gerade aus).
func step(dt: float, info: Dictionary) -> void:
	_t += dt
	var player: Vector3 = info.get("player", Vector3.INF)
	var near := model.to_local(player) if player.is_finite() else Vector3(0, 0, -99)
	var dist := near.length() * size
	var side := atan2(-near.x, -near.z)
	var talks := spot != null and spot.partner().is_finite()
	if talks:
		near = model.to_local(spot.partner())
		side = atan2(-near.x, -near.z)
	if dist < GREET and not _seen and not talks:
		_seen = true
		_greet = 2.8
	elif dist > GREET * 2.0:
		_seen = false
	_greet = maxf(0.0, _greet - dt)
	var scared: bool = info.get("scared", false)
	_mood.step(dt, BlobMood.Mood.STRAIN if scared or role == &"row" else BlobMood.Mood.JOY if _greet > 0.0 or role == &"stand" else BlobMood.Mood.HAPPY)
	model.set_face(_mood)
	var notices := talks or dist < GREET
	_look = lerp_angle(_look, clampf(side, -0.8, 0.8) if notices else 0.35 * sin(_t * 0.37), 1.0 - exp(-4.0 * dt))
	model.look(_look * 0.6, 0.0)
	var body := model.pivot
	body.transform = Transform3D(Basis.from_euler(Vector3(0, _look * 0.6, -float(info.get("roll", 0.0)) * 0.8)).scaled_local(Vector3(1, 1.0 + 0.012 * sin(_t * 2.0), 1)), Vector3.ZERO)
	for i in 2:
		var s := -1.0 if i == 0 else 1.0
		model.arms[i].swing(Vector3(0, 0, 0.3 * s))
		model.feet[i].position = Vector3(0.17 * s, 0.02 + 0.02 * sin(_t * 1.6 + i * 2.0), -0.40) if role in SEATED else BlobModel.foot_rest(i)
	var helm: float = info.get("helm", 0.0)
	var beat: float = info.get("beat", 0.0)
	match role:
		&"helm":
			_point(0, Vector3(-0.22, 0.55 + 0.12 * helm, -0.52))
			_point(1, Vector3(0.22, 0.55 - 0.12 * helm, -0.52))
		&"pole":
			var nip := smoothstep(0.90, 0.92, fposmod(_t * 0.09, 1.0)) * (1.0 - smoothstep(0.97, 1.0, fposmod(_t * 0.09, 1.0)))
			_point(1, Vector3(0.24, 0.62 + 0.05 * sin(_t * 0.8) + 0.14 * nip * sin(_t * 26.0), -0.55))
			_point(0, Vector3(-0.10, 0.52, -0.55))
			body.rotation.x += 0.05 * nip
		&"trim":
			_point(0, Vector3(-0.38, 0.72 + 0.04 * sin(_t * 1.7), -0.36))
			_point(1, Vector3(0.16, 0.50, -0.5))
		&"row":
			var pull := 0.5 - 0.5 * cos(beat)
			body.rotation.x += lerpf(-0.30, 0.20, pull)
			for i in 2:
				_point(i, Vector3(-0.24 if i == 0 else 0.24, lerpf(0.50, 0.62, pull), lerpf(-0.68, -0.40, pull)))
		&"shout":
			var yell := maxf(0.0, sin(beat))
			_point(1, Vector3(0.10, 0.92, -0.50))
			_point(0, Vector3(-0.44, 0.75 + 0.35 * yell, -0.30))
			body.scale.y *= 1.0 + 0.03 * yell
		&"ride":
			_point(0, Vector3(-0.32, 0.36, -0.42))
			_point(1, Vector3(0.32, 0.36, -0.42))
		&"stand":
			var stroke := sin(beat)
			body.rotation.z += 0.05 * sin(_t * 1.6)
			_point(0, Vector3(-0.06 - 0.10 * stroke, 0.95, -0.50))
			_point(1, Vector3(0.26, 0.55, -0.42 + 0.16 * stroke))
		&"keeper":
			_point(1, Vector3(0.34, 0.44, -0.44))
			_point(0, Vector3(-0.34, 0.44, -0.44))
	if talks:
		var busy := spot.speaking()
		body.rotation.x += 0.05 * sin(_t * 5.0) * busy
		_point(0, Vector3(-0.40, 0.55 + 0.25 * sin(_t * 6.3) * busy, -0.42))
	elif _greet > 0.0 and role not in [&"row", &"stand", &"pole"]:
		var on := smoothstep(0.0, 0.3, _greet) * (1.0 - smoothstep(2.4, 2.8, _greet))
		if on > 0.4:
			_point(0, Vector3(-0.42 + 0.12 * sin(_t * 11.0), 1.35, -0.12))


func _point(arm: int, to: Vector3) -> void:
	model.arms[arm].point(to)
