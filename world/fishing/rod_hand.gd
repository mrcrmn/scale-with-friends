class_name RodHand
extends Node
## Angel in der Hand des eigenen Blobs, an Land wie im Boot: LMB halten holt aus, loslassen wirft; beißt etwas,
## LMB schlägt an, halten kurbelt. A/D oder der Blick lehnt die Rute gegen den Fisch. Große müssen am Ende in
## den Kescher: X im ruhigen Augenblick, oder ein Mitspieler daneben drückt X (klappt immer).
##
## Den Ablauf rechnet Angler (ohne Nodes), was beißt, sagt der Host (FishingSync).

const FIGHT_LOOK := 0.6          ## Blick im Drill ruhiger
const LOOK_LEAN := 0.55          ## rad neben dem Fisch = Rute ganz zur Seite
const HELP := 7.0                ## m: so nah hält man Mitspielern den Kescher
const NOTE_S := 2.8
const CREAK_AT := 0.82

var blob: Blob
var sync: FishingSync
var angler := Angler.new()
var state := RodState.new()
var bot := {}                    ## Prüfläufe: {"held", "lean", "net"} statt der Tasten

var _had := false
var _locked := true              ## Taste erst loslassen (z. B. nach dem Klick ins Fenster)
var _captured := false
var _from := Vector3.ZERO        ## Wurf: Start und Ziel
var _target := Vector3.INF
var _bearing := 0.0              ## Richtung zum Fisch beim Anschlag
var _side := 0.0
var _net := false
var _tick := 0.0
var _creak := 0.0
var _turned := 0.0
var _note := ""
var _note_tint := UiKit.PAPER
var _note_t := 0.0
var _sent := 0.0


func _init(b: Blob, s: FishingSync) -> void:
	blob = b
	sync = s
	name = "RodHand"
	process_priority = 1         # nach der Kamera (Blob), vor dem Viewmodel


func holds() -> bool:
	return RodHold.holds(blob.inventory.selected_item()) and blob.carried == null and blob.vehicle == null


func able() -> bool:
	return holds() and not blob.is_ragdoll() and not blob.sleep.active() and blob.swim.share < 0.3 and (blob.input_enabled or not bot.is_empty()) \
		and not blob.phone_open and not blob.mirror_view


## Steht oder sitzt er fest, weil etwas an der Schnur hängt?
func rooted() -> bool:
	return angler.phase == Angler.Phase.FIGHT or angler.phase == Angler.Phase.NET


func look_factor() -> float:
	return FIGHT_LOOK if rooted() else 1.0


func note(text: String, tint := UiKit.PAPER) -> void:
	_note = text
	_note_tint = tint
	_note_t = NOTE_S


## X: eigener Kescher oder der eines Mitspielers. true = die Taste war dafür.
func net_key() -> bool:
	if angler.phase == Angler.Phase.NET:
		_net = true
		return true
	var friend := net_friend()
	if friend == 0:
		return false
	sync.ask_help(friend)
	if blob.viewmodel:
		blob.viewmodel.poke(1.5)
	return true


## Mitspieler in der Nähe, der gerade einen großen Fisch am Boot hat, 0 = keiner
func net_friend() -> int:
	for id: int in sync.states:
		var b: Blob = sync.world.blobs.get(id)
		if id != blob.peer_id and is_instance_valid(b) and sync.states[id].phase == Angler.Phase.NET and b.global_position.distance_to(blob.global_position) < HELP:
			return id
	return 0


func _keys() -> Dictionary:
	if not bot.is_empty():
		return bot
	var grabbed := InputDevice.grabbed()
	var down := Input.is_action_pressed(&"use") and grabbed
	if not down:
		_locked = false
	elif not _captured:
		_locked = true
	_captured = grabbed
	return {"held": down and not _locked, "lean": Input.get_axis(&"move_left", &"move_right"), "net": false}


func _process(dt: float) -> void:
	_note_t = maxf(_note_t - dt, 0.0)
	var now := holds()
	if now != _had:
		_had = now
		_locked = true
		if not now:
			_give_up()
	var rod := blob.visual.rod if blob.visual else null
	if not now or rod == null:
		if rod:
			rod.reset()
		_publish(dt)
		return
	if not able():
		if rooted() or angler.is_out():
			note("You let go of the rod.", UiKit.CORAL_BG)
		_give_up()
	else:
		_play(dt, _keys(), rod)
	_pose(rod)
	rod.step(dt)
	_publish(dt)


func _give_up() -> void:
	if angler.is_out():
		sync.ask_result(&"lost", Vector3.ZERO)
	angler.stop()
	state.at = Vector3.INF
	_net = false


# --- Ablauf ---------------------------------------------------------------------------------------

func _play(dt: float, keys: Dictionary, rod: RodHold) -> void:
	var lean: float = keys.lean
	if is_zero_approx(lean) and rooted() and bot.is_empty():
		lean = clampf(-angle_difference(_bearing, _yaw()) / LOOK_LEAN, -1.0, 1.0)
	var events := angler.step(dt, keys.held, lean, _reach(), _net or bool(keys.net))
	_net = false
	for e in events:
		_on(e, rod)
	_move(dt)
	_feel(dt, keys.held)


