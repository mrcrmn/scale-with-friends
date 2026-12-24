class_name BoatSync
extends Node
## Boote im Netz (world.boats): legt die fahrbaren Boote an ihre Liegeplätze, vergibt Sitze (Host), verteilt
## Lage und Motorstand dessen, der steuert, und hält die Ladung fest.
##
## - Wer steuert, rechnet; ohne Steuermann der Host. Leere, stille Boote ruhen und kosten kein Netz.
## - Ladung: Was ruhig im Boot liegt, zurrt der Host fest (stowed). Jeder zeigt es an seiner Stelle an Deck,
##   gerechnet wird es nicht mehr. Wer es greift oder das Boot umkippt, löst es.
## - Was ins Wasser fällt, schwimmt (WaterFloat) und landet irgendwann in der Fundkiste der Marina.
## - Herrenlose Boote sind am nächsten Morgen wieder an ihrem Platz.

const RATE := 1.0 / 30.0
const HOLD_EVERY := 0.5          ## s zwischen zwei Blicken in die Boote
const CALM := 0.7                ## m/s: so ruhig muss Ladung liegen
const GRACE := 1.2               ## s nach dem Lösen, bevor wieder festgezurrt wird
const NUDGE := 4.0               ## m/s: schneller macht ein Rempler kein ruhendes Boot
const HOME_FAR := 70.0           ## m: näher holt nachts niemand ein Boot weg
const HOME_OFF := 6.0            ## m vom Liegeplatz, ab hier gilt es als weg

var world: Node
var boats: Array[Boat] = []
var berths: Array[Dictionary] = []     ## je Boot {boat, xf, dock}
var stowed := {}                 ## uid → [Boot, Lage an Deck]
var drift: WaterFloat
var traffic: BoatTraffic

var _t := 0.0
var _look := 0.0
var _grace := {}                 ## uid → Zeitpunkt (ms), ab dem es wieder festgezurrt werden darf


func _init(w: Node) -> void:
	world = w
	name = "Boote"
	process_physics_priority = 2     # nach den Booten: Ladung und Mitfahrer sitzen im selben Schritt richtig


func _ready() -> void:
	Controls.ensure_van()
	Boat.stream = Stream.new(world.valley)
	Boat.ground = world.valley.height
	berths = HarborPlan.berths()
	for i in berths.size():
		var b := Boat.create(berths[i].boat)
		b.index = i
		b.title = berths[i].title
		b.paint = berths[i].paint
		b.name = "Boat%d" % i
		b.transform = berths[i].xf               # vor dem Einhängen: Im Ursprung steht die Garage
		add_child(b)
		boats.append(b)
		b.rest(berths[i].xf)
		b.seats.changed.connect(_on_seats)
	drift = WaterFloat.new(world, self)
	add_child(drift)
	traffic = BoatTraffic.new(world)
	add_child(traffic)
	Game.sim_event.connect(_on_sim_event)


func _exit_tree() -> void:
	Boat.stream = null
	Boat.ground = Callable()
	WakeField.reset()


func _decides() -> bool:
	return not Net.is_online() or Net.is_host()


func _boat(i: int) -> Boat:
	return boats[i] if i >= 0 and i < boats.size() else null


## Boot, in dem dieser Spieler sitzt.
func boat_of(peer: int) -> Boat:
	for b in boats:
		if b.seats.seat_of(peer) >= 0:
			return b
	return null


# --- Laufend ------------------------------------------------------------------------------------

func _physics_process(dt: float) -> void:
	_carry_cargo()
	_look -= dt
	if _look <= 0.0:
		_look = HOLD_EVERY
		if _decides():
			_stow_calm()
		_weigh()
	if not Net.is_online():
		return
	_t += dt
	if _t < RATE:
		return
	_t = 0.0
	for b in boats:
		if b.resting or not b.simulating or b.seats.authority() != Net.my_id():
			continue
		var s := b.net_state()
		_state.rpc(b.index, s[0], s[1], s[2], s[3], s[4])


