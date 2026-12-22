class_name BoardHand
extends Node
## Malhand des eigenen Blobs: Wer mit Stift oder Schwamm in der Hand auf ein Board schaut, sieht einen
## Zielpunkt; LMB halten malt, mit dem Schwamm wischt E gehalten alles weg. Führt die Hand in der
## Ich-Ansicht ans Board und bremst dabei den Blick.

const SEND_S := 0.04               ## so oft gehen Striche auf die Reise
const KEEP_REACH := 2.9            ## m; beim Malen darf man etwas weiter weg geraten als beim Ansetzen
const LOOK := 0.45                 ## Umsehen beim Malen …
const LOOK_NEAR := 0.75            ## … und beim Zielen
const HOLD_S := 0.9                ## E halten bis „alles wischen“
const HOLD_SHOW := 0.12            ## ein Antippen zeigt noch keinen Ring
const CAP_ON_S := 2.5              ## so lange nach dem letzten Blick aufs Board kommt die Kappe drauf
const HINTS := 3                   ## nach so vielen Strichen verschwindet der Hinweistext beim Zielen
const EDGE := 40.0                 ## Rasterpunkte über den Rand hinaus, bevor der Strich endet
const HOVER := 0.05                ## m; so weit schwebt der Stift vor dem Ansetzen über dem Board
const FAR_HAND := 1.5              ## m; weiter weg wird die Hand nicht gezeichnet, sondern größer
const FOREARM_PEN := Vector3(0.40, -0.46, 0.0)     ## Unterarm in Kamerakoordinaten: nach rechts unten …
const FOREARM_SPONGE := Vector3(0.38, -1.0, 0.0)   ## … der Schwamm liegt flach an, der Arm kommt von unten

var blob: Blob
var boards: BoardSync
var board: Whiteboard              ## angeschautes oder bemaltes Board
var aim := Vector2.INF             ## Zielpunkt (Rasterpunkte)
var progress := 0.0                ## „alles wischen“, 0..1
var pen := BoardPen.new()
## Prüfläufe drücken hier statt auf der Maus: {"use": bool, "interact": bool}
var bot := {}

var _send := 0.0
var _down := false
var _captured := false             ## Maus gehörte im letzten Bild schon dem Spiel
var _locked := false               ## Taste erst loslassen, dann geht es weiter
var _e_locked := false
var _e_down := false
var _expected := &""
var _uid := 0
var _hovered: Whiteboard
var _off := 10.0                   ## s seit dem letzten Blick aufs Board
var _cap := 0.0                    ## 0 = Kappe auf der Spitze, 1 = hinten aufgesteckt
var _capped := true
var _strokes := 0
var _work := 0.0
var _touch := 0.0                  ## 0 schwebt, 1 sitzt auf
var _pose := Transform3D()         ## Hand in Kamerakoordinaten
var _lean := Vector2.ZERO
var _time := 0.0


func _init(b: Blob, all: BoardSync) -> void:
	blob = b
	boards = all
	name = "Hand"
	process_priority = 1               # nach der Kamera (Blob), vor dem Viewmodel


func drawing() -> bool:
	return pen.drawing()


## Zielpunkt liegt auf dem Board: Das Fadenkreuz stört dann nur.
func aiming() -> bool:
	return board != null and aim.is_finite()


## Hinweistext beim Zielen: nur am Anfang und nie beim Malen.
func quiet() -> bool:
	return aiming() and (drawing() or progress > 0.0 or _strokes >= HINTS or board.sweeping())


func look_factor() -> float:
	return LOOK if drawing() else (LOOK_NEAR if aiming() else 1.0)


## LMB gehört dem Board, solange man darauf zielt.
func takes_use() -> bool:
	return aiming()


## Dieser Gegenstand kommt gleich vom Host und soll dann in der Hand liegen.
func expect(id: StringName) -> void:
	_expected = id


## Strich abbrechen, ohne ihn zu verschicken (Host hat abgelehnt oder das Board wird gewischt).
func interrupt() -> void:
	pen = BoardPen.new()
	if board:
		board.feed.sketch = null
	_locked = true
	progress = 0.0


