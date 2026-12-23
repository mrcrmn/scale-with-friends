class_name ReactorSync
extends Node
## Das Kernkraftwerk im Spiel: Plätze am Pult und an den Ventilen, das gemeinsame Hochfahren übers Netz,
## Aussehen des Bauwerks (PowerStation) und Aushang am Tor. Liegt als Kind „Reactor“ unter der Welt, damit
## der Node-Pfad auf allen Rechnern gleich ist.
##
## Der Host rechnet die StartupLogic und schickt ihren ganzen Stand mehrmals je Sekunde: Wer später
## beitritt, sieht den Versuch deshalb von selbst. Jeder schickt nur seine Eingaben. Kaufen und Bauen
## läuft über Befehle (AppCommands.PLANT), der Zustand des Werks steht in der Simulation (PlantSource);
## ein laufender Versuch wird nicht gespeichert, nach dem Laden ist der Reaktor einfach bereit.

signal happened(event: Dictionary)   ## jedes Ereignis des Startversuchs, auf jedem Rechner

## Steuerkreuz am Pult: Ventil 1 bis 4 im Uhrzeigersinn ansagen
const PAD_CALLS := ["pad_up", "pad_right", "pad_down", "pad_left"]
const STATE_S := 1.0 / 12.0
const INPUT_S := 1.0 / 15.0
const INPUT_TIMEOUT := 1.0         ## s ohne Eingabe, dann gilt die Achse als losgelassen
const REACH := 4.5                 ## m vom Platz; weiter weg darf ihn niemand nehmen oder halten
const CREW_IN := 45.0              ## m vom Pult: wer näher ist, zählt zur Mannschaft
const CREW_OUT := 80.0
const WHEEL_STAND := 1.05          ## m vor dem Handrad
const DARK_S := 20.0               ## so lange ist das Tal nach einer Notabschaltung dunkel
const MERCY_STEP := 0.34           ## je Fehlversuch in Folge steigt das Risiko langsamer
const RESULT_S := 9.0
## Aushang neben dem Tor, in Koordinaten von PowerStation.GATE (+Z zeigt hinaus)
const NOTICE := Transform3D(Basis(), Vector3(5.2, 0.0, 1.2))

var world: Node
var logic := StartupLogic.new()
var view := ReactorView.new()
var hud: ReactorHud
var hand: ReactorHand
var notice: PlantNotice
var bot: StartupBot                 ## --reactor-bot: spielt für den eigenen Blob
var my_seat := -1
## Ergebnis des letzten Versuchs für die Anzeige: {"ok", "seconds", "stars", "reason", "left"}
var result := {}
var fails := 0                      ## Fehlversuche in Folge (Host)

var _state_t := 0.0
var _input_t := 0.0
var _axis := Vector2.ZERO
var _heard := {}                    ## Host: Peer-id → Sekunden seit der letzten Eingabe
var _helpers: Array[StartupBot] = []
var _asked := 0.0                   ## s, bis nach einer Anfrage wieder gefragt werden darf
var _alarm_t := 0.0
var _look := &""                    ## zuletzt gezeigter Zustand des Bauwerks und sein Wert
var _amount := 0.0


func _init(w: Node) -> void:
	world = w
	name = "Reactor"
	process_priority = 5              # nach den Blobs: Haltung und Hände


func _ready() -> void:
	var station := _station()
	for seat in StartupLogic.SEATS:
		var post := ReactorPost.new(self, seat)
		post.transform = PowerStation.DESK if seat == StartupLogic.DESK else PowerStation.VALVES[_pipe(seat - 1)]
		station.add_child(post)
	notice = PlantNotice.new(self)
	notice.transform = PowerStation.GATE * NOTICE
	station.add_child(notice)
	if not Args.is_headless():
		hud = ReactorHud.new(self)
		add_child(hud)
		hand = ReactorHand.new(self)
		add_child(hand)
	if Net.is_host():
		Net.player_registered.connect(_on_registered)
	Game.sim_event.connect(_on_sim_event)


func _station() -> PowerStation:
	return world.power_station


## Ventil 1 ist von Pult und Halle aus gesehen ganz links, das Bauwerk zählt von der anderen Seite.
static func _pipe(valve: int) -> int:
	return StartupLogic.VALVES - 1 - valve


func me() -> int:
	return Net.my_id()


## Entscheidet dieser Rechner (Host oder ohne Netz)?
func decides() -> bool:
	return not Net.is_online() or Net.is_host()


