class_name TurbineSync
extends Node3D
## Gasturbinen in der Welt und über das Netz: stellt für jede TurbineSource einen Anhänger hin, hängt ihn
## an den Van, steckt Kabel, tankt. Der Host entscheidet; den Anhänger am Haken rechnet, wer den Van rechnet,
## Kabel und Schlauch rechnet, wer ihr Ende hält. Liegt als Kind „Turbines“ unter der Welt, damit der
## Node-Pfad auf allen Rechnern gleich ist.
##
## Dauerhaft steht alles in der Quelle (at, towed, socket, fuel): So kommt es in den Spielstand und jede
## Sekunde zu den Gästen. Was sofort passieren soll, läuft über die RPCs hier.

const TURN_RATE := 1.0 / 30.0
const POINT_RATE := 1.0 / 15.0
const NOTE_TIME := 0.5                 ## so oft merkt sich der Host, wo der gezogene Anhänger ist
const LOOK_TIME := 0.2
const GRAB_WAY := 4.5                  ## m; weiter weg glaubt der Host keinem Griff
const KNOCK := 2.2                     ## m/s: Ab hier wirft der Anhänger Leute um

var world: Node
var units := {}                        ## id der Quelle → TurbineUnit
var station: FuelStation
var yard: TurbineYard

var _pending := {}                     ## Gast: Stand aus dem Snapshot, bis die Quelle da ist
var _look := 0.0
var _turn_t := 0.0
var _point_t := 0.0
var _note_t := 0.0
var _calm := 0.0
var _started := false
var _ball: MeshInstance3D


func _init(w: Node) -> void:
	world = w
	name = "Turbines"
	process_priority = 100             # nach Blobs und Kamera: Das Kabel endet in der Hand dieses Bilds
	process_physics_priority = 2       # nach Van und Anhänger


func _ready() -> void:
	yard = TurbineYard.new(self)
	add_child(yard)
	station = FuelStation.new(self)
	add_child(station)
	station.show_parts(false, false)


func me() -> int:
	return Net.my_id()


func decides() -> bool:
	return not Net.is_online() or Net.is_host()


func ground(x: float, z: float) -> float:
	return world.valley.height(x, z)


func number_of(line: TurbineLine) -> int:
	return (units[line.key] as TurbineUnit).number if units.has(line.key) else 0


func unit_of(number: int) -> TurbineUnit:
	return units.get(StringName("turbine_%d" % number))


func towed_unit() -> TurbineUnit:
	for u: TurbineUnit in units.values():
		if u.trailer.is_towed():
			return u
	return null


## Turbine, in deren Stutzen gerade die Zapfpistole steckt
func fuelling() -> TurbineUnit:
	return unit_of(station.line.state.circuit) if station.line.state.mode == CordState.PLUGGED else null


func lines() -> Array[TurbineLine]:
	var out: Array[TurbineLine] = [station.line]
	for u: TurbineUnit in units.values():
		out.append(u.line)
	return out


func line_at(key: StringName) -> TurbineLine:
	if key == station.line.key:
		return station.line
	return (units[key] as TurbineUnit).line if units.has(key) else null


# --- Abgleich mit der Simulation -----------------------------------------------------------------------

func _refresh() -> void:
	if Game.sim == null:
		return
	if _ball == null and world.van:
		_ball = _fit_ball(world.van)
	var fleet := TurbineFleet.all(Game.sim.sources)
	var seen := {}
	var lamps: Array[StringName] = [&"off", &"off", &"off", &"off"]
	for t in fleet:
		seen[t.id] = true
		if not units.has(t.id):
			_bring(t)
		var u: TurbineUnit = units[t.id]
		u.model.show_source(t)
		u.model.night = world.day_night.is_night()
		if u.line.state.mode == CordState.PLUGGED:
			lamps[u.line.state.socket] = u.model.lamp
	for id: StringName in units.keys():
		if not seen.has(id):
			_take_away(id)
	_started = true
	station.show_parts(not fleet.is_empty(), not fleet.is_empty() and world.get(&"datacenter") == null)
	station.show_lamps(lamps)
	yard.show_bays(units)


