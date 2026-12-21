class_name WorldSync
extends Node
## Netzwerkabgleich der Welt nach GDD „Multiplayer“:
## - eigene Bewegung: jeder Client schickt seinen Blob, die anderen laufen weich hinterher
## - lose Gegenstände: Host simuliert und verteilt
## - getragene Gegenstände: der erste Träger simuliert, weitere Träger schicken ihm ihre Haltepunkte
## - Spawnen, Entfernen, Kisten öffnen, Einbauen: nur der Host entscheidet, Gäste fragen per RPC
## Liegt als Kind „Sync“ unter der Welt, damit der Node-Pfad auf allen Instanzen gleich ist.

const BLOB_RATE := 1.0 / 30.0
const PROP_RATE := 1.0 / 20.0
const PROP_FULL_RATE := 1.0      ## so oft auch ruhende Gegenstände (falls ein Paket verloren ging)
const HOLD_RATE := 1.0 / 30.0
const PUSH_RATE := 1.0 / 30.0
const VAN_RATE := 1.0 / 30.0
const VAN_IDLE_RATE := 0.5     ## geparkt ohne Fahrer reicht selten
const FOLLOW := 18.0             ## wie schnell fremd simulierte Gegenstände ihrem Ziel folgen
const EXTRAPOLATE := 0.15        ## so lange (s) wird ohne neues Paket weitergerechnet

var world: Node
## uid → Peer, der den Gegenstand gerade simuliert. Fehlt der Eintrag, ist es der Host.
var owners := {}
## Gast: Snapshot vom Host erhalten, Welt ist vollständig
var has_snapshot := false

var _targets := {}       ## uid → {pos, rot, vel, age}
var _last_sent := {}     ## uid → Vector3
var _push_acc := {}      ## uid → [Impuls, Angriffspunkt]
var _blob_t := 0.0
var _prop_t := 0.0
var _full_t := 0.0
var _hold_t := 0.0
var _push_t := 0.0
var _van_t := 0.0


func _init(w: Node) -> void:
	world = w
	name = "Sync"


func online() -> bool:
	return Net.is_online()


func me() -> int:
	return Net.my_id()


func owner_of(uid: int) -> int:
	return owners.get(uid, 1)


func owns(p: Prop) -> bool:
	return owner_of(p.uid()) == me()


# ---------------------------------------------------------------------------
# Simulationshoheit über einen Gegenstand
# ---------------------------------------------------------------------------

## Selbst simulieren oder dem Simulierenden folgen (kinematisch, ohne eigene Physik).
func apply_authority(p: Prop) -> void:
	if not is_instance_valid(p):
		return
	# Eine fremd simulierte Kopie ist kinematisch, also unendlich schwer: Sie würde den Van
	# über Reibung mitschleifen. Deshalb berührt sie ihn nicht, sie folgt ja ohnehin dem Netz.
	var k: Van = world.van
	if owns(p):
		p.freeze = false
		_targets.erase(p.uid())
		if k:
			p.remove_collision_exception_with(k)
	else:
		p.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
		p.freeze = true
		if k:
			p.add_collision_exception_with(k)
		if not _targets.has(p.uid()):
			_targets[p.uid()] = {"pos": p.global_position, "rot": p.global_basis.get_rotation_quaternion(), "vel": Vector3.ZERO, "age": 0.0}


func _set_owner_local(uid: int, id: int) -> void:
	var was_mine := owner_of(uid) == me()
	if id == 1:
		owners.erase(uid)
	else:
		owners[uid] = id
	var p: Prop = world.props.get(uid)
	if p == null or not is_instance_valid(p):
		return
	var t: Dictionary = _targets.get(uid, {})
	apply_authority(p)
	# Übernahme: mit dem zuletzt gesehenen Schwung weitermachen
	if not was_mine and id == me() and not t.is_empty():
		p.global_position = t.pos
		p.linear_velocity = t.vel


## Nur der Host: neuen Simulierenden festlegen und allen sagen.
func host_set_owner(uid: int, id: int) -> void:
	if owner_of(uid) == id:
		return
	_set_owner_local(uid, id)
	if online():
		_owner_changed.rpc(uid, id)


