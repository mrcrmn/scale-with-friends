class_name PitchTable
extends Node
## Pitch & Guess an den Whiteboards: Mitmachen und Starten mit X am Board, Raten mit 1–6. Der Host
## führt die Partie (PitchRound), räumt das Board dafür frei und hängt danach das alte Bild wieder auf.
## Er schickt jedem Spieler nur, was der wissen darf (PitchRound.view): Den Begriff bekommt vor der
## Auflösung allein der Zeichner. Kennt nur die Liste in BoardSync, keine einzelnen Plätze.
## Liegt als Kind „Pitch“ unter der Welt, damit der Node-Pfad auf allen Rechnern gleich ist.

enum Wish { JOIN, START, LEAVE }

const S := PitchRound.Stage
const REACH := 6.0                 ## m vom Board: so nah muss man sein, um mitzumachen …
const AWAY := 11.0                 ## … und wer weiter weg geht …
const AWAY_S := 5.0                ## … steigt nach dieser Zeit aus
const PEN_REACH := 2.6             ## m; näher am Board bekommt der Zeichner seinen Stift in die Hand
const SURE_S := 2.5                ## zweimal X in dieser Zeit steigt mitten in der Partie aus
const HURRY_S := 10.0

var world: Node
var match_round: PitchRound        ## nur auf dem Host, solange jemand am Tisch ist
var board := -1                    ## Nummer des Boards, −1 = es wird nirgends gespielt
var seen := {}                     ## was dieser Rechner von der Partie weiß (PitchRound.view)
var clock := 0.0                   ## Restzeit, läuft zwischen zwei Nachrichten selbst weiter
var picked := -1                   ## mit Mausrad oder Schultertasten markierte Antwort
var last_guess := -1               ## eigene letzte Antwort in diesem Zug
var card: PitchCard
var fest: PitchFest                ## Klang und Konfetti
var names := {}                    ## Mitspieler ohne eigenen Rechner (Bot): Peer → [Name, Farbe]
var watcher := Callable()          ## Prüfläufe: bekommt jede Nachricht über die Partie

var _before: Variant = null        ## Host: Bild von vorher (BoardLog.to_text), null = Board gehört allen
var _dirty := false
var _away := {}                    ## Host: Peer → s außer Reichweite
var _want_pen := false
var _lent := false                 ## der Stift in der Hand kam vom Spiel
var _sure := 0.0
var _tick := 0
var _scroll := ScrollStepper.new()


func _init(w: Node) -> void:
	world = w
	name = "Pitch"
	fest = PitchFest.new(self)


func me() -> int:
	return Net.my_id()


func decides() -> bool:
	return not Net.is_online() or Net.is_host()


# --- Auskunft -----------------------------------------------------------------------------------

func stage() -> int:
	return seen.get("stage", S.LOBBY)


func live() -> bool:
	return stage() in [S.READY, S.DRAW, S.REVEAL]


func players() -> Array:
	return seen.get("players", [])


func plays(peer: int) -> bool:
	return peer in players()


func draws(peer: int) -> bool:
	return live() and seen.get("drawer", 0) == peer


## Darf ich gerade raten?
func may_guess() -> bool:
	return stage() == S.DRAW and plays(me()) and not draws(me()) and not (me() in seen.get("solved", [])) \
		and not (me() in seen.get("out", []))


## Zahlentasten gehören dem Spiel, solange man mitspielt und nicht selbst malt: Auch wer schon geraten
## hat oder zu früh drückt, wechselt damit nicht aus Versehen das Werkzeug.
func takes_keys() -> bool:
	return live() and plays(me()) and not draws(me())


func place() -> Whiteboard:
	return world.boards.board_at(board)


func name_of(peer: int) -> String:
	return names[peer][0] if names.has(peer) else Net.player_name(peer)


func color_of(peer: int) -> Color:
	return names[peer][1] if names.has(peer) else Net.player_color(peer)


## Steht der eigene Blob so nah, dass er als Zuschauer etwas davon hat?
func in_sight() -> bool:
	return place() != null and _far(me(), place()) < AWAY


func leaving() -> bool:
	return _sure > 0.0


## Zeile am Board für jemanden, der davorsteht ("" = nichts zu tun).
func prompt(b: Whiteboard) -> String:
	if board >= 0 and board != b.index:
		return ""
	if plays(me()):
		return ""                          # was X jetzt tut, steht auf der Karte
	if players().is_empty():
		return tr("X: Pitch & Guess")
	return tr("X: Join Pitch & Guess") if players().size() < 4 else tr("Pitch & Guess (full)")


# --- Wünsche des eigenen Blobs ------------------------------------------------------------------

## X an diesem Board.
func use(b: Whiteboard) -> void:
	if plays(me()):
		press()
	else:
		_ask(b.index, Wish.JOIN)


## X als Mitspieler: starten, Revanche oder aussteigen.
func press() -> void:
	if live():
		if leaving():
			_sure = 0.0
			_ask(board, Wish.LEAVE)
		else:
			_sure = SURE_S
			_show_card()
	else:
		_ask(board, Wish.START if players().size() > 1 else Wish.LEAVE)