## Kugelkopf am Rahmen des Vans; in der Explosionsansicht wandert er mit dem Rahmen
func _fit_ball(van: Van) -> MeshInstance3D:
	var frame := van.model.part(&"Frame") if van.model else null
	var ball := ModelShelf.take(TrailerModel.FILE, &"van_ball")
	var at := Transform3D(Basis.IDENTITY, Vector3(0, 0, Trailer.BALL.z))
	ball.transform = van.model.rest(&"Frame").affine_inverse() * at if frame else at
	(frame if frame else van as Node3D).add_child(ball)
	return ball


func _bring(t: TurbineSource) -> void:
	var u := TurbineUnit.new(self, t.id)
	units[t.id] = u
	add_child(u)
	var known: Dictionary = _pending.get(t.id, {})
	_pending.erase(t.id)
	var pose: Transform3D = known.get("pose", TurbineSource.unpack_pose(t.at) if not t.at.is_empty() else TurbinePlan.bay(u.number - 1, ground))
	u.trailer.park(pose)
	var towed: bool = known.get("towed", t.towed)
	if towed and world.van and towed_unit() == null:
		u.trailer.hitch(world.van, true)
		u.trailer.snap(known.get("turn", _near_turn(pose)))
	elif decides():
		t.towed = false
	var d: Dictionary = known.get("line", {"mode": CordState.PLUGGED, "circuit": 0, "socket": t.socket} if t.socket >= 0 else {})
	_restore_line(u.line, d)
	if _started and world.is_inside_tree() and t.at.is_empty():
		Sfx.play("set_heavy", pose.origin, -4.0)


## Lage hinter dem Van aus einem Spielstand; der Van kann inzwischen versetzt worden sein.
func _near_turn(pose: Transform3D) -> Quaternion:
	var turn: Vector3 = (world.van.global_basis.orthonormalized().inverse() * pose.basis.orthonormalized()).get_euler()
	return Quaternion(Vector3.UP, clampf(turn.y, -Trailer.FOLD, Trailer.FOLD))


func _take_away(id: StringName) -> void:
	var u: TurbineUnit = units[id]
	units.erase(id)
	if world.local_blob and world.local_blob.plug == u.line:
		world.local_blob.hold_plug(null)
	u.trailer.unhitch()
	Sfx.play("whoosh", u.trailer.global_position, -4.0, 0.7)
	u.queue_free()


# --- Kuppeln -------------------------------------------------------------------------------------------

func request_tow(u: TurbineUnit, on: bool) -> void:
	if decides():
		_host_tow(me(), u.id, on)
	else:
		_req_tow.rpc_id(1, u.id, on)


@rpc("any_peer", "call_remote", "reliable")
func _req_tow(id: StringName, on: bool) -> void:
	if Net.is_host():
		_host_tow(multiplayer.get_remote_sender_id(), id, on)


func _host_tow(peer: int, id: StringName, on: bool) -> void:
	var u: TurbineUnit = units.get(id)
	var b: Blob = world.blobs.get(peer)
	if u == null or b == null or u.trailer.is_towed() == on or b.global_position.distance_to(u.trailer.hitch_point()) > GRAB_WAY:
		return
	if on and u.hitch_problem(world.van) != "":
		return
	if not on and absf(world.van.speed) > 1.2:
		return
	_tow(id, on, u.trailer.global_transform)
	if Net.is_online():
		_tow.rpc(id, on, u.trailer.global_transform)
	_note(u)
	Game.send_state()


@rpc("authority", "call_remote", "reliable")
func _tow(id: StringName, on: bool, pose: Transform3D) -> void:
	var u: TurbineUnit = units.get(id)
	if u == null:
		if _pending.has(id):
			_pending[id].towed = on
			_pending[id].pose = pose
		return
	if on:
		u.trailer.hitch(world.van)
		Sfx.play("clack", u.trailer.hitch_point(), 0.0, 0.7)
		Sfx.play("set_heavy", u.trailer.hitch_point(), -8.0, 1.3)
	else:
		u.trailer.park(pose)
		Sfx.play("clack", u.trailer.hitch_point(), -2.0, 0.85)
		Sfx.play("drill", u.trailer.hitch_point(), -14.0, 0.6)


