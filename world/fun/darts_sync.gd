class_name DartsSync
extends Node
## Dart in der Bar über das Netz: Wer mitmacht oder wirft, fragt den Host; der prüft Zug, Abstand und
## Takt, zählt und sagt es allen. Liegt als Kind „Darts“ unter der Welt, damit der Node-Pfad auf allen
## Rechnern gleich ist. Gezeigt wird überall erst, wenn der Pfeil angekommen ist: Neuigkeiten stehen
## dafür in einer Schlange, `shown` ist der Stand auf der Tafel.

const JOIN_REACH := 9.0            ## m von der Scheibe; weiter weg macht niemand mit
const FAR := 15.0                  ## … und wer so weit weggeht, ist raus
const CHECK_S := 0.5
const HAND_REACH := 2.6            ## m vom Werfer, so weit weg darf der Pfeil starten
const PATIENCE := 2.0              ## s auf Antwort des Hosts, dann darf man wieder werfen
const BODY_RADIUS := 0.60          ## sichtbarer Bauch, etwas schmaler als die Kollision
const BODY_HEIGHT := 1.95

var world: Node
var game := DartMatch.new()        ## gilt nur auf dem Host
var shown := DartMatch.new()       ## was Tafel, Scheibe und HUD zeigen
var records := DartRecords.new()
var corner: DartsCorner
var hand: DartHand
var waiting := 0.0                 ## > 0: eigener Wurf ist unterwegs zum Host

var _news: Array[Dictionary] = []  ## {throw, state, t}
var _launched := -INF              ## wann der eigene Pfeil losflog (s)
var _time := 0.0
var _check := 0.0


func _init(w: Node) -> void:
	world = w
	name = "Darts"


func _ready() -> void:
	corner = DartsCorner.new(self)
	world.bar.inside().add_child(corner)


func me() -> int:
	return Net.my_id()


## Entscheidet dieser Rechner (Host oder ohne Netz)?
func decides() -> bool:
	return not Net.is_online() or Net.is_host()


func _process(delta: float) -> void:
	_time += delta
	waiting = maxf(waiting - delta, 0.0)
	if hand == null and world.local_blob:
		hand = DartHand.new(world.local_blob, self)
		add_child(hand)
		world.local_blob.darts = hand
	if decides():
		if game.step(delta):
			_tell({})
		_check += delta
		if _check >= CHECK_S:
			_check = 0.0
			_drop_absent()
	if shown.rest <= 0.0:
		shown.state.step(delta)        # nur die Uhr zum Anzeigen; der Zug wechselt erst mit dem Host
	_read_news(delta)


# --- Mitmachen ----------------------------------------------------------------------------------

## what: „join“, „start“ (auch Revanche) oder „leave“
func ask(what: StringName) -> void:
	if decides():
		_do(me(), what)
	else:
		_req.rpc_id(1, what)


@rpc("any_peer", "call_remote", "reliable")
func _req(what: StringName) -> void:
	if Net.is_host():
		_do(multiplayer.get_remote_sender_id(), what)


func _do(peer: int, what: StringName) -> void:
	var done := false
	match what:
		&"join":
			done = _distance(peer) < JOIN_REACH and game.join(peer)
		&"start":
			done = game.state.has(peer) and game.start()
		&"leave":
			done = game.state.has(peer)
			game.leave(peer)
	if done:
		_tell({"sound": "ui_toggle" if what != &"start" else "bell"})


func host_player_left(peer: int) -> void:
	if game.state.has(peer):
		game.leave(peer)
		_tell({})


## Wer aus der Bar geht, einsteigt und wegfährt oder verschwindet, hält die anderen nicht auf.
func _drop_absent() -> void:
	for peer in game.state.players.duplicate():
		if _distance(peer) > FAR:
			game.leave(peer)
			_tell({})


func _distance(peer: int) -> float:
	var b: Blob = world.blobs.get(peer)
	return b.global_position.distance_to(corner.board.global_position) if b else INF


# --- Werfen -------------------------------------------------------------------------------------

## Eigener Wurf: fliegt sofort los, gezählt wird beim Host. from und at in Koordinaten der Scheibe.
func throw(from: Vector3, at: Vector2) -> void:
	waiting = PATIENCE
	_launched = _time
	corner.fly(me(), from, at, blocker(me(), from, at))
	if decides():
		_judge(me(), from, at)
	else:
		_req_throw.rpc_id(1, from, at)


