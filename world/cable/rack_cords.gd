class_name RackCords
extends Node
## Die Stromkabel aller Racks und ihr Abgleich. Der Host entscheidet, wer einen Stecker hält und in
## welcher Dose er steckt; davon hängt der Stromkreis des Racks ab. Das Seil rechnet, wer den
## Stecker hält, sonst der Host; die anderen bekommen die Punkte und gleiten ihnen nach.
## Liegt als Kind „Cords“ unter der Welt, damit der Node-Pfad auf allen Rechnern gleich ist.

## Warum ein Stecker loskam; bestimmt Ton und Meldung
enum Why { DROPPED, SLIPPED, YANKED, TRIPPED, LEFT }

const SEND_TIME := 1.0 / 15.0
const GRAB_WAY := 4.0              ## m; weiter weg glaubt der Host keinem Griff
const PLUG_WAY := 5.0
const NEAR := 12.0                 ## m; weiter weg vom Rack stolpert niemand über sein Kabel
## Hand mit dem Stecker, von den Augen aus (m)
const HAND := Vector3(0.26, -0.24, -0.46)

var world: Node
var cords: Array[RackCord] = []

var _sockets: Array[SocketTarget] = []
var _send := 0.0
var _calm := 0.0                   ## so lange stolpert der eigene Blob nicht noch einmal
var _was_resting: Array[bool] = []


func _init(w: Node) -> void:
	world = w
	name = "Cords"
	process_priority = 100         # nach Blobs und Kamera: Das Kabel endet in der Hand dieses Bilds


func _ready() -> void:
	for r: Rack in world.racks:
		var c := RackCord.new(cords.size(), r, self)
		cords.append(c)
		_was_resting.append(true)
		add_child(c)
		c.cable.push = _push
		c.lay_coil()
		c.state.come_loose()
		_show_built(c)
	for s: PowerStripVisual in get_tree().get_nodes_in_group(PowerStripVisual.GROUP):
		var t := SocketTarget.new(s, self)
		_sockets.append(t)
		s.add_child(t)


# --- Wer und wo ----------------------------------------------------------------------------

func me() -> int:
	return Net.my_id()


func _decides() -> bool:
	return not Net.is_online() or Net.is_host()


func cord_at(i: int) -> RackCord:
	return cords[i] if i >= 0 and i < cords.size() else null


## Wer das Seil rechnet.
func simulator(c: RackCord) -> int:
	return c.state.holder if c.state.mode == CordState.HELD else 1


func mine(c: RackCord) -> bool:
	return not Net.is_online() or simulator(c) == me()


## Leiste eines Stromkreises im Gebäude des Racks; bei mehreren die nächste.
func strip_of(rack: Rack, circuit: int) -> PowerStripVisual:
	var best: PowerStripVisual = null
	for t in _sockets:
		var s := t.strip
		if s.circuit == circuit and (best == null
				or s.global_position.distance_to(rack.global_position) < best.global_position.distance_to(rack.global_position)):
			best = s
	return best


## Steckt an dieser Stelle der Welt schon ein Rack-Stecker? (Für Geräte, die sich selbst einstecken.)
func takes(socket: Vector3) -> bool:
	for c in cords:
		if c.visible and c.state.mode == CordState.PLUGGED and c.socket_pose().origin.distance_to(socket) < 0.03:
			return true
	return false


## Freie Dose einer Leiste, möglichst die gewünschte; -1, wenn alle belegt sind.
func free_socket(strip: PowerStripVisual, wanted: int) -> int:
	var taken: Array[int] = []
	for i in PowerStripVisual.SOCKETS.size():
		var at := strip.plug_at(i, strip.global_position).origin
		if takes(at) or (world.devices and world.devices.takes(at)):
			taken.append(i)
	return CableRules.free_socket(taken, wanted, PowerStripVisual.SOCKETS.size())


## Stellen über den Leisten, die dieses Kabel erreichen kann und die noch eine Dose frei haben
func free_strips(c: RackCord) -> Array:
	var out := []
	for t in _sockets:
		var at := t.strip.global_position
		if at.distance_to(c.exit()) < CableRules.LENGTH and strip_of(c.rack, t.strip.circuit) == t.strip \
				and free_socket(t.strip, 0) >= 0:
			out.append(at + Vector3.UP * 0.45)
	return out


# --- Anfang, Spielstand, Beitritt ------------------------------------------------------------

## Neues Spiel: Alles liegt aufgerollt da. Mit `plugged` (Startpaket, Prüfläufe) steckt jedes Rack.
func start(plugged: bool) -> void:
	if plugged:
		apply_save(null)
	else:
		for c in cords:
			_restore(c, {}, PackedByteArray())