## Host: Lage in die Quelle schreiben, von dort geht sie in Spielstand und Zustand.
func _note(u: TurbineUnit) -> void:
	var t := u.source()
	if t:
		t.towed = u.trailer.is_towed()
		t.at = TurbineSource.pack_pose(u.trailer.global_transform)


@rpc("any_peer", "call_remote", "unreliable_ordered")
func _bearing(turn: Quaternion) -> void:
	var u := towed_unit()
	if u and multiplayer.get_remote_sender_id() == world.van.seats.authority():
		u.trailer.follow(turn)


# --- Kabel und Schlauch ----------------------------------------------------------------------------------

func request_grab(line: TurbineLine) -> void:
	if decides():
		_host_grab(me(), line.key)
	else:
		_req_grab.rpc_id(1, line.key)


@rpc("any_peer", "call_remote", "reliable")
func _req_grab(key: StringName) -> void:
	if Net.is_host():
		_host_grab(multiplayer.get_remote_sender_id(), key)


func _host_grab(peer: int, key: StringName) -> void:
	var line := line_at(key)
	var b: Blob = world.blobs.get(peer)
	if line == null or b == null or b.global_position.distance_to(line.plug_position()) > GRAB_WAY:
		return
	for other in lines():
		if other.state.holder == peer:
			return
	var was := line.state.mode
	if units.has(key):
		var u: TurbineUnit = units[key]
		if u.trailer.is_towed() or was == CordState.LOOSE and not TurbinePlan.in_reach(u.trailer.global_position):
			return
	var at := line.plug_position()                # gleich gilt es als gehalten, liegt aber noch nicht aus
	if not line.state.grab(peer):
		return
	if was == CordState.PLUGGED and units.has(key):
		var live: bool = (units[key] as TurbineUnit).source().is_running()
		TurbineFleet.plug(Game.sim, key, -1)
		if live:
			world.sync.fx_all(&"sound", at, ["zap", -2.0, 0.8])
		Game.send_state()
	world.sync.fx_all(&"sound", at, ["clack" if was == CordState.PLUGGED else "pop", -6.0, 1.0])
	_spread(line, peer)


func request_plug(line: TurbineLine, socket: int) -> void:
	if decides():
		_host_plug(me(), line.key, socket)
	else:
		_req_plug.rpc_id(1, line.key, socket)


@rpc("any_peer", "call_remote", "reliable")
func _req_plug(key: StringName, socket: int) -> void:
	if Net.is_host():
		_host_plug(multiplayer.get_remote_sender_id(), key, socket)


func _host_plug(peer: int, key: StringName, wanted: int) -> void:
	var line := line_at(key)
	var b: Blob = world.blobs.get(peer)
	if line == null or not units.has(key) or b == null or line.state.holder != peer or b.global_position.distance_to(TurbinePlan.feed()) > GRAB_WAY:
		return
	if not Game.sim.sites.is_rented(TurbineFleet.SITE):
		_say(peer, "The data center is not finished yet")
		return
	var socket := CableRules.free_socket(TurbineFleet.taken(Game.sim.sources), clampi(wanted, 0, TurbineFleet.MAX - 1), TurbineFleet.MAX)
	if socket < 0 or not TurbineFleet.plug(Game.sim, key, socket) or not line.state.plug(peer, 0, socket):
		return
	world.sync.fx_all(&"sound", TurbinePlan.feed(), ["clack", 0.0, 0.8])
	_spread(line, peer)
	Game.send_state()


## Der eigene Blob lässt los. Die Hände sind sofort frei, der Host zieht nach.
func request_drop(line: TurbineLine) -> void:
	if line.state.mode != CordState.HELD or line.state.holder != me():
		return
	if world.local_blob and world.local_blob.plug == line:
		world.local_blob.hold_plug(null)
	if decides():
		_host_drop(me(), line.key)
	else:
		_req_drop.rpc_id(1, line.key)