func _online() -> bool:
	return Net.is_online() and not multiplayer.get_peers().is_empty()


# --- Zustand des Werks -----------------------------------------------------------------

func plant() -> PlantSource:
	return PlantDeal.plant(Game.sim) if Game.sim else null


## Zustand des Werks; leer, solange es der Stadt gehört
func plant_state() -> StringName:
	var p := plant()
	return p.state if p else &""


## Standplatz in der Welt: Füße am Boden, −Z ist die Blickrichtung
func stand(seat: int) -> Transform3D:
	var base := _station().global_transform
	if seat == StartupLogic.DESK:
		return base * PowerStation.DESK
	var wheel := PowerStation.VALVES[_pipe(seat - 1)]
	var at := wheel.origin + wheel.basis.z * WHEEL_STAND
	return base * Transform3D(wheel.basis, Vector3(at.x, 0.0, at.z))


func wheel_at(valve: int) -> Vector3:
	return _station().global_transform * PowerStation.VALVES[_pipe(valve)].origin


## Lage des Handrads in der Welt, +Z zum Spieler
func wheel_frame(valve: int) -> Transform3D:
	return _station().global_transform * PowerStation.VALVES[_pipe(valve)]


# --- Bedienung: Anfragen ----------------------------------------------------------------

func prompt(seat: int, blob: Node) -> String:
	if not result.is_empty():
		return ""          # die Ergebniskarte steht an derselben Stelle
	if blob.get("carried") != null or blob.get("plug") != null:
		return tr("Hands full")
	var state := plant_state()
	if not logic.is_live():
		if seat != StartupLogic.DESK:
			return tr("Valve %d · %s") % [seat, tr(StartupLogic.VALVE_NAMES[seat - 1])] if state == PlantSource.IDLE else ""
		if state == PlantSource.FAULT:
			return tr("Cooling down: %s") % PlantNews.clock(cooling_s())
		var problem := PlantDeal.start_problem(state)
		return tr("E: Start the reactor") if problem == "" else tr(problem)
	var there := logic.at(seat)
	if seat == StartupLogic.DESK:
		return tr("E: Take the desk") if there.is_empty() else tr("%s runs the desk") % _name_of(there[0])
	if there.size() >= StartupLogic.MAX_PER_VALVE:
		return tr("No room left at this valve")
	return (tr("E: Help at valve %d") if not there.is_empty() else tr("E: Take valve %d")) % seat


## Restzeit der Abkühlung in echten Sekunden
func cooling_s() -> float:
	var p := plant()
	if p == null or Game.sim == null:
		return 0.0
	return maxf(p.ready_h - Game.sim.time_h, 0.0) * 50.0 / maxf(Game.speed, 0.01)


func _name_of(peer: int) -> String:
	return Net.player_name(peer) if peer > 0 else tr("The crew")


## Platz nehmen; am Pult beginnt damit auch ein neuer Versuch.
func ask_seat(seat: int, blob: Node = null) -> void:
	if my_seat >= 0 or _asked > 0.0:
		return
	if blob and (blob.get("carried") != null or blob.get("plug") != null):
		return
	_asked = 0.4
	if decides():
		_seat(me(), seat)
	else:
		_req_seat.rpc_id(1, seat)


func leave_seat() -> void:
	if my_seat < 0:
		return
	_stand_up()
	if decides():
		_unseat(me())
	else:
		_req_leave.rpc_id(1)


## Einmaliger Handgriff: &"call" (Ventil 0–3), &"tug", &"switch" (Stellung des Zeigers), &"red"
func act(what: StringName, value := 0.0) -> void:
	if my_seat < 0:
		return
	if decides():
		_do(me(), what, value)
	else:
		_req_act.rpc_id(1, what, value)


func open_card(blob: Node) -> void:
	if world.get_node_or_null("PlantCard") != null:
		return
	var card := PlantGateCard.new(blob)
	world.add_child(card)
	card.open()


# --- Anfragen beim Host -----------------------------------------------------------------

@rpc("any_peer", "call_remote", "reliable")
func _req_seat(seat: int) -> void:
	if Net.is_host():
		_seat(multiplayer.get_remote_sender_id(), seat)


@rpc("any_peer", "call_remote", "reliable")
func _req_leave() -> void:
	if Net.is_host():
		_unseat(multiplayer.get_remote_sender_id())