@rpc("any_peer", "call_remote", "unreliable_ordered")
func _state(i: int, pos: Vector3, rot: Quaternion, vel: Vector3, spin: Vector3, engine: Vector4) -> void:
	var b := _boat(i)
	if b == null or multiplayer.get_remote_sender_id() != b.seats.authority():
		return
	if pos.is_finite() and rot.is_finite() and rot.length_squared() > 0.5 and vel.is_finite() and spin.is_finite() and engine.is_finite():
		b.apply_net_state(pos, rot.normalized(), vel.limit_length(40.0), spin.limit_length(12.0), engine.clamp(-Vector4.ONE * 1.5, Vector4.ONE * 1.5))


# --- Sitze --------------------------------------------------------------------------------------

## Platz in Boot index, −1, −1 = aussteigen.
func request_seat(index: int, seat: int) -> void:
	if _decides():
		_host_seat(Net.my_id(), index, seat)
	else:
		_req_seat.rpc_id(1, index, seat)


@rpc("any_peer", "call_remote", "reliable")
func _req_seat(index: int, seat: int) -> void:
	if Net.is_host():
		_host_seat(multiplayer.get_remote_sender_id(), index, seat)


func _host_seat(peer: int, index: int, seat: int) -> void:
	var to := _boat(index)
	if to:
		seat = to.seats.pick(seat)
		if seat < 0:
			return
		if world.van and world.van.seats.seat_of(peer) >= 0:
			world.sync._host_seat(peer, -1)
	for b in boats:
		if b != to and b.seats.leave(peer) >= 0:
			_tell_seats(b)
	if to and to.seats.sit(peer, seat):
		_tell_seats(to)


func _tell_seats(b: Boat) -> void:
	if Net.is_online():
		_seats_state.rpc(b.index, b.seats.seats)


@rpc("authority", "call_remote", "reliable")
func _seats_state(i: int, list: PackedInt32Array) -> void:
	var b := _boat(i)
	if b:
		b.seats.set_all(list)


func _on_seats() -> void:
	for id: int in world.blobs:
		if is_instance_valid(world.blobs[id]):
			seat_blob(world.blobs[id])


## Blob dorthin setzen, wo er laut Host sitzt (auch gleich beim Entstehen eines Mitspielers).
func seat_blob(blob: Blob) -> void:
	var b := boat_of(blob.peer_id)
	if b:
		blob.aboard.sit(b, b.seats.seat_of(blob.peer_id))
	elif blob.aboard.active():
		blob.aboard.leave()


func host_player_left(peer: int) -> void:
	_host_seat(peer, -1, -1)


## Tritt eines Mitfahrers im Tretboot, an den, der es rechnet.
func send_legs(b: Boat, push: float) -> void:
	if b.simulating:
		b.legs[Net.my_id()] = push
	elif Net.is_online():
		_legs.rpc_id(b.seats.authority(), b.index, push)


@rpc("any_peer", "call_remote", "unreliable_ordered")
func _legs(i: int, push: float) -> void:
	var b := _boat(i)
	var peer := multiplayer.get_remote_sender_id()
	if b and b.seats.seat_of(peer) > 0 and is_finite(push):
		b.legs[peer] = clampf(push, -1.0, 1.0)


# --- Ruhen und wecken ---------------------------------------------------------------------------

## Host: Boot liegt still, alle legen es an dieselbe Stelle.
func host_rest(b: Boat) -> void:
	if not _decides():
		return
	var xf := b.resting_place()
	b.rest(xf)
	if Net.is_online():
		_rest.rpc(b.index, xf)


@rpc("authority", "call_remote", "reliable")
func _rest(i: int, xf: Transform3D) -> void:
	var b := _boat(i)
	if b and b.seats.is_empty():
		b.rest(xf)


## Ein fahrendes Boot stößt mit diesem Schwung (Ns) an ein ruhendes.
func nudge(b: Boat, swing: Vector3, at: Vector3) -> void:
	if _decides():
		_host_nudge(b, swing, at)
	else:
		_req_nudge.rpc_id(1, b.index, swing, at)


@rpc("any_peer", "call_remote", "reliable")
func _req_nudge(i: int, swing: Vector3, at: Vector3) -> void:
	var b := _boat(i)
	if Net.is_host() and b and swing.is_finite() and at.is_finite() and boat_of(multiplayer.get_remote_sender_id()):
		_host_nudge(b, swing, at)


