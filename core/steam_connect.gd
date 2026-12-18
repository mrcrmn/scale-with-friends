class_name SteamConnect
extends RefCounted
## Steam-Hilfen ohne Steam: Lobby-IDs aus Startzeilen lesen, Antwortcodes in
## Spielertexte übersetzen und entscheiden, ob Steam überhaupt gestartet wird.

## Testkennung von Valve („Spacewar“), bis das Spiel eine eigene App-ID hat
const APP_ID := 480
## Steam startet das Spiel mit diesem Argument, wenn man über die Freundesliste beitritt
const CONNECT_ARG := "+connect_lobby"
## Lobby-Daten, an denen wir unsere eigenen Lobbys unter allen Spacewar-Lobbys erkennen
const GAME_KEY := "game"
const GAME_VALUE := "scale-with-friends"

## Antwortcodes von lobby_joined (EChatRoomEnterResponse)
const ENTER_SUCCESS := 1
const ENTER_ERRORS := {
	2: "This garage no longer exists.",
	3: "You are not allowed into this garage.",
	4: "This garage is full.",
	5: "Steam could not open the garage.",
	6: "You are banned from this garage.",
	7: "Limited Steam accounts cannot join.",
	9: "Your Steam account is restricted.",
	10: "Someone in this garage blocked you.",
	11: "You blocked someone in this garage.",
	15: "Too many attempts. Try again in a moment.",
}


## Lobby-ID aus Argumenten wie ["+connect_lobby", "1099…"]; 0, wenn keine dabei ist.
static func lobby_from_args(args: PackedStringArray) -> int:
	for i in args.size():
		var a := args[i].strip_edges()
		if a == CONNECT_ARG and i + 1 < args.size():
			return _id(args[i + 1])
		if a.begins_with(CONNECT_ARG + " ") or a.begins_with(CONNECT_ARG + "="):
			return _id(a.substr(CONNECT_ARG.length() + 1))
	return 0


## Dasselbe für eine ganze Befehlszeile (Steam.getLaunchCommandLine, Rich-Presence „connect“).
static func lobby_from_line(line: String) -> int:
	return lobby_from_args(PackedStringArray(line.strip_edges().split(" ", false)))


## Rich-Presence-Wert, mit dem Freunde über die Steam-Freundesliste beitreten können.
static func connect_string(lobby_id: int) -> String:
	return "%s %d" % [CONNECT_ARG, lobby_id]


## Englischer Spielertext (wird mit tr() übersetzt) zu einem Beitritts-Fehler; "" bei Erfolg.
static func enter_error(code: int) -> String:
	if code == ENTER_SUCCESS:
		return ""
	return ENTER_ERRORS.get(code, "Could not join the garage (Steam code %d)." % code)


## Steam nur in echten Spielfenstern starten: nicht headless, nicht in Tests, nicht abgeschaltet.
static func should_start(headless: bool, automated: bool, disabled: bool) -> bool:
	return not (headless or automated or disabled)


static func _id(text: String) -> int:
	var t := text.strip_edges()
	return int(t) if t.is_valid_int() and int(t) > 0 else 0
