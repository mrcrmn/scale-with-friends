class_name ColdSafe
extends FindSpot
## Carls „Cold Wallet“: ein Tresor, der vom Laster fiel. Drei Bewohner kennen je eine Zahl. Was sie verraten
## haben, steht auf dem Zettel an der Tür; dann dreht man die Zahlen am Rad ein.

const WORK_TIME := 0.9           ## s je Zahl
const SWING := 1.95              ## so weit geht die Tür auf (rad)

var _model: Node3D
var _door: Node3D
var _dial: Node3D
var _handle: Node3D
var _lamps: Array[Node3D] = []
var _wallet: Node3D
var _note: Label3D
var _angle := 0.0
var _open := 0.0
var _unlocked := 0.0


func _ready() -> void:
	_model = _take(&"tresor", MORE)
	_model.transform = Transform3D(Basis.from_euler(Vector3(-0.055, 0.0, 0.085)), Vector3(0, -0.05, 0))
	_door = _model.get_node("TresorTuer")
	_dial = _door.get_node("TresorRad")
	_handle = _door.get_node("TresorGriff")
	for i in FindLog.DIGITS:
		_lamps.append(_door.get_node("TresorLampe%d" % (i + 1)))
	_wallet = ItemVisual.build(ItemDB.get_item(&"cold_wallet"))
	_model.add_child(_wallet)
	_wallet.transform = Transform3D(Basis.from_euler(Vector3(0.0, 0.35, 0.0)), _point(_model, "slot") + Vector3.UP * -0.028)
	var body := _body()
	_box(body, Vector3(0.80, 0.98, 0.72), Transform3D(_model.basis, _model.transform * Vector3(0, 0.48, -0.02)))
	add_child(body)
	_open = 1.0 if taken else 0.0
	_unlocked = 1.0 if done() else 0.0
	_angle = stage * 2.1
	refresh()
	_pose()


## Zettel und Lampen auf den Stand des Buchs bringen.
func refresh() -> void:
	if _note:
		_note.free()
	_note = print_on(_door, "note", world.finds.safe_note(), Palette.INK)
	for i in _lamps.size():
		_lamps[i].visible = i < stage


func can_work() -> bool:
	return world.finds.log.known_count() > stage


func interaction_prompt(blob: Node) -> String:
	if taken or blob.get("carried"):
		return ""
	if done():
		return tr("E: Open the cold wallet")
	if can_work():
		return tr("Hold E: Dial in the next number (%d/%d)") % [stage, FindLog.DIGITS]
	return tr("Three neighbors know one number each. Go and ask! (%d/%d)") % [world.finds.log.known_count(), FindLog.DIGITS]


func work_time() -> float:
	return WORK_TIME


func start_work() -> void:
	Sfx.play("click", _dial.global_position, -6.0, 1.2)


func show_stage(n: int, from: Blob = null) -> void:
	var before := stage
	stage = n
	refresh()
	if from == null or n <= before:
		_unlocked = 1.0 if done() else 0.0
		_pose()
		return
	Sfx.play("latch", _dial.global_position, -2.0, 0.9 + 0.12 * n)
	Sfx.play("bell", _dial.global_position, -10.0, 0.9 + 0.12 * n)
	if done():
		Sfx.play("door_stop", _dial.global_position, -2.0, 0.8)
		Sfx.play("sparkle", _dial.global_position, -6.0)
		if Fx._on():
			Fx.stage.word(tr("CLICK!"), global_position + Vector3.UP * 1.25, UiKit.BUTTER, 0.22)


func show_taken(finder: Blob) -> void:
	taken = true
	stage = FindLog.steps(id)
	refresh()
	_wallet.visible = false
	(_model.get_node("TresorGeld") as Node3D).visible = false
	if finder == null:
		_open = 1.0
		_unlocked = 1.0
		_pose()
		return
	Sfx.play("squeak", global_position, -4.0, 0.45)
	Sfx.play("cash_big", global_position, -4.0)
	if Fx._on():
		var at := _model.global_transform * Vector3(0, 0.55, -0.35)
		var out := -global_basis.z
		Fx.stage.burst(FxParticles.Form.PUFF, 26, at, {"colors": [Color("eaf5fa"), Color("cfe6ef")], "dir": out + Vector3.UP * 0.1, "spread": 0.7,
			"speed": Vector2(0.4, 1.5), "life": Vector2(0.9, 1.8), "size": Vector2(0.18, 0.42), "ground": global_position.y, "alpha": 0.6, "over": 0.4})
		Fx.stage.burst(FxParticles.Form.STAR, 14, at, {"colors": Fx.GOLD, "dir": out + Vector3.UP, "spread": 0.6, "speed": Vector2(1.2, 2.8),
			"gravity": 5.0, "life": Vector2(0.7, 1.2), "size": Vector2(0.06, 0.13), "ground": global_position.y, "delay": 0.3})
	var wallet := ItemVisual.build(ItemDB.get_item(&"cold_wallet"))
	add_child(wallet)
	wallet.position = _model.transform * _point(_model, "slot")
	launch(wallet, Vector3(0, 0.35, -0.95), finder)


func _live(dt: float) -> void:
	var open := 1.0 if taken else 0.0
	var free := 1.0 if done() else 0.0
	var want := (stage + minf(turning, 1.0)) * 2.1 * (1.0 if stage % 2 == 0 else -1.0)
	if absf(_angle - want) < 0.001 and is_equal_approx(_open, open) and is_equal_approx(_unlocked, free):
		return
	_angle = lerpf(_angle, want, 1.0 - exp(-12.0 * dt))
	_unlocked = move_toward(_unlocked, free, dt * 2.0)
	if _unlocked >= 1.0:
		_open = move_toward(_open, open, dt * 0.9)
	_pose()


func _pose() -> void:
	_dial.rotation.z = _angle
	_handle.rotation.z = -ease(_unlocked, 0.4) * TAU / 3.0
	_door.rotation.y = ease(_open, -1.8) * SWING