@rpc("authority", "call_remote", "reliable")
func _owner_changed(uid: int, id: int) -> void:
	_set_owner_local(uid, id)


# ---------------------------------------------------------------------------
# Laufende Zustände
# ---------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	_follow_props(delta)
	if not online():
		return
	var blob: Blob = world.local_blob
	_blob_t += delta
	if blob and _blob_t >= BLOB_RATE:
		_blob_t = 0.0
		var carrying := blob.carried.uid() if blob.carried and is_instance_valid(blob.carried) else 0
		var rag := blob.is_ragdoll()
		var rot := blob.ragdoll_body.torso.global_basis.get_rotation_quaternion() if rag else Quaternion.IDENTITY
		var vel := blob.ragdoll_body.torso.linear_velocity if rag else blob.velocity
		_blob_state.rpc(blob.global_position, vel, blob.look_yaw, blob.look_pitch, carrying, rag, rot)
	_prop_t += delta
	_full_t += delta
	if _prop_t >= PROP_RATE:
		_prop_t = 0.0
		var full := _full_t >= PROP_FULL_RATE
		if full:
			_full_t = 0.0
		_send_props(full)
	_hold_t += delta
	if blob and blob.carried and is_instance_valid(blob.carried) and not owns(blob.carried) and _hold_t >= HOLD_RATE:
		_hold_t = 0.0
		_hold_update.rpc_id(owner_of(blob.carried.uid()), blob.carried.uid(), blob.hold_point(), blob.velocity, blob.look_yaw)
	_push_t += delta
	if _push_t >= PUSH_RATE and not _push_acc.is_empty():
		_push_t = 0.0
		for uid: int in _push_acc:
			var a: Array = _push_acc[uid]
			_push.rpc_id(owner_of(uid), uid, a[0], a[1])
		_push_acc.clear()
	_send_van(delta)


func _send_props(full: bool) -> void:
	var list := []
	for uid: int in world.props:
		var p: Prop = world.props[uid]
		if not is_instance_valid(p) or owner_of(uid) != me():
			continue
		var moved := p.global_position.distance_squared_to(_last_sent.get(uid, Vector3.INF)) > 0.000004
		if not full and not moved and p.sleeping:
			continue
		_last_sent[uid] = p.global_position
		list.append([uid, p.global_position, p.global_basis.get_rotation_quaternion(), p.linear_velocity])
	if not list.is_empty():
		_prop_states.rpc(list)


## Fremd simulierte Gegenstände weich ihrem letzten bekannten Zustand nachführen.
func _follow_props(delta: float) -> void:
	var k := 1.0 - exp(-delta * FOLLOW)
	for uid: int in _targets.keys():
		var p: Prop = world.props.get(uid)
		if p == null or not is_instance_valid(p) or owns(p):
			_targets.erase(uid)
			continue
		var t: Dictionary = _targets[uid]
		t.age += delta
		if t.age < EXTRAPOLATE:
			t.pos += t.vel * delta
		var pos := p.global_position
		var target_pos: Vector3 = t.pos
		pos = target_pos if pos.distance_to(target_pos) > 3.0 else pos.lerp(target_pos, k)
		var rot := p.global_basis.get_rotation_quaternion().slerp(t.rot, k)
		p.global_transform = Transform3D(Basis(rot), pos)


@rpc("any_peer", "call_remote", "unreliable_ordered")
func _blob_state(pos: Vector3, vel: Vector3, yaw: float, pitch: float, carrying: int, rag: bool, rot: Quaternion) -> void:
	var b: Blob = world.blobs.get(multiplayer.get_remote_sender_id())
	if b and not b.local:
		b.apply_net_state(pos, vel, yaw, pitch, carrying != 0, rag, rot)


@rpc("any_peer", "call_remote", "unreliable_ordered")
func _prop_states(list: Array) -> void:
	var sender := multiplayer.get_remote_sender_id()
	for e: Array in list:
		var uid: int = e[0]
		if owner_of(uid) != sender or not world.props.has(uid):
			continue
		_targets[uid] = {"pos": e[1], "rot": e[2], "vel": e[3], "age": 0.0}


