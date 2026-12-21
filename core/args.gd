extends Node
## Startargumente nach `--` (siehe CLAUDE.md). Setzt auch Fensterlage und -größe.

var host := false
var join_ip := ""
var port := 24565
var player_name := ""
var steam := false            ## --steam: mit --host eine Steam-Lobby statt ENet öffnen
var steam_lobby := 0          ## --lobby <id>: dieser Steam-Lobby beitreten
var no_steam := false         ## --no-steam: Steam gar nicht starten (nur ENet)
var offline := false          ## Welt ohne Netzwerk laden (für Headless-Start-Prüfung)
var smoke := false
var autotest := false
var tools := false           ## --tools: alle Werkzeuge ab Start im Inventar (Hotbar prüfen)
var starter := false         ## --starter: altes Startpaket (Rack steht, Werkzeug auf der Werkbank, Kisten); im Ablauf-Test und bei --minigame immer
var intro := ""              ## --intro / --no-intro: Vorfahrt-Intro erzwingen bzw. abschalten (sonst nur bei neuem Spiel mit Fenster)
var kit := false             ## --kit: Rack-Bausatz in den Händen, Werkzeug im Inventar, nach 2 s E (Aufbau prüfen)
var dummy := false           ## Test-Blob vor die Kamera stellen (Aussehen prüfen)
var flop := false            ## eigener Blob fällt nach kurzer Zeit als Ragdoll um (Kamera prüfen)
var screenshot_path := ""
var shot_at := -1.0          ## --shot-at <s>: Zeitpunkt des Screenshots (Standard 6 s, beim Ablauf-Test 14 s)
var start_hour := -1.0       ## Uhrzeit beim Start (0–24), z. B. für Screenshots bei Nacht
var load_name := ""          ## --load <name>: Spielstand laden (als Host bzw. offline)
var save_name := ""          ## --save <name>: in diesen Spielstand speichern (auch im Test)
var seat := -1             ## --seat n: im Van starten (0 Fahrer, 1 Beifahrer)
var bail := -1.0           ## --bail s: nach s Sekunden aus dem (fahrenden) Van springen
var drive := 0.0           ## --drive t: Van fährt mit Gas t (0–1) von selbst, zum Prüfen der Fahrkamera
var perf := 0.0            ## --perf s: s Sekunden Frame-Zeiten messen, Zusammenfassung ausgeben, beenden
var trunk := ""            ## --trunk open|closed: Heckklappe des Vans beim Start (Host/offline)
var open := ""             ## --open trunk,slide,hood|all: Klappen des Vans beim Start öffnen (Host/offline)
var explode := 0.0         ## --explode <0–1>: Van in der Explosionsansicht zeigen
var car_cam := false       ## --carcam: im Van die Außenkamera statt Cockpit
var minigame := &""        ## --minigame server|gpu: Minigame sofort öffnen (zum Ausprobieren)
var laptop := ""           ## --laptop [app]: GaragOS auf der Werkbank sofort öffnen (ohne app: "1")
var phone := ""            ## --phone [app]: Telefon sofort zücken (ohne app: Startseite)
var event := ""            ## --event <id>: dieses Ereignis sofort auslösen (Host/offline, zum Prüfen)
var footprint := -1        ## --footprint <0–3>: Nachbarschaft der Garage sofort auf diese Stufe setzen (Host/offline)
var scroll := 0            ## --scroll px: geöffnete Laptop-App so weit nach unten rollen (Screenshots)
var hat := ""              ## --hat <id>: Wunschhut (data/hats/); am Dummy auch gesperrte Hüte zum Ansehen
var wardrobe := false      ## --wardrobe: Kleiderschrank sofort öffnen
var friends := false       ## --friends: Freundesliste zum Einladen sofort öffnen (ohne Steam mit Beispielfreunden)
var minigame_bot := -1.0   ## --minigame-bot s: ein Bot mit Können s (0–1) spielt es
var spawn := Vector4(INF, 0, 0, 0)   ## --spawn x,y,z[,yaw]: Startpunkt zum Testen (yaw in Grad)
var window_pos := Vector2i(-1, -1)
var window_size := Vector2i(-1, -1)


func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var i := 0
	while i < a.size():
		var k: String = a[i]
		var v: String = a[i + 1] if i + 1 < a.size() else ""
		match k:
			"--host":
				host = true
			"--join":
				join_ip = v
				i += 1
			"--port":
				port = int(v)
				i += 1
			"--name":
				player_name = v
				i += 1
			"--load":
				load_name = v
				i += 1
			"--save":
				save_name = v
				i += 1
			"--steam":
				steam = true
			"--no-steam":
				no_steam = true
			"--lobby":
				steam_lobby = int(v)
				i += 1
			"--offline":
				offline = true
			"--smoke":
				smoke = true
			"--autotest":
				autotest = true
			"--tools":
				tools = true
			"--dummy":
				dummy = true
			"--flop":
				flop = true
			"--screenshot":
				screenshot_path = v
				i += 1
			"--shot-at":
				shot_at = float(v)
				i += 1
			"--time":
				start_hour = float(v)
				i += 1
			"--seat":
				seat = int(v)
				i += 1
			"--kit":
				kit = true
			"--starter":
				starter = true
			"--intro":
				intro = "on"
			"--no-intro":
				intro = "off"
			"--trunk":
				trunk = v
				i += 1
			"--open":
				open = v
				i += 1
			"--explode":
				explode = clampf(float(v), 0.0, 1.0)
				i += 1
			"--perf":
				perf = float(v)
				i += 1
			"--drive":
				drive = float(v)
				i += 1
			"--bail":
				bail = float(v)
				i += 1
			"--carcam":
				car_cam = true
			"--minigame":
				minigame = StringName(v)
				i += 1
			"--laptop":
				laptop = "1"
				if v != "" and not v.begins_with("--"):
					laptop = v
					i += 1
			"--scroll":
				scroll = int(v)
				i += 1
			"--event":
				event = v
				i += 1
			"--footprint":
				footprint = clampi(int(v), 0, Footprint.STAGES)
				i += 1
			"--phone":
				phone = "home"
				if v != "" and not v.begins_with("--"):
					phone = v
					i += 1
			"--minigame-bot":
				minigame_bot = float(v)
				i += 1
			"--hat":
				hat = v
				i += 1
			"--wardrobe":
				wardrobe = true
			"--friends":
				friends = true
			"--spawn":
				var parts := v.split(",")
				if parts.size() >= 3:
					spawn = Vector4(float(parts[0]), float(parts[1]), float(parts[2]), float(parts[3]) if parts.size() > 3 else 0.0)
				i += 1
			"--pos":
				window_pos = _vec(v)
				i += 1
			"--size":
				window_size = _vec(v)
				i += 1
		i += 1


func _ready() -> void:
	if is_headless():
		return
	if window_size.x > 0:
		DisplayServer.window_set_size(window_size)
	if window_pos.x >= 0:
		DisplayServer.window_set_position(window_pos)


func wants_direct_start() -> bool:
	return host or join_ip != "" or offline


func is_headless() -> bool:
	return DisplayServer.get_name() == "headless"


static func _vec(s: String) -> Vector2i:
	var p := s.split(",")
	if p.size() != 2:
		return Vector2i(-1, -1)
	return Vector2i(int(p[0]), int(p[1]))