func _pressed(action: StringName) -> bool:
	if not bot.is_empty():
		return bool(bot.get(String(action), false))
	return Input.is_action_pressed(action)


func _free() -> bool:
	return blob.carried == null and blob.vehicle == null and not blob.is_ragdoll() \
		and (blob.input_enabled or not bot.is_empty()) and not blob.phone_open and not blob.mirror_view


func _process(delta: float) -> void:
	_time += delta
	_pick_expected()
	var item := blob.inventory.selected_item()
	var tool := BoardToolData.in_hand(blob)
	var uid := item.uid if tool else 0
	if uid != _uid:
		_stop()
		_uid = uid
		_capped = true
		_cap = 0.0
		boards.hold(item if tool else null)
	var down := _pressed(&"use")
	if not down:
		_locked = false
	elif not _down and (not aiming() or not _captured):
		_locked = true                     # neben dem Board gedrückt oder Fenster angeklickt: kein Strich
	_down = down
	_captured = Input.mouse_mode == Input.MOUSE_MODE_CAPTURED or not bot.is_empty()
	var e := _pressed(&"interact")
	if not e:
		_e_locked = false
	elif not _e_down and not aiming():
		_e_locked = true                   # E von der Ablage her gehalten wischt nichts
	_e_down = e
	_hover()
	if tool == null or not _free():
		if board or _work > 0.0 or drawing():
			_stop()
			_leave()
			_pull_back(delta)
		return
	_look(tool)
	if drawing():
		_draw(delta)
	elif aiming() and not board.sweeping():
		if _pressed(&"use") and not _locked:
			pen.start(aim, tool.ink)
			_strokes += 1
			_flush()
		_hold_to_wipe(tool, delta)
	else:
		progress = 0.0
	if board:
		board.show_aim(aim if not drawing() and not board.sweeping() else Vector2.INF, tool.ink)
	_move_cap(tool, delta)
	_reach(tool, delta)


func _pick_expected() -> void:
	if _expected == &"":
		return
	var bar := blob.inventory.hotbar
	for i in bar.size():
		var it: ItemInstance = bar[i]
		if it and it.data.id == _expected:
			_expected = &""
			blob.inventory.select(i)
			return


## Angeschauter Platz auf der Ablage hebt sich leicht an.
func _hover() -> void:
	var b := blob.focus as Whiteboard if is_instance_valid(blob.focus) else null
	if _hovered and _hovered != b:
		_hovered.hover(-1)
	_hovered = b
	if b:
		b.hover(b.slot_at(blob.focus_point) if not drawing() else -1)


# --- Zielen und Malen ----------------------------------------------------------------------

func _look(_tool: BoardToolData) -> void:
	var cam := blob.camera
	var from := cam.global_position
	var dir := -cam.global_basis.z
	if drawing():
		var hit := board.ray(from, dir)
		aim = Vector2(hit.x, hit.y) if hit.z < KEEP_REACH else Vector2.INF
		return
	var b := blob.focus as Whiteboard if is_instance_valid(blob.focus) else null
	if b == null or not b.on_face(blob.focus_point) or not b.free_for(boards.me()):
		_leave()
		return
	if b != board:
		_leave()
		board = b
	var hit := b.ray(from, dir)
	aim = Vector2(hit.x, hit.y)
	if not Whiteboard.inside(aim):
		aim = Vector2.INF


func _leave() -> void:
	if board:
		board.show_aim(Vector2.INF)
	board = null
	aim = Vector2.INF
	progress = 0.0


func _draw(delta: float) -> void:
	var b := board
	var out := not aim.is_finite() or not Whiteboard.inside(aim, EDGE)
	if out or not _pressed(&"use"):
		# Über den Rand hinaus endet der Strich an der Kante; kommt der Blick zurück, geht es weiter
		pen.finish(aim.clamp(Vector2.ZERO, Vector2(BoardLog.SIZE)) if out and aim.is_finite() else Vector2.INF)
	else:
		pen.move(aim.clamp(Vector2.ZERO, Vector2(BoardLog.SIZE)), delta)
		b.scratch(pen.at, pen.tool == BoardLog.WIPE, pen.speed)
	_flush()
	_send += delta
	if _send >= SEND_S or not drawing():
		_send = 0.0
		boards.post(b)


