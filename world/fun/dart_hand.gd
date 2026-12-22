class_name DartHand
extends Node
## Wurfhand des eigenen Blobs: Wer dran ist und hinter der Linie steht, hat einen Pfeil in der Hand.
## LMB halten holt aus, loslassen wirft, RMB hält den Atem an. Der Zielpunkt schwankt mit der Hand
## (DartAim, im Rausch stärker), die Kamera geht näher an die Scheibe.

const LOOK := 0.42                 ## Umsehen beim Zielen …
const LOOK_STEADY := 0.24          ## … und mit angehaltenem Atem
const ZOOM := 40.0                 ## Blickfeld beim Zielen (Grad) …
const ZOOM_STEADY := 27.0          ## … und mit angehaltenem Atem
const NEXT_S := 0.62               ## s bis zum nächsten Pfeil
const NEW_DART := 0.36             ## s ist die Hand nach einem Wurf leer
const HINTS := 3                   ## nach so vielen Würfen verschwindet der Hinweistext
const AIM_ROOM := 1.15             ## m um die Scheibenmitte, in denen man zielt
## Pfeil in Kamerakoordinaten bei normalem Blickfeld: ruhig, ausgeholt, losgelassen
const AT_REST := Vector3(0.150, -0.125, -0.46)
const AT_PULL := Vector3(0.165, -0.095, -0.36)
const AT_THROWN := Vector3(0.090, -0.060, -0.62)
const FOREARM := Vector3(0.42, -0.90, 0.35)        ## Richtung vom Handgelenk zum Ellbogen

var blob: Blob
var darts: DartsSync
var aim := DartAim.new()
var spot := Vector2.INF            ## wohin der Blick auf die Scheibe trifft (m), INF = daneben
## Prüfläufe drücken hier statt auf der Maus: {"use": bool, "aim": bool}
var bot := {}

var _ready_now := false
var _locked := true                ## Taste erst loslassen, dann zählt sie
var _down := false
var _captured := false
var _wait := 0.0
var _empty := 0.0
var _throws := 0
var _time := 0.0
var _zoom := 0.0
var _work := 0.0
var _held := Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3.ZERO)     ## Lage des letzten Pfeils in der Hand
var _flick := 0.0
var _my_turn := false
var _shown: ItemInstance


func _init(b: Blob, all: DartsSync) -> void:
	blob = b
	darts = all
	name = "Hand"
	process_priority = 1               # nach der Kamera (Blob) und der Malhand, vor dem Viewmodel


# --- Fragen anderer ------------------------------------------------------------------------

## Hält der Blob gerade einen Pfeil statt seines gewählten Gegenstands? Kurz nach dem Wurf ist die Hand leer.
func holds() -> bool:
	return _ready_now


func item() -> ItemInstance:
	return DartItem.item(blob.color) if _empty <= 0.0 else null


## Zielpunkt liegt an der Scheibe: Fadenkreuz und Hinweistext stören dann nur.
func aiming() -> bool:
	return _ready_now and spot.is_finite()


func quiet() -> bool:
	return aiming()


## Bedienung beim Zielen; steht unten im Bild, damit die Scheibe frei bleibt.
func hint() -> String:
	return tr("LMB: Hold and let go to throw · RMB: Steady") if aiming() and _throws < HINTS else ""


func takes_use() -> bool:
	return _ready_now


func look_factor() -> float:
	return lerpf(LOOK, LOOK_STEADY, aim.steady) if aiming() else 1.0


## Stelle auf der Scheibe, auf die der Pfeil gerade zeigt.
func point() -> Vector2:
	return spot + aim.offset


## Streuung um diese Stelle (m).
func spread() -> float:
	return aim.scatter(Vector2.RIGHT).x


# --- Ablauf --------------------------------------------------------------------------------

func _pressed(action: StringName) -> bool:
	if not bot.is_empty():
		return bool(bot.get(String(action), false))
	return Input.is_action_pressed(action)


func _free() -> bool:
	return blob.carried == null and blob.plug == null and blob.vehicle == null and not blob.is_ragdoll() \
		and (blob.input_enabled or not bot.is_empty()) and not blob.phone_open and not blob.mirror_view


func _process(delta: float) -> void:
	_time += delta
	_wait = maxf(_wait - delta, 0.0)
	_flick = maxf(_flick - delta / 0.22, 0.0)
	_announce()
	_ready_now = _free() and darts.shown.may_throw(darts.me()) and darts.waiting <= 0.0 \
		and DartLane.behind_line(darts.corner.to_board(blob.global_position))
	# Der Pfeil bleibt in der Hand, solange der eigene Wurf noch unterwegs ist und weitere folgen
	if not _ready_now and darts.waiting > 0.0 and darts.shown.darts_left() > 1 and _free():
		_ready_now = true
	_empty = maxf(_empty - delta, 0.0)
	var it := item() if _ready_now else null
	if it != _shown:
		_shown = it
		blob.show_held()
	if not _ready_now:
		_rest(delta)
		return
	_look()
	_press(delta)
	_view(delta)
	_reach(delta)