@rpc("any_peer", "call_remote", "unreliable_ordered")
func _hold_update(uid: int, pos: Vector3, vel: Vector3, yaw: float) -> void:
	var p: Prop = world.props.get(uid)
	if p and is_instance_valid(p):
		p.set_hold(multiplayer.get_remote_sender_id(), pos, vel, yaw)


## Ein Blob schiebt einen Gegenstand, den jemand anderes simuliert.
func remote_push(p: Prop, impulse: Vector3, offset: Vector3) -> void:
	if not online():
		return
	var a: Array = _push_acc.get(p.uid(), [Vector3.ZERO, offset])
	a[0] += impulse
	a[1] = offset
	_push_acc[p.uid()] = a


@rpc("any_peer", "call_remote", "unreliable")
func _push(uid: int, impulse: Vector3, offset: Vector3) -> void:
	var p: Prop = world.props.get(uid)
	if p and is_instance_valid(p) and owns(p):
		p.apply_impulse(impulse.limit_length(40.0), offset)


# ---------------------------------------------------------------------------
# Tragen: Hände dran, Hände weg
# ---------------------------------------------------------------------------

## Der lokale Blob hat zugepackt (Prop.grab ist schon passiert).
func local_grab(p: Prop) -> void:
	if not online():
		return
	if Net.is_host():
		_host_grab(1, p.uid(), p.hold_target(), 0.0)
	else:
		_req_grab.rpc_id(1, p.uid(), p.hold_target(), world.local_blob.look_yaw)


@rpc("any_peer", "call_remote", "reliable")
func _req_grab(uid: int, pos: Vector3, yaw: float) -> void:
	if Net.is_host():
		_host_grab(multiplayer.get_remote_sender_id(), uid, pos, yaw)


func _host_grab(id: int, uid: int, pos: Vector3, yaw: float) -> void:
	var p: Prop = world.props.get(uid)
	if p == null or not is_instance_valid(p):
		if id != 1:
			_grab_denied.rpc_id(id, uid)
		return
	if id != 1:
		_add_hold(p, id, pos, yaw)
	# Erster Träger simuliert; weitere Träger schicken ihm nur ihre Haltepunkte
	if p.carrier_count() == 1:
		host_set_owner(uid, id)
	_hold_changed.rpc(uid, id, true, pos, yaw)


@rpc("authority", "call_remote", "reliable")
func _grab_denied(uid: int) -> void:
	var b: Blob = world.local_blob
	if b and b.carried and is_instance_valid(b.carried) and b.carried.uid() == uid:
		b.let_go()


@rpc("authority", "call_remote", "reliable")
func _hold_changed(uid: int, id: int, on: bool, pos: Vector3, yaw: float) -> void:
	if id == me():
		return
	var p: Prop = world.props.get(uid)
	if p == null or not is_instance_valid(p):
		return
	if on:
		_add_hold(p, id, pos, yaw)
	else:
		_remove_hold(p, id)


func _add_hold(p: Prop, id: int, pos: Vector3, yaw: float) -> void:
	if p.holds.has(id):
		return
	p.grab(id, pos, yaw)
	var b: Blob = world.blobs.get(id)
	if b and is_instance_valid(b):
		b.add_collision_exception_with(p)


func _remove_hold(p: Prop, id: int) -> void:
	p.release(id)
	var b: Blob = world.blobs.get(id)
	if b and is_instance_valid(b):
		b.remove_collision_exception_with(p)


