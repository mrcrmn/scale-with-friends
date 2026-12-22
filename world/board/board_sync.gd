class_name BoardSync
extends Node
## Alle Whiteboards der Welt und ihr Abgleich: Der Host nimmt Strichstücke an (BoardGate), legt ihre
## Reihenfolge fest und verteilt sie, dazu die Ablagen. Was jemand in der Hand hält, zeigt WorldSync.
## Eigenes ist sofort zu sehen und wird alle paar Bilder gebündelt verschickt. Liegt als Kind „Boards“
## unter der Welt, damit der Node-Pfad auf allen Rechnern gleich ist.

const CHECK_S := 0.5               ## so oft schaut der Host nach verlorenen Stiften
const NEAR := 10.0                 ## m; ein loser Stift gilt als bewacht, wenn jemand so nah ist
const AT_BOARD := 40.0             ## m; weiter weg vom Board ist ein Stift verschleppt
const LOST_Y := -20.0
const TIDY_FROM := 16 * 1024       ## ab dieser Größe wird Überwischtes aus dem Protokoll geräumt
const REASON_FULL := 1

var world: Node
var boards: Array[Whiteboard] = []
var gate := BoardGate.new()
var hand: BoardHand                ## Malhand des eigenen Blobs

var _uids := {}                    ## Host: Peer → uid von Stift oder Schwamm in seiner Hand
var _check := 0.0
var _tidy_at: Array[int] = []
var _tidy_task := -1
var _tidy_board := -1
var _tidy_stamp := 0
var _tidy_out: Array[PackedInt32Array] = []
var _stamp: Array[int] = []        ## zählt Leeren und Räumen; ein altes Ergebnis passt dann nicht mehr


func _init(w: Node) -> void:
	world = w
	name = "Boards"


func _ready() -> void:
	_place(&"garage", world.garage, Garage.BOARD, false)
	_place(&"hall", world.hall, Hall.BOARD, true)
	_place(&"bar", world.bar, Bar.BOARD, false)


func _exit_tree() -> void:
	if _tidy_task >= 0:
		WorkerThreadPool.wait_for_task_completion(_tidy_task)


func _place(key: StringName, parent: Node3D, at: Transform3D, wheels: bool) -> void:
	var b := Whiteboard.new(key, wheels, boards.size())
	b.boards = self
	b.transform = at
	boards.append(b)
	_tidy_at.append(TIDY_FROM)
	_stamp.append(0)
	parent.add_child(b)


## Neues Spiel oder alter Spielstand: Auf den Boards steht schon etwas (in der Sprache des Hosts).
func start_pictures() -> void:
	for b in boards:
		b.feed.log = BoardScript.start_picture(b.key, tr)
		b.repaint()


func board_at(i: int) -> Whiteboard:
	return boards[i] if i >= 0 and i < boards.size() else null


## Board, vor dem man hier am ehesten steht.
func nearest(point: Vector3) -> Whiteboard:
	var best := boards[0]
	for b in boards:
		if b.global_position.distance_to(point) < best.global_position.distance_to(point):
			best = b
	return best


func me() -> int:
	return Net.my_id()


func _online() -> bool:
	return Net.is_online()


func _decides() -> bool:
	return not _online() or Net.is_host()


## Pakete, die vor dem Snapshot kommen, stecken schon in ihm.
func _ready_for_news() -> bool:
	return world.sync.has_snapshot


func _process(delta: float) -> void:
	if hand == null and world.local_blob:
		hand = BoardHand.new(world.local_blob, self)
		add_child(hand)
		world.local_blob.board_hand = hand
	_check += delta
	if _check >= CHECK_S:
		if _decides():
			gate.tick(_check)
			_fetch_lost(_check)
		_check = 0.0
	if _tidy_task >= 0 and WorkerThreadPool.is_task_completed(_tidy_task):
		_finish_tidy()


# --- Malen ---------------------------------------------------------------------------------

## Vorgemerktes Stück des eigenen Stifts (BoardFeed.sketch) auf den Weg bringen.
func post(b: Whiteboard) -> void:
	if b.feed.sketch == null:
		return
	var p := b.feed.sketch
	var number := b.feed.post()
	if _decides():
		var own := BoardLog.unpack(BoardLog.pack_piece(p)) as Array
		_host_ink(me(), b, own[0], number)
	else:
		_req_ink.rpc_id(1, b.index, number, BoardLog.pack_piece(p))


