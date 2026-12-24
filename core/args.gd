extends Node
## Startargumente nach `--` (siehe CLAUDE.md). Setzt auch Fensterlage und -größe.

## Schalter ohne Wert → Variable
const FLAGS := {
	"--host": "host", "--steam": "steam", "--no-steam": "no_steam", "--offline": "offline", "--smoke": "smoke",
	"--autotest": "autotest", "--tools": "tools", "--dummy": "dummy", "--flop": "flop", "--kit": "kit",
	"--starter": "starter", "--carcam": "car_cam", "--wardrobe": "wardrobe", "--friends": "friends",
	"--gas": "gas", "--plain": "plain", "--boardtest": "board_test", "--pitchtest": "pitch_test", "--navi": "navi", "--pause": "pause", "--jump": "jump",
	"--bartest": "bar_test", "--storetest": "store_test", "--trigger-lab": "trigger_lab",
	"--sleeptest": "sleep_test", "--pooltest": "pool_test", "--reactortest": "reactor_test", "--archerytest": "archery_test",
	"--curlingtest": "curling_test", "--stacktest": "stack_test", "--boattest": "boat_test", "--pizzatest": "pizza_test", "--fishingtest": "fishing_test",
	"--taxitest": "taxi_test",
}
## Option mit einem Wert → Variable (deren Typ bestimmt die Umwandlung)
const VALUES := {
	"--join": "join_ip", "--port": "port", "--name": "player_name", "--load": "load_name", "--save": "save_name",
	"--lobby": "steam_lobby", "--screenshot": "screenshot_path", "--shot-at": "shot_at", "--shots": "shots", "--time": "start_hour",
	"--turbine": "turbine",
	"--seat": "seat", "--trunk": "trunk", "--open": "open", "--perf": "perf", "--perf-tour": "perf_tour", "--perf-shots": "perf_shots", "--drive": "drive", "--bail": "bail",
	"--minigame": "minigame", "--minigame-bot": "minigame_bot", "--scroll": "scroll", "--train": "train", "--turnkey": "turnkey", "--event": "event", "--weather": "weather", "--hat": "hat",
	"--music": "music", "--cable": "cable", "--drunk": "drunk", "--finds": "finds", "--grid": "grid", "--datacenter": "datacenter",
	"--power-station": "power_station", "--reactor-bot": "reactor_bot", "--reactor-crew": "reactor_crew",
	"--ram": "ram", "--boat": "boat",
	"--talk": "talk", "--favor": "favor", "--damage": "damage", "--sleep": "sleep", "--wind": "wind",
	"--renewables": "renewables", "--surplus": "surplus", "--town-stage": "town_stage", "--plea": "plea", "--reflect": "reflect", "--quality": "quality", "--reflect-lab": "reflect_lab",
	"--pad": "pad",
}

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
var gas := false          ## --gas: Lachgasflasche in der Hand, nach kurzer Zeit wird inhaliert
var drunk := -1           ## --drunk <0–3>: Bier in der Hand und diese Rauschstufe, nach 2 s ein Schluck
var sleep := ""           ## --sleep sofa|cot|bed[,still]: abends sofort ins Bett (mit --time 21), --carcam von außen, --dummy schläft mit; still: die Nacht beginnt nicht
var sleep_test := false      ## --sleeptest: Host und Gast schlafen zwei Nächte, Prüfung für check.sh
var whiteboard := ""         ## --whiteboard [draw|full|wipe|clear|tray|hold|hall]: am Board beginnen, ein Bot malt
var board_test := false      ## --boardtest: Host und Gast malen und wischen gleichzeitig, vergleichen, laden neu (check.sh)
var pitch := ""              ## --pitch [guess|draw|hall]: Pitch & Guess mit einem Bot, er malt zuerst oder man selbst
var pitch_test := false      ## --pitchtest: Partie mit Host und Gast, der mittendrin dazukommt (check.sh)
var bar := ""                ## --bar [beer|darts|aim|pool]: in der Bar beginnen; beer bestellt, bei darts wirft ein Bot, bei aim zielt er nur
var bar_test := false        ## --bartest: Host und Gast bestellen und spielen Dart, vergleichen, laden neu (check.sh)
var store := ""              ## --store <laden>[:shelf|carry|till|gate|street]: in diesem Laden beginnen (shop, racklord, bliss, frostbyte); carry hält unbezahlte Ware, gate trägt sie zur Tür
var pizza := ""              ## --pizza [counter|door|van|lap]: Pizza-Job, vor der Ausgabe, mit dem Stapel vor der ersten Haustür oder damit im Van
var pizza_test := false      ## --pizzatest: Host und Gast fahren eine Tour (check.sh)
var fishing := ""            ## --fishing [stand|market|pier|boat|spot][:<fisch|stufe|bot>[,out][,quick]]: angeln; mit Fisch oder Stufe angelt ein Bot genau den, out zeigt es von außen
var fishing_test := false    ## --fishingtest: Host und Gast leihen, angeln, keschern und verkaufen (check.sh)
var robotaxi := ""           ## --robotaxi [cone|ring|captcha][:side|:open|:free]: vor einem Robotaxi beginnen, das nicht weiterweiß; side von der Seite, open mit offenem CAPTCHA, free löst es nach 3 s
var taxi_test := false       ## --taxitest: Host und Gast helfen drei Robotaxis (check.sh)
var store_test := false      ## --storetest: Host und Gast kaufen ein, stellen zurück und versuchen zu klauen (check.sh)
var pool := ""               ## --pool [play|top|bots][:short|eight|nine]: am Billardtisch in der Bar beginnen; play spielt sofort gegen einen Stammgast, dahinter die Spielart
var pool_test := false       ## --pooltest: Host und Gast spielen Billard und vergleichen die Endpositionen (check.sh)
var reactor_test := false    ## --reactortest: Host und Gast fahren als Bots den Reaktor hoch, Gast geht, Notabschaltung (tools/check.sh)
var trigger_lab := false     ## --trigger-lab: die adaptiven Trigger des DualSense zum Fühlen, ohne Spielwelt (TriggerLab)
var pad := ""                ## --pad ps|xbox: Hinweise für dieses Gamepad zeigen, auch wenn keins angesteckt ist
var plain := false           ## --plain: ohne Oberflächenstruktur und Decals (Vergleich, Leistung messen)
var dummy := false           ## Test-Blob vor die Kamera stellen (Aussehen prüfen)
var flop := false            ## eigener Blob fällt nach kurzer Zeit als Ragdoll um (Kamera prüfen)
var screenshot_path := ""
var shots := 1                ## --shots <n>: so viele Bilder im Abstand einer halben Sekunde (name_1.png, name_2.png …)
var shot_at := -1.0          ## --shot-at <s>: Zeitpunkt des Screenshots (Standard 6 s, beim Ablauf-Test 14 s)
var start_hour := -1.0       ## Uhrzeit beim Start (0–24), z. B. für Screenshots bei Nacht
var load_name := ""          ## --load <name>: Spielstand laden (als Host bzw. offline)
var save_name := ""          ## --save <name>: in diesen Spielstand speichern (auch im Test)
var seat := -1             ## --seat n: im Van starten (0 Fahrer, 1 Beifahrer)
var bail := -1.0           ## --bail s: nach s Sekunden aus dem (fahrenden) Van springen
var drive := 0.0           ## --drive t: Van fährt mit Gas t (0–1) von selbst, zum Prüfen der Fahrkamera
var perf := 0.0            ## --perf s: s Sekunden Frame-Zeiten messen, Zusammenfassung ausgeben, beenden
var perf_tour := ""        ## --perf-tour all|<ort,…>|what:|who:|looks:|lamps:<ort>: Bildzeiten an festen Orten messen und aufschlüsseln (PerfTour), beenden
var perf_shots := ""       ## --perf-shots <ordner>: dabei je Ort ein Bild ablegen (Vorher-nachher-Vergleich)
var trunk := ""            ## --trunk open|closed: Heckklappe des Vans beim Start (Host/offline)
var open := ""             ## --open trunk,slide,hood|all: Klappen des Vans beim Start öffnen (Host/offline)
var damage := 0.0          ## --damage <0–1>: Van und Verkehrsautos so stark verbeult (Host/offline), mit --cars auch die Aufstellung
var explode := 0.0         ## --explode <0–1>: Van in der Explosionsansicht zeigen
var turbine := ""           ## --turbine yard|towed|pad|cable|fuel|run: Gasturbinen in dieser Lage (TurbineDemo, Host/offline)
var jump := false          ## --jump: Van am Anfang der Sprungschanze, man sitzt am Steuer (Host/offline); mit --drive springt er von selbst
var ram := &""              ## --ram <modell|art>: Van fährt mit Anlauf das nächste Stück dieser Art um (Host/offline oder Gast am Steuer)
var archery := ""           ## --archery [play|draw|zoom|bot|watch]: mit Bogen am Schießstand beginnen; „bot“ schießt eine Partie, „watch“ sieht dem Dummy zu
var archery_test := false   ## --archerytest: Host und Gast schießen eine Partie und vergleichen (check.sh)
var curling := ""           ## --curling [play|coop|bots|watch|place][:aim|:push]: an der Stuhl-Curlingbahn beginnen (CurlingCheck.show)
var curling_test := false   ## --curlingtest: Host und Gast schieben Stühle und vergleichen (check.sh)
var stack := ""             ## --stack [play|versus|bots|watch|place|tower][:<Können>]: am Pfannkuchenturm des Diners beginnen (StackCheck.show)
var stack_test := false     ## --stacktest: Host und Gast stapeln und vergleichen (check.sh)
var boat := ""               ## --boat <art>[:drive|dock|jump]: am Steuer eines Boots beginnen (dinghy, workboat, pedalo; Host/offline), siehe BoatDemo
var boat_test := false       ## --boattest: Host und Gast fahren zusammen Boot (check.sh)
var navi := false          ## --navi: mit --seat die Kamera ans Navi heranholen (wie Tab)
var train := -1.0           ## --train <0–1>: Training sofort bis zu diesem Anteil (HUD und Zeugnis prüfen, Host/offline)
var turnkey := ""           ## --turnkey full|mix|crate|unpack: gemietete Halle mit fertigen Racks (Host/offline)
var datacenter := -1.0      ## --datacenter <0–1>: Rechenzentrum so weit gebaut, 1 = fertig mit Rack-Reihen in jedem Zustand (Host/offline)
var pause := false              ## Pausenmenü sofort öffnen
var car_cam := false       ## --carcam: im Van die Außenkamera statt Cockpit
var talk := ""             ## --talk <dialog>[/<Person>][:<Tasten>]: vor diese Figur stellen und ansprechen, z. B. cats:ee1 (TalkDemo)
var favor := &""           ## --favor <id>|all: Gefallen gleich angenommen, die Sachen dafür in der Tasche (Host/offline)
var minigame := &""        ## --minigame server|gpu|<id einer Karte>: Minigame sofort öffnen (zum Ausprobieren)
var laptop := ""           ## --laptop [app]: GaragOS am nächsten Laptop sofort öffnen (ohne app: "1")
var phone := ""            ## --phone [app]: Telefon sofort zücken (ohne app: Startseite)
var weather := ""          ## --weather <id>: Wetterlage oder Tagesablauf (data/weather/) festhalten, „cycle“ zeigt alle nacheinander (Host/offline)
var wind := -1.0           ## --wind <stärke>: Wind in Laub und Gras festhalten (0 windstill, 1 normal, 2.5 Sturm), nur auf diesem Rechner
var event := ""            ## --event <id>: dieses Ereignis sofort auslösen (Host/offline, zum Prüfen)
var grid := ""             ## --grid tight|overload|dc|both: Stromnetz des Tals knapp, überlastet, mit laufendem Rechenzentrum (GridDemo, Host/offline)
var renewables := ""       ## --renewables bought|site|run|wipe: Solarfeld, Windräder und Batterien in diesem Zustand (RenewablesDemo, Host/offline)
var footprint := -1        ## --footprint <0–3>: Nachbarschaft der Garage sofort auf diese Stufe setzen (Host/offline)
var surplus := -1.0        ## --surplus <kW>: Testquelle, die den Verbrauch deckt und so viel übrig lässt (Host/offline)
var town_stage := -1       ## --town-stage <0–6>: so viel der Stadt hängt schon an euch; 4 = Feier wartet, 5 = der Schalter wird nach 6 s umgelegt, 6 = Feier vorbei (Host/offline)
var plea := ""             ## --plea <id>: diese Bitte des Bürgermeisters sofort stellen (data/power/pleas/, Host/offline)
var scroll := 0            ## --scroll px: geöffnete Laptop-App so weit nach unten rollen (Screenshots)
var hat := ""              ## --hat <id>: Wunschhut (data/hats/); am Dummy auch gesperrte Hüte zum Ansehen
var wardrobe := false      ## --wardrobe: Kleiderschrank sofort öffnen
var friends := false       ## --friends: Freundesliste zum Einladen sofort öffnen (ohne Steam mit Beispielfreunden)
var traffic := 1.0         ## --traffic <0–2> / --no-traffic: Dichte des Straßenverkehrs (1 = normal)
var cars := ""             ## --cars [typ]: alle Fahrzeugtypen (bzw. Lackierungen eines Typs) vor der Garage aufstellen
var music := &""           ## --music <stimmung>: Musik dieser Stimmung erzwingen (MusicDirector.MOODS), „off“ schaltet sie ab
var reflect := ""           ## --reflect off|simple|raytraced: Spiegelungen nur für diesen Start (raytraced braucht --rendering-driver vulkan)
var quality := ""           ## --quality fast|balanced|sharp: Bildqualität nur für diesen Start (RenderQuality)
var reflect_lab := ""       ## --reflect-lab <ordner>: Bilder und Bildzeiten aller Spiegelungen im Vergleich, dann beenden (ReflectLab)
var cable := ""            ## --cable coil|plugged|hand|box|plug: Startpaket, dazu das Stromkabel des Racks vorführen (CableDemo)
var power_station := ""      ## --power-station <zustand>[:<0–1>]: Kraftwerk in diesem Zustand zeigen, z. B. running:0.8
var reactor := ""            ## --reactor [sale|ruin|building|idle|start|sync|running|fault]: Kraftwerk gehört der Firma und hat diesen Stand, der Blob steht dort; ohne Angabe start (hochfahren)
var reactor_bot := -1.0      ## --reactor-bot s: der eigene Blob fährt mit Können s (0–1) von selbst mit hoch
var reactor_crew := 0        ## --reactor-crew n: so viele zusätzliche Bots an den Ventilen (Host)
var minigame_bot := -1.0   ## --minigame-bot s: ein Bot mit Können s (0–1) spielt es
var finds := ""             ## --finds <Stelle>[,dig[,wait]|,<Schritte>]: vor eine Fundstelle stellen (tree, lake, hill, rack, sunk, van, safe, beep, stand), siehe FindDemo
var spawn := Vector4(INF, 0, 0, 0)   ## --spawn x,y,z[,yaw]: Startpunkt zum Testen (yaw in Grad)
var window_pos := Vector2i(-1, -1)
var window_size := Vector2i(-1, -1)


