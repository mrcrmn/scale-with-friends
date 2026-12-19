class_name SteamFriends
extends RefCounted
## Freundesliste für Einladungen ohne Steam-Overlay: sortieren, filtern und den Status als
## Spielertext. Ein Freund ist ein Dictionary {id, name, state, app, in_lobby}:
## state = EPersonaState von Steam, app = App-ID des Spiels, das er gerade spielt (0 = keins),
## in_lobby = schon in unserer Garage.

## EPersonaState (Steam.PERSONA_STATE_*)
const OFFLINE := 0
const ONLINE := 1
const BUSY := 2
const AWAY := 3
const SNOOZE := 4
const LOOKING_TO_TRADE := 5
const LOOKING_TO_PLAY := 6
const INVISIBLE := 7


static func make(id: int, name: String, state: int, app := 0, in_lobby := false) -> Dictionary:
	return {"id": id, "name": name, "state": state, "app": app, "in_lobby": in_lobby}


## Unsichtbare Freunde meldet Steam wie offline; beide bekommen keine Einladung.
static func is_online(f: Dictionary) -> bool:
	return int(f.state) != OFFLINE and int(f.state) != INVISIBLE


static func can_invite(f: Dictionary) -> bool:
	return is_online(f) and not f.in_lobby


## Reihenfolge in der Liste: wer schon dieses Spiel spielt, dann freie, dann beschäftigte,
## dann die, die schon in der Garage sind, ganz unten offline.
static func rank(f: Dictionary, app_id: int) -> int:
	if not is_online(f):
		return 5
	if f.in_lobby:
		return 4
	if int(f.app) == app_id:
		return 0
	if int(f.app) != 0:
		return 2
	if int(f.state) in [BUSY, AWAY, SNOOZE]:
		return 3
	return 1


## Neue, sortierte Liste: nach Rang, dann nach Name (ohne Groß- und Kleinschreibung).
static func sorted(friends: Array, app_id: int) -> Array:
	var out := friends.duplicate()
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var ra := rank(a, app_id)
		var rb := rank(b, app_id)
		if ra != rb:
			return ra < rb
		var na := str(a.name).to_lower()
		var nb := str(b.name).to_lower()
		if na != nb:
			return na < nb
		return int(a.id) < int(b.id))
	return out


## Nur Freunde, deren Name den Suchtext enthält; leerer Suchtext lässt alle durch.
static func filtered(friends: Array, query: String) -> Array:
	var q := query.strip_edges().to_lower()
	if q == "":
		return friends.duplicate()
	return friends.filter(func(f: Dictionary) -> bool: return str(f.name).to_lower().contains(q))


## Englischer Spielertext für den Status (wird mit tr() übersetzt).
static func status_text(f: Dictionary, app_id: int) -> String:
	if not is_online(f):
		return "Offline"
	if f.in_lobby:
		return "In your garage"
	if int(f.app) == app_id:
		return "In Scale with Friends"
	if int(f.app) != 0:
		return "In another game"
	match int(f.state):
		BUSY:
			return "Busy"
		AWAY, SNOOZE:
			return "Away"
	return "Online"


## Farbton der Status-Pille (UiKit.TONES)
static func status_tone(f: Dictionary, app_id: int) -> StringName:
	match rank(f, app_id):
		0, 1:
			return &"ok"
		2, 3:
			return &"warn"
		4:
			return &"lilac"
	return &"neutral"


## Beispielfreunde für die Vorschau ohne Steam (--friends mit --no-steam)
static func sample(app_id: int) -> Array:
	return [
		make(1, "Pixelpilz", ONLINE),
		make(2, "Rack Rabbit", ONLINE, app_id),
		make(3, "nullpointer", AWAY),
		make(4, "Gerda", BUSY, 730),
		make(5, "Kabelsalat", ONLINE, 0, true),
		make(6, "Moritz", OFFLINE),
		make(7, "Lötkolben-Lena", LOOKING_TO_PLAY),
		make(8, "zzz", SNOOZE),
	]
