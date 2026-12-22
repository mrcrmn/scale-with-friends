class_name GridGlow
extends RefCounted
## Wie viel Strom an einem Ort des Tals ankommt (0–1): Lage der Viertel und das Flackern. Das Flackern
## hängt nur an der Spieluhr, deshalb sehen alle Mitspieler dasselbe. Dieselbe Rechnung für Shader
## steht in grid.gdshaderinc.

## Viertel (ids aus data/grid/valley.tres) als Rechtecke der Karte: x, z, Breite, Tiefe
const AREAS := {
	&"residential": Rect2(-150, -105, 330, 160),
	&"old_town": Rect2(-75, 55, 195, 225),
	&"business": Rect2(-505, -90, 270, 215),
	&"harbor": Rect2(365, 625, 330, 135),
	&"industrial": Rect2(-650, -670, 300, 260),
}
## Hier brennt immer Licht: Gebäude der Spieler und das Casino (eigenes Aggregat, die Automaten laufen weiter)
const OWN: Array[Rect2] = [Rect2(-4.5, -5.5, 9, 10.5), Rect2(-354, -9, 18, 18), Rect2(-60, 198, 34, 30),
	Rect2(-492, -555, 90, 50)]

const SECONDS_PER_HOUR := 50.0      ## Spielstunde in echten Sekunden bei normalem Tempo
const BEAT := 0.55                  ## s: höchstens ein Einbruch je Takt, also keine schnellen Blitze


static func area_of(at: Vector2) -> StringName:
	for id: StringName in AREAS:
		if (AREAS[id] as Rect2).has_point(at):
			return id
	return &""


static func is_own(at: Vector2) -> bool:
	return OWN.any(func(r: Rect2) -> bool: return r.has_point(at))


## Helligkeit bei dieser Unruhe (0–1) zu diesem Zeitpunkt (Spielstunden seit Beginn): meist etwas
## matter, immer wieder kurze Einbrüche, dazwischen ruhige Phasen.
static func flicker(strain: float, time_h: float) -> float:
	if strain <= 0.0:
		return 1.0
	var sec := time_h * SECONDS_PER_HOUR
	var beat := floorf(sec / BEAT)
	var calm := 1.0 - 0.14 * strain
	# Alle paar Sekunden eine unruhige Phase; je knapper der Strom, desto öfter
	if _hash(floorf(beat / 7.0), 3.0) > 0.25 + 0.6 * strain or _hash(beat, 1.0) > 0.45 + 0.35 * strain:
		return calm
	var t := fposmod(sec, BEAT) / BEAT
	var depth := lerpf(0.35, 0.85, _hash(beat, 7.0)) * lerpf(0.6, 1.0, strain)
	return calm * (1.0 - depth * smoothstep(0.0, 0.15, t) * (1.0 - smoothstep(0.35, 0.8, t)))


static func _hash(a: float, b: float) -> float:
	return fposmod(sin(a * 12.9898 + b * 78.233) * 43758.5453, 1.0)