@rpc("any_peer", "call_remote", "reliable")
func _req_act(what: StringName, value: float) -> void:
	if Net.is_host():
		_do(multiplayer.get_remote_sender_id(), what, value)


@rpc("any_peer", "call_remote", "unreliable_ordered")
func _req_axis(axis: Vector2) -> void:
	if Net.is_host():
		_steer(multiplayer.get_remote_sender_id(), axis)


func _seat(peer: int, seat: int) -> void:
	if seat < 0 or seat >= StartupLogic.SEATS or not _in_reach(peer, seat):
		return
	if not logic.is_live():
		if seat != StartupLogic.DESK:
			return
		var problem := PlantDeal.start_problem(plant_state())
		if problem != "":
			_refuse(peer, problem)
			return
		_begin(peer)
	logic.join(peer)
	if not logic.take(peer, seat):
		_refuse(peer, "Somebody is already there")
		return
	_heard[peer] = 0.0
	if peer == me():
		_sit_down(seat)
	else:
		_seated.rpc_id(peer, seat)
	_send_now()


func _unseat(peer: int) -> void:
	logic.let_go(peer)
	_send_now()


func _do(peer: int, what: StringName, value: float) -> void:
	match what:
		&"call":
			logic.call_out(peer, clampi(int(value), 0, StartupLogic.VALVES - 1) if is_finite(value) else 0)
		&"tug":
			logic.tug(peer)
		&"switch":
			logic.throw_switch(peer, value)
		&"red":
			logic.red_button(peer)


func _steer(peer: int, axis: Vector2) -> void:
	_heard[peer] = 0.0
	logic.steer(peer, axis)


func _in_reach(peer: int, seat: int) -> bool:
	var b: Blob = world.blobs.get(peer)
	return b != null and not b.is_ragdoll() and b.vehicle == null and b.global_position.distance_to(stand(seat).origin) < REACH


func _refuse(peer: int, reason: String) -> void:
	if peer == me():
		_refused(reason)
	elif peer > 0:
		_refused.rpc_id(peer, reason)


@rpc("authority", "call_remote", "reliable")
func _refused(reason: String) -> void:
	Sfx.play("ui_deny", null, -4.0)
	if world.hud:
		world.hud.toast(tr(reason), Palette.ZONE)


@rpc("authority", "call_remote", "reliable")
func _seated(seat: int) -> void:
	_sit_down(clampi(seat, 0, StartupLogic.SEATS - 1))


# --- Ablauf auf dem Host ----------------------------------------------------------------

func _begin(peer: int) -> void:
	var run := logic.run
	logic = StartupLogic.new()
	logic.run = run
	logic.mercy = clampf(fails * MERCY_STEP, 0.0, 1.0)
	_heard.clear()
	logic.join(peer)
	_muster()
	_helpers.clear()
	for i in Args.reactor_crew:
		_helpers.append(StartupBot.new(-2 - i, 0.8 if Args.reactor_bot < 0.0 else Args.reactor_bot, false, i + 1))
		logic.join(-2 - i)
	logic.start()


## Zum Prüfen (--reactor valve): Ein Bot führt das Pult, der eigene Blob steht am Ventil.
func start_with_crew(seat: int) -> void:
	_begin(me())
	var chief := StartupBot.new(-20, 0.85, true, 7)
	_helpers.append(chief)
	logic.join(chief.peer)
	logic.take(chief.peer, StartupLogic.DESK)
	ask_seat(seat)


## Wer in der Nähe ist, zählt zur Mannschaft; wer weggeht, nicht mehr.
func _muster() -> void:
	var desk := stand(StartupLogic.DESK).origin
	for peer: int in world.blobs:
		var b: Blob = world.blobs[peer]
		if peer <= 0 or b.has_meta("dummy"):
			continue
		var far := b.global_position.distance_to(desk)
		if far < CREW_IN:
			logic.join(peer)
		elif far > CREW_OUT:
			logic.leave(peer)
	for peer: int in logic.crew.keys():
		if peer > 0 and not world.blobs.has(peer):
			logic.leave(peer)
			continue
		# Umgefallen, weggestoßen oder eingestiegen: Platz ist frei
		var seat := logic.seat_of(peer)
		if peer > 0 and seat >= 0 and not _in_reach(peer, seat):
			logic.let_go(peer)


