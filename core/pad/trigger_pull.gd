class_name TriggerPull
extends RefCounted
## Kraft aus dem Weg einer Schultertaste, ohne Nodes: Je weiter man sie drückt, desto stärker. Wer sie schlagartig
## loslässt, löst mit der Kraft aus, die er gerade hielt. Wer langsam nachgibt, senkt sie nur, bis nichts mehr übrig ist.

const START := 0.1          ## ab diesem Weg zählt es
const FULL := 0.95          ## volle Kraft
const REST := 0.04          ## darunter gilt die Taste als losgelassen
const WINDOW := 0.07        ## s, die für „schlagartig“ zurückgeschaut wird
const SNAP := 2.5           ## so schnell (Wege je Sekunde) muss sie mindestens zurückkommen
const SHARE := 0.35         ## … und so viel von dem verlieren, was gehalten war
const DROP := 0.15          ## mindestens so viel Weg, damit ein Zittern des Fingers nicht auslöst

var power := 0.0            ## Kraft 0–1, mit der es jetzt losginge
var _trail: Array[Vector2] = []     ## (Weg, Alter in s), das Neueste hinten
var _armed := false         ## war die Taste seit dem letzten Mal losgelassen?


static func strength(way: float) -> float:
	return clampf(inverse_lerp(START, FULL, way), 0.0, 1.0)


## Von vorn: Erst wenn die Taste einmal losgelassen war, zählt sie wieder.
func cancel() -> void:
	power = 0.0
	_armed = false
	_trail.clear()


## Ein Bild: way = Weg der Taste 0–1. Rückgabe: Kraft, wenn gerade ausgelöst wurde, sonst −1
func step(way: float, dt: float) -> float:
	if not _armed:
		_armed = way <= REST
		return -1.0
	for i in _trail.size():
		_trail[i].y += dt
	while _trail.size() > 1 and _trail[0].y > WINDOW:   # eins bleibt immer, auch wenn ein Bild lange dauert
		_trail.remove_at(0)
	var held := Vector2.ZERO
	for s in _trail:
		if s.x >= held.x:
			held = s
	_trail.append(Vector2(way, 0.0))
	var fall := held.x - way
	if held.x > START and fall >= SNAP * held.y and fall >= SHARE * held.x and (fall >= DROP or way <= REST):
		cancel()
		return strength(held.x)
	power = strength(way)
	return -1.0