## Kurzer Hinweis, wenn man an der Reihe ist, auch wenn man gerade an der Theke steht.
func _announce() -> void:
	var now := darts.shown.playing() and darts.shown.state.is_turn(darts.me())
	if now and not _my_turn and darts.shown.state.players.size() > 1:
		Sfx.play("ui_notify", null, -6.0)
		if not DartLane.behind_line(darts.corner.to_board(blob.global_position)):
			darts.world.hud.toast(tr("Darts: your throw"), UiKit.BUTTER)
	_my_turn = now


func _look() -> void:
	var into := darts.corner.board.global_transform.affine_inverse()
	var cam := blob.camera.global_transform
	spot = DartLane.on_board(into * cam.origin, into.basis * -cam.basis.z)
	if spot.is_finite() and spot.length() > AIM_ROOM:
		spot = Vector2.INF


func _press(delta: float) -> void:
	var use := _pressed(&"use")
	var free_mouse := Input.mouse_mode == Input.MOUSE_MODE_CAPTURED or not bot.is_empty()
	if not use:
		_locked = false
	elif not _down and (not aiming() or not _captured or _wait > 0.0):
		_locked = true                 # neben der Scheibe gedrückt oder Fenster angeklickt: kein Wurf
	_down = use
	_captured = free_mouse
	if use and _locked:
		use = false
		aim.release()
	var gone := aim.step(delta, use and aiming(), _pressed(&"aim") and aiming(), blob.tipsy.aim_sway(_time))
	if gone and aiming() and _wait <= 0.0 and darts.waiting <= 0.0:
		_throw()
	elif gone:
		aim.release()


func _throw() -> void:
	var at := point() + aim.scatter(Vector2.from_angle(randf() * TAU) * sqrt(randf()))
	var from := darts.corner.to_board(blob.camera.global_transform * AT_THROWN)
	aim.release()
	_wait = NEXT_S
	_empty = NEW_DART
	_flick = 1.0
	_throws += 1
	darts.throw(from, at)


# --- Bild ----------------------------------------------------------------------------------

## Näher an die Scheibe. Nach dem Zielen holt der Blob das Blickfeld selbst zurück.
func _view(delta: float) -> void:
	_zoom = move_toward(_zoom, 1.0 if aiming() else 0.0, delta / 0.3)
	if _zoom > 0.0:
		blob.camera.fov = lerpf(blob.camera.fov, lerpf(ZOOM, ZOOM_STEADY, smoothstep(0.0, 1.0, aim.steady)), smoothstep(0.0, 1.0, _zoom))


func _rest(delta: float) -> void:
	spot = Vector2.INF
	aim.step(delta, false, false, Vector2.ZERO)
	aim.release()
	_locked = true
	_down = false
	_zoom = move_toward(_zoom, 0.0, delta / 0.3)
	if _work > 0.0:
		_work = move_toward(_work, 0.0, delta / 0.18)
		blob.viewmodel.work = smoothstep(0.0, 1.0, _work)


## Stelle vor der Kamera, die bei jedem Blickfeld gleich im Bild liegt: Der Arm streckt sich weiter.
func _place(at: Vector3) -> Vector3:
	return Vector3(at.x, at.y, at.z * tan(deg_to_rad(Blob.FOV * 0.5)) / tan(deg_to_rad(blob.camera.fov * 0.5)))


## Pfeil vor die Kamera halten, die Spitze zeigt auf den schwankenden Zielpunkt.
func _reach(delta: float) -> void:
	_work = move_toward(_work, 1.0 if aiming() else 0.0, delta / 0.2)
	blob.viewmodel.work = smoothstep(0.0, 1.0, _work)
	if not aiming():
		return
	var at := AT_REST.lerp(AT_PULL, smoothstep(0.0, 1.0, aim.pull)).lerp(AT_THROWN, sin(PI * _flick) if _flick > 0.0 else 0.0)
	# Ein neuer Pfeil kommt von unten herein
	at.y -= 0.16 * smoothstep(0.0, NEW_DART, _empty)
	at = _place(at)
	var goal := blob.camera.global_transform.affine_inverse() * darts.corner.to_world(point())
	# Schaft zeigt zurück zum Werfer und beim Ausholen etwas nach unten, der Unterarm kommt von rechts unten
	var shaft := (at - goal).normalized() + Vector3.DOWN * (0.10 + 0.22 * aim.pull)
	# Nach dem Wurf ist die Hand kurz leer: Dann bleibt sie, wie sie den letzten Pfeil hielt
	var now := blob.viewmodel.held_pose()
	if now != Transform3D():
		_held = now
	var basis := hand_turn(shaft, _held.basis.z)
	blob.viewmodel.work_pose = Transform3D(basis, at - basis * _held.origin)


## Drehung der Hand, in der ein Pfeil mit der Achse held (in der Hand) entlang shaft liegt und der Unterarm
## nach FOREARM zeigt. Liegt der Pfeil in der Hand genau längs, zählt nur seine Achse.
static func hand_turn(shaft: Vector3, held: Vector3) -> Basis:
	var axis := held.normalized() if held.length_squared() > 0.0001 else Vector3.LEFT
	if absf(axis.z) > 0.999:
		return GripSolver.frame(shaft, FOREARM) * GripSolver.frame(axis, Vector3.UP).transposed()
	return GripSolver.frame(shaft, FOREARM) * GripSolver.frame(axis, Vector3.BACK).transposed()
