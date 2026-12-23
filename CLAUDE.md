# Scale with Friends

Koop-Spiel in Godot 4.8 (GDScript, Jolt Physics). Design: `docs/GDD.md`. Antworten und Kommentare auf Deutsch.

## Befehle

Godot liegt nicht im PATH:

```bash
GODOT=/Applications/Godot.app/Contents/MacOS/Godot
```

Spiel starten (Menü mit Host/Beitreten):

```bash
$GODOT --path .
```

Alle Prüfungen (Import, headless Start ohne Fehler, vorberechnete Welt nachrechnen, GUT-Tests, Netzwerk-Smoke-Test, Ablauf-Test, dazu Whiteboard, Bar, Pitch & Guess, Schlafen, Billard, Bogenplatz und Kraftwerk mit Host und Gast). `--parallel` startet dieselben Prüfungen gleichzeitig (gut eine Minute), `--quick` lässt Netzwerk und Ablauf weg:

```bash
tools/check.sh --parallel
```

Jede Prüfung mit Host und Gast braucht einen eigenen Port, gezählt ab `CHECK_PORT`: 0 Smoke, 1 Ablauf, 2 Whiteboard, 3 Bar, 4 Pitch & Guess, 5 Schlafen, 6 Billard, 7 Bogenplatz, 8 Kraftwerk.
Nur die Unit-Tests (GUT, headless):

```bash
$GODOT --headless --path . -s addons/gut/gut_cmdln.gd -gdir=res://tests/unit -ginclude_subdirs -gexit
```

Zwei lokale Instanzen für Multiplayer (Host links, Gast rechts):

```bash
tools/two.sh
```

Einzeln: `$GODOT --path . -- --host --pos 0,40` und `$GODOT --path . -- --join 127.0.0.1 --pos 960,40`.

Testbuilds (Presets „macOS“ und „Windows“ in `export_presets.cfg`, landen in `build/`):

```bash
$GODOT --headless --path . --export-release "Windows" build/windows/ScaleWithFriends.exe
```

Unter Windows besser `tools/export_windows.sh` (Git Bash): baut, sammelt in Probeläufen die übersetzten Shader ein und liefert sie mit (`addons/shader_ship/`), damit schon der erste Start schnell ist.

Das Windows-Icon `assets/icon/icon.ico` entsteht aus `assets/icon/icon.svg`: nach Änderungen am SVG `$GODOT --headless --path . -s tools/make_icon.gd` laufen lassen und die `.ico` einchecken. Das Steam-Overlay geht nur, wenn Steam das Spiel startet; I öffnet deshalb eine eigene Freundesliste.

Balancing prüfen (Bot spielt mehrere Seeds und Spielweisen, gut 30 s): Stand vor der Änderung mit `--save` ablegen, danach mit `--against vorher.json` vergleichen:

```bash
$GODOT --headless --path . -s tools/balance_check.gd -- --save vorher.json
```

Vorberechnete Welt: Straßennetze, Natur, Straßenmöbel und die Plätze der Deko liegen fertig in `world/bake/`. Nach Änderungen an Karte, Straßen, Natur oder Deko-Plänen neu erzeugen und einchecken (nach `tools/build_terrain.gd`). `tools/check.sh` rechnet nach und nennt, was veraltet ist; bis dahin rechnet die Welt aus den Quellen selbst und startet nur langsamer:

```bash
$GODOT --headless --path . -s tools/build_world.gd
```

Weitere Prüfwerkzeuge (Wetter, Paketbote, Anhänger, Turbinen) stehen mit Aufruf in `docs/ARCHITEKTUR.md`, Abschnitt „Prüfwerkzeuge“.
## Startargumente (nach `--`)