@rpc("any_peer", "call_remote", "reliable")
func _req_ink(board: int, number: int, data: PackedByteArray) -> void:
	if not Net.is_host():
		return
	var peer := multiplayer.get_remote_sender_id()
	var b := board_at(board)
	# Ein Stück hat höchstens 64 Punkte, mehr Bytes liest hier niemand
	var list: Variant = BoardLog.unpack(data) if b and data.size() <= BoardLog.MAX_POINTS * 6 + 16 else null
	if list is Array and (list as Array).size() == 1:
		_host_ink(peer, b, list[0], number)
	else:
		_ink_denied.rpc_id(peer, board, number, 0)


func _host_ink(peer: int, b: Whiteboard, p: BoardLog.Piece, number: int) -> void:
	if p.begins():
		_close(peer)
	var verdict := gate.admit(peer, b.index, b.feed.log, p, _held(peer), b.to_board(_eye(peer))) if b.free_for(peer) else BoardGate.Verdict.REFUSED
	if verdict != BoardGate.Verdict.OK:
		_close(peer)
		var reason := REASON_FULL if verdict == BoardGate.Verdict.FULL else 0
		if peer == me():
			_denied(b, number, reason)
		else:
			_ink_denied.rpc_id(peer, b.index, number, reason)
		if reason == REASON_FULL:
			_tidy(b)
		return
	if _online():
		_ink.rpc(b.index, peer, number, BoardLog.pack_piece(p))
	_apply_ink(b, peer, number, [p] as Array[BoardLog.Piece])
	if p.ends() and b.feed.log.bytes > _tidy_at[b.index]:
		_tidy(b)


@rpc("authority", "call_remote", "reliable")
func _ink(board: int, author: int, number: int, data: PackedByteArray) -> void:
	var b := board_at(board)
	var list: Variant = BoardLog.unpack(data)
	if _ready_for_news() and b and list is Array:
		_apply_ink(b, author, number, list)


func _apply_ink(b: Whiteboard, author: int, number: int, pieces: Array[BoardLog.Piece]) -> void:
	b.commit(pieces, number if author == me() else 0)
	if author != me():
		_show_stroke(b, author, pieces)


@rpc("authority", "call_remote", "reliable")
func _ink_denied(board: int, number: int, reason: int) -> void:
	var b := board_at(board)
	if b:
		_denied(b, number, reason)


func _denied(b: Whiteboard, number: int, reason: int) -> void:
	b.refuse(number)
	if hand and hand.board == b:
		hand.interrupt()
	if reason == REASON_FULL and world.hud:
		world.hud.toast(tr("No room left on this board. Time for the sponge!"), Palette.LED_YELLOW)


## Angefangener Strich, der nicht weitergeht (Abgang, Ablehnung, neuer Strich): für alle abschließen.
func _close(peer: int) -> void:
	var rest := gate.close(peer)
	if rest.is_empty():
		return
	var b := board_at(rest[0])
	var p: BoardLog.Piece = rest[1]
	if _online():
		_ink.rpc(b.index, peer, 0, BoardLog.pack_piece(p))
	_apply_ink(b, peer, 0, [p] as Array[BoardLog.Piece])


## Zeit ist um (Host): Was der Zeichner gerade malt, endet hier.
func end_stroke(peer: int) -> void:
	_close(peer)


## Mitspieler beim Malen: Arm zum Strich, Geräusch nach Tempo.
func _show_stroke(b: Whiteboard, author: int, pieces: Array[BoardLog.Piece]) -> void:
	var arm := _arm(author)
	for p in pieces:
		if p.at.is_empty():
			if arm and p.ends():
				arm.lift_off()
			continue
		var way := 0.0
		for i in range(1, p.at.size()):
			way += p.at[i].distance_to(p.at[i - 1])
		b.scratch(p.at[-1], p.is_wipe(), way * BoardLog.STEP / BoardHand.SEND_S)
		if arm:
			arm.aim(b, p.at[-1])
			if p.ends():
				arm.lift_off()


func _blob(peer: int) -> Blob:
	var b: Variant = world.blobs.get(peer)
	return b if is_instance_valid(b) else null


## Malarm dieses Spielers; er entsteht mit dem ersten Strich.
func _arm(peer: int) -> BoardArm:
	var blob := _blob(peer)
	if blob == null or blob.visual == null:
		return null
	if blob.visual.board_arm == null:
		blob.visual.board_arm = BoardArm.new(blob.visual)
	return blob.visual.board_arm