func _init() -> void:
	parse(OS.get_cmdline_user_args())


func parse(a: PackedStringArray) -> void:
	var i := 0
	while i < a.size():
		var k := a[i]
		var v := a[i + 1] if i + 1 < a.size() else ""
		var takes := true   # gehört das nächste Wort zu dieser Option?
		if VALUES.has(k):
			set(VALUES[k], type_convert(v, typeof(get(VALUES[k]))))
		else:
			match k:
				"--explode":
					explode = clampf(float(v), 0.0, 1.0)
				"--footprint":
					footprint = clampi(int(v), 0, Footprint.STAGES)
				"--pos":
					window_pos = _vec(v)
				"--size":
					window_size = _vec(v)
				"--spawn":
					var p := v.split_floats(",")
					if p.size() >= 3:
						spawn = Vector4(p[0], p[1], p[2], p[3] if p.size() > 3 else 0.0)
				"--laptop":
					takes = v != "" and not v.begins_with("--")
					laptop = v if takes else "1"
				"--phone":
					takes = v != "" and not v.begins_with("--")
					phone = v if takes else "home"
				"--whiteboard":
					takes = v != "" and not v.begins_with("--")
					whiteboard = v if takes else "draw"
				"--pitch":
					takes = v != "" and not v.begins_with("--")
					pitch = v if takes else "guess"
				"--bar":
					takes = v != "" and not v.begins_with("--")
					bar = v if takes else "door"
				"--store":
					takes = v != "" and not v.begins_with("--")
					store = v if takes else "shop"
				"--pizza":
					takes = v != "" and not v.begins_with("--")
					pizza = v if takes else "counter"
				"--fishing":
					takes = v != "" and not v.begins_with("--")
					fishing = v if takes else "pier"
				"--robotaxi":
					takes = v != "" and not v.begins_with("--")
					robotaxi = v if takes else "cone"
				"--pool":
					takes = v != "" and not v.begins_with("--")
					pool = v if takes else "table"
				"--reactor":
					takes = v != "" and not v.begins_with("--")
					reactor = v if takes else "start"
				"--archery":
					takes = v != "" and not v.begins_with("--")
					archery = v if takes else "play"
				"--curling":
					takes = v != "" and not v.begins_with("--")
					curling = v if takes else "play"
				"--stack":
					takes = v != "" and not v.begins_with("--")
					stack = v if takes else "play"
				"--no-traffic":
					takes = false
					traffic = 0.0
				"--traffic":
					traffic = clampf(float(v), 0.0, 2.0)
				"--cars":
					takes = v != "" and not v.begins_with("--")
					cars = v if takes else "all"
				"--intro", "--no-intro":
					takes = false
					intro = "on" if k == "--intro" else "off"
				_:
					takes = false
					if FLAGS.has(k):
						set(FLAGS[k], true)
		i += 2 if takes else 1


func _ready() -> void:
	if is_headless():
		return
	if window_size.x > 0:
		DisplayServer.window_set_size(window_size)
	if window_pos != Vector2i(-1, -1):   # links vom Hauptbildschirm ist x negativ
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
