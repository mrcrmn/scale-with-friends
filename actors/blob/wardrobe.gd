class_name Wardrobe
extends RefCounted
## Hüte und Blob-Farben ohne Szene: welche Hüte es gibt, welche frei sind und
## welche Farbe ein Spieler bekommt, wenn seine Wunschfarbe schon vergeben ist.

const DIR := "res://data/hats/"
const GIVEN := DIR + "given/"      ## Hüte, die man aufgesetzt bekommt (Praktikant): nie zur Auswahl

static var _cache: Array[HatData] = []


## Alle Hüte, sortiert nach `order`.
static func all() -> Array[HatData]:
	if _cache.is_empty():
		for f in ResourceLoader.list_directory(DIR):
			if f.ends_with(".tres"):
				var h := load(DIR + f) as HatData
				if h:
					_cache.append(h)
		_cache.sort_custom(func(a: HatData, b: HatData) -> bool: return a.order < b.order)
	return _cache


static func find(id: StringName) -> HatData:
	if id == &"":
		return null
	for h in all():
		if h.id == id:
			return h
	return null


## Jeder Hut, den ein Blob auf dem Kopf haben kann, auch die aufgesetzten. Nur fürs Bild: Was man sich
## wünschen darf, sagt allowed().
static func wearable(id: StringName) -> HatData:
	var h := find(id)
	if h == null and id != &"" and String(id).is_valid_ascii_identifier() and ResourceLoader.exists(GIVEN + id + ".tres"):
		h = load(GIVEN + id + ".tres") as HatData
	return h


## Ist der Hut mit diesen Meilensteinen (GameSim.milestone_flags(), Flag → bool) tragbar?
static func unlocked(id: StringName, flags: Dictionary) -> bool:
	if id == &"":
		return true
	var h := find(id)
	return h != null and (h.unlock == &"" or bool(flags.get(h.unlock, false)))


## Gibt den Hut zurück, wenn er erlaubt ist, sonst &"" (ohne Hut).
static func allowed(id: StringName, flags: Dictionary) -> StringName:
	return id if find(id) != null and unlocked(id, flags) else &""


## Wunschfarbe, falls frei, sonst die nächste freie danach.
## Sind alle vergeben, bleibt es bei der Wunschfarbe (Zwillinge sind erlaubt).
static func free_color(wish: int, used: Array, count: int) -> int:
	var w := posmod(wish, count)
	for i in count:
		var c := (w + i) % count
		if not c in used:
			return c
	return w
