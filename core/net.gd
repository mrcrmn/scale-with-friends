extends Node
## Verbindung über Steam (Lobby, Einladungen, Relays ohne Portfreigabe) oder ENet
## (Entwicklung und LAN). Beide liefern nur den MultiplayerPeer; Spielerliste und
## Anmeldung darüber sind gleich. Der Host führt die Spielerliste.

signal session_started
signal session_failed(reason: String)
signal player_registered(id: int)   ## nur beim Host: Gast ist bereit für Spawns
signal player_left(id: int)
signal players_changed

const MAX_PLAYERS := 4

## id -> {"name": String, "color": int}
var players := {}
var my_name := ""
## Im Menü gewählte Blobfarbe (Index in Palette.BLOBS); der Host vergibt sie, wenn sie frei ist
var preferred_color := 0
var active := false
## Steam-Lobby und -Client; steam.available ist falsch, wenn Steam nicht läuft
var steam: SteamLobby
## Die laufende Sitzung geht über Steam (sonst ENet oder offline)
var via_steam := false


func _ready() -> void:
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected)
	multiplayer.connection_failed.connect(func() -> void: session_failed.emit(tr("Could not connect.")))
	multiplayer.server_disconnected.connect(func() -> void: session_failed.emit(tr("The host ended the session.")))
	steam = SteamLobby.new()
	steam.name = "SteamLobby"
	add_child(steam)
	steam.lobby_ready.connect(_on_steam_lobby)
	steam.lobby_failed.connect(func(why: String) -> void: session_failed.emit(why))


func steam_ready() -> bool:
	return steam != null and steam.available


## Steam-Lobby nur für Freunde öffnen; die Sitzung startet, sobald die Lobby steht.
func host_steam(player_name: String) -> void:
	my_name = player_name
	steam.host(MAX_PLAYERS)


## Einer Steam-Lobby beitreten (Einladung, Freundesliste oder --lobby).
func join_steam(lobby_id: int, player_name: String) -> void:
	my_name = player_name
	print("NET trete Steam-Lobby %d bei" % lobby_id)
	steam.join(lobby_id)


## Freunde über das Steam-Overlay einladen. Falsch ohne Steam-Lobby.
func invite_friends() -> bool:
	return via_steam and steam.invite()


func _on_steam_lobby(lobby_id: int, as_host: bool) -> void:
	var peer := steam.make_peer(as_host)
	if peer == null:
		steam.leave()
		session_failed.emit(tr("Steam networking could not start."))
		return
	multiplayer.multiplayer_peer = peer
	via_steam = true
	if as_host:
		_start_local(my_name)
		print("NET Steam-Host, Lobby %d" % lobby_id)
	else:
		print("NET verbinde über Steam-Lobby %d" % lobby_id)


func host_game(port: int, player_name: String) -> Error:
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_server(port, MAX_PLAYERS)
	if err != OK:
		session_failed.emit(tr("Port %d is already in use.") % port)
		return err
	multiplayer.multiplayer_peer = peer
	_start_local(player_name)
	print("NET Host auf Port %d" % port)
	return OK


func join_game(ip: String, port: int, player_name: String) -> Error:
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(ip, port)
	if err != OK:
		session_failed.emit(tr("Cannot reach %s.") % ip)
		return err
	multiplayer.multiplayer_peer = peer
	my_name = player_name
	print("NET verbinde mit %s:%d" % [ip, port])
	return OK


## Ohne Netzwerk spielen: OfflineMultiplayerPeer verhält sich wie ein Host ohne Gäste.
func start_offline(player_name: String) -> void:
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	_start_local(player_name)


func leave() -> void:
	if multiplayer.multiplayer_peer:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	if steam:
		steam.leave()
	via_steam = false
	players.clear()
	active = false


func is_host() -> bool:
	return multiplayer.is_server()


func my_id() -> int:
	return multiplayer.get_unique_id()


## Echte Verbindung mit (möglichen) Mitspielern, nicht der Offline-Peer.
func is_online() -> bool:
	return multiplayer.has_multiplayer_peer() and not (multiplayer.multiplayer_peer is OfflineMultiplayerPeer)


func player_name(id: int) -> String:
	return players.get(id, {}).get("name", "Blob %d" % id)


func player_color(id: int) -> Color:
	return Palette.blob(players.get(id, {}).get("color", 0))


func _start_local(player_name: String) -> void:
	my_name = player_name
	players = {1: {"name": player_name, "color": posmod(preferred_color, Palette.BLOBS.size())}}
	active = true
	session_started.emit()
	players_changed.emit()
	player_registered.emit(1)


func _on_connected() -> void:
	active = true
	session_started.emit()
	_register.rpc_id(1, my_name, preferred_color)


@rpc("any_peer", "reliable")
func _register(player_name: String, wish := 0) -> void:
	if not is_host():
		return
	var id := multiplayer.get_remote_sender_id()
	var used := []
	for p: Dictionary in players.values():
		used.append(p.color)
	# Wunschfarbe, sonst die erste freie
	var color := posmod(wish, Palette.BLOBS.size())
	if color in used:
		color = 0
		while color in used:
			color += 1
	players[id] = {"name": player_name.substr(0, 16) if player_name != "" else "Blob %d" % id, "color": color}
	_sync_players.rpc(players)
	players_changed.emit()
	player_registered.emit(id)


@rpc("authority", "reliable")
func _sync_players(list: Dictionary) -> void:
	players = list
	players_changed.emit()


func _on_peer_disconnected(id: int) -> void:
	if players.erase(id):
		if is_host():
			_sync_players.rpc(players)
		players_changed.emit()
		player_left.emit(id)
