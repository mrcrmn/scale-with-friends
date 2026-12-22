class_name HouseSync
extends Node
## Türen und Licht der WG über das Netz: Wer etwas umstellt, fragt den Host; der prüft Reichweite und
## freie Türöffnung und schickt allen den ganzen Zustand (ein Bit je Tür und Lampe). Liegt als Kind
## „House“ unter der Welt, damit der Node-Pfad auf allen Rechnern gleich ist.

const REACH := 4.5             ## m bis zur Tür oder zum Schalter (Prüfung auf dem Host)

var world: Node


func _init(w: Node) -> void:
	world = w
	name = "House"


func request(bit: int, on: bool) -> void:
	if not Net.is_online() or Net.is_host():
		_decide(Net.my_id(), bit, on)
	else:
		_ask.rpc_id(1, bit, on)


@rpc("any_peer", "call_remote", "reliable")
func _ask(bit: int, on: bool) -> void:
	if Net.is_host():
		_decide(multiplayer.get_remote_sender_id(), bit, on)


func _decide(peer: int, bit: int, on: bool) -> void:
	var house: House42 = world.house
	var guest: Blob = world.blobs.get(peer)
	if guest == null or bit < 0 or bit >= House42.bits() or guest.global_position.distance_to(house.place_of(bit)) > REACH:
		return
	if not on and bit < house.doors.size() and not house.doors[bit].is_free():
		return
	var next := with(house.state, bit, on)
	if next == house.state:
		return
	house.apply(next)
	if Net.is_online():
		_set_state.rpc(next)


@rpc("authority", "call_remote", "reliable")
func _set_state(v: int) -> void:
	world.house.apply(v)


## Zustand für Beitretende und den Spielstand; beim Einlesen bleibt Unbekanntes beim Anfangszustand.
func snapshot() -> int:
	return world.house.state


func apply_snapshot(v: Variant) -> void:
	world.house.apply(clean(v), true)


static func with(state: int, bit: int, on: bool) -> int:
	return state | (1 << bit) if on else state & ~(1 << bit)


static func clean(v: Variant) -> int:
	if v is int or v is float:
		return int(v) & ((1 << House42.bits()) - 1)
	return House42.START