func _eye(peer: int) -> Vector3:
	var b := _blob(peer)
	return b.global_position + Vector3.UP * Blob.EYE_HEIGHT if b else Vector3.INF


# --- Alles wischen -------------------------------------------------------------------------

func wipe_all(b: Whiteboard) -> void:
	if _decides():
		_host_wipe(me(), b)
	else:
		_req_wipe.rpc_id(1, b.index)


@rpc("any_peer", "call_remote", "reliable")
func _req_wipe(board: int) -> void:
	if Net.is_host() and board_at(board):
		_host_wipe(multiplayer.get_remote_sender_id(), board_at(board))


func _host_wipe(peer: int, b: Whiteboard) -> void:
	var eye := b.to_board(_eye(peer))
	var near := eye.distance_to(Vector3(clampf(eye.x, 0, Whiteboard.FACE.x), clampf(eye.y, 0, Whiteboard.FACE.y), 0))
	if not (BoardLog.WIPE in _held(peer)) or eye.z < 0.0 or near > BoardGate.REACH or b.sweeping() or not b.free_for(peer):
		return
	clean(b, peer)


## Board für alle leeren; geprüft ist schon (Host).
func clean(b: Whiteboard, peer: int) -> void:
	gate.board_cleared(b.index)
	_stamp[b.index] += 1
	_tidy_at[b.index] = TIDY_FROM
	if _online():
		_wiped.rpc(b.index, peer)
	_apply_wipe(b, peer)


@rpc("authority", "call_remote", "reliable")
func _wiped(board: int, author: int) -> void:
	if _ready_for_news() and board_at(board):
		_apply_wipe(board_at(board), author)


func _apply_wipe(b: Whiteboard, author: int) -> void:
	b.wipe()
	if hand and hand.board == b:
		hand.interrupt()
	var arm := _arm(author)
	if arm:
		arm.sweep(b)


# --- Aufräumen -----------------------------------------------------------------------------

## Überwischtes aus dem Protokoll nehmen. Rechnen darf ein Thread, die anderen bekommen die Nummern.
func _tidy(b: Whiteboard) -> void:
	if _tidy_task >= 0:
		return
	_tidy_board = b.index
	_tidy_stamp = _stamp[b.index]
	_tidy_out = []
	var data := b.feed.log.pack()
	var into := _tidy_out
	_tidy_task = WorkerThreadPool.add_task(func() -> void: into.append(BoardLog.spare(data)), false, "Whiteboard aufräumen")


func _finish_tidy() -> void:
	WorkerThreadPool.wait_for_task_completion(_tidy_task)
	_tidy_task = -1
	var b := boards[_tidy_board]
	if _tidy_stamp == _stamp[b.index] and not _tidy_out[0].is_empty():
		_stamp[b.index] += 1
		b.feed.log.drop(_tidy_out[0])
		if _online():
			_tidied.rpc(b.index, _tidy_out[0])
	_tidy_at[b.index] = maxi(TIDY_FROM, b.feed.log.bytes * 3 / 2)


@rpc("authority", "call_remote", "reliable")
func _tidied(board: int, indices: PackedInt32Array) -> void:
	if _ready_for_news() and board_at(board):
		board_at(board).feed.log.drop(indices)


# --- Stifte und Schwamm --------------------------------------------------------------------

## Vom Platz nehmen. Liegt schon ein Werkzeug in der Hand, geht das gleich zurück.
func take(b: Whiteboard, slot: int) -> void:
	var blob: Blob = world.local_blob
	var inv := blob.inventory
	var held := inv.selected_item()
	var back := held.uid if held and held.data is BoardToolData else 0
	if back == 0 and not inv.can_add(ItemDB.get_item(BoardTray.SLOTS[slot])):
		world.hud.toast(tr("Your pockets are full."), Palette.LED_YELLOW)
		Sfx.play("ui_deny", null, -8.0)
		return
	if back != 0:
		inv.remove_uid(back)
	hand.expect(BoardTray.SLOTS[slot])
	blob.viewmodel.poke(0.8)
	Sfx.play("pop", b.to_global(Vector3(0, Whiteboard.TRAY_TOP, 0.05)), -8.0, 1.5)
	if _decides():
		_host_take(me(), b, slot, back)
	else:
		_req_take.rpc_id(1, b.index, slot, back)