@rpc("any_peer", "call_remote", "reliable")
func _req_drop(key: StringName) -> void:
	if Net.is_host():
		_host_drop(multiplayer.get_remote_sender_id(), key)


func _host_drop(peer: int, key: StringName) -> void:
	var line := line_at(key)
	if line and line.state.drop(peer):
		_spread(line, 0)


func host_player_left(peer: int) -> void:
	for line in lines():
		if line.state.holder == peer:
			line.state.come_loose()
			_spread(line, 0)
		elif line.worker == peer:
			line.freeze()


## Host: neuen Zustand anwenden und allen sagen. by: wer das Ende in der Hand hat oder eben eingesteckt hat
func _spread(line: TurbineLine, by: int) -> void:
	_settle(line, by)
	if Net.is_online():
		_line.rpc(line.key, line.state.to_dict(), by)


@rpc("authority", "call_remote", "reliable")
func _line(key: StringName, d: Dictionary, by: int) -> void:
	var line := line_at(key)
	if line == null:
		if _pending.has(key):
			_pending[key].line = d
		return
	line.state.apply(d)
	_settle(line, by)


## Folgen eines Zustands auf diesem Rechner.
func _settle(line: TurbineLine, by: int) -> void:
	line.reset_pull()
	var b: Blob = world.local_blob
	var own := line.state.mode == CordState.HELD and line.state.holder == me()
	if b and own and b.plug != line:
		b.hold_plug(line)
	elif b and not own and b.plug == line:
		b.hold_plug(null)
	match line.state.mode:
		CordState.HELD:
			var c: Blob = world.blobs.get(line.state.holder)
			line.take(not line.cable.visible or line.paid <= 0.0, world.cords._hand_of(c) if c else line.exit(), own)
		CordState.PLUGGED:
			line.seat_in(by, by == me())
		_:
			line.reel_home()
	line.spot.set_active(line.state.mode != CordState.HELD)
	line.show_plug()


## Ohne Weg dorthin: Spielstand und spätes Beitreten
func _restore_line(line: TurbineLine, d: Dictionary) -> void:
	line.state.apply(d)
	match line.state.mode:
		CordState.PLUGGED:
			var y: float = line.floor_y.call()
			line.lie_on(TurbinePlan.hose_way(line.exit(), line.cord_point(), y) if line == station.line \
				else TurbinePlan.cable_way(line.exit(), line.cord_point(), line.state.socket, y))
		CordState.HELD:
			line.take(true, line.exit() + Vector3.DOWN * 0.2, line.state.holder == me())
		_:
			line.stow()
	line.spot.set_active(line.state.mode != CordState.HELD)


# --- Tanken ----------------------------------------------------------------------------------------------

func request_fuel(u: TurbineUnit) -> void:
	if decides():
		_host_fuel(me(), u.id)
	else:
		_req_fuel.rpc_id(1, u.id)


@rpc("any_peer", "call_remote", "reliable")
func _req_fuel(id: StringName) -> void:
	if Net.is_host():
		_host_fuel(multiplayer.get_remote_sender_id(), id)


func _host_fuel(peer: int, id: StringName) -> void:
	var u: TurbineUnit = units.get(id)
	var b: Blob = world.blobs.get(peer)
	var hose := station.line
	if u == null or b == null or hose.state.holder != peer or b.global_position.distance_to(u.model.filler().origin) > GRAB_WAY:
		return
	if u.source().fuel > 0.99:
		_say(peer, "The tank is full")
		return
	if not Game.sim.ledger.can_afford(TurbineFleet.tank_price() * 0.02):
		_say(peer, "Not enough money")
		return
	if hose.state.plug(peer, u.number, 0):
		world.sync.fx_all(&"sound", u.model.filler().origin, ["clack", -4.0, 1.2])
		_spread(hose, peer)