## Ein Rack wurde aufgebaut: Sein Kabel liegt aufgerollt daneben.
func host_rack_built(i: int) -> void:
	var c := cord_at(i)
	if c:
		c.state.come_loose()
		c.lay_coil()
		_show_built(c)
		_spread(c, Why.DROPPED, false)


func to_save() -> Array:
	return cords.map(func(c: RackCord) -> Dictionary:
		var d := c.state.saved()
		d.pts = Marshalls.raw_to_base64(c.pack())
		return d)


## Spielstände ohne Kabel: Jedes Rack steckt in seinem bisherigen Kreis.
func apply_save(list: Variant) -> void:
	for c in cords:
		var d: Variant = list[c.index] if list is Array and c.index < (list as Array).size() else null
		if d is Dictionary:
			_restore(c, d, Marshalls.base64_to_raw(String(d.get("pts", ""))))
		else:
			_restore(c, {"circuit": maxi(c.rack.circuit, 0), "socket": 0}, PackedByteArray())


func snapshot() -> Array:
	return cords.map(func(c: RackCord) -> Array: return [c.state.to_dict(), c.pack()])


func apply_snapshot(list: Variant) -> void:
	if not list is Array:
		return
	for c in cords:
		if c.index < (list as Array).size():
			_restore(c, list[c.index][0], list[c.index][1])


func _restore(c: RackCord, d: Dictionary, data: PackedByteArray) -> void:
	c.state.apply(d)
	if c.state.mode == CordState.PLUGGED and c.strip() == null:
		c.state.come_loose()
	var pts := c.unpack(data)
	if not pts.is_empty():
		c.cable.lay(pts, CableRules.LENGTH, true)
	elif c.state.mode == CordState.PLUGGED:
		c.lay_plugged()
	else:
		c.lay_coil()
	_settle(c)


# --- Greifen, Einstecken, Loslassen -----------------------------------------------------------

func request_grab(c: RackCord) -> void:
	if _decides():
		_host_grab(c, me())
	else:
		_req_grab.rpc_id(1, c.index)


@rpc("any_peer", "call_remote", "reliable")
func _req_grab(i: int) -> void:
	if Net.is_host() and cord_at(i):
		_host_grab(cords[i], multiplayer.get_remote_sender_id())


func _host_grab(c: RackCord, peer: int) -> void:
	var b: Blob = world.blobs.get(peer)
	if b == null or not c.visible or b.global_position.distance_to(c.plug_position()) > GRAB_WAY:
		return
	for other in cords:
		if other.state.holder == peer:
			return
	var was := c.state.mode
	if not c.state.grab(peer):
		return
	world.sync.fx_all(&"sound", c.plug_position(), ["clack" if was == CordState.PLUGGED else "pop", -6.0, 1.2])
	_spread(c, Why.DROPPED, false)


func request_plug(c: RackCord, strip: PowerStripVisual, socket: int) -> void:
	if _decides():
		_host_plug(c, me(), strip.circuit, socket)
	else:
		_req_plug.rpc_id(1, c.index, strip.circuit, socket)


@rpc("any_peer", "call_remote", "reliable")
func _req_plug(i: int, circuit: int, socket: int) -> void:
	if Net.is_host() and cord_at(i):
		_host_plug(cords[i], multiplayer.get_remote_sender_id(), circuit, socket)


func _host_plug(c: RackCord, peer: int, circuit: int, socket: int) -> void:
	var strip := strip_of(c.rack, circuit)
	var b: Blob = world.blobs.get(peer)
	if strip == null or b == null or b.global_position.distance_to(strip.global_position) > PLUG_WAY:
		return
	var free := free_socket(strip, clampi(socket, 0, PowerStripVisual.SOCKETS.size() - 1))
	if free < 0 or not c.state.plug(peer, circuit, free):
		return
	world.sync.fx_all(&"sound", strip.global_position, ["click", -2.0, 1.0])
	_spread(c, Why.DROPPED, false)


## Der eigene Blob lässt los. Die Hände sind sofort frei, der Host zieht nach.
func request_drop(c: RackCord, why := Why.DROPPED) -> void:
	if c.state.mode != CordState.HELD or c.state.holder != me():
		return
	if world.local_blob and world.local_blob.plug == c:
		world.local_blob.hold_plug(null)
	if _decides():
		_host_drop(c, me(), why)
	else:
		_req_drop.rpc_id(1, c.index, why)


@rpc("any_peer", "call_remote", "reliable")
func _req_drop(i: int, why: int) -> void:
	if Net.is_host() and cord_at(i):
		_host_drop(cords[i], multiplayer.get_remote_sender_id(), why)