func guess(option: int) -> void:
	if not may_guess() or option in seen.get("wrong", []) or option >= (seen.options as Array).size():
		return
	last_guess = option
	picked = -1
	if decides():
		_host_guess(me(), seen.turn, option)
	else:
		_req_guess.rpc_id(1, seen.turn, option)


func _ask(index: int, wish: Wish) -> void:
	if decides():
		_host_wish(me(), index, wish)
	else:
		_req_wish.rpc_id(1, index, wish)


## Vor der Hotbar: 1–6 rät, Mausrad oder Schultertasten markieren, LMB bestätigt. X gehört dem Spiel.
func _input(event: InputEvent) -> void:
	if not plays(me()) or not _hands_free():
		return
	var mine := false
	if event.is_action_pressed("inspect"):
		press()
		mine = true
	elif takes_keys():
		for i in PitchDeck.OPTIONS:
			if event.is_action_pressed("slot_%d" % (i + 1)):
				guess(i)
				mine = true
		for dir: int in [1, -1]:
			if event.is_action_pressed("slot_next" if dir > 0 else "slot_prev"):
				_pick(event, dir)
				mine = true
		if event.is_action_pressed("use") and picked >= 0:
			guess(picked)
			mine = true
	if mine:
		get_viewport().set_input_as_handled()


func _hands_free() -> bool:
	var b: Blob = world.local_blob
	return b != null and b.input_enabled and not b.phone_open and b.vehicle == null


func _pick(event: InputEvent, dir: int) -> void:
	if event is InputEventMouseButton:
		dir = _scroll.feed(dir, (event as InputEventMouseButton).factor, Time.get_ticks_msec() / 1000.0)
	if dir == 0 or not may_guess():
		return
	for i in PitchDeck.OPTIONS:
		picked = posmod((picked if picked >= 0 or dir > 0 else 0) + dir, PitchDeck.OPTIONS)
		if not (picked in seen.get("wrong", [])):
			break
	Sfx.play("ui_hover", null, -4.0)
	_show_card()


# --- Host: Partie führen ------------------------------------------------------------------------

@rpc("any_peer", "call_remote", "reliable")
func _req_wish(index: int, wish: int) -> void:
	if Net.is_host():
		_host_wish(multiplayer.get_remote_sender_id(), index, wish)


@rpc("any_peer", "call_remote", "reliable")
func _req_guess(turn: int, option: int) -> void:
	if Net.is_host():
		_host_guess(multiplayer.get_remote_sender_id(), turn, option)


func _host_wish(peer: int, index: int, wish: int) -> void:
	if wish == Wish.JOIN:
		var b: Whiteboard = world.boards.board_at(index)
		if b == null or not b.visible or _far(peer, b) > REACH:
			return
		if match_round == null:
			match_round = PitchRound.new()
			match_round.stage_changed.connect(_host_stage)
			match_round.changed.connect(func() -> void: _dirty = true)
		if match_round.empty():
			board = index
		if board == index:
			match_round.join(peer)
			_away.erase(peer)
	elif match_round and match_round.game.has(peer):
		if wish == Wish.START:
			match_round.start()
		elif wish == Wish.LEAVE:
			match_round.leave(peer)
	_publish()


func _host_guess(peer: int, turn: int, option: int) -> void:
	if match_round:
		match_round.guess(peer, turn, option)
		_publish()


func host_player_left(peer: int) -> void:
	_away.erase(peer)
	if match_round:
		match_round.leave(peer)
		_publish()


## Board zum Stand der Partie: freiräumen, dem Zeichner geben, sperren, zurückgeben.
func _host_stage(to: PitchRound.Stage) -> void:
	var b := place()
	if b == null:
		return
	match to:
		S.READY:
			if _before == null:
				_before = b.feed.log.to_text()
			world.boards.clean(b, match_round.drawer)
		S.REVEAL, S.OVER:
			world.boards.end_stroke(match_round.drawer)
		S.LOBBY:
			if _before != null:
				world.boards.end_stroke(match_round.drawer)
				if Net.is_online():
					_hang.rpc(board, _before)
				_hang(board, _before)
				_before = null
	_reserve(b, to, match_round.drawer)
	_dirty = true


## Wer auf dieses Board malen darf: im Spiel nur der Zeichner und nur in seiner Zeit.
func _reserve(b: Whiteboard, at_stage: int, drawer: int) -> void:
	b.artist = -1 if at_stage == S.LOBBY else drawer if at_stage == S.DRAW else 0
	var hand: BoardHand = world.boards.hand
	if hand and hand.board == b and not b.free_for(me()):
		hand.interrupt()


## Altes Bild zurück aufs Board.
@rpc("authority", "call_remote", "reliable")
func _hang(index: int, ink: String) -> void:
	var b: Whiteboard = world.boards.board_at(index)
	if b and _ready_for_news():
		world.boards.apply_state({"list": [{"key": String(b.key), "ink": ink}]})