func _host_step(delta: float) -> void:
	for peer: int in _heard:
		_heard[peer] += delta
		if _heard[peer] > INPUT_TIMEOUT:
			logic.steer(peer, Vector2.ZERO)
	_muster()
	for h in _helpers:
		h.act(delta, logic)
	logic.step(delta)
	var events := logic.take_events()
	if not events.is_empty():
		_settle(events)
		_send_now()
		if _online():
			_events.rpc(events)
		_show(events)
	_state_t += delta
	if _state_t >= STATE_S and _online():
		_state_t = 0.0
		_state.rpc(logic.to_state())


## Folgen für die Firma: ans Netz gehen oder Notabschaltung
func _settle(events: Array) -> void:
	for e: Dictionary in events:
		match e.type:
			&"online":
				fails = 0
				PlantDeal.online(Game.sim, e.seconds, e.stars, e.crew)
				Game.send_state()
			&"scram":
				fails += 1
				PlantDeal.scram(Game.sim, e.reason)
				_black_out_valley(DARK_S)
				Game.send_state()


## Verpatzter Start: Das Tal ist kurz dunkel (ValleyLights).
func _black_out_valley(seconds: float) -> void:
	_go_dark(seconds)
	if _online():
		_go_dark.rpc(seconds)


@rpc("authority", "call_remote", "reliable")
func _go_dark(seconds: float) -> void:
	world.valley_lights.black_out(clampf(seconds, 0.0, 120.0))


func host_player_left(peer: int) -> void:
	logic.leave(peer)
	_heard.erase(peer)


func _on_registered(peer: int) -> void:
	if peer == me():
		return
	if world.valley_lights.blackout > 0.0:
		_go_dark.rpc_id(peer, world.valley_lights.blackout)
	_state_sure.rpc_id(peer, logic.to_state())


## Wichtige Änderungen gehen sofort und sicher hinaus, der Rest mit dem nächsten Takt.
func _send_now() -> void:
	if _online():
		_state_sure.rpc(logic.to_state())


@rpc("authority", "call_remote", "unreliable_ordered")
func _state(s: PackedFloat32Array) -> void:
	_take_state(s)


@rpc("authority", "call_remote", "reliable")
func _state_sure(s: PackedFloat32Array) -> void:
	_take_state(s)


func _take_state(s: PackedFloat32Array) -> void:
	var before := logic.run
	if logic.apply_state(s) and logic.run != before:
		view.snap(logic)


@rpc("authority", "call_remote", "reliable")
func _events(events: Array) -> void:
	_show(events)


# --- Am Platz ---------------------------------------------------------------------------

func _sit_down(seat: int) -> void:
	var b: Blob = world.local_blob
	if b == null:
		return
	my_seat = seat
	_axis = Vector2.ZERO
	b.input_enabled = false
	b.velocity = Vector3.ZERO
	var xf := stand(seat)
	b.global_position = xf.origin
	b.look_yaw = xf.basis.get_euler().y
	b.look_pitch = -0.12 if seat == StartupLogic.DESK else -0.05
	b.reset_physics_interpolation()
	Sfx.play("latch", b.global_position + Vector3.UP, -6.0)


func _stand_up() -> void:
	my_seat = -1
	var b: Blob = world.local_blob
	if is_instance_valid(b):
		b.input_enabled = true
		b.viewmodel.work = 0.0


func _input(event: InputEvent) -> void:
	if my_seat < 0 or bot != null:
		return
	var b: Blob = world.local_blob
	if event is InputEventMouseMotion:
		if InputDevice.grabbed():
			var rel := (event as InputEventMouseMotion).relative
			b._look(-rel.x * Blob.MOUSE_SENS, -rel.y * Blob.MOUSE_SENS)
		return
	if event is InputEventMouseButton and event.is_pressed() and not InputDevice.grabbed():
		b.capture_mouse(true)      # Fenster war nicht im Vordergrund
		get_viewport().set_input_as_handled()
		return
	if event.is_echo():
		return
	if event.is_action_pressed("interact") or event.is_action_pressed("pause"):
		leave_seat()
	elif event.is_action_pressed("jump") or event.is_action_pressed("use"):
		_press()
	elif event.is_action_pressed("drop"):
		if my_seat == StartupLogic.DESK:
			act(&"red")
	else:
		for v in StartupLogic.VALVES:
			if event.is_action_pressed("slot_%d" % (v + 1)) or event.is_action_pressed(PAD_CALLS[v]):
				if my_seat == StartupLogic.DESK:
					act(&"call", v)
				get_viewport().set_input_as_handled()
		return
	get_viewport().set_input_as_handled()