## Der lokale Blob hat losgelassen (Prop.release ist schon passiert).
## Einen Physik-Takt warten, damit ein Wurfimpuls in der Geschwindigkeit steckt.
func local_release(p: Prop) -> void:
	if not online():
		return
	var uid := p.uid()
	await get_tree().physics_frame
	var xf := Transform3D()
	var lin := Vector3.ZERO
	var ang := Vector3.ZERO
	if is_instance_valid(p):
		xf = p.global_transform
		lin = p.linear_velocity
		ang = p.angular_velocity
	if Net.is_host():
		_host_release(1, uid, xf, lin, ang)
		return
	if is_instance_valid(p) and owns(p):
		# Sofort abgeben, sonst simulieren kurz zwei Seiten denselben Gegenstand
		_targets[uid] = {"pos": xf.origin, "rot": xf.basis.get_rotation_quaternion(), "vel": lin, "age": 0.0}
		_set_owner_local(uid, 1)
	_req_release.rpc_id(1, uid, xf, lin, ang)


@rpc("any_peer", "call_remote", "reliable")
func _req_release(uid: int, xf: Transform3D, lin: Vector3, ang: Vector3) -> void:
	if Net.is_host():
		_host_release(multiplayer.get_remote_sender_id(), uid, xf, lin, ang)


func _host_release(id: int, uid: int, xf: Transform3D, lin: Vector3, ang: Vector3) -> void:
	var p: Prop = world.props.get(uid)
	if p == null or not is_instance_valid(p):
		return
	if id != 1:
		_remove_hold(p, id)
	if owner_of(uid) == id and id != 1:
		host_set_owner(uid, 1)
		p.global_transform = xf
		p.linear_velocity = lin
		p.angular_velocity = ang
	elif owner_of(uid) != 1 and p.holds.is_empty():
		host_set_owner(uid, 1)
	_hold_changed.rpc(uid, id, false, Vector3.ZERO, 0.0)


## Spieler weg: seine Gegenstände übernimmt der Host, seine Hände verschwinden.
func host_player_left(id: int) -> void:
	for uid: int in world.props:
		var p: Prop = world.props[uid]
		if not is_instance_valid(p):
			continue
		if p.holds.has(id):
			_remove_hold(p, id)
			if online():
				_hold_changed.rpc(uid, id, false, Vector3.ZERO, 0.0)
		if owner_of(uid) == id:
			host_set_owner(uid, 1)
	if world.van.seats.seat_of(id) >= 0:
		_host_seat(id, -1)


# ---------------------------------------------------------------------------
# Spawnen und Entfernen (Host entscheidet)
# ---------------------------------------------------------------------------

func host_spawned(p: Prop) -> void:
	if online():
		_spawn.rpc(p.item.to_dict(), p.global_transform, p.linear_velocity)


@rpc("authority", "call_remote", "reliable")
func _spawn(item: Dictionary, xf: Transform3D, vel: Vector3) -> void:
	var it := ItemInstance.from_dict(item)
	if it and not world.props.has(it.uid):
		world.create_prop(it, xf, vel)


func host_removed(uid: int) -> void:
	owners.erase(uid)
	if online():
		_remove.rpc(uid)


@rpc("authority", "call_remote", "reliable")
func _remove(uid: int) -> void:
	owners.erase(uid)
	world.destroy_prop(uid)


## Gast hebt etwas Kleines auf: lokal sofort weg, der Host bestätigt.
func request_take(uid: int) -> void:
	_req_take.rpc_id(1, uid)


@rpc("any_peer", "call_remote", "reliable")
func _req_take(uid: int) -> void:
	if not Net.is_host():
		return
	var p: Prop = world.props.get(uid)
	if p and is_instance_valid(p):
		world.remove_prop(p)
	else:
		# Jemand war schneller
		_take_denied.rpc_id(multiplayer.get_remote_sender_id(), uid)


@rpc("authority", "call_remote", "reliable")
func _take_denied(uid: int) -> void:
	if world.local_blob:
		world.local_blob.inventory.remove_uid(uid)


func request_drop(item: ItemInstance, xf: Transform3D, vel: Vector3) -> void:
	_req_drop.rpc_id(1, item.to_dict(), xf, vel)


@rpc("any_peer", "call_remote", "reliable")
func _req_drop(item: Dictionary, xf: Transform3D, vel: Vector3) -> void:
	if not Net.is_host():
		return
	var it := ItemInstance.from_dict(item)
	if it and not world.props.has(it.uid):
		world.spawn_prop(it, xf, vel)


