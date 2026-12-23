class_name ArcherySync
extends Node
## „Moving Targets“ über das Netz. Der Host führt die Partie (ArcheryRound) und rechnet jeden Schuss
## selbst nach; wer schießt, sieht seinen Pfeil sofort und bekommt den gültigen Treffer nachgereicht.
## Liegt als Kind „Archery“ unter der Welt, damit der Node-Pfad auf allen Rechnern gleich ist. Der Ort
## (ArcheryRange) hängt darunter.

const FAR := 45.0              ## m vom Stand: So weit trägt niemand einen Bogen weg
const HEAR := 90.0             ## m: So weit feiert man mit
const CHECK_S := 0.5
const BEAT_S := 4.0            ## s zwischen zwei Abgleichen der Uhr
const DRAW_S := 0.06           ## s zwischen zwei Meldungen, wie weit jemand gespannt hat
const NUDGE := 0.35            ## s: kleinere Unterschiede der Uhr gleichen sich weich aus

var world: Node
var play := ArcheryRound.new()
var book := ArcheryBoard.new()                 ## Rekorde; der Host entscheidet, Gäste spiegeln
var place: ArcheryRange
var hand: ArcherHand                           ## Bogenhand des eigenen Blobs

var _draws := {}                               ## Peer → Zug der Mitspieler (0..1)
var _mine: Array[ArrowView] = []               ## eigene Pfeile, die der Host noch nicht bestätigt hat
var _shots := 0
var _check := 0.0
var _beat := 0.0
var _post := 0.0
var _posted := 0.0
var _last_phase := MatchState.Phase.LOBBY


func _init(w: Node) -> void:
	world = w
	name = "Archery"


func _ready() -> void:
	ArcherySounds.add()
	place = ArcheryRange.new(world)
	add_child(place)
	Net.player_left.connect(host_player_left)
	play.finished.connect(_on_finished)
	play.wind.source = _weather_wind
	play.wind.roll(play.rng, 0)
	_show(true)


## Grundwind aus dem Wetter: dieselbe Richtung wie in Gras und Regen, je Runde etwas gedreht und
## kräftiger. An normalen Tagen weht es mit gut 1,5 m/s, im Sturm mit vollen 6.
func _weather_wind() -> Vector2:
	var to: Vector3 = place.global_basis.inverse() * Rain.WIND
	var late := clampf(float(play.state.round_no) / ArcheryRound.ROUNDS, 0.0, 1.0)
	var power := lerpf(RangeWind.CALM, RangeWind.STRONG, Game.sim.wind_share()) * lerpf(1.0, 1.5, late)
	return Vector2(to.x, to.z).rotated(play.rng.randf_range(-0.5, 0.5)) * power


func me() -> int:
	return Net.my_id()


## Entscheidet dieser Rechner (Host oder ohne Netz)?
func decides() -> bool:
	return not Net.is_online() or Net.is_host()


func _process(dt: float) -> void:
	if hand == null and world.local_blob:
		hand = ArcherHand.new(world.local_blob, self)
		add_child(hand)
		world.local_blob.archer = hand
	if decides():
		if play.step(dt):
			_send_state()
	else:
		play.follow(dt)
	place.show_clock(play, dt)
	_check -= dt
	if _check <= 0.0:
		_check = CHECK_S
		if decides():
			_send_off_strays()
		_dress_all()
	_beat += dt
	if _beat > BEAT_S and decides() and not play.state.players.is_empty():
		_send_state()
	_post_draw(dt)


# --- Mitmachen ----------------------------------------------------------------------------------

func ask_join() -> void:
	if decides():
		host_join(me())
	else:
		_req_join.rpc_id(1)


func ask_leave() -> void:
	if decides():
		host_leave(me())
	else:
		_req_leave.rpc_id(1)


func ask_start() -> void:
	if decides():
		host_start(me())
	else:
		_req_start.rpc_id(1)


@rpc("any_peer", "call_remote", "reliable")
func _req_join() -> void:
	if Net.is_host():
		host_join(multiplayer.get_remote_sender_id())


@rpc("any_peer", "call_remote", "reliable")
func _req_leave() -> void:
	if Net.is_host():
		host_leave(multiplayer.get_remote_sender_id())