func _process(delta: float) -> void:
	if match_round:
		match_round.step(delta)
		_watch_distance(delta)
		if _dirty:
			_publish()
	if board < 0:
		return
	clock = maxf(clock - delta, 0.0)
	if _sure > 0.0:
		_sure -= delta
		if _sure <= 0.0:
			_show_card()
	var second := ceili(clock)
	if second != _tick:
		_tick = second
		if stage() == S.DRAW and plays(me()):
			fest.tick(second)
	if _want_pen:
		_hand_pen()


## Wer weggeht oder wegfährt, spielt nicht mehr mit.
func _watch_distance(delta: float) -> void:
	var b := place()
	if b == null:
		return
	for peer: int in match_round.game.players.duplicate():
		_away[peer] = _away.get(peer, 0.0) + delta if _far(peer, b) > AWAY else 0.0
		if _away[peer] > AWAY_S:
			_away.erase(peer)
			match_round.leave(peer)


func _far(peer: int, b: Whiteboard) -> float:
	var blob: Variant = world.blobs.get(peer)
	return (blob as Node3D).global_position.distance_to(b.global_position) if is_instance_valid(blob) else INF


# --- Netz ---------------------------------------------------------------------------------------

## Jedem Rechner seine eigene Sicht schicken.
func _publish() -> void:
	_dirty = false
	if match_round.empty():
		board = -1
	for peer: int in Net.players:
		if peer != me():
			_send(peer, board, match_round.view(peer))
	_apply(board, match_round.view(me()))


## Einziger Weg, auf dem etwas über die Partie das Haus verlässt.
func _send(peer: int, index: int, view: Dictionary) -> void:
	_news.rpc_id(peer, index, view)


@rpc("authority", "call_remote", "reliable")
func _news(index: int, view: Dictionary) -> void:
	if watcher.is_valid():
		watcher.call(view)
	if _ready_for_news():
		_apply(index, view)


## Pakete, die vor dem Snapshot kommen, stecken schon in ihm.
func _ready_for_news() -> bool:
	return decides() or world.sync.has_snapshot


## Für den Snapshot eines neuen Spielers.
func snapshot_for(peer: int) -> Dictionary:
	return {"board": board, "view": match_round.view(peer)} if match_round and board >= 0 else {}


func apply_snapshot(d: Variant) -> void:
	if d is Dictionary and (d as Dictionary).get("view") is Dictionary:
		_apply(int(d.get("board", -1)), d.view, true)


## Stand der Boards für den Spielstand: Mitten im Spiel zählt das Bild von vorher.
func original(state: Dictionary) -> Dictionary:
	if _before != null:
		for e: Dictionary in state.get("list", []):
			if e.key == String(place().key):
				e.ink = _before
	return state


func _apply(index: int, view: Dictionary, quiet := false) -> void:
	var was := seen
	var old := place()
	seen = view
	clock = view.time
	if old and old.index != index:
		_reserve(old, S.LOBBY, 0)
	board = index
	if place():
		_reserve(place(), stage(), view.drawer)
	if was.get("turn") != view.get("turn") or was.get("stage") != view.get("stage"):
		picked = -1
		_sure = 0.0
	if was.get("turn") != view.get("turn"):
		last_guess = -1
		_want_pen = draws(me())
	if not quiet and (plays(me()) or was.get("players", []).has(me()) or in_sight()):
		fest.react(was)
	if _lent and not draws(me()):
		_return_pen(old)
	_show_card()


## Karte aufstellen, sobald der eigene Blob da ist. hidden: Laptop, Telefon und Minigame gehen vor;
## das Zeugnis eines Modells wartet, bis die Partie vorbei ist, denn es läge an derselben Stelle.
func show_card(hidden: Callable) -> void:
	card = PitchCard.new(self, hidden)
	world.add_child(card)
	add_child(PitchGhost.new(self))
	world.bench_card.blocked = func() -> bool: return hidden.call() or card.showing()


func _show_card() -> void:
	if card:
		card.show_table()


# --- Stift --------------------------------------------------------------------------------------

## Der Zeichner soll nicht erst suchen: Steht er am Board, liegt ein Stift in seiner Hand.
func _hand_pen() -> void:
	var blob: Blob = world.local_blob
	var b := place()
	if blob == null or b == null or blob.carried or not (stage() in [S.READY, S.DRAW]) or _far(me(), b) > PEN_REACH:
		return
	_want_pen = false
	if _is_pen(blob.inventory.selected_item()):
		return
	for i in blob.inventory.hotbar.size():
		if _is_pen(blob.inventory.hotbar[i]):
			blob.inventory.select(i)
			return
	var slot := b.first_pen()
	if slot >= 0:
		_lent = true
		world.boards.take(b, slot)


static func _is_pen(it: ItemInstance) -> bool:
	return it != null and it.data is BoardToolData and not (it.data as BoardToolData).is_wipe()


## Nach dem eigenen Zug liegt der geliehene Stift wieder auf der Ablage, der Nächste braucht ihn.
func _return_pen(b: Whiteboard) -> void:
	_lent = false
	var blob: Blob = world.local_blob
	if blob == null or b == null or _far(me(), b) > REACH:
		return
	for it in blob.inventory.all_items():
		if _is_pen(it):
			world.boards.put(b, it)
			return