## Leertaste oder LMB: am Pult der Schalter, am Ventil ein Ruck am klemmenden Rad
func _press() -> void:
	if my_seat != StartupLogic.DESK:
		if hand:
			hand.tug()
		act(&"tug")
	elif logic.phase == StartupLogic.Phase.SYNC:
		act(&"switch", view.needle)


func _physics_process(delta: float) -> void:
	# Der letzte Schalter und der rote Knopf beenden den Versuch zwischen zwei Schritten: Folgen noch abholen
	if decides() and (logic.is_live() or logic.has_events()):
		_host_step(delta)
	_hold_seat()


## Am Platz stehen bleiben; aufstehen, sobald der Versuch vorbei ist oder der Host den Platz vergeben hat.
func _hold_seat() -> void:
	if my_seat < 0:
		return
	var b: Blob = world.local_blob
	if not is_instance_valid(b):
		my_seat = -1
		return
	if not logic.is_live() or b.is_ragdoll() or b.vehicle != null or b.global_position.distance_to(stand(my_seat).origin) > REACH:
		leave_seat()
		return
	b.velocity = Vector3.ZERO
	b.global_position = b.global_position.lerp(stand(my_seat).origin, 0.3)


func _process(delta: float) -> void:
	_asked = maxf(_asked - delta, 0.0)
	view.follow(logic, delta, decides())
	if bot:
		_drive_bot(delta)
	elif my_seat >= 0:
		_axis = Input.get_vector("move_left", "move_right", "move_back", "move_forward")
		if InputDevice.grabbed() and is_instance_valid(world.local_blob):
			(world.local_blob as Blob).pad_look(delta)
	if my_seat >= 0:
		_send_axis(delta)
	for peer: int in world.blobs:
		(world.blobs[peer] as Blob).at_wheel = logic.is_live() and logic.seat_of(peer) >= 0
	_dress(delta)
	if not result.is_empty():
		result.left = float(result.left) - delta
		if result.left <= 0.0:
			result = {}
	if logic.is_live() and view.risk >= StartupLogic.ALARM_AT and near():
		_alarm_t -= delta
		if _alarm_t <= 0.0:
			_alarm_t = 1.5
			Sfx.play("alarm", stand(StartupLogic.DESK).origin + Vector3.UP * 2.0, 0.0)


func _send_axis(delta: float) -> void:
	_input_t += delta
	if _input_t < INPUT_S:
		return
	_input_t = 0.0
	if decides():
		_steer(me(), _axis)
	else:
		_req_axis.rpc_id(1, _axis)


## Ist der eigene Blob am Kraftwerk?
func near() -> bool:
	var b: Blob = world.local_blob
	return is_instance_valid(b) and b.global_position.distance_to(stand(StartupLogic.DESK).origin) < CREW_IN


## Bauwerk nach dem Zustand des Werks und des Versuchs
func _dress(_delta: float) -> void:
	var state := plant_state()
	if notice:
		var for_sale := Game.sim != null and state == &"" and PlantDeal.unlocked(Game.sim)
		notice.show_state((PlantView.SALE if for_sale else PlantView.LOCKED) if state == &"" else state)
	var s := _station()
	for v in StartupLogic.VALVES:
		s.turn_valve(_pipe(v), view.valves[v])
	if Args.power_station != "":
		return       # Bau wird einzeln geprüft
	var p := plant()
	var look := PowerStation.RUIN
	var amount := 0.0
	match state:
		PlantSource.BUILDING:
			look = PowerStation.BUILDING
			amount = p.progress
		PlantSource.IDLE:
			look = PowerStation.STARTING if logic.is_live() else PowerStation.IDLE
			amount = logic.progress() if logic.is_live() else 0.0
		PlantSource.RUNNING:
			look = PowerStation.RUNNING
			amount = 1.0
		PlantSource.FAULT:
			look = PowerStation.FAULT
			amount = 1.0 - p.progress
	if logic.is_live():
		s.set_dials({&"heat": view.rods, &"pressure": view.pressure, &"water": 1.0 - view.vent, &"power": view.power})
	else:
		s.set_dials(PowerStationLook.dials(look, amount))
	if look != _look or absf(amount - _amount) > 0.003:
		_look = look
		_amount = amount
		s.show_state(look, amount)


# --- Was man davon hört und sieht -------------------------------------------------------

