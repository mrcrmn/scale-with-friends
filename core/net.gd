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
## So lange darf ein Mitspieler beim Beitreten die Welt laden, ohne zu antworten
const LOADING_MS := 180000
const SETTLE_S := 15.0

## id -> {"name": String, "color": int, "hat": String}
var players := {}
var my_name := ""
## Im Menü gewählte Blobfarbe (Index in Palette.BLOBS); der Host vergibt sie, wenn sie frei ist
var preferred_color := 0
## Im Menü bzw. Kleiderschrank gewählter Hut (id aus data/hats/); der Host prüft, ob er frei ist
var preferred_hat := ""
var active := false
## Steam-Lobby und -Client; steam.available ist falsch, wenn Steam nicht läuft
var steam: SteamLobby
## Die laufende Sitzung geht über Steam (sonst ENet oder offline)
var via_steam := false


func _ready() -> void:
	preferred_hat = Args.hat
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.connected_to_server.connect(_on_connected)
	# Geht der Host, während der Gast noch aufbaut, meldet Godot das als gescheiterten Versuch
	multiplayer.connection_failed.connect(func() -> void:
		session_failed.emit(tr("The host ended the session.") if active else tr("Could not connect.")))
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


func player_color_index(id: int) -> int:
	return int(players.get(id, {}).get("color", 0))


func player_hat(id: int) -> StringName:
	return StringName(str(players.get(id, {}).get("hat", "")))


## Farbe und Hut ändern. Der Host prüft (Farbe frei? Hut freigeschaltet?) und verteilt.
func request_look(color: int, hat: StringName) -> void:
	preferred_color = color
	preferred_hat = str(hat)
	if not active:
		return
	if is_host():
		_apply_look(my_id(), color, hat)
	else:
		_req_look.rpc_id(1, color, str(hat))


@rpc("any_peer", "reliable")
func _req_look(color: int, hat: String) -> void:
	if is_host():
		_apply_look(multiplayer.get_remote_sender_id(), color, StringName(hat))


func _apply_look(id: int, color: int, hat: StringName) -> void:
	if not players.has(id):
		return
	var used := []
	for pid: int in players:
		if pid != id:
			used.append(players[pid].color)
	players[id].color = Wardrobe.free_color(color, used, Palette.BLOBS.size())
	players[id].hat = str(Wardrobe.allowed(hat, _hat_flags()))
	if is_online():
		_sync_players.rpc(players)
	players_changed.emit()


## Meilensteine für die Hüte; ohne laufende Simulation ist nur die Grundausstattung frei.
func _hat_flags() -> Dictionary:
	return Game.sim.milestone_flags() if Game.sim else {}


func _start_local(player_name: String) -> void:
	my_name = player_name
	# Der Hut kommt erst mit der Simulation dazu (World ruft request_look), dann sind die Meilensteine bekannt
	players = {1: {"name": player_name, "color": posmod(preferred_color, Palette.BLOBS.size()), "hat": ""}}
	active = true
	session_started.emit()
	players_changed.emit()
	player_registered.emit(1)


## Wer beitritt, baut zuerst die Welt auf und antwortet dabei nur, wenn der Aufbau Gelegenheit gibt
## (_answer_host). ENet trennt sonst nach 5 bis 30 s, auf langsamen Rechnern also mitten im Laden.
## Betrifft nur ENet, nicht die Steam-Verbindung.
func _patience(id: int, loading: bool) -> void:
	var enet := multiplayer.multiplayer_peer as ENetMultiplayerPeer
	if enet == null:
		return
	var ms := LOADING_MS if loading else 0  # 0 = Vorgabe von ENet
	enet.get_peer(id).set_timeout(0, ms, ms)


## Zurück zur Vorgabe, aber erst nach einer Weile: Was sich beim Laden angestaut hat, muss vorher bestätigt
## sein, sonst trennt ENet genau dann, wenn der Mitspieler fertig ist.
func _end_patience(id: int) -> void:
	var peer := multiplayer.multiplayer_peer
	await get_tree().create_timer(SETTLE_S).timeout
	if multiplayer.multiplayer_peer == peer and id in multiplayer.get_peers():
		_patience(id, false)


func _on_peer_connected(id: int) -> void:
	if is_host():
		_patience(id, true)


func _on_connected() -> void:
	active = true
	_patience(1, true)
	# Die Bestätigung geht sonst erst nach dem Aufbau der Welt hinaus
	if multiplayer.multiplayer_peer is ENetMultiplayerPeer:
		(multiplayer.multiplayer_peer as ENetMultiplayerPeer).host.flush()
	BuildPulse.listen(get_tree(), _answer_host, session_started.emit)
	if multiplayer.multiplayer_peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED:
		_register.rpc_id(1, my_name, preferred_color, preferred_hat)


## Mitten im Aufbau der Welt: ENet bestätigt, was der Host schickt, und legt es für danach zurück. Schwiege
## der Gast so lange, hielte ENet die Ladezeit für die Laufzeit der Leitung und wartete dreimal so lang, bis
## es ein verlorenes Paket noch einmal schickt; darüber riss die Verbindung kurz nach dem Beitreten ab.
func _answer_host() -> void:
	var enet := multiplayer.multiplayer_peer as ENetMultiplayerPeer
	if enet and enet.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED:
		enet.poll()


@rpc("any_peer", "reliable")
func _register(player_name: String, wish := 0, hat := "") -> void:
	if not is_host():
		return
	var id := multiplayer.get_remote_sender_id()
	_end_patience(id)
	var used := []
	for p: Dictionary in players.values():
		used.append(p.color)
	# Wunschfarbe, sonst die nächste freie; Hut nur, wenn er schon freigeschaltet ist
	var color := Wardrobe.free_color(wish, used, Palette.BLOBS.size())
	players[id] = {"name": player_name.substr(0, 16) if player_name != "" else "Blob %d" % id, "color": color,
		"hat": str(Wardrobe.allowed(StringName(hat), _hat_flags()))}
	_sync_players.rpc(players)
	players_changed.emit()
	player_registered.emit(id)


@rpc("authority", "reliable")
func _sync_players(list: Dictionary) -> void:
	if players.is_empty():
		_end_patience(1)
	players = list
	players_changed.emit()


func _on_peer_disconnected(id: int) -> void:
	if players.erase(id):
		if is_host():
			_sync_players.rpc(players)
		players_changed.emit()
		player_left.emit(id)