- `--host` / `--join <ip>` / `--port <n>` (Standard 24565) / `--name <text>`
- Steam: läuft der Steam-Client, startet das Spiel ihn mit der Test-App 480 (Spacewar); „Host“ im Menü öffnet dann eine Lobby nur für Freunde, I öffnet im Spiel eine eigene Freundesliste zum Einladen (das Steam-Overlay hängt sich nur ein, wenn Steam das Spiel startet), angenommene Einladungen treten automatisch bei. `--steam` mit `--host` öffnet die Lobby direkt, `--lobby <id>` tritt einer Lobby bei, `--no-steam` schaltet Steam ab (nur ENet). Headless, Smoke-, Ablauf-Test und Screenshots starten Steam nie.
- `--pos x,y` und `--size w,h` für die Fensterlage
- `--smoke`: verbinden, prüfen, dass jeder beide Blobs sieht, beenden (Exit-Code 0/1)
- `--autotest`: kompletter Ablauf ohne Eingaben (Kiste öffnen, Server tragen, einbauen, GPU einsetzen), danach Wirtschaft im Zeitraffer bis zur Seed-Runde; der Gast nimmt das Angebot per Befehl an
- `--bartest`, `--pitchtest`, `--sleeptest`: kurze Prüfungen mit Host und Gast, laufen in `tools/check.sh` mit
- `--screenshot <pfad>`: nach ein paar Sekunden ein Bild speichern und beenden; `--shot-at <s>` wählt den Zeitpunkt
- `--tools`: alle Werkzeuge ab Start im Inventar (Hotbar prüfen)
- Neues Spiel: leere Garage, nur der Laptop; Werkzeug, Rack (Flachkarton, mit dem Akkuschrauber am abgeklebten Platz aufbauen), Server und GPU kauft man im Tutorial. Vorher spielt ein Intro (Van fährt vor), das jede Taste überspringt; es läuft nur bei neuem Spiel im Fenster ohne Prüf-Optionen. `--intro` erzwingt es, `--no-intro` schaltet es ab.
- `--starter`: altes Startpaket (Rack steht, Werkzeug auf der Werkbank, Kisten im Van und beim Händler); Smoke-, Ablauf-Test und `--minigame` nutzen es immer
- `--kit`: Rack-Bausatz in den Händen und Werkzeug im Inventar, nach 2 s wird E gedrückt (Aufbau prüfen, z. B. mit `--spawn 2.0,0.1,-1.3,0`)
- `--cable coil|plugged|hand|box|plug`: Stromkabel des Garagen-Racks vorführen: aufgerollt, eingesteckt, Stecker in der Hand, um eine Kiste gezogen, zur Leiste am Tor getragen und eingesteckt. Nimmt das Startpaket (`--starter`); danach gehört der Blob wieder dem Spieler
- `--dummy`: zusätzlicher Test-Blob vor der Kamera (Aussehen prüfen)
- `--flop`: eigener Blob fällt nach 1,5 s als Ragdoll um (Third-Person-Kamera prüfen)
- `--time <stunde>`: Uhrzeit beim Start (0–24), z. B. `--time 21.5` für Abenddämmerung
- `--reflect off|simple|raytraced`: Spiegelungen nur für diesen Start (sonst gilt F10). `raytraced` braucht unter Windows `--rendering-driver vulkan` vor dem `--` und eine Karte mit Raytracing, sonst läuft `simple`
- `--spawn x,y,z[,yaw]`: Startpunkt des eigenen Blobs (yaw in Grad), z. B. `--spawn 6,0.1,16,30`
- `--open trunk,slide,hood` (oder `all`): Heckklappe, Schiebetür und Haube beim Start öffnen; `--explode <0–1>`: Van in der Explosionsansicht zeigen
- `--seat <n>`: im Van starten (0 Fahrer, 1 Beifahrer); `--carcam` mit Außenkamera; `--trunk open|closed` Heckklappe beim Start (Host/offline); `--drive <0–1>` lässt ihn mit diesem Gas von selbst die nächste Straße entlangfahren; `--bail <s>` springt nach s Sekunden heraus (ab 14 km/h als Ragdoll)
- `--ram <modell|art>`: fährt mit Anlauf das nächste Stück dieses Modells oder dieser Art (`data/breakage/`) um, z. B. `--ram mailbox` oder `--footprint 3 --ram pappe`; `--damage <0–1>`: Van und Verkehrsautos so stark verbeult (Host/offline)
- `--perf <s>`: nach 4 s Einschwingen s Sekunden die Frame-Zeiten messen, Zusammenfassung mit `PERF` (bei den längsten Frames samt neu übersetzten Shadern) ausgeben und beenden (z. B. Host mit `--seat 0 --drive 1 --perf 40`, Gast mit `--seat 1 --perf 30`)
- `--load <name>`: Spielstand aus `user://saves/<name>.json` laden (Host/offline); `--save <name>`: in diesen Spielstand speichern. Der Host speichert automatisch bei jedem neuen Spieltag und beim Schließen des Fensters, im Smoke- und Ablauf-Test nur mit `--save`. Namen mit `_` vorn (z. B. `_check` aus `tools/check.sh`) erscheinen nicht im Menü.
- `--laptop [app]`: GaragOS auf der Werkbank sofort öffnen, `--scroll <px>` rollt die App nach unten; `--phone [app]`: Telefon sofort zücken (z. B. `--phone news` oder `--phone map`)
- `--event <id>`: Ereignis sofort auslösen (Host/offline), z. B. `--event heat_wave`; ids in `data/events/`
- `--weather <id>`: Wetterlage oder Tagesablauf festhalten (Host/offline; ids in `data/weather/` und `data/weather/days/`), z. B. `--weather storm`; `--weather cycle` zeigt alle Lagen nacheinander
- `--wind <stärke>`: Wind in Laub und Gras festhalten (0 windstill, 0.7 Nebel, 1 normal, 2.5 Sturm), nur auf diesem Rechner; Regen und Windgeräusch folgen mit
- `--train <0–1>`: das erste Modell trainiert schon und steht bei diesem Anteil; bei 1 erscheint das Zeugnis (Host/offline)
- `--turnkey full|mix|crate|unpack`: gemietete Halle mit fertigen KI-Racks (alle laufen, jeder Zustand einmal, nur Kisten, eine Kiste geht nach 6 s auf), z. B. mit `--spawn -345,0.2,6.6,0` (Host/offline)
- `--datacenter <0–1>`: Rechenzentrum neben dem Umspannwerk so weit gebaut, 1 = fertig mit Rack-Reihen in jedem Zustand (Host/offline), z. B. mit `--spawn -430,12.2,-478,15`
- `--turbine yard|towed|pad|cable|fuel|run`: Gasturbinen am Rechenzentrum in dieser Lage (Host/offline)
- `--renewables bought|site|run|wipe`: Solarfeld, Windräder und Batterien gerade gekauft und voller Sand, als Baustelle mit klemmender Bremse, in Betrieb oder mit putzendem Bot (Host/offline), z. B. `--renewables run --spawn 575,32.2,-508,-90 --time 12`; mit `--grid dc` verbraucht auch jemand den Strom
- `--power-station <zustand>[:<0–1>]`: Aussehen des Kraftwerks festhalten (`ruin`, `building`, `idle`, `starting`, `running`, `fault`), z. B. `--power-station building:0.6 --spawn -378,12.2,-580,90`
- `--reactor [sale|ruin|building|idle|start|sync|valve|running|fault]`: Kraftwerk gehört der Firma und hat diesen Stand (Host/offline), der Blob steht am Aushang, am Pult oder am Ventil, Gäste an den Ventilen; ohne Angabe beginnt das Hochfahren sofort. `--reactor-bot <0–1>` lässt den eigenen Blob mitspielen, `--reactor-crew <n>` stellt Bots an die Ventile. `--reactortest` ist die kurze Prüfung mit Host und Gast
- `--grid tight|overload|dc|both`: Stromnetz des Tals knapp, überlastet, mit laufendem Rechenzentrum oder beides (Host/offline), gut mit `--time 21.5` und `--laptop power`
- `--surplus <kW>`: so viel eigener Strom bleibt ab Start übrig (Host/offline); `--town-stage <0–6>`: Anteil der Stadt, der an euch hängt (4 Bühne mit dem großen Schalter, 5 er wird nach 6 s umgelegt, 6 Feier vorbei); `--plea <id>`: Bitte des Bürgermeisters sofort (ids in `data/power/pleas/`). Feier ansehen: `--surplus 3000 --town-stage 4 --spawn 14,21.2,207,180`
- `--navi`: mit `--seat` die Kamera ans Navi heranholen (wie Tab); `--pause`: Pausenmenü sofort öffnen
- `--footprint <0–3>`: Nachbarschaft der Garage sofort auf diese Stufe setzen (Host/offline): Zettel an der Tür, Schilder im Garten, Protest am Bordstein
- `--talk <dialog>[/<Person>][:<Tasten>]`: vor diese Figur stellen, ansprechen und Tasten drücken (`e` weiter, Ziffer = Antwort), z. B. `--time 16.5 --talk cats:eee1`; `--favor <id>|all`: Gefallen schon angenommen (Host/offline). ids in `data/dialogs/` und `data/favors/`
- `--finds tree|lake|hill|rack|stand[,dig]`: vor einer Fundstelle bzw. am Schaufelständer starten, `dig` gräbt oder schraubt von selbst
- `--minigame server|gpu|<Karten-id>`: Minigame sofort als Probelauf öffnen, z. B. `--minigame gpu_hodler`; `--minigame-bot <0–1>` lässt einen Bot mit diesem Können spielen
- `--hat <id>`: Wunschhut (ids in `data/hats/`; gesperrte Hüte setzt der Host nicht), mit `--dummy` trägt ihn auch der Test-Blob; `--wardrobe`: Kleiderschrank am Spiegel sofort öffnen; `--hat intern` setzt den Praktikanten-Hut auf (Host/offline)
- `--friends`: Freundesliste zum Einladen sofort öffnen (ohne Steam, also auch mit `--screenshot`, mit Beispielfreunden)
- `--gas`: Lachgasflasche in der Hand, nach 2,5 s wird eingeatmet (mit `--dummy` macht der Test-Blob mit)
- `--sleep sofa|cot|bed[,still]`: legt sich beim Start hin (mit `--dummy` auch der Test-Blob), z. B. `--time 21 --sleep cot`; `still` lässt die Nacht nicht beginnen, `--carcam` zeigt es von außen
- `--drunk <0–3>`: Bier in der Hand und diese Rauschstufe, nach 2 s ein Schluck (mit `--dummy` macht der Test-Blob mit)
- `--bar [beer|darts|aim|pool]`: in der Bar „The Stand-up“ beginnen; `beer` bestellt, bei `darts` wirft ein Bot, bei `aim` zielt er nur, `pool` steht am Platz des Billardtischs
- `--pool [play|top|bots]`: am Billardtisch in der Bar beginnen; `play` spielt sofort gegen einen Stammgast, `top` dasselbe von oben, `bots` lässt zwei Stammgäste gegeneinander spielen. `--pooltest` ist die kurze Prüfung mit Host und Gast
- `--pitch [guess|draw|hall]`: Pitch & Guess mit einem Bot am Whiteboard der Garage; bei `guess` malt er zuerst, bei `draw` man selbst, `hall` spielt in der Halle
- `--jump`: Van steht am Anlauf der Sprungrampe „Park & Fly“, eigener Blob am Steuer (Host/offline); mit `--drive 1` fährt er selbst an, springt und bremst hinter der Landung
- `--archery [play|draw|zoom|bot|watch]`: mit Bogen am Schießstand „Moving Targets“ beginnen; `draw` und `zoom` halten den Bogen gespannt, `bot` schießt eine ganze Partie (Ausgabe `ARCHERY`), `watch` sieht mit `--dummy` dem Test-Blob zu. `--archerytest` ist die kurze Prüfung mit Host und Gast