func _host_nudge(b: Boat, swing: Vector3, at: Vector3) -> void:
	if not b.resting:
		return
	_host_wake(b)
	swing.y = 0.0
	b.apply_impulse(swing.limit_length(b.mass * NUDGE), (at - b.global_position).limit_length(b.tune.length * 0.5))


func _host_wake(b: Boat) -> void:
	if not b.resting:
		return
	b.wake_up()
	if Net.is_online():
		_woken.rpc(b.index)


@rpc("authority", "call_remote", "reliable")
func _woken(i: int) -> void:
	var b := _boat(i)
	if b:
		b.wake_up()


# --- Zurückstellen ------------------------------------------------------------------------------

## Boot flottmachen: aufrichten, wo es liegt, oder ins tiefe Wasser setzen.
func request_rescue(b: Boat, upright := false) -> void:
	if _decides():
		_host_rescue(Net.my_id(), b, upright)
	else:
		_req_rescue.rpc_id(1, b.index, upright)


@rpc("any_peer", "call_remote", "reliable")
func _req_rescue(i: int, upright: bool) -> void:
	var b := _boat(i)
	if Net.is_host() and b:
		_host_rescue(multiplayer.get_remote_sender_id(), b, upright)


func _host_rescue(peer: int, b: Boat, upright: bool) -> void:
	if b.seats.driver() != 0 and b.seats.seat_of(peer) < 0:
		return                                   # jemand anderes fährt gerade damit
	_host_place(b, b.upright() if upright or b.trouble.over and not b.high_and_dry() else b.rescue_spot())
	world.sync.fx_all(&"sound", b.global_position, ["splash", -3.0, 0.9])


func _host_place(b: Boat, xf: Transform3D) -> void:
	_host_wake(b)
	b.place(xf)
	if Net.is_online():
		_placed.rpc(b.index, xf)


@rpc("authority", "call_remote", "reliable")
func _placed(i: int, xf: Transform3D) -> void:
	var b := _boat(i)
	if b:
		b.wake_up()
		b.place(xf)


func _on_sim_event(e: Dictionary) -> void:
	if e.get("type", &"") == &"new_day" and _decides():
		host_bring_home()


## Herrenlose Boote zurück an ihren Platz (über Nacht, wenn niemand daneben steht).
func host_bring_home() -> int:
	var moved := 0
	for i in boats.size():
		var b := boats[i]
		var home: Transform3D = berths[i].xf
		if not b.seats.is_empty() or b.global_position.distance_to(home.origin) < HOME_OFF or _watched(b.global_position) or _watched(home.origin):
			continue
		b.rest(home)
		if Net.is_online():
			_rest.rpc(i, home)
		moved += 1
	return moved


func _watched(at: Vector3) -> bool:
	for id: int in world.blobs:
		var blob: Blob = world.blobs[id]
		if is_instance_valid(blob) and blob.global_position.distance_to(at) < HOME_FAR:
			return true
	return false


# --- Ladung -------------------------------------------------------------------------------------

## Was im Boot zur Ruhe gekommen ist, fährt ab jetzt fest mit.
func _stow_calm() -> void:
	for b in boats:
		if b.trouble.over:
			for uid: int in stowed.keys():
				if stowed[uid][0] == b.index:
					_host_loosen(uid)
	for p: Prop in world.all_props():
		var uid := p.uid()
		if stowed.has(uid) or p.is_carried() or not p.is_inside_tree() or world.sync.owner_of(uid) != 1 or int(_grace.get(uid, 0)) > Time.get_ticks_msec():
			continue
		var b := boat_under(p.global_position)
		if b == null or b.trouble.over:
			continue
		var arm := p.global_position - b.global_position
		if (p.linear_velocity - b.velocity() - b.angular_velocity.cross(arm)).length() > CALM:
			continue
		var at := (b.deck().affine_inverse() * p.global_transform).orthonormalized()
		_stow(uid, b.index, at)
		if Net.is_online():
			_stow_state.rpc(uid, b.index, at)


## Gleich festzurren (Host), z. B. einen Fang: at ist die Lage an Deck.
func host_stow(p: Prop, b: Boat, at: Transform3D) -> void:
	_stow(p.uid(), b.index, at)
	if Net.is_online():
		_stow_state.rpc(p.uid(), b.index, at)


