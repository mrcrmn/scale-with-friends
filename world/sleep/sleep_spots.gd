class_name SleepSpots
extends RefCounted
## Alle festen Schlafplätze der Welt. Wer ein Bett aufstellt, meldet es hier einmal an (auf jedem
## Rechner gleich); SleepSync baut daraus eine Fläche zum Hinlegen. Die Feldbetten stehen nicht hier,
## sie werden erst abends aufgeklappt (CotStand).

const SOFA := &"sofa"
const COT := &"cot"
const BED := &"bed"

static var _places := {}       ## Schlüssel → {"key", "place", "kind"}
static var _version := 0


## Schlafplatz anmelden. platz in Weltkoordinaten: Ursprung Mitte der Matratzenoberseite, −Z zeigt zum
## Kopfkissen, +Y nach oben. art: &"bed", &"sofa" … Gibt den Schlüssel zurück; derselbe Platz zählt einmal.
static func register(platz: Transform3D, art: StringName = BED) -> StringName:
	var key := key_for(platz, art)
	if not _places.has(key):
		_places[key] = {"key": key, "place": platz.orthonormalized(), "kind": art}
		_version += 1
	return key


## Schlüssel aus Art und Lage: auf jedem Rechner derselbe, egal in welcher Reihenfolge angemeldet wird.
static func key_for(platz: Transform3D, art: StringName) -> StringName:
	var p := (platz.origin * 10.0).round()
	return StringName("%s@%d,%d,%d" % [art, int(p.x), int(p.y), int(p.z)])


static func all() -> Array:
	return _places.values()


## {"key", "place", "kind"} oder leer, wenn es den Platz nicht gibt.
static func find(key: StringName) -> Dictionary:
	return _places.get(key, {})


## Zählt bei jeder Änderung weiter, damit man nur dann neu baut.
static func version() -> int:
	return _version


## Beim Verlassen der Welt: Die nächste meldet ihre Betten neu an.
static func clear() -> void:
	if not _places.is_empty():
		_places.clear()
		_version += 1