@rpc("any_peer", "call_remote", "reliable")
func _req_start() -> void:
	if Net.is_host():
		host_start(multiplayer.get_remote_sender_id())


func host_join(peer: int) -> void:
	if _too_far(peer) or not play.state.join(peer):
		return
	if play.state.players.size() == 1 and play.state.phase == MatchState.Phase.LOBBY:
		play.wind.roll(play.rng, 0)            # frischer Wind zum Üben
	_send_state()


func host_leave(peer: int) -> void:
	if play.state.has(peer):
		play.leave(peer)
		_draws.erase(peer)
		_send_state()


func host_start(peer: int) -> void:
	if play.state.has(peer) and play.start():
		_send_state()


## Verbindung weg (Net.player_left)
func host_player_left(peer: int) -> void:
	_draws.erase(peer)
	if decides():
		host_leave(peer)


## Wer in den Van steigt, weit weggeht oder verschwindet, gibt den Bogen ab.
func _send_off_strays() -> void:
	for peer in play.state.players.duplicate():
		if _too_far(peer):
			host_leave(peer)


func _too_far(peer: int) -> bool:
	var b := blob_of(peer)
	return b == null or b.vehicle != null or b.global_position.distance_to(place.global_position) > FAR


func blob_of(peer: int) -> Blob:
	var b: Variant = world.blobs.get(peer)
	return b if is_instance_valid(b) else null


# --- Schießen -----------------------------------------------------------------------------------

## Der eigene Pfeil verlässt den Bogen (in den Koordinaten des Schießstands).
func shoot(from: Vector3, dir: Vector3, power: float) -> void:
	var raw := {"from": from, "dir": dir, "draw": power, "clock": play.clock}
	var start := place.to_local(hand.muzzle())
	Sfx.play("bow_shot", world.local_blob.global_position + Vector3.UP, -3.0, 0.85 + 0.25 * power)
	if decides():
		_host_shot(me(), raw, 0, start)
		return
	# Der Gast sieht den Pfeil sofort; wo er wirklich landet, sagt gleich der Host
	_shots += 1
	var shot := raw.merged({"wind": play.wind.at(play.clock), "peer": me()})
	var guess := ArcheryRound.outcome(shot, place.obstacle(shot, world.local_blob), play.salt, play.tempo())
	var view := ArrowView.new(guess, start)
	view.sure = false
	view.number = _shots
	view.arrived.connect(_arrived)
	place.launch(view)
	_mine.append(view)
	_req_shot.rpc_id(1, raw, _shots)


@rpc("any_peer", "call_remote", "reliable")
func _req_shot(raw: Dictionary, number: int) -> void:
	if Net.is_host():
		_host_shot(multiplayer.get_remote_sender_id(), raw, number)


func _host_shot(peer: int, raw: Dictionary, number: int, start := Vector3.INF) -> void:
	var shot := play.admit(peer, raw)
	var shooter := blob_of(peer)
	if shot.is_empty() or shooter == null or place.to_global(shot.from).distance_to(shooter.global_position) > 3.5:
		if peer != me():
			_refused.rpc_id(peer, number)
		return
	var hit := play.shoot(shot, place.obstacle(shot, shooter))
	if Net.is_online():
		_flies.rpc(hit, number)
	_show_shot(hit, start)
	_send_state()


@rpc("authority", "call_remote", "reliable")
func _refused(number: int) -> void:
	for view in _mine.duplicate():
		if view.number == number:
			_mine.erase(view)
			if is_instance_valid(view):
				view.queue_free()


@rpc("authority", "call_remote", "reliable")
func _flies(hit: Dictionary, number: int) -> void:
	if int(hit.peer) == me():
		_mine = _mine.filter(func(v: Variant) -> bool: return is_instance_valid(v))
		for view in _mine:
			if view.number == number:
				_mine.erase(view)
				view.adopt(hit)
				return
	_show_shot(hit)


