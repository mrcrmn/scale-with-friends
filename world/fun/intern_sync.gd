class_name InternSync
extends Node
## Der Verlierer trägt den Praktikanten-Hut: Wer beim Dart, Billard, Curling oder Turmbau verliert, hat ihn für
## InternRoster.SECONDS auf, eine gewonnene Revanche erlöst ihn früher. Der Hut sitzt nur über dem eigenen:
## Net.players und profile.cfg bleiben unberührt, danach ist der alte wieder da. Der Host entscheidet.
## Liegt als Kind „Intern“ unter der Welt, damit der Node-Pfad auf allen Rechnern gleich ist. Steht nicht
## im Spielstand, und wer geht, nimmt ihn nicht mit.

const HAT := &"intern"             ## data/hats/given/intern.tres
const CURLING := -100              ## Bots von „Rolling Release“ und „Full Stack“ in der Liste: Bereich + ihre id
const STACK := -200
const SUSPENSE := 1.6              ## s nach dem letzten Pfeil oder Stoß, damit ihn jeder gesehen hat

var world: Node
var roster := InternRoster.new()

var _darts := LoserWatch.new()
var _pool := LoserWatch.new()
var _soon: Array[Dictionary] = []  ## {lost, won, t}: entschieden, aber noch nicht aufgesetzt


func _init(w: Node) -> void:
	world = w
	name = "Intern"


func _ready() -> void:
	world.darts.game.changed.connect(_on_darts)
	world.pool.game.changed.connect(_on_pool)
	Net.player_left.connect(_on_left)


func me() -> int:
	return Net.my_id()


## Entscheidet dieser Rechner (Host oder ohne Netz)?
func decides() -> bool:
	return not Net.is_online() or Net.is_host()


func wears(peer: int) -> bool:
	return roster.wears(peer)


## Hut, den dieser Spieler gerade wirklich aufhat.
func hat_of(peer: int) -> StringName:
	return HAT if roster.wears(peer) else Net.player_hat(peer)


# --- Host -----------------------------------------------------------------------------------------

func _on_darts() -> void:
	var g: DartMatch = world.darts.game
	_judge(_darts.look(g.state, g.losers))


func _on_pool() -> void:
	var g: PoolMatch = world.pool.game
	_judge(_pool.look(g.match_state, g.losers))


## Weiteres Spiel, dessen Verlierer den Hut tragen; duel sagt, ob es gegeneinander geht. shift ist der
## Bereich für die ids seiner Bots.
func watch(changed: Signal, state: MatchState, losers: Callable, duel: Callable, shift: int) -> void:
	var eye := LoserWatch.new()
	var ids := func(list: Array) -> Array: return list.map(func(p: int) -> int: return p + shift if p < 0 else p)
	changed.connect(func() -> void:
		var r := eye.look(state, losers)
		if not r.is_empty() and duel.call():
			_judge({"lost": ids.call(r.lost), "won": ids.call(r.won)}))


func _judge(result: Dictionary) -> void:
	if decides() and not result.is_empty():
		_soon.append(result.merged({"t": SUSPENSE}))


func _process(delta: float) -> void:
	if not decides():
		return
	while not _soon.is_empty() and _soon[0].t <= delta:
		var r: Dictionary = _soon.pop_front()
		take(r.won)
		give(r.lost)
	for r in _soon:
		r.t -= delta
	var done := roster.step(delta)
	if not done.is_empty():
		_tell(done, &"over")


## Hut aufsetzen; wer nicht (mehr) mitspielt, bekommt keinen.
func give(peers: Array) -> void:
	var who := peers.filter(func(p: int) -> bool: return p < 0 or Net.players.has(p))
	for p: int in who:
		roster.give(p)
	if not who.is_empty():
		_tell(who, &"given")


## Hut vorzeitig abnehmen, weil jemand gewonnen hat.
func take(peers: Array) -> void:
	var who := peers.filter(func(p: int) -> bool: return roster.take(p))
	if not who.is_empty():
		_tell(who, &"won")


func _on_left(peer: int) -> void:
	if decides() and roster.take(peer):
		_tell([], &"")


func _tell(who: Array, what: StringName) -> void:
	var list := roster.to_dict()
	_show(list, who, what)
	if Net.is_online():
		_news.rpc(list, who, what)


# --- Alle -----------------------------------------------------------------------------------------

@rpc("authority", "call_remote", "reliable")
func _news(list: Dictionary, who: Array, what: StringName) -> void:
	# Was vor dem Snapshot kommt, steckt schon in ihm
	if world.sync.has_snapshot:
		_show(list, who, what)


func _show(list: Dictionary, who: Array, what: StringName) -> void:
	if list != roster.left:
		roster.apply_dict(list)
	dress()
	for peer: int in who:
		_announce(peer, what)


## Jedem Blob den Hut aufsetzen, den er jetzt tragen soll.
func dress() -> void:
	for id: int in world.blobs:
		var b: Blob = world.blobs[id]
		if is_instance_valid(b) and Net.players.has(id) and not b.has_meta("dummy") and b.hat != hat_of(id):
			b.set_look(Net.player_color(id), hat_of(id))


func _announce(peer: int, what: StringName) -> void:
	var b: Blob = world.blobs.get(peer)
	if b:
		var head := b.global_position + Vector3.UP * Blob.HEIGHT
		if what == &"given":
			Sfx.play("boing", head, -4.0)
			Fx.steam(head + Vector3.UP * 0.35, [Color("7a5236"), Color("a47a55"), Color("e9ddcb")], 14)
		else:
			Sfx.play("pop", head, -6.0)
	if world.hud == null or (what != &"given" and peer != me()):
		return
	match what:
		&"given" when peer == me():
			world.hud.toast(tr("You're the intern for %d minutes. Win a rematch to get out of it.") % roundi(InternRoster.SECONDS / 60.0), Palette.ZONE)
		&"given":
			world.hud.toast(tr("%s is the intern now.") % name_of(peer))
		&"won":
			world.hud.toast(tr("You won. The intern hat is off."), UiKit.MINT)
		&"over":
			world.hud.toast(tr("Internship over. No return offer."))


static func name_of(peer: int) -> String:
	if peer < STACK:
		return StackSync.title(peer - STACK)
	if peer < CURLING:
		return CurlingSync.title(peer - CURLING)
	return PoolRegular.title(peer) if PoolMatch.is_bot(peer) else Net.player_name(peer)


# --- Beitritt -------------------------------------------------------------------------------------

func snapshot() -> Dictionary:
	return roster.to_dict()


func apply_snapshot(d: Variant) -> void:
	roster.apply_dict(d)
	dress()