## Steuerung

Zu Fuß: WASD, Leertaste springen, Shift rennen, E benutzen/einsteigen (am Rack mit freien Händen: Server ausbauen), F fallen lassen, G umplumpsen, E am Spiegel Farbe und Hut wählen, LMB Werkzeug (mit der Lachgasflasche: einatmen, mit einem Glas: trinken), am Spielautomaten E drehen und X Einsatz wechseln, am Tresen (Casino und Bar) E bestellen und X nächstes Getränk, 1–6 Hotbar, I Steam-Freunde einladen.
E hinter dem Van öffnet und schließt die Heckklappe (egal, wohin genau man auf das Heck schaut, auch mit einer Kiste in den Händen; nur eine Kiste direkt im Blick geht mit freien Händen vor), E an der rechten Seite die Schiebetür, E vorn die Motorhaube; geschlossen halten sie die Ladung drin. X vor der Haube zieht den Van zur Explosionsansicht auseinander und wieder zusammen (nur auf dem eigenen Bildschirm). E mit dem Rack-Bausatz am abgeklebten Platz baut das Rack auf (Akkuschrauber im Inventar nötig).
Gespräche: E vor einer Figur beginnt eins und blättert weiter, 1–6 antwortet, wer weggeht, beendet es. Am Tresen zählt der Blick: auf den Tresen bestellt, auf den Barkeeper spricht ihn an. In Nr. 42 bedient E Türen und Lichtschalter und klopft an Doris' Tür.
Schlafen: ab 20 Uhr E am Sofa, an den Feldbetten links neben dem Tor oder an den Betten in Nr. 42. Im Bett: Maus umsehen, V Außenkamera, E aufstehen.
Funde: E am Schaufelständer neben der Einfahrt nimmt eine Schaufel, damit LMB halten am roten Kreuz, danach E an der Kiste. Am alten Rack in der Wüste dasselbe mit dem Akkuschrauber.
Dart in der Bar: E an der Scheibe mitmachen, starten und Revanche, X aussteigen; LMB halten holt aus, loslassen wirft, RMB hält den Atem an (etwa 2 s).
Billard: E am Tisch mitspielen, noch einmal E anstoßen (allein gegen einen Stammgast), X aussteigen. Beim Stoß: Maus dreht den Queue, LMB halten lädt, loslassen stößt, RMB schaut von oben, Shift zielt feiner, E bricht ab oder tritt zurück. Wer nicht dran ist, trinkt mit LMB.
Pitch & Guess: X am Whiteboard mitmachen, starten und Revanche, zweimal X steigt aus; raten mit 1–6 oder Mausrad und LMB.
Bogenplatz: E am Bogenständer nimmt einen Bogen und macht mit, noch einmal E startet die Partie oder die Revanche, F gibt ihn zurück. LMB halten spannt, loslassen schießt (zu langes Halten zittert), RMB zoomt. Die Marken unter dem Visier gelten für 12, 20, 30 und 60 m, den Wind zeigt die Fahne.
Stromkabel: E auf den Stecker neben dem Rack nimmt ihn (freie Hände nötig), E an einer Steckdosenleiste steckt ihn ein, E auf den eingesteckten Stecker zieht ihn heraus, F lässt ihn fallen.
Im Van (Sitz 0 fährt): W/S Gas, Bremse und Rückwärts, A/D lenken, Leertaste Handbremse, H hupen, V Außenkamera, E aussteigen.
Im Van holt Tab die Navi-Karte groß heran, R tippen richtet ihn auf, R halten stellt ihn zurück auf die Straße (auch zu Fuß neben dem Van). Esc öffnet das Pausenmenü.
E am Werkzeugwagen (neben dem Garagentor und an der Tankstelle) repariert den Van, wenn er in der Nähe steht.
Gasturbinen: E an der Deichsel kuppelt an und ab (Van mit der Kugel davor). E nimmt Stecker oder Zapfpistole und steckt sie am gelben Kasten bzw. am Tankstutzen an, F lässt los, E an der Schalttafel startet und stoppt.
Solarfeld und Windpark: E am Unterstand nimmt den Fensterwischer, damit LMB halten und an den Paneelen entlanglaufen. E halten am Schrank vor einem gepachteten Windrad löst die Rotorbremse.
Am fertigen KI-Rack in Halle und Rechenzentrum: E auspacken, einschalten bzw. tote Einschübe tauschen, X halten gibt es in Zahlung.
Kraftwerk: E am Aushang neben dem Tor kauft und restauriert, E am Pult fährt den Reaktor an. Am Pult W/S Leistung, A/D Dampf ablassen, 1–4 Ventil ansagen, Leertaste oder LMB Schalter umlegen (wenn der Zeiger oben steht), F roter Knopf, E aufstehen. Am Ventil A/D drehen, Leertaste oder LMB schlägt ein klemmendes Rad los, E lässt los.
Am vollen Server tauscht E mit einer GPU in der Hand die ausgefallene oder schwächste Karte aus.
Stromfeier: E am großen Schalter vor dem Rathaus legt ihn um. Bitten des Bürgermeisters beantwortet man in der App „Power“ oder am Telefon.
Minigames (E am Rack mit Server in den Händen bzw. GPU in der Hand): Maus ausrichten, LMB halten schieben/absenken, LMB im grünen Bereich schrauben/einrasten, Q/R Stecker drehen, Esc abbrechen.