## Boot, in dessen Laderaum dieser Punkt liegt.
func boat_under(p: Vector3) -> Boat:
	for b in boats:
		if b.global_position.distance_squared_to(p) < 36.0 and b.tune.hold.has_point(b.deck().affine_inverse() * p):
			return b
	return null


@rpc("authority", "call_remote", "reliable")
func _stow_state(uid: int, index: int, at: Transform3D) -> void:
	if index < 0:
		_loosen(uid)
	else:
		_stow(uid, index, at)


func _stow(uid: int, index: int, at: Transform3D) -> void:
	var p: Prop = world.prop(uid)
	var b := _boat(index)
	if p == null or b == null or p.is_carried():
		return
	stowed[uid] = [index, at]
	p.linear_velocity = Vector3.ZERO
	p.angular_velocity = Vector3.ZERO
	p.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	p.freeze = true
	p.add_collision_exception_with(b)


func _host_loosen(uid: int) -> void:
	_loosen(uid)
	if Net.is_online():
		_stow_state.rpc(uid, -1, Transform3D())


## Wieder ein gewöhnlicher Gegenstand; er behält den Schwung des Boots.
func _loosen(uid: int) -> void:
	if not stowed.has(uid):
		return
	var b := _boat(stowed[uid][0])
	stowed.erase(uid)
	_grace[uid] = Time.get_ticks_msec() + int(GRACE * 1000.0)
	var p: Prop = world.prop(uid)
	if p == null:
		return
	p.remove_collision_exception_with(b)
	world.sync.apply_authority(p)
	if not p.freeze:
		p.linear_velocity = b.velocity()


func _carry_cargo() -> void:
	for uid: int in stowed.keys():
		var p: Prop = world.prop(uid)
		if p == null:
			stowed.erase(uid)
			continue
		if p.is_carried():
			_loosen(uid)
			continue
		p.global_transform = boats[stowed[uid][0]].deck() * stowed[uid][1]


## Gewicht der Ladung je Boot: festgezurrte Stücke und was jemand an Bord in den Händen hat.
func _weigh() -> void:
	for b in boats:
		if b.resting and stowed.is_empty():
			continue
		var list := []
		for uid: int in stowed:
			var p: Prop = world.prop(uid)
			if p and stowed[uid][0] == b.index:
				list.append([p.mass, (stowed[uid][1] as Transform3D).origin])
		b.cargo = list


# --- Beitritt und Spielstand --------------------------------------------------------------------

func snapshot() -> Dictionary:
	return {"boats": boats.map(func(b: Boat) -> Array: return [b.global_transform, b.seats.seats, b.resting]), "stowed": stowed.duplicate(true), "traffic": traffic.snapshot()}


func apply_snapshot(d: Variant) -> void:
	if not d is Dictionary:
		return
	var list: Array = d.get("boats", [])
	for i in mini(list.size(), boats.size()):
		var b := boats[i]
		if bool(list[i][2]):
			b.rest(list[i][0])
		else:
			b.wake_up()
			b.place(list[i][0])
		b.seats.set_all(list[i][1])
	traffic.apply_snapshot(d.get("traffic"))
	for uid: int in d.get("stowed", {}):
		var e: Array = d.stowed[uid]
		_stow(uid, int(e[0]), e[1])


func to_save() -> Dictionary:
	return {"boats": boats.map(func(b: Boat) -> Array: return [b.tune.id, b.resting_place() if not b.trouble.over else b.upright()]), "stowed": stowed.duplicate(true)}


## Lage aus einem Spielstand (nach den Gegenständen). Ältere Stände kennen keine Boote, dann liegen alle am Steg.
func apply_save(d: Variant) -> void:
	if not d is Dictionary:
		return
	var list: Array = d.get("boats", [])
	for i in mini(list.size(), boats.size()):
		var e: Array = list[i]
		if e.size() == 2 and StringName(e[0]) == boats[i].tune.id and e[1] is Transform3D and HarborPlan.floats_at(world.valley, e[1].origin):
			boats[i].rest((e[1] as Transform3D).orthonormalized())
	var kept: Variant = d.get("stowed", {})
	if kept is Dictionary:
		for uid: int in kept:
			_stow(uid, int(kept[uid][0]), kept[uid][1])
