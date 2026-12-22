class_name FlashGate
extends RefCounted
## Bremse für Blitze: höchstens drei je Sekunde, egal wie viel gleichzeitig passiert
## (schnelles Flackern ist für manche Menschen gefährlich). Zu frühe Blitze fallen aus; was im selben
## Augenblick kommt (Licht in der Welt und Leuchten am Bildrand), zählt als ein Blitz.

const PER_SECOND := 3
const SAME := 0.005           ## s, die noch derselbe Blitz sind (ein Bild)

var _last := -INF


func allow(now: float) -> bool:
	var gap := now - _last
	if gap < SAME:
		return true
	if gap < 1.0 / PER_SECOND:
		return false
	_last = now
	return true