func request_stop_fuel() -> void:
	if decides():
		_host_stop_fuel()
	else:
		_req_stop_fuel.rpc_id(1)          # die Entfernung prüft der Host


@rpc("any_peer", "call_remote", "reliable")
func _req_stop_fuel() -> void:
	var b: Blob = world.blobs.get(multiplayer.get_remote_sender_id())
	if Net.is_host() and b and b.global_position.distance_to(station.line.plug_position()) <= GRAB_WAY:
		_host_stop_fuel()


## Pistole raus; die Feder zieht den Schlauch zurück zur Säule.
func _host_stop_fuel() -> void:
	var hose := station.line
	if hose.state.mode != CordState.PLUGGED:
		return
	world.sync.fx_all(&"sound", hose.plug_position(), ["clack", -2.0, 1.4])
	hose.state.come_loose()
	_spread(hose, 0)
	Game.send_state()


func _pump(delta: float) -> void:
	var u := fuelling()
	if station.line.state.mode != CordState.PLUGGED or station.line.cable.arrival() < 1.0:
		return
	if u == null or u.trailer.is_towed() or TurbineFleet.fill(Game.sim, u.id, delta / TurbineFleet.FILL_S) <= 0.0:
		_host_stop_fuel()


func _say(peer: int, text: String) -> void:
	if peer == me():
		_refused(text)
	else:
		_refused.rpc_id(peer, text)


@rpc("authority", "call_remote", "reliable")
func _refused(text: String) -> void:
	Sfx.play("ui_deny", null, -4.0)
	if world.hud:
		world.hud.toast(tr(text), Palette.ZONE)


# --- Jeder Schritt -----------------------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	_look -= delta
	if _look <= 0.0:
		_look = LOOK_TIME
		if decides() or world.sync.has_snapshot:
			_refresh()
	var b: Blob = world.local_blob
	var held := b.plug as TurbineLine if b else null
	if held and held.pull(b, world.cords._hand_of(b), delta):
		request_drop(held)
		Sfx.play("whoosh", held.cable.tip(), -6.0, 1.2)
		world.hud.toast(tr("That is all the cable there is"), Palette.LED_YELLOW)
	for line in lines():
		if line.settle(delta) and Net.is_online():
			_rest.rpc(line.key, line.pack())
	for u: TurbineUnit in units.values():
		u.model.paid = u.line.out_share()
	if decides() and Game.sim:
		_pump(delta)
	_drag_along(delta)
	if b:
		_knock(b, delta)
	if Net.is_online():
		_stream(delta)


func _drag_along(delta: float) -> void:
	var u := towed_unit()
	if u == null:
		return
	if Net.is_online() and world.van.seats.authority() == me() and world.van.simulating:
		_turn_t += delta
		if _turn_t >= TURN_RATE:
			_turn_t = fmod(_turn_t, TURN_RATE)
			_bearing.rpc(u.trailer.bearing())
	if decides():
		_note_t += delta
		if _note_t >= NOTE_TIME:
			_note_t = 0.0
			_note(u)


## Wer dem Anhänger im Weg steht, purzelt. Jeder rechnet das für seinen eigenen Blob, wie beim Van.
func _knock(b: Blob, delta: float) -> void:
	_calm = maxf(0.0, _calm - delta)
	var u := towed_unit()
	if u == null or _calm > 0.0 or b.vehicle or b.is_ragdoll() or absf(world.van.speed) < KNOCK:
		return
	var t := u.trailer
	var at := t.global_transform.affine_inverse() * (b.global_position + Vector3.UP * 0.6)
	if not Trailer.BOX.grow(Blob.RADIUS + 0.12).has_point(at):
		return
	_calm = 1.0
	var way: Vector3 = -t.global_basis.z * world.van.speed
	var out := t.global_basis.x * signf(at.x)
	b.flop(way * 0.7 + out * 2.0 + Vector3.UP * 2.2, out.cross(Vector3.UP) * 5.0)
	Sfx.play("thud", b.global_position, 0.0, 0.8)