## Neues vom Stift auf die Leinwand.
func _flush() -> void:
	var p := pen.take()
	if p:
		board.draft(p)


func _stop() -> void:
	if drawing():
		pen.finish()
		_flush()
		boards.post(board)


func _hold_to_wipe(tool: BoardToolData, delta: float) -> void:
	if not tool.is_wipe() or drawing() or _e_locked or not _pressed(&"interact"):
		progress = 0.0
		return
	progress += delta / HOLD_S
	board.scratch(aim, true, 0.5 * progress)
	if progress >= 1.0:
		progress = 0.0
		_e_locked = true
		boards.wipe_all(board)


# --- Hand in der Ich-Ansicht ---------------------------------------------------------------

## Kappe: ab, sobald man auf ein Board zielt, und nach einer Weile wieder drauf.
func _move_cap(tool: BoardToolData, delta: float) -> void:
	_off = 0.0 if aiming() or drawing() else _off + delta
	var closed := _off > CAP_ON_S
	if closed != _capped and not tool.is_wipe():
		_capped = closed
		Sfx.play("cap_on" if closed else "cap_off", blob.global_position + Vector3.UP * 1.2, -12.0)
	_cap = move_toward(_cap, 0.0 if closed else 1.0, delta / 0.16)
	BoardToolData.place_cap(blob.viewmodel.held(), _cap)


func _pull_back(delta: float) -> void:
	_work = move_toward(_work, 0.0, delta / 0.18)
	blob.viewmodel.work = smoothstep(0.0, 1.0, _work)
	_touch = 0.0


## Werkzeug so vor die Kamera halten, dass die Spitze genau auf dem Zielpunkt sitzt.
func _reach(tool: BoardToolData, delta: float) -> void:
	var sweeps := board != null and board.sweeping() and tool.is_wipe()
	var at := pen.at if drawing() else aim
	if sweeps:
		at = board.sweep_at()
	if board == null or not at.is_finite():
		_pull_back(delta)
		return
	var down := drawing() or sweeps or progress > 0.0
	_touch = move_toward(_touch, 1.0 if down else 0.0, delta / 0.07)
	if progress > HOLD_SHOW:
		at += Vector2.from_angle(_time * 16.0) * 70.0 * progress
	var cam := blob.camera.global_transform
	var goal := cam.affine_inverse() * board.to_world(at)
	var normal := (cam.basis.inverse() * board.global_basis.z).normalized()
	var far := goal.length()
	goal = goal * minf(1.0, FAR_HAND / far) + normal * HOVER * (1.0 - smoothstep(0.0, 1.0, _touch))
	# Beim Ziehen neigt sich die Hand ein wenig hinterher
	var drift := Vector2.ZERO
	if drawing():
		drift = ((aim if aim.is_finite() else at) - at).limit_length(200.0) / 200.0
	_lean = _lean.lerp(drift, 1.0 - exp(-10.0 * delta))
	var held := blob.viewmodel.held_pose()
	var forearm := FOREARM_SPONGE + Vector3(-_lean.x * 0.4, 0.0, 0.0) if tool.is_wipe() else FOREARM_PEN + Vector3(_lean.x * 0.25, -_lean.y * 0.2, 0.0)
	var basis := tool.hand_basis(held, normal, forearm)
	if _work > 0.0:
		basis = _pose.basis.slerp(basis, 1.0 - exp(-16.0 * delta))
	_pose = Transform3D(basis, goal - basis * (held * tool.contact()))
	_work = move_toward(_work, 1.0, delta / 0.16)
	blob.viewmodel.work = smoothstep(0.0, 1.0, _work)
	blob.viewmodel.work_pose = _pose