## Gegenstand zurück ins Inventar (z. B. Einbau abgelehnt). Passt er nicht, fällt er vor die Füße.
@rpc("authority", "call_remote", "reliable")
func _give_item(item: Dictionary) -> void:
	world.give_item_local(ItemInstance.from_dict(item))


func give_item(peer: int, it: ItemInstance) -> void:
	if peer == me():
		world.give_item_local(it)
	else:
		_give_item.rpc_id(peer, it.to_dict())


# ---------------------------------------------------------------------------
# Aktionen, die der Host ausführt
# ---------------------------------------------------------------------------

func request_open_crate(uid: int) -> void:
	_req_open.rpc_id(1, uid)


@rpc("any_peer", "call_remote", "reliable")
func _req_open(uid: int) -> void:
	if Net.is_host():
		var p: Prop = world.props.get(uid)
		if p and is_instance_valid(p):
			world.open_crate(p)


func request_install(kind: StringName, rack_i: int, target: int, item: Dictionary, quality: float, damaged := false) -> void:
	_req_install.rpc_id(1, kind, rack_i, target, item, quality, damaged)


@rpc("any_peer", "call_remote", "reliable")
func _req_install(kind: StringName, rack_i: int, target: int, item: Dictionary, quality: float, damaged: bool) -> void:
	if Net.is_host():
		world.host_install(multiplayer.get_remote_sender_id(), kind, rack_i, target, item, quality, damaged)


func request_uninstall(rack_i: int, server_uid: int) -> void:
	_req_uninstall.rpc_id(1, rack_i, server_uid)


@rpc("any_peer", "call_remote", "reliable")
func _req_uninstall(rack_i: int, server_uid: int) -> void:
	if Net.is_host():
		world.host_uninstall(rack_i, server_uid)


## Rack-Bausatz am leeren Platz aufbauen (Host prüft und baut für alle).
func request_build_rack(rack_i: int, kit_uid: int) -> void:
	if not online() or Net.is_host():
		world.host_build_rack(rack_i, kit_uid)
	else:
		_req_build_rack.rpc_id(1, rack_i, kit_uid)


@rpc("any_peer", "call_remote", "reliable")
func _req_build_rack(rack_i: int, kit_uid: int) -> void:
	if Net.is_host():
		world.host_build_rack(rack_i, kit_uid)


func host_rack_built(rack_i: int) -> void:
	if online():
		_rack_built.rpc(rack_i)


@rpc("authority", "call_remote", "reliable")
func _rack_built(rack_i: int) -> void:
	var r: Rack = world.rack_at(rack_i)
	if r:
		r.set_built(true, true)


func host_rack_changed(rack_i := 0) -> void:
	if online() and Net.is_host() and world.rack_at(rack_i):
		_rack_state.rpc(rack_i, world.rack_at(rack_i).model.to_dict())


@rpc("authority", "call_remote", "reliable")
func _rack_state(rack_i: int, d: Dictionary) -> void:
	var r: Rack = world.rack_at(rack_i)
	if r:
		r.model.from_dict(d)


## Alle Racks als Liste (Index wie world.racks) für Snapshot und Spielstand.
func racks_dict() -> Array:
	var out := []
	for r: Rack in world.racks:
		out.append(r.model.to_dict())
	return out


## Racks aus einer Liste setzen; alte Snapshots und Spielstände kennen nur "rack" (Garage).
func apply_racks(d: Dictionary) -> void:
	var list: Variant = d.get("racks", null)
	if not (list is Array):
		list = [d.get("rack", {})]
	for i in mini((list as Array).size(), world.racks.size()):
		var m: Variant = list[i]
		if m is Dictionary:
			world.racks[i].model.from_dict(m)


## Tore je Standort; alte Daten kennen nur "door" (Garage).
func doors_dict() -> Dictionary:
	return {"garage": world.garage.door.open, "hall": world.hall.door.open}