## Zurück auf die Ablage. Gehört der Stift zum anderen Board, tauschen die beiden.
func put(b: Whiteboard, it: ItemInstance) -> void:
	var blob: Blob = world.local_blob
	blob.inventory.remove_uid(it.uid)
	blob.viewmodel.poke(0.6)
	Sfx.play("clack", b.to_global(Vector3(0, Whiteboard.TRAY_TOP, 0.05)), -12.0, 1.5)
	if _decides():
		_host_put(me(), b, it.uid)
	else:
		_req_put.rpc_id(1, b.index, it.uid)


@rpc("any_peer", "call_remote", "reliable")
func _req_take(board: int, slot: int, back: int) -> void:
	if Net.is_host() and board_at(board):
		_host_take(multiplayer.get_remote_sender_id(), board_at(board), slot, back)


@rpc("any_peer", "call_remote", "reliable")
func _req_put(board: int, uid: int) -> void:
	if Net.is_host() and board_at(board):
		_host_put(multiplayer.get_remote_sender_id(), board_at(board), uid)


func _host_take(peer: int, b: Whiteboard, slot: int, back: int) -> void:
	if back != 0:
		_host_put(peer, b, back)
	if not b.tray.is_home(slot) or _eye(peer).distance_to(b.global_position) > BoardGate.REACH:
		return
	var it: ItemInstance = world.make_item(BoardTray.SLOTS[slot])
	b.tray.give(slot, it.uid)
	_send_tray(b)
	world.sync.give_item(peer, it)


func _host_put(peer: int, b: Whiteboard, uid: int) -> void:
	var home := _home_of(uid)
	if home == null or world.prop(uid) != null:
		return
	for other: int in _uids:
		if other != peer and _uids[other] == uid:
			return                         # hat gerade jemand anderes in der Hand
	var slot := home.tray.slot_of(uid)
	if home != b and not b.tray.is_home(slot):
		BoardTray.swap(b.tray, home.tray, slot)
		_send_tray(b)
	else:
		home.tray.take_back(uid)
	_send_tray(home)


## Board, das dieses Exemplar vermisst, oder null.
func _home_of(uid: int) -> Whiteboard:
	for b in boards:
		if b.tray.slot_of(uid) >= 0:
			return b
	return null


func _send_tray(b: Whiteboard) -> void:
	b.refresh_tray()
	if _online():
		_tray.rpc(b.index, b.tray.out)


@rpc("authority", "call_remote", "reliable")
func _tray(board: int, out: PackedInt64Array) -> void:
	var b := board_at(board)
	if _ready_for_news() and b:
		b.tray.set_all(out)
		b.refresh_tray()


## Der eigene Blob hält jetzt dieses Werkzeug (null = keins mehr).
func hold(it: ItemInstance) -> void:
	var uid := it.uid if it else 0
	var tool := (it.data as BoardToolData).ink if it else -1
	if _decides():
		_host_hold(me(), uid, tool)
	else:
		_req_hold.rpc_id(1, uid, tool)


@rpc("any_peer", "call_remote", "reliable")
func _req_hold(uid: int, tool: int) -> void:
	if Net.is_host():
		_host_hold(multiplayer.get_remote_sender_id(), uid, tool)


## Nur echte, ausgegebene Exemplare zählen, und jedes nur in einer Hand.
func _host_hold(peer: int, uid: int, tool: int) -> void:
	var home := _home_of(uid)
	if home == null or home.tray.slot_of(uid) != tool or world.prop(uid) != null:
		uid = 0
	for other: int in _uids.keys():
		if other != peer and uid != 0 and _uids[other] == uid:
			_uids.erase(other)
	if uid == 0:
		_uids.erase(peer)
	else:
		_uids[peer] = uid
	_close(peer)


## Werkzeuge, die der Host diesem Spieler abnimmt.
func _held(peer: int) -> Array:
	var uid: int = _uids.get(peer, 0)
	var home := _home_of(uid)
	return [home.tray.slot_of(uid)] if home and world.prop(uid) == null else []


# --- Verlorenes ----------------------------------------------------------------------------

func _fetch_lost(delta: float) -> void:
	for b in boards:
		for slot in BoardTray.SLOTS.size():
			var uid := b.tray.out[slot]
			if uid != 0 and b.tray.tick(slot, _whereabouts(uid, b), delta):
				_bring_home(b, uid)