func _host_drop(c: RackCord, peer: int, why: int) -> void:
	if c.state.drop(peer):
		_spread(c, why, true)


## Host: Stecker kommt von selbst los (Riss, Stolpern, Spieler weg).
func _host_loose(c: RackCord, why: int) -> void:
	if c.state.mode == CordState.LOOSE:
		return
	c.state.come_loose()
	_spread(c, why, true)


func host_player_left(id: int) -> void:
	for c in cords:
		if c.state.holder == id:
			_host_loose(c, Why.LEFT)


## Host: neuen Zustand anwenden und allen sagen.
func _spread(c: RackCord, why: int, tell: bool) -> void:
	_settle(c)
	if tell:
		_tell(c, why)
	if Net.is_online():
		_state.rpc(c.index, c.state.to_dict(), why, tell)


@rpc("authority", "call_remote", "reliable")
func _state(i: int, d: Dictionary, why: int, tell: bool) -> void:
	var c := cord_at(i)
	if c == null or not world.sync.has_snapshot:
		return
	c.state.apply(d)
	_settle(c)
	if tell:
		_tell(c, why)


## Folgen eines Zustands auf diesem Rechner.
func _settle(c: RackCord) -> void:
	_show_built(c)
	c.rack.circuit = c.state.circuit
	c.reset_pull()
	c.cable.simulated = mine(c)
	var own := c.state.mode == CordState.HELD and c.state.holder == me()
	var b: Blob = world.local_blob
	if b:
		if own and b.plug != c:
			b.hold_plug(c)
		elif not own and b.plug == c:
			b.hold_plug(null)
	if c.state.mode == CordState.HELD:
		c.passes = world.blobs.get(c.state.holder)
	_let_pass(c)
	match c.state.mode:
		CordState.PLUGGED:
			c.cable.pin(c.cord_point())
		CordState.HELD:
			c.cable.hold(_hand_of(b) if own and b else c.cable.rope.end())
		_:
			c.cable.let_loose()
	if c.state.mode != CordState.HELD:
		c.cable.detach()
	c.target.set_active(c.visible and c.state.mode != CordState.HELD)
	c.show_plug()
	if _decides():
		world._sync_rack_sim()


## Durch den Körper des Trägers läuft das Kabel hindurch, und nach dem Loslassen so lange, bis
## er heraus ist. Sonst steckte es plötzlich in ihm und würde mit voller Kraft hinausgedrückt.
func _let_pass(c: RackCord) -> void:
	var b := c.passes
	if b and (not is_instance_valid(b) or c.state.mode != CordState.HELD and not c.runs_through(b)):
		b = null
	c.passes = b
	var out: Array[RID] = []
	if b:
		out.append(b.get_rid())
	c.cable.contacts.exclude = out


func _show_built(c: RackCord) -> void:
	c.visible = c.rack.built
	c.process_mode = Node.PROCESS_MODE_INHERIT if c.visible else Node.PROCESS_MODE_DISABLED
	c.target.set_active(c.visible and c.state.mode != CordState.HELD)


## Ton und Meldung, wenn ein Stecker unfreiwillig loskam.
func _tell(c: RackCord, why: int) -> void:
	var at := c.cable.tip()
	match why:
		Why.DROPPED, Why.LEFT:
			Sfx.play("drop", at, -10.0, 1.3)
		Why.SLIPPED:
			Sfx.play("whoosh", at, -6.0, 1.3)
			world.hud.toast(tr("The plug of rack %d slipped away. The cable is only so long.") % c.rack.rack_id, Palette.LED_YELLOW)
		Why.YANKED:
			Sfx.play("clack", at, 0.0, 0.9)
			world.hud.toast(tr("Rack %d got yanked out of its socket. No power!") % c.rack.rack_id, Palette.LED_RED)
		Why.TRIPPED:
			Sfx.play("clack", at, 0.0, 0.9)
			world.hud.toast(tr("Someone tripped over the cable of rack %d. No power!") % c.rack.rack_id, Palette.LED_RED)


# --- Jeder Schritt ----------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	for c in cords:
		if c.visible != c.rack.built:
			_show_built(c)
		if c.passes and c.state.mode != CordState.HELD:
			_let_pass(c)
	var b: Blob = world.local_blob
	var c := b.plug if b else null
	if c and c.cords != self:
		c = null                   # Kabel einer Turbine: führt TurbineSync
	for t in _sockets:
		t.set_active(c != null)
	if c:
		_carry(b, c, delta)
	if _decides():
		for other in cords:
			if other.visible and other.state.mode == CordState.PLUGGED and other.yanked(delta):
				_host_loose(other, Why.YANKED)
	_calm = maxf(0.0, _calm - delta)
	if b and _calm <= 0.0:
		_trip(b)
	if Net.is_online():
		_stream(delta)