func apply_doors(d: Dictionary, instant := true) -> void:
	var doors: Variant = d.get("doors", null)
	if not (doors is Dictionary):
		doors = {"garage": d.get("door", true)}
	for site: Variant in doors:
		var id := StringName(str(site))
		if id == &"garage" or id == Hall.SITE:
			world.door_of(id).set_open(bool(doors[site]), instant)


## Geräusch und Effekt bei allen.
func fx_all(kind: StringName, pos: Vector3, args: Array = []) -> void:
	_fx(kind, pos, args)
	if online():
		_fx.rpc(kind, pos, args)


@rpc("authority", "call_remote", "reliable")
func _fx(kind: StringName, pos: Vector3, args: Array) -> void:
	world.play_fx(kind, pos, args)


## Effekt von jedem Spieler aus an alle (z. B. die Hupe des Fahrers).
func fx_any(kind: StringName, pos: Vector3, args: Array = []) -> void:
	world.play_fx(kind, pos, args)
	if online():
		_fx_peer.rpc(kind, pos, args)


@rpc("any_peer", "call_remote", "reliable")
func _fx_peer(kind: StringName, pos: Vector3, args: Array) -> void:
	if kind == &"sound":
		world.play_fx(kind, pos, args)


# ---------------------------------------------------------------------------
# Garage: Rolltor und Sicherungen schaltet der Host für alle
# ---------------------------------------------------------------------------

func request_door(open: bool, site := &"garage") -> void:
	if not online() or Net.is_host():
		_host_door(open, site)
	else:
		_req_door.rpc_id(1, open, site)


@rpc("any_peer", "call_remote", "reliable")
func _req_door(open: bool, site: StringName) -> void:
	if Net.is_host():
		_host_door(open, site)


func _host_door(open: bool, site: StringName) -> void:
	if site != &"garage" and site != Hall.SITE:
		return
	var door: GarageDoor = world.door_of(site)
	if door.locked():
		return
	door.set_open(open)
	if online():
		_door_state.rpc(open, site)


@rpc("authority", "call_remote", "reliable")
func _door_state(open: bool, site: StringName) -> void:
	if site == &"garage" or site == Hall.SITE:
		world.door_of(site).set_open(open)


## Heckklappe, Schiebetür und Motorhaube des Vans: schaltet der Host für alle (wie das Rolltor).
func request_panel(panel: int, open: bool) -> void:
	if not online() or Net.is_host():
		_host_panel(panel, open)
	else:
		_req_panel.rpc_id(1, panel, open)


@rpc("any_peer", "call_remote", "reliable")
func _req_panel(panel: int, open: bool) -> void:
	if Net.is_host() and panel in Van.Flap.values():
		_host_panel(panel, open)


func _host_panel(panel: int, open: bool) -> void:
	world.van.set_panel(panel, open)
	if online():
		_panel_state.rpc(panel, open)


@rpc("authority", "call_remote", "reliable")
func _panel_state(panel: int, open: bool) -> void:
	world.van.set_panel(panel, open)


func request_breaker_reset(site := &"garage") -> void:
	if not online() or Net.is_host():
		_host_breaker_reset(site)
	else:
		_req_breaker_reset.rpc_id(1, site)


@rpc("any_peer", "call_remote", "reliable")
func _req_breaker_reset(site: StringName) -> void:
	if Net.is_host():
		_host_breaker_reset(site)


func _host_breaker_reset(site: StringName) -> void:
	if site != &"garage" and site != Hall.SITE:
		return
	_breaker_reset(site)
	if online():
		_breaker_reset.rpc(site)


## Jeder Rechner spielt Klacken und Flackern; der Host schaltet dabei verbindlich ein,
## der Spiegel der Gäste nimmt es vorweg, bis der nächste Zustand kommt.
@rpc("authority", "call_remote", "reliable")
func _breaker_reset(site: StringName) -> void:
	world.reset_breakers(site)


# ---------------------------------------------------------------------------
# Van: Sitze vergibt der Host, gefahren wird beim Fahrer
# ---------------------------------------------------------------------------