func _whereabouts(uid: int, b: Whiteboard) -> BoardTray.Where:
	var p: Prop = world.prop(uid)
	if p:
		if p.global_position.y < LOST_Y:
			return BoardTray.Where.LOST
		for blob: Variant in world.blobs.values():
			if is_instance_valid(blob) and (blob as Blob).global_position.distance_to(p.global_position) < NEAR:
				return BoardTray.Where.LOOSE
		return BoardTray.Where.ALONE
	var owner_id := _owner_of(uid)
	if owner_id == 0:
		return BoardTray.Where.GONE
	var holder := _blob(owner_id)
	return BoardTray.Where.HELD if holder and holder.global_position.distance_to(b.global_position) < AT_BOARD else BoardTray.Where.FAR


## Spieler, der dieses Exemplar bei sich hat, 0 = keiner. Inventare der Gäste kennt der WorldSaver.
func _owner_of(uid: int) -> int:
	for peer: int in _uids:
		if _uids[peer] == uid and _blob(peer):
			return peer
	if world.local_blob and world.local_blob.inventory.find_uid(uid):
		return me()
	for peer: int in Net.players:
		if peer != me() and _in_dict(world.saver.inventory_for(peer), uid):
			return peer
	return 0


static func _in_dict(inv: Dictionary, uid: int) -> bool:
	for e: Variant in (inv.get("hotbar", []) as Array) + (inv.get("backpack", []) as Array):
		if e is Dictionary and int((e as Dictionary).get("uid", 0)) == uid:
			return true
	return false


## Exemplar aus der Welt nehmen, der Stift liegt wieder auf der Ablage.
func _bring_home(b: Whiteboard, uid: int) -> void:
	var p: Prop = world.prop(uid)
	if p:
		world.remove_prop(p)
	b.tray.take_back(uid)
	_send_tray(b)
	_drop_uid(uid)
	if _online():
		_revoke.rpc(uid)


@rpc("authority", "call_remote", "reliable")
func _revoke(uid: int) -> void:
	_drop_uid(uid)


func _drop_uid(uid: int) -> void:
	var blob: Blob = world.local_blob
	var it := blob.inventory.find_uid(uid) if blob else null
	if it:
		blob.inventory.remove_uid(uid)
		world.hud.toast(tr("%s got homesick and is back at its board.") % tr(it.data.display_name))


# --- Spielstand, Beitritt, Abgang ----------------------------------------------------------

## Stand aller Boards für Spielstand und Snapshot.
func state() -> Dictionary:
	var list := []
	for b in boards:
		list.append({"key": String(b.key), "out": Array(b.tray.out), "ink": b.feed.log.to_text()})
	return {"list": list}


## Stand übernehmen (fremde Daten, also vorsichtig). Fehlt ein Board, bleibt es beim Startbild.
func apply_state(d: Variant) -> void:
	var list: Variant = (d as Dictionary).get("list") if d is Dictionary else null
	if not (list is Array):
		return
	for e: Variant in list:
		if not (e is Dictionary):
			continue
		for b in boards:
			if String(b.key) != str((e as Dictionary).get("key", "")):
				continue
			var fresh := BoardFeed.new()
			if not fresh.log.from_text(str(e.get("ink", ""))):
				push_warning("Whiteboard %s: Bild nicht lesbar" % b.key)
			b.feed = fresh
			_stamp[b.index] += 1
			var out := PackedInt64Array()
			for uid: Variant in (e.get("out", []) as Array if e.get("out") is Array else []):
				out.append(int(uid) if uid is int or uid is float else 0)
			b.tray.set_all(out)
			b.refresh_tray()
			b.repaint()


## Gibt es dieses Exemplar noch? Stifte, die inzwischen zurück auf der Ablage liegen, gelten nicht mehr.
func is_real(item: Variant) -> bool:
	if not (item is Dictionary) or not (ItemDB.get_item(StringName(str((item as Dictionary).get("id", "")))) is BoardToolData):
		return true
	return _home_of(int((item as Dictionary).get("uid", 0))) != null


## Gemerktes Inventar ohne solche Stifte.
func clean_inventory(inv: Dictionary) -> Dictionary:
	if inv.is_empty():
		return inv
	var out := inv.duplicate()
	out.hotbar = (inv.get("hotbar", []) as Array).map(func(e: Variant) -> Variant: return e if is_real(e) else {})
	out.backpack = (inv.get("backpack", []) as Array).filter(is_real)
	return out


func host_player_left(peer: int) -> void:
	_close(peer)
	gate.forget(peer)
	_uids.erase(peer)
