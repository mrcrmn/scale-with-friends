class_name MirrorPace
extends RefCounted
## Wie oft der Spiegel ein neues Bild braucht (ohne Nodes). Steht man irgendwo still und geht niemand
## umher, ändert sich darin fast nichts, dann genügt jedes zweite Bild. Vor dem Spiegel bleibt es bei
## jedem: Da sieht man sich selbst atmen, blinzeln und winken.

const NEAR := 2.5                ## so nah am Glas schaut sich jemand an (m)
const CALM := 0.4                ## so lange muss es ruhig sein (s)
const SLOW := 0.02               ## Bilder, die länger brauchen, lässt man nicht aus: Das fiele auf (s)
const STEP := 0.0001             ## so weit darf sich dabei etwas bewegen (m)

var _eye := Vector3.INF
var _glass := Vector3.INF
var _blobs := PackedVector3Array()
var _still := 0.0
var _odd := false


## Darf dieses Bild ausfallen? eye: Auge des Betrachters, blobs: Orte aller Blobs.
func skips(eye: Vector3, glass: Vector3, blobs: PackedVector3Array, delta: float) -> bool:
	var busy := eye.distance_to(_eye) > STEP or glass != _glass or blobs.size() != _blobs.size()
	for i in blobs.size():
		busy = busy or blobs[i].distance_to(_blobs[i]) > STEP or blobs[i].distance_to(glass) < NEAR
	_eye = eye
	_glass = glass
	_blobs = blobs
	_still = 0.0 if busy else _still + delta
	_odd = not _odd
	return _odd and _still > CALM and delta < SLOW
