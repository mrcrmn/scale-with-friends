class_name SteamLobby
extends Node
## Steam-Anbindung über GodotSteam: startet den Client mit der Test-App 480, legt eine
## Lobby nur für Freunde an, tritt Lobbys bei und öffnet den Einladungsdialog.
## Ist Steam nicht da (kein Client, headless, Tests, --no-steam), bleibt available falsch
## und Net nutzt weiter ENet. Steam wird nur dynamisch angesprochen, damit dieses Skript
## auch ohne geladene Erweiterung fehlerfrei lädt.

signal lobby_ready(lobby_id: int, as_host: bool)   ## Lobby steht, jetzt den Peer anlegen
signal lobby_failed(reason: String)
signal join_requested(lobby_id: int)   ## Einladung angenommen oder „Beitreten“ in der Freundesliste

enum Mode { NONE, HOSTING, JOINING }

const LOBBY_FRIENDS_ONLY := 1   ## Steam.LOBBY_TYPE_FRIENDS_ONLY
const RESULT_OK := 1            ## Steam.RESULT_OK
const INIT_OK := 0              ## Steam.STEAM_API_INIT_RESULT_OK
const FRIEND_FLAG_IMMEDIATE := 4   ## Steam.FRIEND_FLAG_IMMEDIATE: echte Freunde

var available := false
var lobby_id := 0
var my_steam_id := 0
var persona := ""               ## Steam-Anzeigename, Vorschlag für den Blob-Namen
var _st = null                  ## Steam-Singleton (bewusst ohne Typ, s. o.)
var _mode := Mode.NONE


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var automated := Args.smoke or Args.autotest or Args.screenshot_path != ""
	if not SteamConnect.should_start(Args.is_headless(), automated, Args.no_steam):
		return
	if not Engine.has_singleton("Steam"):
		print("STEAM Erweiterung fehlt, nur ENet")
		return
	var st = Engine.get_singleton("Steam")
	if not st.isSteamRunning():
		print("STEAM Client läuft nicht, nur ENet")
		return
	var r: Dictionary = st.steamInitEx(SteamConnect.APP_ID, false)
	if int(r.get("status", -1)) != INIT_OK:
		print("STEAM Start fehlgeschlagen: ", r.get("verbal", "?"))
		return
	_st = st
	available = true
	my_steam_id = int(_st.getSteamID())
	persona = str(_st.getPersonaName())
	_st.lobby_created.connect(_on_lobby_created)
	_st.lobby_joined.connect(_on_lobby_joined)
	_st.join_requested.connect(_on_join_requested)
	_st.join_game_requested.connect(_on_join_game_requested)
	print("STEAM bereit als %s (App %d)" % [persona, SteamConnect.APP_ID])
	# Über die Freundesliste gestartet? Dann steht die Lobby in der Befehlszeile.
	var launch := SteamConnect.lobby_from_args(OS.get_cmdline_args())
	if launch == 0:
		launch = SteamConnect.lobby_from_line(str(_st.getLaunchCommandLine()))
	if launch == 0:
		launch = Args.steam_lobby
	if launch != 0:
		join_requested.emit.call_deferred(launch)


func _process(_delta: float) -> void:
	if available:
		_st.run_callbacks()


func _exit_tree() -> void:
	leave()


## Neue Lobby anlegen; lobby_ready(…, true) oder lobby_failed folgen.
func host(max_members: int) -> void:
	if not available:
		lobby_failed.emit(tr("Steam is not running."))
		return
	leave()
	_mode = Mode.HOSTING
	_st.createLobby(LOBBY_FRIENDS_ONLY, max_members)


## Einer Lobby beitreten; lobby_ready(…, false) oder lobby_failed folgen.
func join(id: int) -> void:
	if not available:
		lobby_failed.emit(tr("Steam is not running."))
		return
	leave()
	_mode = Mode.JOINING
	_st.joinLobby(id)