## Architektur

- Spiellogik ohne Nodes (testbar ohne 3D): `items/inventory.gd`, `building/rack/rack_model.gd`, `actors/blob/carry_model.gd`, `minigames/*_logic.gd`, `minigames/quality_score.gd`.
- Daten als Resources: Werkzeuge in `data/tools/*.tres`, Hardware in `data/hardware/*.tres`, Shop-Angebote je Warengruppe in `data/catalog/*.tres` (`unlock` = Meilenstein oder Forschung, `site` = gemieteter Standort; Preis und Bestand rechnet `core/sim/shop_catalog.gd`).
- Welt: `world/world.gd` baut auf und hält die Verweise, `rack_work.gd` Ein- und Ausbau an den Racks, `deliveries.gd` Pakete, `world_sync.gd` RPCs, `world_saver.gd` Spielstand. Startargumente stehen als Tabellen in `core/args.gd`; was sie in der Welt auslösen, in `world/start_options.gd`.
- Oberfläche: Bausteine in `ui/kit/` (`UiKit`), Laptop in `ui/garagos/` mit einer Datei je App, Telefon in `ui/phone/`, Fenster über dem Spiel erben von `ui/card_overlay.gd`. Texte und Zahlen der Apps rechnet `core/apps/app_views.gd`, Ziele `core/goal_steps.gd`, Meldungen `event_news.gd` und `rival_news.gd`. Rollbereiche entstehen immer über `UiKit.scroll()` (Mausrad, Trackpad-Gesten, waagerecht).
- Scharfe Oberfläche: Wer vor dem Laptop sitzt, sieht GaragOS in echter Bildschirmauflösung, ein Bildpunkt je Pixel (`world/screen_fit.gd`); das Layout bleibt in `GaragOS.SIZE`. UI-Icons (`assets/ui/icons/*.svg`) mit dem Importer „SVG“ (`DPITexture`) importieren, nicht als `Texture2D`, und mit `UiKit.icon_tex(name, größe)` in der Zeichengröße holen; `test_sharp_ui.gd` prüft das.
- Steam (`core/steam_lobby.gd`, Hilfen ohne Steam in `core/steam_connect.gd`): GodotSteam 4.24 als GDExtension in `addons/godotsteam/` (nur macOS, Windows 64, Linux 64; Updater weggelassen). Liefert nur den `SteamMultiplayerPeer`, alles darüber bleibt wie bei ENet.
- Netzwerk (`core/net.gd`, `world/world.gd`): Host-autoritativ nach GDD-Tabelle. Eigene Bewegung = Client, getragene Objekte = Träger, lose Objekte = Host, Van und seine Ladung = Fahrer, Minigames = Ausführender schickt Ergebnis, Host prüft und baut ein. Über ENet wartet der Host bis zu 180 s auf einen ladenden Gast (`LOADING_MS`), über Steam nicht.
- Gelände (`docs/WELT.md`): Terrain3D, Karte in `world/terrain/valley_layout.gd`, Straßennetz in `world/terrain/road_network.gd` (Meshes und Schilder: `world/road_builder.gd`), Orte und Kulissen-Parzellen in `world/terrain/town_plan.gd` (gebaut von `world/scenery.gd`), Natur in `world/terrain/nature_plan.gd` (gezeichnet von `world/nature.gd`), Wasser in `world/water.gd`, benannte Orte in `world/terrain/places.gd`, Wegweiser-Ziele in `world/terrain/signposts.gd`, Kartenbild der Karten-App aus `world/terrain/map_painter.gd`. Nach Änderungen an der Karte `$GODOT --headless --path . -s tools/build_terrain.gd` laufen lassen und `world/terrain/data/` sowie `assets/map/valley_map.png` mit einchecken (nur das Kartenbild: `tools/build_map.gd`, z. B. nach Änderungen an Parzellen oder Natur).
- Licht und Farben: Tageslauf, Belichtung und Kontaktschatten in `world/day_night.gd` (überschreibt Sky3D von außen), Grundlicht der Innenräume über `RoomLight.add()`. Alle 3D-Farben laufen durch `Palette.mat()` → `Palette.natural()`, Laub und Gras durch `Palette.leaf()`; wer Farben an Shadern oder MultiMesh-Instanzen selbst setzt, muss sie dort auch umrechnen. Die UI nimmt die Palette unverändert.
- Wetter: `core/sim/weather.gd` leitet alles aus Startwert und Spieluhr ab (Lagen `data/weather/*.tres`, Tagesabläufe `data/weather/days/*.tres`), `world/weather/weather_view.gd` verteilt es an Himmel, Regen, Ton, Van-Scheibe und Haftung. Neue Dächer brauchen nur eine Kollision auf Ebene 1, dann misst `ShelterMap` sie mit Strahlen von oben. Neue Bodenshader rufen `soak()` aus `world/weather/wet.gdshaderinc` und setzen mit dessen letztem Wert `RADIANCE = water_image(…)` (Vorlage: `paved.gdshader`), sonst spiegeln ihre Pfützen nur den Himmel. In Shadern kein `%` mit negativen Ganzzahlen, unter D3D12 regnete es dadurch in die Halle.
- Spiegelungen (`world/reflect/`): `reflections.gd` sucht die nächsten Flächen (`mirror_surface.gd`) und lässt ihr Bild malen, von einer zweiten Kamera (`planar_view.gd`, Standard) oder mit Raytracing (`ray_view.gd`, nur Vulkan). Ein neuer Spiegel braucht einen `MirrorSurface` vor seinem Glas und ein Material mit `view_tex` und `view_strength`. Ein neuer eigener Shader braucht einen Zweig in `ray_materials.gd`, sonst ist seine Fläche im Raytracing-Spiegel grau. Wer eine Kamera mit eigener `cull_mask` baut, lässt Ebene 4 weg und Ebene 5 an. Pfützen und nasse Straßen: `puddle_mirror.gd` mit `puddle_plane.gd` (Lage der Ebene, ohne Nodes) und `puddle_view.gd` (zweite Kamera, nur bei Nässe). Was in Pfützen fehlen darf, kommt auf `PuddlePlane.LAYER_SKIP`; eine neue Kamera mit eigener `cull_mask` lässt auch Ebene 6 weg.
- Gegenstände, Rack und Strom: `tools/blender/build_items.py`, `build_rack.py`, `build_power.py` (Bausteine in `tech_parts.py`), geladen über `items/model_shelf.gd`. Ein neuer Gegenstand braucht in `items.glb` ein Modell, das wie seine id heißt; sonst erscheint ein Quader und `test_tech_models.gd` schlägt fehl.
- Grafikkarten und ihre Kartons: `tools/blender/build_gpus.py` → `gpus.glb`, Werte in `data/hardware/gpu_*.tres`, Angebote in `data/catalog/gpus.tres`. Eine neue Karte passt in 0,27 × 0,04 × 0,12 m und braucht einen Karton (`CrateData.contents`). `test_gpu_lineup.gd` prüft, dass keine Karte eine andere in allem schlägt. Das Minigame zeigt das Modell über `minigames/card_portrait.gd`.
- Kabel (`world/cable/`): `cable_rope.gd` rechnet das Seil als Punkte mit fester Gesamtlänge (ohne Nodes), `cable_contacts.gd` fragt den Physikraum ab (auch die Strecken zwischen den Punkten), `cable.gd` ist das fertige Kabel für beliebige Geräte (`lay`, `hold`, `pin`, `let_loose`), zeichnet, gibt Kräfte an Gegenstände weiter und schläft, wenn es ruht. `cable_rules.gd` hält Länge, Abreißen, Stolpern und die Wege. Stromkabel der Racks: `rack_cord.gd` (ein Kabel mit Stecker), `cord_state.gd` (lose, gehalten, eingesteckt), `rack_cords.gd` (Bedienung, Netzwerk, Spielstand). Wer den Stecker hält, rechnet das Kabel, sonst der Host; ob und wo es steckt, entscheidet der Host. `Rack.circuit = -1` heißt nicht eingesteckt. Die Ventilatoren zeichnen ihr Kabel weiter nur (`world/cable_shape.gd`).
- Gebäude: Garage, Halle, Händler, Türen und Einrichtung aus `build_garage.py`, `build_hall.py`, `build_shop.py`, `build_door.py`, `build_interior.py` (Wände und Dächer in `swf_house.py`), Kulissenhäuser weiter aus `build_kit.py`.
- Wohnhaus Nr. 42: Das Erdgeschoss ist die begehbare WG, oben wohnt Doris. Grundriss, Betten, Lampen und Möbel in `world/house_plan.gd` (ohne Nodes), Aufbau `world/house42.gd`, Türen und Licht im Netz `house_sync.gd`. Modell `house42.glb` aus `tools/blender/build_house42.py`; dieselben Maße stehen in `house_plan.gd`, `test_house42.gd` vergleicht sie. Hülle, Dach und obere Fenster gehören zu `garage.glb`.
- Schlafen (`world/sleep/`): Regeln ohne Nodes in `sleep_roster.gd`, `sleep_lapse.gd` und `sleep_report.gd`, Netz `sleep_sync.gd` (der Host entscheidet; `Game.skip()` rechnet jeden Takt der Nacht wirklich mit), der liegende Blob in `actors/blob/blob_sleep.gd`. Neue Betten melden sich beim Aufbau der Welt mit `SleepSpots.register(platz, SleepSpots.BED)` an (Mitte der Matratzenoberseite, −Z zum Kopfkissen).
- Natur und Straßenmöbel: `build_nature.py` → `nature.glb`, `build_street.py` → `street.glb`. Plätze planen `world/terrain/street_plan.gd` und `meadow_plan.gd`, gezeichnet wird gebündelt über `world/instances.gd` (Laub und Gras mit `Instances.foliage()`).
- Wind in Pflanzen: `world/plant_wind.gd` (ohne Nodes) sagt je Pflanzenart in `RULES`, wie weit sie ausschlägt und bis zu welcher Höhe sie steht (Topfrand, Pfahl). Was dort fehlt, bewegt sich nicht: Eine neue Pflanze braucht eine Zeile. Böen und Zittern rechnet `world/wind.gdshaderinc`, dort steht auch die einzige Deklaration von `weather_wind`. `test_plant_wind.gd` prüft Töpfe, Pfähle, Nähte und Tippfehler.
- Deko: `world/decor/`, je Thema eine Klasse auf Basis von `DecorSet`; Plätze draußen vergibt `DecorSpots` aus den Kartendaten, nie feste Weltkoordinaten.
- Rückseiten, Mauern, Parkplätze und Höfe: je ein Plan ohne Nodes (`backs_plan.gd`, `walls_plan.gd`, `parking_plan.gd`, `yard_plan.gd`) und eine Klasse, die ihn zeichnet, dazu `substation_decor.gd` fürs Umspannwerk. Was im Weg steht, braucht einen Kasten in `SOLIDS` des Plans. Strahler über Schildern: `world/sign_lamps.gd`.
- Gärten im Wohngebiet: `world/decor/garden_plan.gd` stellt je Haus aus dessen Seed einen Bewohnertyp und die Gartenstücke zusammen (ohne Nodes, Plätze relativ zur Parzelle), `homes_decor.gd` verschmilzt sie je Garten zu wenigen Netzen und bewegt Mähroboter, Lichter und umkippende Figuren (`tip_toy.gd`, nur lokal). Modelle aus `tools/blender/build_homes_decor.py`. Ein neues Stück braucht seine Grundfläche in `GardenPlan.SIZE` und, wenn man nicht hindurchlaufen soll, einen Kasten in `HomesDecor.SOLIDS`.
- Grafik aus Primitiven (`core/shapes.gd`, `core/palette.gd`), Stil „Soft Toy Tech“. Ausnahme: Bausatz für Gebäude und Natur `assets/models/kit.glb` aus `tools/blender/build_kit.py` (in Blender ausführen, dann die `.glb` einchecken; Materialnamen → Farben in `world/kit.gd`).
- Modelle aus Blender: `tools/blender/build_*.py` mit der gemeinsamen Bibliothek `tools/blender/swf_lib.py` (Godot-Koordinaten, ein Objekt je Bauteil mit Ursprung am Gelenk) → `assets/models/*.glb`. Ohne offenes Blender: `blender -b --factory-startup -P tools/blender/build_van.py -- --preview <ordner>`. `core/model_lib.gd` lädt sie und ordnet Materialien `swf_<name>` der Palette zu; neue Namen in beiden Dateien eintragen.
- Van (`vehicles/van/`): `van.gd` Fahrphysik und Klappen, `van_body.gd` Kollision und Schilder, `van_model.gd` die 57 Bauteile in sieben Ebenen (Fahrwerk, Federung, Räder, Boden, Innenraum, Karosserie, Anbauteile), `suspension_model.gd` Lenker, Federn und Dämpfer nach Radstellung, `exploded_view.gd` Ablauf der Explosionsansicht, `van_lights.gd` Scheinwerfer, Rück- und Bremslichter (gehen mit Fahrer bei Dunkelheit und im Tunnel von selbst an). In Blender steuert der Regler „explosion“ am Empty „Van“ dieselbe Ansicht.
- Schäden (`vehicles/damage/`): nur Optik, das Fahren ändert sich nicht. `car_damage.gd` Trefferliste ohne Nodes, `loose_parts.gd` Stoßstangen, Spiegel und Kennzeichen, `van_damage.gd` erkennt und zeigt Treffer, `world/damage_sync.gd` verteilt sie und rechnet die Reparatur (`world/repair_point.gd`). Andere Systeme melden Treffer mit `van.damage.hit(ort, richtung, stärke)`.
- Umfahren (`world/breakage/`): Welches Modell bricht, sich biegt oder hält, steht in `data/breakage/*.tres`. Ein neues Modell für draußen gehört dort in genau eine Datei, sonst schlagen `test_break_table.gd` und `test_break_world.gd` fehl. Wer draußen Netze verschmilzt, nimmt `BreakMark.append()` und `BreakMark.seal()` statt `append_from()` allein. `break_sync.gd` (`world.wreck`) stellt den Treffer fest, wo der Van gerechnet wird, der Host führt das Buch. Ein eigener Knoten draußen (z. B. ein Protestschild) meldet sich beim Aufbau mit `BreakMark.prop(knoten, datei, modell, fuß)` an und verschwindet als Ganzes samt Schrift. Steht er gerade nicht da, setzt sein Besitzer `piece.absent`; `world.wreck.renew(stücke)` stellt ihn auf dem Host wieder auf.
- Nachbarn vor der Garage: `world/neighbors.gd` Zettel, Schilder und Gruppe je Stufe, `world/protester.gd` ein Anwohner mit Schild, `world/van_dodge.gd` (ohne Nodes) Wegspringen vor dem Van. Umgefahrene Schilder kommen mit der nächsten Stufe neu, sonst nach einem Spieltag.
- Motorklang: `gearbox.gd` Motor und Automatik, `engine_mix.gd` und `engine_sound.gd` mischen die Aufnahmen aus `assets/audio/engine/` (erzeugt von `tools/build_engine_sound.py`, in Blender ausführen und samt `.import` einchecken).
- Blobs (`actors/blob/`): `blob_model.gd` Teile, Farben und Hut, `blob_mood.gd` Mimik (Stimmung, Lider, Brauen, Blinzeln), `blob_visual.gd` Bewegung, `blob_skin.gdshader` Haut mit Bauchfleck und Wangen. Modell und Hüte aus `tools/blender/build_blob.py`; Maße des Körpers stehen dort und im Shader.
- Lachgas: `items/boost_data.gd` Flasche mit Zügen, `actors/blob/gas_boost.gd` Ablauf und Wirkung (doppeltes Tempo, dreifache Kraft), `gas_gear.gd` Maske, Flasche und Schlauch, `ui/gas_overlay.gd` mit Shader für den Bildschirm. Wirkung rechnet jeder Rechner für seinen Blob, Mitspieler bekommen nur die Phase. Modelle: `boost.glb` aus `tools/blender/build_boost.py` (`lachgas` als Gegenstand, `lachgas_flasche`, `lachgas_maske`, `lachgas_maske_hand` beim Einatmen; „hose“ und „hose_dir“ in den Extras sind der Schlauchanschluss).
- Gespräche und Gefallen: Texte in `data/dialogs/*.tres` und `data/favors/*.tres`, Ablauf ohne Nodes in `core/talk/`, Netz, Dank und Spielstand in `world/talk/talk_sync.gd` (`world.talk`, der Host führt), Untertitel `ui/subtitles.gd`. Neue Figur: `TalkSpot.new(dialog, schlüssel)` als Kind anhängen und eine Datei in `data/dialogs/` anlegen. Bedingte Sätze (`need`) meldet man in `world.talk.conditions` an.
- Funde (`world/finds/`): `find_plan.gd` sucht je Stelle bis zu fünf Plätze aus den Kartendaten und wählt mit dem Seed des Spielstands, `find_log.gd` hält den Stand, `find_sync.gd` (`world.finds`) das Netz. Obergrenze in `MAX_CE` und `MAX_VALUE`; `test_finds_balance.gd` prüft mit einem Bot, dass die Funde den Einkauf nicht ersetzen.
- Casino: `core/sim/slot_logic.gd` Walzen und Auszahlung (Erwartungswert genau 0,99, bei Änderungen an Walzen oder Tabelle prüft das `test_slot_logic.gd`), `core/sim/slot_floor.gd` Einsatz und Gewinn auf dem Host (nur Bargeld, kein Kredit), `world/slot_machine.gd` Bedienung, `world/casino_play.gd` Verbindung zur Simulation.
- Tresen und Rausch: `core/sim/bar_tab.gd` Karte und Rechnung (Getränke in `data/items/*.tres`, `items/drink_data.gd`), `world/fun/bar_counter.gd` Bedienung, `world/fun/fun_sync.gd` Bestellung beim Host. `actors/blob/tipsy.gd` rechnet Pegel, Stufen, Torkeln und Lenkfehler (ohne Nodes, jeder für seinen Blob; Mitspieler bekommen nur Stufe und Schluck), `ui/tipsy_overlay.gd` das Bild unter dem HUD. Modelle: `drinks.glb` aus `tools/blender/build_drinks.py`.
- Bar „The Stand-up“ (`world/bar.gd`) und Dart: Plätze als Konstanten (`Bar.POOL`, `Bar.BOARD`, `Bar.DARTS`, `Bar.SLATE`), Einrichtung hängt an `bar.inside()`, Modell aus `tools/blender/build_bar.py`. Dart-Regeln ohne Nodes in `minigames/darts/`, Netz `world/fun/darts_sync.gd`: Der Werfer schickt den Zielpunkt samt Schwanken, der Host prüft und zählt.
- Praktikanten-Hut: Wer beim Dart oder Billard verliert (oder mitten in der Partie geht), trägt ihn fünf Minuten, eine gewonnene Partie erlöst. `minigames/loser_watch.gd` und `intern_roster.gd` ohne Nodes, Netz `world/fun/intern_sync.gd` (`world.intern`). Was ein Blob aufhat, sagt `world.intern.hat_of(id)`, was er sich ausgesucht hat, `Net.player_hat(id)`. Hüte in `data/hats/given/` sind nicht wählbar. Modell `intern_hat.glb` aus `tools/blender/build_intern_hat.py`.
- Kneipenmusik: zwei Stücke aus `tools/build_pub_music.py` (Blender-Python, `-- --check` misst), Stimmung `bar` in `MusicDirector`. `enabled = false` in `data/music/pub_*.tres` nimmt ein Stück heraus, ohne beide gilt wieder die Stimmung des Casinos.
- Billard: Rechnung und Regeln ohne Nodes in `minigames/pool/` (Kugeln mit festem Zeitschritt in `pool_table.gd`), Tisch, Bedienung und Stammgäste in `world/fun/pool_*.gd`, Netz `pool_sync.gd` (`world.pool`). Übertragen werden Winkel und Stärke, jeder rechnet den Stoß selbst, der Host schickt am Ende die gültigen Positionen. Den Tisch stellt `world.pool.place()` auf `Bar.POOL`.
- Park & Fly Open (Van-Weitsprung): Regeln ohne Nodes in `minigames/jump/`: `jump_meter.gd` Phasen, Weite, Überschläge und verlorene Mitfahrer, `jump_board.gd` Rekorde und Prüfung der Meldung, `jump_arrows.gd` Schub der Pfeile, `flap_text.gd` Fallblatt-Zeile. `world/fun/jump_course.gd` baut Tafel, Pfeile, Lichtschranke und Schilder auf; jeder Rechner misst für die Anzeige, gemeldet wird vom Rechner, der den Van fährt, gewertet auf dem Host (`fun_sync.gd`). Weite im HUD: `ui/jump_readout.gd`. Die Schneise `TownPlan.JUMP` muss frei bleiben, `street_plan.gd` und `landmarks.gd` prüfen das. Modelle: `jump.glb` aus `tools/blender/build_jump.py`.
- Pitch & Guess: Regeln in `minigames/pitch/pitch_round.gd`, Begriffe in `data/pitch/words.tres`, `world/fun/pitch_table.gd` führt die Partie auf dem Host. Jeder bekommt nur `PitchRound.view(peer)`: Der Begriff steht vor der Auflösung nur beim Zeichner. Was alle sehen sollen, gehört in `view()`, nie direkt in einen RPC. Das alte Bild kommt danach zurück und steht immer im Spielstand.
- Bogenplatz „Moving Targets“ (`TownPlan.ARCHERY`): Regeln ohne Nodes in `minigames/archery/`, Ort, Netz und Bogen in `world/archery/`, Modell aus `tools/blender/build_archery.py`, Griffe `data/grips/Bow.tres` und `Arrow.tres`. Alles am Platz steht in seinen Koordinaten (Schütze im Ursprung, geschossen wird nach −Z). Den Grundwind liefert `RangeWind.source` aus dem Wetter (`ArcherySync`), je Runde etwas gedreht und kräftiger.
- Führung am Anfang: `core/goal_steps.gd` die Schritte, `core/goal_guide.gd` und `world/goal_tracker.gd` Ziel und Wegmarke in der Welt, `core/apps/laptop_guide.gd` welcher Knopf im Laptop dran ist, `ui/garagos/spotlight.gd` der Rahmen darum, `core/starter_keys.gd` die Tastenhinweise. Ein offenes Überbrückungsangebot schiebt den Schritt `bridge` davor.
- Krypto: `core/sim/coin_market.gd` Kurs, `ComputePool` teilt CE auf Inferenz, Training, Forschung und Mining auf, `core/apps/mining_view.gd` rechnet Mining gegen Inferenz.
- Training und Benchmarks: `core/sim/training_run.gd` würfelt das Trainingsglück, `core/sim/bench_suite.gd` rechnet aus Güte, Forschung und Team die Werte je Benchmark (`data/benchmarks/*.tres`) und die der Konkurrenz (`data/rivals/*.tres`); Platz 1 bringt Kundschaft und höhere Preise. Anzeige: `core/apps/bench_view.gd`, `ui/training_bar.gd` (HUD), `ui/bench_card.gd` (Zeugnis).
- Fertige KI-Racks (`&"turnkey"`): Regeln in `core/sim/turnkey_floor.gd` (Kiste → offen → an; Stellplätze je Standort in `BAYS`: acht in der Halle, 24 im Rechenzentrum), Texte in `core/apps/turnkey_view.gd`, Plätze in `world/turnkey_row.gd`, Anzeige und Bedienung in `world/turnkey_rack.gd`. Werte in `data/hardware/airack_*.tres`, Angebote in `data/catalog/turnkey.tres`, Modelle aus `tools/blender/build_ai_racks.py` → `ai_racks.glb`. Sie hängen nicht an Steckdosen, sondern an eigenen Abgängen der Stromschiene (`feeds` und `feed_kw` in `data/sites/hall.tres`).
- Rechenzentrum: `world/datacenter_plan.gd` hält alle Maße ohne Nodes (Baustufen, Teile, Kollision, Stellplätze) und darf keine Autoloads nach sich ziehen, weil `tools/build_map.gd` ihn lädt. `world/datacenter.gd` zeigt den Stand allein aus `sites.build_progress()`, übertragen wird nichts. Modell `datacenter.glb` aus `tools/blender/build_datacenter.py`. Neue feste Teile in der Halle auch ins Schattennetz eintragen (`DatacenterPlan.shell()`).
- Stromnetz des Tals: `core/sim/valley_grid.gd` rechnet Stadt, Engpass, Überlast und Preis (Werte in `data/grid/valley.tres`), `core/sim/valley_link.gd` verbindet es mit der Firma. Eigene Quellen melden sich bei `GameSim.sources` an, eingespeister Strom steht in `sim.valley.feed_in_kw`. App „Power“: `ui/garagos/apps/power_app.gd`, neue Karten in ihrer Liste `CARDS`. `world/power/valley_lights.gd` dimmt alle Lichter; Shader malen ihre Leuchtkraft mal `grid_at(xz)` aus `world/power/grid.gdshaderinc`.
- Stromverkauf: `core/sim/power_market.gd` Preis, Leitung, Liefervertrag, Vertrauen und Bitten des Bürgermeisters (ohne GameSim testbar), `core/sim/power_sales.gd` Verbindung zu Kasse, Netz und Beliebtheit. Zahlen in `data/power/market.tres`, eine Bitte je Datei in `data/power/pleas/`. In der Welt baut `world/town_power/town_power.gd` aus `Game.sim.power_market`, was zur Stufe gehört.
- Gasturbinen: Regeln in `core/sim/turbine_fleet.gd`, Zustand je Stück in `core/sim/sources/turbine.gd` (speichert und spiegelt sich dadurch von selbst), Welt in `world/turbines/`, Verleih „Megawatt Mike“ an der Mill Road. Den Anhänger (`vehicles/trailer/trailer.gd`) rechnet nur der Fahrer, der Van kennt ihn über `van.towing`.
- Sonne, Wind, Batterien: Quellen in `core/sim/sources/` (`solar.gd`, `wind.gd`, `battery.gd`), Regeln und Befehle in `core/sim/renewables.gd`, Preise in `data/power/renewables.tres`, Trainingszeiten in `core/sim/training_hours.gd`. Welt in `world/renewables/`: `renewables_plan.gd` alle Plätze (ohne Nodes), `renewables_world.gd` Netz und Kindknoten, die nur `Game.sim` lesen. Zustand eines Ortes auf Karte und Navi: `Places.look[id] = {name, note, tone}`.
- Kraftwerk „Valley Atomic“ (`world/power_station.gd`, Ort `TownPlan.POWER_STATION`): nur Aussehen, Kollision, Licht und Klang, gesteuert über `show_state()`, `turn_valve()` und `set_dials()`. Maße in `power_station_plan.gd`, Modell aus `tools/blender/build_power_station.py`. Eine neue Farbe steht an derselben Stelle in `power_station_parts.py` und in `PowerStationLook.COLORS`.
- Kraftwerk hochfahren: Quelle `core/sim/sources/plant.gd` (Zahlen in `data/sources/plant.tres`), Kauf, Restaurierung und Notabschaltung in `core/sim/plant_deal.gd`. Regeln des Hochfahrens in `minigames/reactor/startup_logic.gd`, Netz und Bedienung `world/reactor/reactor_sync.gd`: Der Host schickt den ganzen Stand zwölfmal je Sekunde, jeder nur seine Eingaben. Nach Änderungen an den Zahlen prüft `test_startup_bot.gd`, dass jede Gruppengröße und auch Anfänger es schaffen. Bei einer Notabschaltung macht `ValleyLights.black_out()` das Tal kurz dunkel, in der Firma fällt nichts aus.
- Lieferung mit Bote und Postvan: `core/sim/order_book.gd` meldet mit `courier = true` fällige Bestellungen (`order_due`) und wartet auf `Game.sim.order_delivered(id)`; ohne Boten (Tests, `--autotest`, kein Verkehr) kommen sie wie früher von selbst an. `world/courier_service.gd` führt auf dem Host je Standort eine Fahrt: Postvan rufen, halten, Tür, Bote geht je Stück einmal (höchstens fünf Gänge, bei großen Bestellungen stellt er je Gang mehr ab), abfahren. Klappt etwas nicht (kein Verkehr, niemand in der Nähe, Van weg, Zeit um), steht die Ware sofort vor der Tür; verloren gehen darf nie etwas. Halteplatz und Anfahrt plant `vehicles/traffic/errand_route.gd`, den Weg zu Fuß um Wände und geparkte Vans `world/courier_path.gd` (beide ohne Nodes), die Figur ist `world/courier.gd`. Der Van ist ein normales Verkehrsauto mit Auftrag (`TrafficCar.Errand`) und verschwindet nach der Abfahrt erst, wenn niemand hinsieht. Der Bote ist fest (`world/courier_body.gd`) und gibt nur nach, wenn man mit dem Rücken zur Wand steht. Deko ohne Kollision meldet sich mit `DecorSpots.mark_low()`, dann geht er lieber darum herum. Wohin er ein Stück stellt, sucht `world/courier_spot.gd` (ohne Nodes): der nächste freie Platz, zu dem es einen Weg gibt, nie im Haus, vor der Tür oder in der Gasse vor dem Tor (`keep_clear()`). Er wartet nur (`STUCK_S`), wenn es keinen gibt.
- Pakete: `world/deliveries.gd` packt kleine Ware ohne eigenen Karton gemeinsam in ein `paket` (`extra.inside`), das man mit E ohne Cutter öffnet (`CrateData.by_hand`); der Inhalt bekommt eigene freie Plätze über `world.free_place`.
- Verlorene Gegenstände: `world/prop_rescue.gd` (`PropRescue`) holt zurück, was durchs Gelände gerutscht ist (die Karte ist eine Fläche ohne Dicke). Jeder Rechner prüft nur, was er selbst simuliert. Whiteboard-Stifte unter `BoardSync.LOST_Y` überlässt es `board_sync.gd`, das sie auf die Ablage legt. Neue Gegenstände trotzdem immer über `world.free_place` hinstellen, nie ineinander.
- Navi im Van: `world/terrain/nav_route.gd` Weg über das Straßennetz, `ui/nav_view.gd` Kartenbild, `vehicles/van/dash_nav.gd` Gerät am Armaturenbrett, `nav_zoom.gd` Kamerafahrt. Zurückstellen: `vehicles/van/van_rescue.gd`, Taste halten: `core/hold_press.gd`.
- Pausenmenü `ui/pause_menu.gd`, Tastenliste `core/key_help.gd`. Lampen an Häusern werfen über `world/porch_lights.gd` nachts je ein kleines Licht ohne Schatten, das mit der Entfernung ausblendet.
- Fahrphysik des Vans stammt aus `../road-trip/scripts/vehicle/car.gd` (Raycast-Räder, Pacejka-Reifen).

## Regeln

- Nach jeder Änderung `tools/check.sh` laufen lassen; es muss ohne `ERROR` durchlaufen.
- Neue Werkzeuge oder Hardware als `.tres` anlegen, nicht im Code.
- Flächen verschiedener Farbe in Modellen nie in dieselbe Ebene legen, sonst flimmern sie. `FaceOverlap.find()` (`tests/support/face_overlap.gd`) findet solche Stellen.
- Logik, die sich ohne Szene testen lässt, gehört in eine RefCounted-Klasse mit GUT-Test in `tests/unit/`.
