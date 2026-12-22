class_name CordState
extends RefCounted
## Zustand eines Rack-Kabels: Der Stecker liegt lose, jemand hält ihn, oder er steckt.
## Der Host entscheidet, alle anderen bekommen das Ergebnis als Dictionary.

enum { LOOSE, HELD, PLUGGED }

var mode := LOOSE
## Wer den Stecker hält (Peer), sonst 0
var holder := 0
var circuit := -1
var socket := -1


func grab(peer: int) -> bool:
	if mode == HELD:
		return false
	mode = HELD
	holder = peer
	circuit = -1
	socket = -1
	return true


## Fallen lassen kann ihn nur, wer ihn hält
func drop(peer: int) -> bool:
	if mode != HELD or holder != peer:
		return false
	come_loose()
	return true


func plug(peer: int, to_circuit: int, to_socket: int) -> bool:
	if mode != HELD or holder != peer or to_circuit < 0 or to_socket < 0:
		return false
	set_plugged(to_circuit, to_socket)
	return true


func set_plugged(to_circuit: int, to_socket: int) -> void:
	mode = PLUGGED
	holder = 0
	circuit = to_circuit
	socket = to_socket


func come_loose() -> void:
	mode = LOOSE
	holder = 0
	circuit = -1
	socket = -1


func to_dict() -> Dictionary:
	return {"mode": mode, "holder": holder, "circuit": circuit, "socket": socket}


## Im Spielstand hält niemand etwas: Der Stecker liegt dann am Boden
func saved() -> Dictionary:
	return {"circuit": circuit, "socket": socket}


func apply(d: Dictionary) -> void:
	mode = int(d.get("mode", PLUGGED if int(d.get("circuit", -1)) >= 0 else LOOSE))
	holder = int(d.get("holder", 0)) if mode == HELD else 0
	circuit = int(d.get("circuit", -1)) if mode == PLUGGED else -1
	socket = int(d.get("socket", -1)) if mode == PLUGGED else -1