func _on(e: StringName, rod: RodHold) -> void:
	var p := state.at if state.at.is_finite() else blob.global_position
	match e:
		&"windup":
			Sfx.play("whoosh", blob.global_position, -16.0, 0.7)
		&"cast":
			_cast(rod)
		&"plop":
			_sound("fish_plop", p, -4.0)
			SwimRings.at(blob, p, 0.8)
			FishLine.splash(p, 0.2)
		&"dry":
			state.at = Vector3.INF
			Sfx.play("clack", p, -6.0, 0.8)
			note("That spot is not water. Aim past the edge.", UiKit.BUTTER)
		&"nibble":
			rod.jolt(0.25)
			Sfx.play("fish_nibble", p, -4.0)
			SwimRings.at(blob, p, 0.4)
			Rumble.tick()
		&"early":
			note("Too early. Wait until the float goes under.", UiKit.BUTTER)
		&"reeled":
			Sfx.play("reel_in", blob.global_position, -8.0)
			_done()
		&"far":
			note("Too far away. The line came back on its own.", UiKit.BUTTER)
			_done()
		&"bite":
			rod.jolt(0.9)
			_sound("fish_bite", p, 0.0)
			FishLine.splash(p, 0.5)
			Rumble.play(0.7, 0.8, 0.25)
		&"hooked":
			rod.jolt(1.0)
			_bearing = _bearing_to(state.at)
			_side = 0.0
			_sound("fish_hook", p, -2.0)
			FishLine.splash(p, 0.8)
			sync.ask_result(&"hooked", state.at)
		&"missed":
			note("Too slow. It took the bait and left a review.", UiKit.CORAL_BG)
			_done()
		&"run":
			rod.jolt(0.7)
			_sound("reel_run", blob.global_position + Vector3.UP, -2.0)
			_sound("splash", p, -8.0)
			FishLine.splash(p, 0.7)
			Rumble.play(0.5, 0.5, 0.35)
		&"net":
			_sound("splash", p, -4.0)
			note("Too big for the line · X: Net it when it holds still, or ask a friend", UiKit.LILAC_BG)
		&"calm":
			Sfx.play("fish_calm", p, -8.0)
		&"thrash":
			rod.jolt(0.4)
			_sound("fish_flap", p, -6.0)
			FishLine.splash(p, 0.9)
		&"net_miss":
			note("Missed! Off it goes again.", UiKit.CORAL_BG)
		&"landed":
			_sound("splash", p, -2.0)
			_note_t = 0.0
			sync.ask_result(&"landed", state.at)
			angler.stop()
			state.at = Vector3.INF
		&"snap":
			_sound("line_snap", blob.global_position + Vector3.UP, 0.0)
			rod.jolt(-1.2)
			Rumble.thump()
			note("The line snapped. Stop reeling when it runs.", UiKit.CORAL_BG)
			_done()
		&"slip":
			Sfx.play("deflate", blob.global_position, -10.0, 1.4)
			note("It slipped off. Keep some tension on the line.", UiKit.CORAL_BG)
			_done()


## Alles zurück auf der Rolle, der Fisch ist weg.
func _done() -> void:
	sync.ask_result(&"lost", Vector3.ZERO)
	angler.stop()
	state.at = Vector3.INF


func _cast(rod: RodHold) -> void:
	rod.flick()
	blob.viewmodel.poke(0.8)
	Sfx.play("rod_cast", blob.global_position + Vector3.UP, -4.0, lerpf(1.15, 0.9, angler.power))
	Rumble.tick()
	var fwd := -blob.camera.global_basis.z
	fwd.y = 0.0
	fwd = fwd.normalized() if fwd.length() > 0.05 else -blob.global_basis.z
	var reach := Angler.reach_of(angler.power)
	_from = _tip()
	_target = blob.global_position + fwd * reach
	var wet := sync.is_wet(_target)
	_target.y = ValleyLayout.WATER_LEVEL if wet else sync.top_at(_target)
	state.at = _from
	angler.fly(reach, wet)
	if wet:
		sync.ask_cast(_target)


# --- Lage im Wasser -------------------------------------------------------------------------------

func _tip() -> Vector3:
	var p := sync.tip_of(blob)
	return p if p.is_finite() else blob.global_position + Vector3.UP * 1.6


func _yaw() -> float:
	var f := -blob.camera.global_basis.z
	return atan2(-f.x, -f.z)


func _bearing_to(p: Vector3) -> float:
	var d := p - blob.global_position
	return atan2(-d.x, -d.z)


func _reach() -> float:
	if not state.at.is_finite():
		return 0.0
	var d := state.at - blob.global_position
	return Vector2(d.x, d.z).length()


