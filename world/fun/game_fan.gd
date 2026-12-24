class_name GameFan
extends Node3D
## Wer an einem Spielort dazugehört: sitzt oder steht da, schaut zu, winkt Besuch und jubelt mit.
## Mit einem Gespräch (data/dialogs/) kann man ihn ansprechen. Nur Bild, gebaut erst in der Nähe.

const SHOW := 60.0
const HIDE := 75.0
const FACE := 16.0                 ## weiter weg sieht man das Gesicht nicht mehr
const GREET := 5.0

var model: BlobModel
var watch := Callable()            ## liefert, wohin er schaut (Welt), oder null
var busy := 0.0                    ## 0..1: rührt mit den Armen (kocht)

var _color: Color
var _hat: StringName
var _sits: bool
var _mood := BlobMood.new()
var _cheer := 0.0
var _spot: TalkSpot
var _rest := 0.0
var _t := randf() * 10.0
var _wait := 0.0


func _init(color: Color, hat := &"", sits := false, dialog := &"") -> void:
	_color = color
	_hat = hat
	_sits = sits
	if dialog != &"":
		_spot = TalkSpot.new(dialog, "game/%s" % dialog, 0, TalkSpot.SIZE * BlobVisual.SIZE)
		add_child(_spot)


func _ready() -> void:
	_rest = rotation.y


func cheer(seconds: float) -> void:
	_cheer = maxf(_cheer, seconds)


func _process(delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	_wait -= delta
	if _wait <= 0.0:
		_wait = 0.4
		var far := cam.global_position.distance_to(global_position)
		if far < SHOW and model == null:
			_build()
		if model:
			model.visible = far < HIDE
	if model and model.visible and is_visible_in_tree():
		_move(delta, cam.global_position)


func _build() -> void:
	model = BlobModel.new(_color, _hat)
	model.scale = Vector3.ONE * BlobVisual.SIZE
	add_child(model)
	for part: GeometryInstance3D in model.find_children("*", "GeometryInstance3D", true, false):
		if part.get_aabb().get_longest_axis_size() < 0.4:
			part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if _sits:
		for foot in model.feet:
			foot.position += Vector3(0, 0.02, -0.26)
			foot.rotation.x = 0.55


func _move(delta: float, eye: Vector3) -> void:
	_t += delta
	_cheer = maxf(_cheer - delta, 0.0)
	if _spot and not _sits:
		rotation.y = lerp_angle(rotation.y, _spot.facing(_rest), 1.0 - exp(-6.0 * delta))
	var goal: Variant = watch.call() if watch.is_valid() else null
	var back := model.global_transform.affine_inverse()
	var to := back * eye
	var greet := to.length() * BlobVisual.SIZE < GREET and to.z < 0.4
	var look := to if goal == null or greet and _spot and _spot.speaking() > 0.0 else back * (goal as Vector3)
	var joy := _cheer > 0.0
	_mood.step(delta, BlobMood.Mood.JOY if joy or greet and sin(_t * 0.7) > 0.3 else BlobMood.Mood.HAPPY)
	if to.length() < FACE:
		model.set_face(_mood)
		model.look(clampf(atan2(-look.x, -look.z), -0.9, 0.9), clampf(atan2(look.y - 1.0, Vector2(look.x, look.z).length()), -0.5, 0.5))
	var arms := Vector2(0.3 + 0.05 * sin(_t * 1.3), 0.3 + 0.05 * cos(_t * 1.1))
	if busy > 0.0:
		arms = arms.lerp(Vector2(0.75 + 0.3 * sin(_t * 4.0), 0.85 + 0.35 * cos(_t * 4.0)), busy)
	if joy:
		arms = Vector2(2.1 + 0.35 * sin(_t * 13.0), 2.1 + 0.35 * cos(_t * 12.0))
	model.arms[0].swing(Vector3(0, 0, -arms.x))
	model.arms[1].swing(Vector3(0, 0, arms.y))
	var hop := absf(sin(_t * 8.0)) * 0.10 if joy and not _sits else 0.0
	var breath := 1.0 + (0.05 * sin(_t * 16.0) if joy else 0.018 * sin(_t * 2.2))
	var thin := 1.0 / sqrt(breath)
	model.pivot.transform = Transform3D(Basis.from_euler(Vector3(-0.05 if _sits else 0.0, 0.0, 0.05 * sin(_t * 0.9))) * Basis.from_scale(Vector3(thin, breath, thin)),
		Vector3(0, hop, 0))