func _show(events: Array) -> void:
	var desk := stand(StartupLogic.DESK).origin + Vector3.UP * 1.2
	for e: Dictionary in events:
		happened.emit(e)
		var valve := int(e.get("valve", -1))
		var at := wheel_at(valve) if valve >= 0 and valve < StartupLogic.VALVES else desk
		match e.get("type", &""):
			&"stage":
				Sfx.play("power_up" if int(e.stage) == 0 else "success", desk, -2.0, 0.8 + 0.08 * int(e.stage))
				ReactorFx.stage(near())
			&"order":
				if my_seat == StartupLogic.DESK:
					Sfx.play("ui_notify", null, -8.0)
			&"call":
				Sfx.play("bell", at, 0.0, 1.0 + 0.12 * valve)
			&"order_done":
				Sfx.play("clack", at, 2.0)
				Sfx.play("sparkle", at, -4.0)
				Fx.steam(at)
			&"order_missed":
				Sfx.play("fail", null if near() else at, -5.0)
				Fx.steam(at, Fx.SMOKE, 26)
				ReactorFx.jolt(at, 0.35)
			&"jam":
				Sfx.play("squeak", at, 2.0, 0.6)
			&"tug":
				Sfx.play("clack", at, 0.0, 0.7)
			&"unjam":
				Sfx.play("pop", at, 3.0, 0.8)
				Fx.steam(at, Fx.SMOKE, 8)
			&"surge":
				Sfx.play("fizzle", desk, 0.0, 0.7)
				ReactorFx.jolt(desk, 0.25)
			&"warn":
				Sfx.play("alarm", desk, 2.0)
				if near():
					ReactorFx.alarm()
			&"sync":
				Sfx.play("spin_up", desk, 2.0)
			&"sync_hit":
				Sfx.play("breaker", desk, 4.0, 0.7 + 0.15 * int(e.hits))
				ReactorFx.jolt(desk, 0.3 + 0.1 * int(e.hits))
			&"sync_miss":
				Sfx.play("zap", desk, 0.0)
				ReactorFx.jolt(desk, 0.3)
			&"online":
				result = {"ok": true, "seconds": e.seconds, "stars": e.stars, "reason": "", "left": RESULT_S}
				ReactorFx.online(_station().global_position)
			&"scram":
				result = {"ok": false, "seconds": 0.0, "stars": 0, "reason": e.reason, "left": RESULT_S}
				Sfx.play("alarm", desk, 4.0)
				ReactorFx.jolt(desk, 0.8)
			&"abort":
				if near() and world.hud:
					world.hud.toast(tr("Nobody at the controls. The start was called off."), Palette.ZONE)
		if hud:
			hud.tell(e)


## Kaufen und Bauen feiern Milestones und Telefon; hier nur, was man am Bauwerk merkt.
func _on_sim_event(e: Dictionary) -> void:
	if e.get("type", &"") == &"plant_scram" and not near() and world.hud:
		world.hud.toast(tr("Emergency shutdown at the plant. The valley is dark."), Palette.LED_RED)


# --- Bots -------------------------------------------------------------------------------

## --reactor-bot: Der eigene Blob spielt von selbst, auf demselben Weg wie ein Spieler. Statt zu laufen,
## steht er nach der Laufzeit am nächsten Platz.
func start_bot(skill: float) -> void:
	bot = StartupBot.new(me(), skill, decides(), 1 + me() % 1000)


var _bot_walk := 0.0

func _drive_bot(delta: float) -> void:
	_axis = Vector2.ZERO
	var b: Blob = world.local_blob
	if b == null or not logic.is_live():
		return
	bot.think(delta, logic)
	if bot.want_seat != my_seat:
		if my_seat >= 0:
			leave_seat()
			_bot_walk = StartupBot.WALK_S
		_bot_walk -= delta
		if bot.want_seat >= 0 and _bot_walk <= 0.0 and _asked <= 0.0:
			go_to(bot.want_seat)
			ask_seat(bot.want_seat)
		return
	_axis = bot.axis
	for m: Array in bot.moves:
		act(m[0], float(m[1]))


## Eigenen Blob an einen Platz stellen (Prüfen, Bots)
func go_to(seat: int) -> void:
	var b: Blob = world.local_blob
	var xf := stand(seat)
	b.velocity = Vector3.ZERO
	b.global_position = xf.origin
	b.look_yaw = xf.basis.get_euler().y
	b.look_pitch = -0.12
	b.reset_physics_interpolation()