## Einsteigen auf Platz seat, −1 = aussteigen.
func request_seat(seat: int) -> void:
	if not online() or Net.is_host():
		_host_seat(me(), seat)
	else:
		_req_seat.rpc_id(1, seat)


@rpc("any_peer", "call_remote", "reliable")
func _req_seat(seat: int) -> void:
	if Net.is_host():
		_host_seat(multiplayer.get_remote_sender_id(), seat)


func _host_seat(peer: int, seat: int) -> void:
	var k: Van = world.van
	var before := k.seats.authority()
	var ok := k.seats.leave(peer) >= 0 if seat < 0 else k.seats.sit(peer, seat)
	if not ok:
		return
	if online():
		_seats_state.rpc(k.seats.seats)
	var now := k.seats.authority()
	if now != before:
		# Die Ladung fährt mit: wer den Van simuliert, simuliert auch, was hinten drin liegt
		for uid: int in world.props:
			var p: Prop = world.props[uid]
			if is_instance_valid(p) and p.holds.is_empty() and k.in_cargo(p.global_position):
				host_set_owner(uid, now)


@rpc("authority", "call_remote", "reliable")
func _seats_state(list: PackedInt32Array) -> void:
	world.van.seats.set_all(list)


func _send_van(delta: float) -> void:
	var k: Van = world.van
	if k == null or not (k.simulating or k.scripted) or k.seats.authority() != me():
		return
	_van_t += delta
	var idle := k.seats.driver() == 0 and k.linear_velocity.length() < 0.05
	if _van_t < (VAN_IDLE_RATE if idle else VAN_RATE):
		return
	_van_t = 0.0
	var s := k.net_state()
	_van_state.rpc(s[0], s[1], s[2], s[3], s[4], s[5])


@rpc("any_peer", "call_remote", "unreliable_ordered")
func _van_state(pos: Vector3, rot: Quaternion, vel: Vector3, steer: float, r: float, thr: float) -> void:
	var k: Van = world.van
	if multiplayer.get_remote_sender_id() != k.seats.authority():
		return
	k.apply_net_state(pos, rot, vel, steer, r, thr)


# ---------------------------------------------------------------------------
# Beitritt: Host schickt den kompletten Weltzustand
# ---------------------------------------------------------------------------

func host_send_snapshot(id: int, spawn: Transform3D) -> void:
	var list := []
	for uid: int in world.props:
		var p: Prop = world.props[uid]
		if not is_instance_valid(p):
			continue
		list.append({
			"item": p.item.to_dict(), "xf": p.global_transform, "vel": p.linear_velocity,
			"owner": owner_of(uid), "holds": p.holds.keys(), "cut": p.cut_progress,
		})
	var data := {
		"props": list,
		"racks": racks_dict(),
		"hours": world.day_night.clock.hours,
		"day": world.day_night.clock.day,
		"spawn": spawn,
		"van": world.van.global_transform,
		"seats": world.van.seats.seats,
		"panels": world.van.panels,
		"rack_built": world.garage.rack.built,
		"doors": doors_dict(),
		"inventory": world.saver.inventory_for(id),
	}
	_snapshot.rpc_id(id, data)


@rpc("authority", "call_remote", "reliable")
func _snapshot(data: Dictionary) -> void:
	for e: Dictionary in data.props:
		var it := ItemInstance.from_dict(e.item)
		if it == null or world.props.has(it.uid):
			continue
		if int(e.owner) != 1:
			owners[it.uid] = int(e.owner)
		var p: Prop = world.create_prop(it, e.xf, e.vel)
		p.cut_progress = e.cut
		for hid: int in e.holds:
			_add_hold(p, hid, p.global_position, 0.0)
	apply_racks(data)
	world.van.place(data.van)
	world.van.seats.set_all(data.seats)
	world.van.apply_panels(data.panels)
	world.garage.rack.set_built(bool(data.get("rack_built", true)))
	apply_doors(data)
	world.day_night.set_time(data.hours, data.day)
	has_snapshot = true
	var inv: Variant = data.get("inventory", {})
	world.on_snapshot(data.spawn, inv if inv is Dictionary else {})