func _hand_of(b: Blob) -> Vector3:
	return b.global_position + Vector3.UP * Blob.EYE_HEIGHT \
			+ Basis(Vector3.UP, b.look_yaw) * Basis(Vector3.RIGHT, b.look_pitch) * HAND


func _carry(b: Blob, c: RackCord, delta: float) -> void:
	var hand := _hand_of(b)
	c.cable.aim(hand)
	c.to_end = c.cable.rope.end() - hand
	c.strain = c.cable.rope.end_pull()
	if c.grip.pull(c.to_end.length(), c.strain, Vector2(b.velocity.x, b.velocity.z).length(), delta):
		request_drop(c, Why.SLIPPED)


## Wer in ein straffes oder abgehobenes Kabel rennt, purzelt.
func _trip(b: Blob) -> void:
	if b.vehicle or b.is_ragdoll() or not b.is_on_floor():
		return
	var v := b.velocity
	if Vector2(v.x, v.z).length() < CableRules.TRIP_SPEED:
		return
	for c in cords:
		if not c.visible or c.rack.global_position.distance_to(b.global_position) > NEAR:
			continue
		var i := CableRules.trips(c.cable.rope.pos, b.global_position, v, RackCord.HOLDER_POINTS if b.plug == c else 0)
		if i < 0:
			continue
		_calm = CableRules.TRIP_PAUSE
		var at := c.cable.rope.pos[i]
		b.flop(v * 0.25 + Vector3.UP * 2.4, Basis(Vector3.UP, b.look_yaw) * Vector3(-7.0, randf_range(-2.0, 2.0), 0))
		if _decides():
			_host_trip(c, at, v)
		else:
			_req_trip.rpc_id(1, c.index, at, v)
		return


@rpc("any_peer", "call_remote", "reliable")
func _req_trip(i: int, at: Vector3, v: Vector3) -> void:
	if Net.is_host() and cord_at(i):
		_host_trip(cords[i], at, v.limit_length(10.0))


func _host_trip(c: RackCord, at: Vector3, v: Vector3) -> void:
	_host_loose(c, Why.TRIPPED)
	c.cable.jerk(at, v * 0.8 + Vector3.UP * 1.5)


## Stoß auf einen Gegenstand: Anwenden darf ihn nur, wer ihn rechnet.
func _push(body: RigidBody3D, impulse: Vector3, at: Vector3) -> void:
	var p := body as Prop
	if p and not world.sync.owns(p):
		world.sync.remote_push(p, impulse, at - p.global_position)
	elif not body.freeze:
		body.apply_impulse(impulse, at - body.global_position)


func _process(_delta: float) -> void:
	for c in cords:
		if not c.visible:
			continue
		if c.state.mode == CordState.HELD:
			c.show_plug(_plug_in_hand(world.blobs.get(c.state.holder)))
		elif not c.cable.resting or c.cable.settling():
			c.show_plug()


## Der Stecker, wie ihn der Blob in der Hand zeigt; null, wenn man ihn dort nicht sieht.
func _plug_in_hand(b: Blob) -> Node3D:
	if b == null or b.is_ragdoll() or b.visual == null:
		return null
	if b.held_item() != PlugItem.item():
		return null
	if b.viewmodel and b.viewmodel.visible:
		return b.viewmodel.held()
	return b.visual.model.arms[1].item if b.visual.model else null


# --- Punkte verschicken -----------------------------------------------------------------------

func _stream(delta: float) -> void:
	if not (Net.is_host() or world.sync.has_snapshot):
		return
	_send += delta
	var due := _send >= SEND_TIME
	if due:
		_send = fmod(_send, SEND_TIME)
	for c in cords:
		if not c.visible or not mine(c):
			_was_resting[c.index] = false
			continue
		if c.cable.resting:
			if not _was_resting[c.index]:
				_rest.rpc(c.index, c.pack())
		elif due:
			_points.rpc(c.index, c.pack())
		_was_resting[c.index] = c.cable.resting


@rpc("any_peer", "call_remote", "unreliable_ordered")
func _points(i: int, data: PackedByteArray) -> void:
	_take_points(i, data)


## Letzter Stand eines Kabels, das jetzt schläft.
@rpc("any_peer", "call_remote", "reliable")
func _rest(i: int, data: PackedByteArray) -> void:
	_take_points(i, data)


func _take_points(i: int, data: PackedByteArray) -> void:
	var c := cord_at(i)
	if c == null or mine(c) or multiplayer.get_remote_sender_id() != simulator(c):
		return
	var pts := c.unpack(data)
	if not pts.is_empty():
		c.cable.follow(pts)