## SteamMultiplayerPeer für die aktuelle Lobby; null, wenn Steam ihn nicht anlegen kann.
func make_peer(as_host: bool) -> MultiplayerPeer:
	if not available or lobby_id == 0 or not ClassDB.class_exists("SteamMultiplayerPeer"):
		return null
	var peer = ClassDB.instantiate("SteamMultiplayerPeer")
	var err: int = peer.host_with_lobby(lobby_id) if as_host else peer.connect_to_lobby(lobby_id)
	if err != OK:
		print("STEAM Peer-Fehler %d (Lobby %d)" % [err, lobby_id])
		return null
	return peer


## Freunde für die Einladungsliste im Spiel (SteamFriends.make), unsortiert.
func friends() -> Array:
	if not available:
		return []
	var here := {}
	if lobby_id != 0:
		for i in int(_st.getNumLobbyMembers(lobby_id)):
			here[int(_st.getLobbyMemberByIndex(lobby_id, i))] = true
	var out := []
	for i in int(_st.getFriendCount(FRIEND_FLAG_IMMEDIATE)):
		var id := int(_st.getFriendByIndex(i, FRIEND_FLAG_IMMEDIATE))
		var game: Dictionary = _st.getFriendGamePlayed(id)
		out.append(SteamFriends.make(id, str(_st.getFriendPersonaName(id)),
				int(_st.getFriendPersonaState(id)), int(game.get("id", 0)), here.has(id)))
	return out


## Einen Freund in die Lobby einladen; er bekommt die Einladung im Steam-Chat.
func invite_friend(steam_id: int) -> bool:
	if not available or lobby_id == 0:
		return false
	var ok := bool(_st.inviteUserToLobby(lobby_id, steam_id))
	print("STEAM Einladung an %d: %s" % [steam_id, "ok" if ok else "fehlgeschlagen"])
	return ok


## Steam-Overlay eingehängt? Startet man die .exe nicht über Steam, hängt es sich nicht in
## die Grafik ein (Steam startet hier erst nach dem Grafikgerät).
func overlay_ready() -> bool:
	return available and bool(_st.isOverlayEnabled())


## Steam-Overlay mit der Freundesliste öffnen. Falsch, wenn es keine Lobby gibt.
func invite() -> bool:
	if not available or lobby_id == 0:
		return false
	# Maus freigeben, damit man im Overlay klicken kann
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_st.activateGameOverlayInviteDialog(lobby_id)
	return true


func leave() -> void:
	_mode = Mode.NONE
	if not available or lobby_id == 0:
		return
	_st.leaveLobby(lobby_id)
	_st.clearRichPresence()
	print("STEAM Lobby %d verlassen" % lobby_id)
	lobby_id = 0


func _on_lobby_created(result: int, id: int) -> void:
	if _mode != Mode.HOSTING:
		return
	if result != RESULT_OK:
		_mode = Mode.NONE
		lobby_failed.emit(tr("Steam could not open a lobby (code %d).") % result)
		return
	lobby_id = id
	_st.setLobbyData(id, SteamConnect.GAME_KEY, SteamConnect.GAME_VALUE)
	_st.setLobbyData(id, "name", persona)
	_st.setLobbyJoinable(id, true)
	_st.setRichPresence("connect", SteamConnect.connect_string(id))
	print("STEAM Lobby %d angelegt" % id)
	lobby_ready.emit(id, true)


func _on_lobby_joined(id: int, _permissions: int, _locked: bool, response: int) -> void:
	# Der Host bekommt dieses Signal für seine eigene Lobby auch; das ist hier kein Beitritt.
	if _mode != Mode.JOINING:
		return
	_mode = Mode.NONE
	var why := SteamConnect.enter_error(response)
	if why != "":
		lobby_failed.emit(tr(why))
		return
	if int(_st.getLobbyOwner(id)) == my_steam_id:
		_st.leaveLobby(id)
		lobby_failed.emit(tr("That is your own garage."))
		return
	lobby_id = id
	_st.setRichPresence("connect", SteamConnect.connect_string(id))
	print("STEAM Lobby %d beigetreten" % id)
	lobby_ready.emit(id, false)


func _on_join_requested(id: int, _friend: int) -> void:
	print("STEAM Einladung in Lobby %d angenommen" % id)
	join_requested.emit(id)


func _on_join_game_requested(_friend: int, connect: String) -> void:
	var id := SteamConnect.lobby_from_line(connect)
	if id != 0:
		join_requested.emit(id)
