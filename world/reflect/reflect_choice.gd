class_name ReflectChoice
extends RefCounted
## Wählt aus, wie gespiegelt wird (ohne Nodes): Wunsch aus den Einstellungen oder --reflect gegen das,
## was der Treiber kann, dazu Bildgröße und welche Flächen gerade ein Bild bekommen.

enum Mode {OFF, SIMPLE, RAYTRACED}
const IDS: Array[StringName] = [&"off", &"simple", &"raytraced"]
const DEFAULT := Mode.SIMPLE

const LEVELS: Array[int] = [192, 320, 512, 768, 1024]      ## lange Kante des Spiegelbilds in Bildpunkten
const KEEP := 0.8      ## kleiner wird das Bild erst bei diesem Anteil der Stufe darunter (sonst springt es an der Grenze)
const FADE := 0.8      ## ab diesem Anteil der Reichweite blendet die Spiegelung aus


## Modus zu einem Wort („raytraced“); unbekannte Wörter ergeben den Ersatz.
static func parse(word: String, fallback := DEFAULT) -> Mode:
	var i := IDS.find(StringName(word.strip_edges().to_lower()))
	return i as Mode if i >= 0 else fallback


static func allowed(mode: Mode, can_trace: bool) -> bool:
	return mode != Mode.RAYTRACED or can_trace


## Was wirklich läuft: Raytracing nur mit passendem Treiber, sonst die zweite Kamera.
static func effective(wanted: Mode, can_trace: bool) -> Mode:
	return wanted if allowed(wanted, can_trace) else Mode.SIMPLE


## Bildgröße für eine Fläche: so fein, wie sie auf dem Bildschirm erscheint, in festen Stufen, damit
## die Puffer nicht bei jedem Schritt neu angelegt werden. before: lange Kante bisher (0 = keine).
static func pixels(size: Vector2, distance: float, fov: float, screen_height: float, before := 0) -> Vector2i:
	var tall := maxf(size.x, size.y)
	var seen := tall / (2.0 * maxf(distance, 0.05) * tan(deg_to_rad(fov) * 0.5)) * screen_height
	var step := LEVELS.size() - 1
	for i in LEVELS.size():
		if seen <= LEVELS[i]:
			step = i
			break
	var old := LEVELS.find(before)
	if old > step and seen > LEVELS[old - 1] * KEEP:
		step = old
	var out := size / tall * LEVELS[step]
	return Vector2i(maxi(roundi(out.x / 8.0) * 8, 8), maxi(roundi(out.y / 8.0) * 8, 8))


## Deckkraft der Spiegelung: voll in der Nähe, zum Rand der Reichweite hin blendet sie aus.
static func strength(distance: float, reach: float) -> float:
	return 1.0 - smoothstep(reach * FADE, reach, distance)


## Die nächsten Flächen, höchstens count (Nummern aus list). Einträge:
## {"distance", "reach", "facing" (Vorderseite zum Auge), "seen" (im Bild)}
static func pick(list: Array[Dictionary], count: int) -> Array[int]:
	var near: Array[int] = []
	for i in list.size():
		var s := list[i]
		if s.facing and s.seen and s.distance < s.reach:
			near.append(i)
	near.sort_custom(func(a: int, b: int) -> bool: return list[a].distance < list[b].distance)
	return near.slice(0, count)