## Pfeil eines Mitspielers (oder der eigene auf dem Host): fliegt vom Bogen los.
func _show_shot(hit: Dictionary, start := Vector3.INF) -> void:
	var peer := int(hit.peer)
	var b := blob_of(peer)
	if peer != me() and b and b.visual and b.visual.bow_arm:
		start = place.to_local(b.visual.bow_arm.muzzle())
		b.visual.bow_arm.loose()
		_draws[peer] = 0.0
		Sfx.play("bow_shot", b.global_position + Vector3.UP, -5.0, 0.85 + 0.25 * float(hit.shot.draw))
	var view := ArrowView.new(hit, start)
	view.arrived.connect(_arrived)
	place.launch(view)


## Ein Pfeil ist (auf diesem Rechner) angekommen.
func _arrived(view: ArrowView) -> void:
	var hit := view.hit
	var mine := int(hit.peer) == me()
	if hit.on == &"water":
		view.float_at(hit.at)
		place.splash(hit.at)
		return
	if not place.hang(view, hit):
		view.queue_free()
		return
	var at := view.global_position
	Sfx.play("suction", at, 2.0 if hit.on == &"target" else -2.0, 1.15 - 0.1 * float(hit.get("i", 0)))
	match hit.on:
		&"target":
			var t := place.targets[int(hit.i)]
			t.startle()
			place.pop_points(place.to_local(at) + Vector3.UP * 0.5, int(hit.points), int(hit.ring))
			Sfx.play("squeak", at, -4.0, 1.25)
			if mine:
				var best := int(hit.ring) == TargetWalk.RINGS
				Sfx.play("bell" if best else "coin", null, -9.0 if best else -13.0)
				hand.praise(hit)
		&"blob":
			_stuck_on(hit)


## Saugnapf auf einem Mitspieler: Der erschrickt, und wer getroffen wurde, erfährt von wem.
func _stuck_on(hit: Dictionary) -> void:
	var b := blob_of(int(hit.to))
	if b == null:
		return
	b.visual.squash(-3.0)
	Sfx.play("giggle" if randf() < 0.5 else "squeak", b.global_position, -5.0, 1.1)
	if b.local:
		b._cam_bump.kick(Vector3(0, -1.6, 0))
		if world.hud:
			world.hud.toast(tr("%s pinned a goal on you") % Net.player_name(int(hit.peer)), UiKit.CORAL)
	elif int(hit.peer) == me() and world.hud:
		world.hud.toast(tr("You aligned %s") % Net.player_name(int(hit.to)), UiKit.MINT)


# --- Zustand ------------------------------------------------------------------------------------

func _send_state() -> void:
	_beat = 0.0
	if Net.is_online():
		_state.rpc(play.to_dict())
	_show()


@rpc("authority", "call_remote", "reliable")
func _state(d: Dictionary) -> void:
	_take_state(d)
	_show()


func _take_state(d: Dictionary) -> void:
	var was := play.clock
	play.apply_dict(d)
	# Kleine Unterschiede (Laufzeit im Netz) nicht als Sprung der Ziele zeigen
	if absf(play.clock - was) < NUDGE:
		play.clock = lerpf(was, play.clock, 0.25)


## Tafel, Ständer und Bögen an den Zustand anpassen.
func _show(instant := false) -> void:
	var s := play.state
	if s.phase != _last_phase:
		if s.phase == MatchState.Phase.PLAY:
			place.clear_targets()
			if hand and s.has(me()):
				Sfx.play("ui_notify", null, -6.0)
		_last_phase = s.phase
	place.show_rows(ArcheryRange.rows(play, book, Net.player_name), instant)
	place.show_bows(s.max_players - s.players.size())
	_dress_all()


## Mitspieler halten ihren Bogen, der eigene Blob auch (für Schatten und Außenansicht).
func _dress_all() -> void:
	for peer: int in world.blobs:
		var b := blob_of(peer)
		if b == null or b.visual == null:
			continue
		var wants := play.state.has(peer)
		if wants and b.visual.bow_arm == null:
			b.visual.bow_arm = BowArm.new(b.visual)
		elif not wants and b.visual.bow_arm != null:
			b.visual.bow_arm.drop()
			b.visual.bow_arm = null
		if b.visual.bow_arm and peer != me():
			b.visual.bow_arm.draw = _draws.get(peer, 0.0)


# --- Spannen der anderen ------------------------------------------------------------------------

