class_name FunSync
extends Node
## Bar und Spiele über das Netz: Wer etwas bestellt, fragt den Host; der bucht das Geld ab und gibt das
## Glas heraus. Liegt als Kind „Fun“ unter der Welt, damit der Node-Pfad auf allen Rechnern gleich ist.

const BAR_REACH := 6.0         ## m vom Tresen; weiter weg wird niemand bedient (Prüfung auf dem Host)

var world: Node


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
	var bar: Node3D = world.casino
	if Game.sim == null or guest == null or guest.global_position.distance_to(bar.to_global(BarCounter.MIDDLE)) > BAR_REACH:
		return
	var r: Dictionary = Game.sim.order_drink(id)
	if r.ok:
		world.sync.give_item(peer, world.make_item(id))
		world.sync.fx_all(&"sound", bar.to_global(BarCounter.MIDDLE), ["glass", -4.0, 1.0])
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