@rpc("any_peer", "call_remote", "reliable")
func _req_throw(from: Vector3, at: Vector2) -> void:
	if Net.is_host():
		_judge(multiplayer.get_remote_sender_id(), from, at)


func _judge(peer: int, from: Vector3, at: Vector2) -> void:
	var b: Blob = world.blobs.get(peer)
	var f := {}
	if b and b.vehicle == null and from.is_finite() and at.is_finite() \
			and DartLane.behind_line(corner.to_board(b.global_position), DartLane.SLACK):
		f = game.throw(peer, at)
	if f.is_empty():
		# Nicht dran, zu nah oder zu schnell: Der voreilige Pfeil verschwindet wieder
		if peer == me():
			_queue({}, _state())
		else:
			_tell_news.rpc_id(peer, {}, _state())
		return
	var eye := corner.to_board(b.global_position + Vector3.UP * Blob.EYE_HEIGHT)
	if from.distance_to(eye) > HAND_REACH:
		from = eye
	var t := {"by": peer, "from": from, "at": game.hits[-1], "hit": blocker(peer, from, at),
		"ring": f.ring, "number": f.number, "points": f.points, "bust": f.bust, "won": f.won, "best": false}
	if f.won:
		t.best = records.submit_finish(int(game.thrown.get(peer, 0)), Net.player_name(peer))
	if not f.bust and (f.won or game.hits.size() >= DartMatch.DARTS):
		t.turn = game.before - game.state.score(peer)
		t.best = records.submit_turn(t.turn, Net.player_name(peer)) or t.best
	_tell(t)


## Wer steht dem Pfeil im Weg? 0 = niemand. Nur fürs Bild, die Punkte zählen trotzdem.
func blocker(thrower: int, from: Vector3, at: Vector2) -> int:
	var best := 0
	var first := 2.0
	for id: int in world.blobs:
		var b: Blob = world.blobs[id]
		if id == thrower or b.vehicle:
			continue
		var t := DartLane.crosses(from, Vector3(at.x, at.y, 0), corner.to_board(b.global_position), BODY_RADIUS, BODY_HEIGHT)
		if t >= 0.0 and t < first:
			best = id
			first = t
	return best


# --- Neuigkeiten --------------------------------------------------------------------------------

func _state() -> Dictionary:
	return {"game": game.to_dict(), "records": records.to_dict()}


func _tell(t: Dictionary) -> void:
	var state := _state()
	_queue(t, state)
	if Net.is_online():
		_tell_news.rpc(t, state)


@rpc("authority", "call_remote", "reliable")
func _tell_news(t: Dictionary, state: Dictionary) -> void:
	# Was vor dem Snapshot kommt, steckt schon in ihm
	if world.sync.has_snapshot:
		_queue(t, state)


func _queue(t: Dictionary, state: Dictionary) -> void:
	_news.append({"throw": t, "state": state, "t": -1.0})


func _read_news(delta: float) -> void:
	while not _news.is_empty():
		var n := _news[0]
		var t: Dictionary = n.throw
		if t.has("by"):
			if n.t < 0.0:
				if t.by == me():
					n.t = maxf(DartLane.FLIGHT - (_time - _launched), 0.0)   # fliegt schon
				else:
					n.t = DartLane.FLIGHT
					corner.fly(t.by, t.from, t.at, t.hit)
			else:
				n.t -= delta
			if n.t > 0.0:
				return
		_news.pop_front()
		_show(t, n.state)


func _show(t: Dictionary, state: Dictionary) -> void:
	waiting = 0.0
	shown.apply_dict(state.get("game", {}))
	records.apply_dict(state.get("records"))
	corner.refresh(t)


## Spielt der eigene Blob gerade mit?
func playing_here() -> bool:
	return shown.state.has(me())


# --- Beitritt und Spielstand --------------------------------------------------------------------

func snapshot() -> Dictionary:
	return _state()


func apply_snapshot(d: Variant) -> void:
	if d is Dictionary:
		_news.clear()
		_show({}, d)


## Im Spielstand stehen nur die Bestmarken; eine Partie überlebt das Beenden nicht.
func to_save() -> Dictionary:
	return records.to_dict()


func apply_save(d: Variant) -> void:
	records.apply_dict(d)
	_show({}, _state())
