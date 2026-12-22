class_name FunSync
extends Node
## Bar und Spiele über das Netz: Wer etwas bestellt, fragt den Host; der bucht das Geld ab und gibt das
## Glas heraus. Liegt als Kind „Fun“ unter der Welt, damit der Node-Pfad auf allen Rechnern gleich ist.

const BAR_REACH := 6.0         ## m vom Tresen; weiter weg wird niemand bedient (Prüfung auf dem Host)
const JUMP_GAP := 2.0          ## s zwischen zwei gewerteten Sprüngen

var world: Node
var _jumped_at := -INF


func _init(w: Node) -> void:
	world = w
	name = "Fun"


func me() -> int:
	return Net.my_id()


## Entscheidet dieser Rechner (Host oder ohne Netz)?
func decides() -> bool:
	return not Net.is_online() or Net.is_host()


# --- Bar ----------------------------------------------------------------------------------------

## Getränk bestellen. Das Glas kommt, sobald der Host bezahlt hat.
func order_drink(id: StringName) -> void:
	if decides():
		_serve(me(), id)
	else:
		_req_drink.rpc_id(1, id)


@rpc("any_peer", "call_remote", "reliable")
func _req_drink(id: StringName) -> void:
	if Net.is_host():
		_serve(multiplayer.get_remote_sender_id(), id)


func _serve(peer: int, id: StringName) -> void:
	var guest: Blob = world.blobs.get(peer)
	if Game.sim == null or guest == null:
		return
	var bar := BarCounter.serving(get_tree().get_nodes_in_group(BarCounter.GROUP), guest.global_position, BAR_REACH)
	if bar == null:
		return
	var r: Dictionary = Game.sim.order_drink(id)
	if r.ok:
		world.sync.give_item(peer, world.make_item(id))
		world.sync.fx_all(&"sound", bar.to_global(bar.middle), ["glass", -4.0, 1.0])
		Game.send_state()
	elif peer == me():
		_refused(r.reason)
	else:
		_refused.rpc_id(peer, r.reason)


@rpc("authority", "call_remote", "reliable")
func _refused(reason: String) -> void:
	Sfx.play("ui_deny", null, -4.0)
	if world.hud:
		world.hud.toast(tr(reason), Palette.ZONE)


# --- Park & Fly Open ----------------------------------------------------------------------------

## Ein Sprung ist gemessen (meldet nur, wer den Van gerechnet hat). Der Host wertet und sagt es allen.
func report_jump(result: Dictionary) -> void:
	if decides():
		_judge(me(), result)
	else:
		_req_jump.rpc_id(1, result)


@rpc("any_peer", "call_remote", "reliable")
func _req_jump(result: Dictionary) -> void:
	if Net.is_host():
		_judge(multiplayer.get_remote_sender_id(), result)


func _judge(peer: int, result: Dictionary) -> void:
	var course: JumpCourse = world.jump
	var now := Time.get_ticks_msec() / 1000.0
	if now - _jumped_at < JUMP_GAP or not JumpCourse.believable(result.get("meters"), world.van.global_position):
		return
	# Der Name gehört dem, der abgesprungen ist, auch wenn er unterwegs ausgestiegen ist
	var pilot := course.pilot if course.pilot != 0 else peer
	var kind := course.board.submit(Net.player_name(pilot), result, world.day_night.clock.day)
	if kind == &"":
		return
	_jumped_at = now
	var state := course.board.to_dict()
	course.show_jump(kind, state)
	if Net.is_online():
		_jumped.rpc(kind, state)


@rpc("authority", "call_remote", "reliable")
func _jumped(kind: StringName, state: Dictionary) -> void:
	world.jump.show_jump(kind, state)
