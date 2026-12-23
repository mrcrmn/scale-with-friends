class_name InternRoster
extends RefCounted
## Wer gerade Praktikant ist und wie lange noch. Ohne Nodes; der Host führt die Liste, Gäste bekommen sie
## als to_dict(). Stammgäste (Bots) haben negative ids und stehen genauso darin.

const SECONDS := 300.0             ## s echte Zeit, so lange sitzt der Hut fest

var left := {}                     ## Peer-id → s


## Hut aufsetzen. Wer ihn schon trägt, fängt von vorn an.
func give(peer: int, seconds := SECONDS) -> void:
	if peer != 0:
		left[peer] = seconds


## Hut vorzeitig abnehmen. false = trug keinen.
func take(peer: int) -> bool:
	return left.erase(peer)


func wears(peer: int) -> bool:
	return left.has(peer)


## Uhr weiterdrehen (nur auf dem Host). Gibt zurück, wessen Praktikum gerade vorbei ist.
func step(dt: float) -> Array[int]:
	var done: Array[int] = []
	for peer: int in left:
		left[peer] -= dt
		if left[peer] <= 0.0:
			done.append(peer)
	for peer in done:
		left.erase(peer)
	return done


func to_dict() -> Dictionary:
	return left.duplicate()


func apply_dict(d: Variant) -> void:
	left.clear()
	if d is Dictionary:
		for peer: Variant in d:
			if peer is int and (d[peer] is float or d[peer] is int):
				give(peer, clampf(float(d[peer]), 0.0, SECONDS))