func _post_draw(dt: float) -> void:
	_post += dt
	if hand == null or _post < DRAW_S or not play.state.has(me()):
		return
	var now := hand.bow.draw
	if absf(now - _posted) < 0.01 and (now > 0.0 or _posted == 0.0):
		return
	_post = 0.0
	_posted = now
	if Net.is_online():
		_draw.rpc(now)


@rpc("any_peer", "call_remote", "unreliable_ordered")
func _draw(pull: float) -> void:
	show_draw(multiplayer.get_remote_sender_id(), pull)


func show_draw(peer: int, pull: float) -> void:
	_draws[peer] = clampf(pull, 0.0, 1.0) if is_finite(pull) else 0.0
	var b := blob_of(peer)
	if b and b.visual and b.visual.bow_arm:
		b.visual.bow_arm.draw = _draws[peer]


# --- Ergebnis -----------------------------------------------------------------------------------

func _on_finished() -> void:
	var s := play.state
	var day: int = world.day_night.clock.day
	var top := &""
	for p in s.players:
		var kind := book.submit(Net.player_name(p), s.score(p), day)
		if kind == &"record" or kind == &"day" and top != &"record":
			top = kind
	var names: Array[String] = []
	for p in s.winners:
		names.append(Net.player_name(p))
	var best := s.score(s.winners[0]) if not s.winners.is_empty() else 0
	if Net.is_online():
		_ended.rpc(names, best, top, book.to_dict())
	_celebrate(names, best, top)


@rpc("authority", "call_remote", "reliable")
func _ended(names: Array, best: int, kind: StringName, state: Dictionary) -> void:
	book.load_dict(state)
	_celebrate(names, best, kind)


func _celebrate(names: Array, best: int, kind: StringName) -> void:
	var blob: Blob = world.local_blob
	var headline := Fmt.t("%s: %d points") % [" & ".join(names), best]
	if blob == null or blob.global_position.distance_to(place.global_position) > HEAR:
		if kind == &"record" and world.hud:
			world.hud.toast(Fmt.t("Archery record – %s") % headline, UiKit.BUTTER)
		return
	var spots: Array[Vector3] = [place.to_global(Vector3(-2, 1.5, -4)), place.to_global(Vector3(2, 1.5, -4))]
	match kind:
		&"record":
			Sfx.play("fanfare_big", null, -6.0)
			_banner(Fmt.t("NEW RECORD · MOVING TARGETS"), headline, UiKit.CORAL, Milestones.Tier.HUGE)
			Fx.party(spots, 150, true)
		&"day":
			Sfx.play("fanfare", null, -7.0)
			_banner(Fmt.t("BEST OF THE DAY · MOVING TARGETS"), headline, UiKit.MINT, Milestones.Tier.BIG)
			Fx.party(spots, 80, false)
		_:
			Sfx.play("success", null, -6.0)
			_banner(Fmt.t("GOALS MET · MOVING TARGETS"), headline, UiKit.SKY, Milestones.Tier.BIG)


func _banner(kicker: String, headline: String, color: Color, tier: int) -> void:
	if Fx.stage and is_instance_valid(Fx.stage):
		Fx.stage.overlay.banner(kicker, headline, color, tier)


# --- Spielstand und Beitritt --------------------------------------------------------------------

## Rekorde aus dem Spielstand.
func apply_book(d: Variant) -> void:
	book.load_dict(d)
	_show(true)


## Alles für einen Gast, der gerade beitritt.
func snapshot() -> Dictionary:
	return {"round": play.to_dict(), "stuck": play.still_stuck(), "book": book.to_dict()}


func apply_snapshot(d: Variant) -> void:
	if typeof(d) != TYPE_DICTIONARY:
		return
	book.load_dict(d.get("book"))
	if d.get("round") is Dictionary:
		play.apply_dict(d.round)
	place.clear_arrows()
	for raw: Variant in d.get("stuck", []):
		if raw is Dictionary:
			var view := ArrowView.new(raw)
			view.mode = ArrowView.Mode.STUCK
			place.launch(view)
			if not place.hang(view, raw, false):
				view.queue_free()
	_show(true)


# --- Anzeige ------------------------------------------------------------------------------------

## Was das HUD zeigt; {} solange man keinen Bogen hat.
func readout() -> Dictionary:
	if hand == null or not hand.holds():
		return {}
	return hand.readout()