func _process(_delta: float) -> void:
	for line in lines():
		if line.state.mode == CordState.HELD:
			line.show_plug(_in_hand(line))
		elif line.is_home() or not line.cable.resting or line.cable.settling():
			line.show_plug()


## Das Ende, wie es der Blob in der Hand zeigt; null, wenn man es dort nicht sieht.
func _in_hand(line: TurbineLine) -> Node3D:
	var b: Blob = world.blobs.get(line.state.holder)
	if b == null or b.is_ragdoll() or b.visual == null or b.held_item() != line.item():
		return null
	if b.viewmodel and b.viewmodel.visible:
		return b.viewmodel.held()
	return b.visual.model.arms[1].item if b.visual.model else null


func _stream(delta: float) -> void:
	_point_t += delta
	if _point_t < POINT_RATE:
		return
	_point_t = fmod(_point_t, POINT_RATE)
	for line in lines():
		if line.cable.simulated and line.cable.visible and (line.state.holder == me() or line.worker == me()):
			_points.rpc(line.key, line.pack())


@rpc("any_peer", "call_remote", "unreliable_ordered")
func _points(key: StringName, data: PackedByteArray) -> void:
	_take_points(key, data)


## Letzter Stand eines Kabels, das jetzt liegt.
@rpc("any_peer", "call_remote", "reliable")
func _rest(key: StringName, data: PackedByteArray) -> void:
	_take_points(key, data)
	var line := line_at(key)
	if line and line.worker == multiplayer.get_remote_sender_id():
		line.worker = 0


func _take_points(key: StringName, data: PackedByteArray) -> void:
	var line := line_at(key)
	var from := multiplayer.get_remote_sender_id()
	if line == null or not (line.state.holder == from or line.worker == from) or line.cable.simulated:
		return
	var pts := line.unpack(data)
	if not pts.is_empty():
		line.paid = CableRope.length_of(pts)
		line.cable.follow(pts)


# --- Karte ---------------------------------------------------------------------------------------------------

## Marken für Karte und Navi: die am Rechenzentrum zusammen als eine, jede andere einzeln. Am Haken fährt
## sie mit dem Van mit und braucht keine.
func map_marks() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var home: Array[TurbineUnit] = []
	for u: TurbineUnit in units.values():
		if u.trailer.is_towed():
			continue
		if TurbinePlan.pad_at(u.trailer.global_position) >= 0:
			home.append(u)
		else:
			out.append(_mark(u, Fmt.t("Turbine %d") % u.number, u.model.lamp))
	if not home.is_empty():
		var worst := &"off"
		for l: StringName in [&"on", &"low", &"dry"]:
			if home.any(func(u: TurbineUnit) -> bool: return u.model.lamp == l):
				worst = l
		out.append(_mark(home[0], Fmt.t("%d turbines") % home.size() if home.size() > 1 else Fmt.t("Turbine %d") % home[0].number, worst))
	return out


func _mark(u: TurbineUnit, label: String, lamp: StringName) -> Dictionary:
	var p := u.trailer.global_position
	var color: Color = {&"on": UiKit.MINT, &"low": UiKit.BUTTER, &"dry": UiKit.ALARM}.get(lamp, UiKit.SAND)
	return {"kind": Places.PIN, "pos": Vector2(p.x, p.z), "label": label, "icon": "fan", "color": color}


# --- Beitritt ------------------------------------------------------------------------------------------------

func snapshot() -> Dictionary:
	var out := {}
	for u: TurbineUnit in units.values():
		out[u.id] = {"pose": u.trailer.global_transform, "towed": u.trailer.is_towed(), "turn": u.trailer.bearing(), "line": u.line.state.to_dict()}
	return {"units": out, "hose": station.line.state.to_dict()}


func apply_snapshot(d: Variant) -> void:
	if not d is Dictionary:
		return
	_pending = (d as Dictionary).get("units", {})
	_look = 0.0
	_refresh()
	var hose: Dictionary = (d as Dictionary).get("hose", {})
	if int(hose.get("mode", 0)) != CordState.LOOSE:
		_restore_line(station.line, hose)
