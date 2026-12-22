class_name DashFigure
extends Node3D
## Wackelblob am Armaturenbrett: ein kleiner Blob auf einer Feder, der bremst, kurvt und hüpft wie der
## Van. Fängt der Fahrer einen Rutscher ab, freut er sich kurz. Reine Zier auf jedem Rechner.

const SCALE := 0.105
const SPOT := Vector3(0.14, 1.115, -1.27)     ## auf der Ablage, rechts neben dem Tacho (Van-Koordinaten)
const FACING := 2.55                          ## rad: schaut zum Fahrer
const SPRING := 0.03                          ## Höhe der Feder unter ihm (m)
const LEAN := 0.6                             ## rad höchstens
const SEEN := 9.0                             ## m: weiter weg zeichnet ihn niemand

var face := BlobMood.new(42)
var _model: BlobModel
var _coils: Array[MeshInstance3D] = []
var _wobble := Jiggle.new(210.0, 3.4)
var _hop := Jiggle.new(320.0, 7.0)
var _scare := 0.0


func _init() -> void:
	name = "DashFigure"
	var foot := Shapes.cylinder(0.036, 0.008, Palette.INK)
	foot.position.y = 0.004
	add_child(foot)
	for i in 3:
		var coil := Shapes.torus(0.011, 0.016, Palette.RACK_RAIL)
		add_child(coil)
		_coils.append(coil)
	_model = BlobModel.new(Color("ffc24d"), &"propeller")
	_model.scale = Vector3.ONE * SCALE
	add_child(_model)
	for mi in ModelLib.meshes(self):
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visibility_range_end = SEEN


func listen(feel: VanFeel) -> void:
	feel.bumped.connect(func(k: float) -> void: _hop.kick(Vector3(0, 0.25 + 0.5 * k, 0)))
	feel.landed.connect(func(k: float) -> void: _hop.kick(Vector3(0, -0.9 * k, 0)))
	feel.caught.connect(func(_a: float) -> void:
		face.cheer(2.5)
		_hop.kick(Vector3(0, 0.9, 0)))


func update(dt: float, feel: VanFeel) -> void:
	if not is_visible_in_tree():
		return
	_scare = maxf(_scare - dt, 0.0)
	if feel.air > 0.2 or absf(feel.slide) > 0.35:
		_scare = 0.5
	# Trägheit: Er bleibt zurück, wenn der Van beschleunigt, und wippt lange nach
	var lean := _wobble.step(dt, Vector3(-feel.acc.x, 0, -feel.acc.z) * 6.5)
	var up := clampf(_hop.step(dt, Vector3(0, -feel.acc.y * 0.12, 0)).y, -0.02, 0.05)
	var tip := Vector2(lean.x, lean.z).limit_length(LEAN)
	var bend := Basis(Vector3.RIGHT, tip.y) * Basis(Vector3.BACK, -tip.x)
	var height := SPRING + up
	_model.transform = Transform3D((bend * Basis(Vector3.UP, FACING)).scaled_local(Vector3.ONE * SCALE), bend * Vector3(0, height, 0))
	for i in _coils.size():
		var t := (i + 0.5) / _coils.size()
		_coils[i].position = Basis().slerp(bend, t) * Vector3(0, 0.008 + (height - 0.008) * t, 0)
	face.step(dt, BlobMood.Mood.JOY if face.cheering() else (BlobMood.Mood.SCARED if _scare > 0.0 else BlobMood.Mood.HAPPY))
	_model.set_face(face)
	_model.look(0.0, 0.12)
