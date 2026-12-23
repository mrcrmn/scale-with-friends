class_name MusicDirector
extends RefCounted
## Welche Stimmung gerade passt. Bekommt Fakten, liefert den Namen einer Stimmung und ist träge:
## Ein Wunsch muss eine Weile bestehen, damit an der Garagentür oder an der Ampel nichts springt.
##
## Fakten: menu, intro, crisis, night, casino, bar, seated (bool), km_h (float) und tier (int): Stufe des
## Standorts, in dem man steht, 0 = in keinem. Laut GDD Lo-Fi in der Garage und mit jeder Stufe
## elektronischer und größer. Leere Fakten heißen: Die Welt lädt noch.

## Stimmung je Standortstufe (Stufe 1 zuerst, wie die Tabelle im GDD). Die Garage hat zusätzlich eine Nacht.
const SITES: Array[StringName] = [&"garage_day", &"hall", &"datacenter", &"campus", &"hyperscale"]
const MOODS: Array[StringName] = [&"menu", &"garage_day", &"garage_night", &"hall", &"datacenter", &"campus",
	&"hyperscale", &"outside", &"drive", &"casino", &"bar", &"crisis", &"success"]
## Gibt es für eine Stimmung kein Stück, springt diese ein: Ein neuer Standort klingt so lange wie der vorige.
const FALLBACK := {&"garage_night": &"garage_day", &"hall": &"garage_day", &"datacenter": &"hall",
	&"campus": &"datacenter", &"hyperscale": &"campus", &"bar": &"casino"}
## Musik, die im Raum selbst spielt: Sie hört auf, wenn man geht, auch wenn es für draußen kein Stück gibt.
const INDOORS: Array[StringName] = [&"bar"]
## s, die ein neuer Wunsch bestehen muss, je Ziel
const HOLD := {&"menu": 0.0, &"crisis": 1.5, &"drive": 3.0, &"casino": 2.5, &"bar": 1.5}
const HOLD_DEFAULT := 6.0
const STAY := 20.0             ## s bleibt jede Stimmung mindestens (Menü und Krise dürfen sofort)
const DRIVE_KMH := 12.0        ## ab hier gilt es als Fahrt
const PARKED := 40.0           ## s Stillstand im Van, bis die Fahrmusik aufhört
const CRISIS_MAX := 100.0      ## s: Danach nervt die Krisenmusik nur noch
const CRISIS_REST := 30.0      ## s Ruhe, bis eine neue Krise wieder Musik bekommt

var mood := &""
var forced := &""              ## feste Stimmung (--music)
var _wish := &""
var _held := 0.0               ## so lange besteht der Wunsch schon
var _age := 0.0                ## so lange gilt die Stimmung schon
var _parked := 0.0
var _crisis_t := 0.0
var _calm_t := CRISIS_REST


## Einmal je Bild aufrufen; gibt die gültige Stimmung zurück.
func update(dt: float, facts: Dictionary) -> StringName:
	_age += dt
	_parked = 0.0 if float(facts.get("km_h", 0.0)) >= DRIVE_KMH else _parked + dt
	_track_crisis(dt, bool(facts.get("crisis", false)))
	var want := forced if forced != &"" else wish(facts)
	if want == mood:
		_wish = mood
		_held = 0.0
		return mood
	if want != _wish:
		_wish = want
		_held = 0.0
	_held += dt
	if _may_change(want):
		mood = want
		_age = 0.0
		_held = 0.0
	return mood


## Stimmung, die ohne Trägheit passen würde.
func wish(facts: Dictionary) -> StringName:
	if facts.get("menu", false):
		return &"menu"
	if facts.is_empty() or facts.get("intro", false) and mood != &"":
		return mood   # die Musik des Menüs läuft ins Intro hinein
	if facts.get("crisis", false) and _crisis_t < CRISIS_MAX:
		return &"crisis"
	if facts.get("seated", false) and (float(facts.get("km_h", 0.0)) >= DRIVE_KMH or mood == &"drive" and _parked < PARKED):
		return &"drive"
	if facts.get("casino", false):
		return &"casino"
	if facts.get("bar", false):
		return &"bar"
	return site_mood(int(facts.get("tier", 0)), bool(facts.get("night", false)))


static func site_mood(tier: int, night := false) -> StringName:
	if tier <= 0:
		return &"outside"
	if tier == 1 and night:
		return &"garage_night"
	return SITES[mini(tier, SITES.size()) - 1]


## Wechsel, bei denen das laufende Stück zu Ende spielen soll (der Abend kommt nicht mit einem Schnitt).
static func gentle(from: StringName, to: StringName) -> bool:
	return from in [&"garage_day", &"garage_night"] and to in [&"garage_day", &"garage_night"]


## Eine Krise zählt einmal: Sie endet mit der Ursache oder nach CRISIS_MAX und braucht dann Ruhe.
func _track_crisis(dt: float, on: bool) -> void:
	if on:
		_calm_t = 0.0
		_crisis_t += dt
	else:
		_calm_t += dt
		if _calm_t >= CRISIS_REST:
			_crisis_t = 0.0


func _may_change(want: StringName) -> bool:
	if mood == &"" or forced != &"":
		return true
	if _held < float(HOLD.get(want, HOLD_DEFAULT)):
		return false
	return _age >= STAY or want in [&"menu", &"crisis"] or mood == &"menu"
