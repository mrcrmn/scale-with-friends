class_name PadLatch
extends RefCounted
## Macht aus einer Schultertaste mit Weg einen Knopf: drückt spät und lässt früh los, dazwischen
## bleibt es, wie es war. Ohne Nodes.

const PRESS := 0.4
const RELEASE := 0.25

var down := false


## true, wenn sich der Zustand geändert hat
func feed(value: float) -> bool:
	var now := value >= (RELEASE if down else PRESS)
	if now == down:
		return false
	down = now
	return true