func _move(dt: float) -> void:
	match angler.phase:
		Angler.Phase.FLIGHT:
			var t := angler.flight
			var at := _from.lerp(_target, t)
			at.y += sin(t * PI) * (1.2 + _from.distance_to(_target) * 0.10)
			state.at = at
		Angler.Phase.WAIT, Angler.Phase.BITE:
			state.at = _target
		Angler.Phase.FIGHT, Angler.Phase.NET:
			var f := angler.fight
			_side = lerpf(_side, f.side, 1.0 - exp(-2.4 * dt))
			var far := maxf(f.distance, 1.7)
			var a := _bearing - _side * minf(0.42, 3.5 / far)
			var to := blob.global_position + Vector3(-sin(a), 0, -cos(a)) * far
			to.y = ValleyLayout.WATER_LEVEL
			state.at = state.at.lerp(to, 1.0 - exp(-6.0 * dt)) if state.at.is_finite() else to


## Rolle, Knarzen, Vibration und der Druck am Trigger
func _feel(dt: float, held: bool) -> void:
	var a := angler
	match a.phase:
		Angler.Phase.WINDUP:
			TriggerFeel.want("use", TriggerModes.effect(&"slope", 0.25 + 0.4 * a.power, 0.05))
		Angler.Phase.FIGHT:
			var f := a.fight
			var hard := clampf(f.tension, 0.0, 1.0)
			if f.tension > CREAK_AT:
				_creak -= dt
				if _creak <= 0.0:
					_creak = lerpf(0.42, 0.16, clampf(f.strain, 0.0, 1.0))
					Sfx.play("line_creak", blob.global_position + Vector3.UP, lerpf(-14.0, -4.0, f.strain), 0.9 + 0.35 * f.strain)
					Rumble.play(0.15 + 0.5 * f.strain, 0.0, 0.08)
				TriggerFeel.want("use", TriggerModes.effect(&"vibrate", clampf(0.35 + f.strain, 0.0, 1.0), 0.15))
			else:
				TriggerFeel.want("use", TriggerModes.effect(&"resist", 0.15 + 0.75 * hard, 0.1))
	# Klicken der Rolle: je Viertelumdrehung
	_turned += absf(state.reel) * dt * 4.0
	if _turned > 1.0:
		_turned = 0.0
		Sfx.play("reel_tick", blob.global_position + Vector3.UP * 0.9, -14.0 if held else -10.0, 1.0 if held else 1.3)


## Haltung und Stand für alle
func _pose(rod: RodHold) -> void:
	var a := angler
	state.phase = a.phase
	state.wind = a.power if a.phase == Angler.Phase.WINDUP else 0.0
	state.dip = a.dip if a.phase == Angler.Phase.WAIT or a.phase == Angler.Phase.BITE else 0.0
	state.tier = a.fish.rarity if a.fish and (rooted() or a.phase == Angler.Phase.BITE) else -1
	state.calm = a.calm and a.phase == Angler.Phase.NET
	var f := a.fight if rooted() else null
	state.tension = f.tension if f else 0.0
	state.lean = f.rod if f else 0.0
	state.side = f.side if f else 0.0
	state.pull = f.pull() if f else 0.0
	state.reel = 0.0
	if a.phase == Angler.Phase.FIGHT:
		state.reel = 1.9 if a._down else -2.6 if f.mode == FishFight.Mode.RUN else 0.0
	FishingSync.pose(rod, state)


func _publish(dt: float) -> void:
	_sent += dt
	sync.tell_state(state, _sent)


# --- HUD ------------------------------------------------------------------------------------------

## Alles, was FishReadout zeichnet ({} = nichts zu zeigen)
func readout() -> Dictionary:
	var friend := net_friend()
	if not _had:
		return {"friend": Net.player_name(friend)} if friend != 0 else {}
	var a := angler
	var f := a.fight if rooted() else null
	return {"phase": a.phase, "power": a.power, "able": able(), "boat": blob.aboard.active(), "steers": blob.aboard.steers(),
		"tension": f.tension if f else 0.0, "strain": f.strain if f else 0.0, "slack": f.slack if f else 0.0, "energy": f.energy if f else 1.0,
		"distance": f.distance if f else 0.0, "side": _side, "lean": f.rod if f else 0.0, "hold": f.hold() if f else 0.0,
		"run": f != null and f.mode == FishFight.Mode.RUN, "tier": state.tier, "calm": a.calm, "net": clampf(a.net_left / Angler.NET_S, 0.0, 1.0),
		"bite": clampf(a.bite_left / a.fish.bite_s, 0.0, 1.0) if a.phase == Angler.Phase.BITE else 0.0,
		"note": _note if _note_t > 0.0 else "", "tint": _note_tint, "fade": clampf(_note_t * 3.0, 0.0, 1.0),
		"friend": Net.player_name(friend) if friend != 0 else "", "spot": sync.spot_near(blob.global_position)}


## Klang bei allen
func _sound(what: String, at: Vector3, db: float, pitch := 1.0) -> void:
	sync.world.sync.fx_any(&"sound", at, [what, db, pitch])
