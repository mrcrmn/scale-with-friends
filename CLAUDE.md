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

Alle Prüfungen (Import, headless Start ohne Fehler, GUT-Tests, Netzwerk-Smoke-Test, Ablauf-Test). `--parallel` startet dieselben Prüfungen gleichzeitig (gut eine Minute), `--quick` lässt Netzwerk und Ablauf weg:

```bash
tools/check.sh --parallel
```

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

Das Windows-Icon `assets/icon/icon.ico` entsteht aus `assets/icon/icon.svg`: nach Änderungen am SVG `$GODOT --headless --path . -s tools/make_icon.gd` laufen lassen und die `.ico` einchecken. Das Steam-Overlay geht nur, wenn Steam das Spiel startet; I öffnet deshalb eine eigene Freundesliste.

## Startargumente (nach `--`)

- `--host` / `--join <ip>` / `--port <n>` (Standard 24565) / `--name <text>`
- Steam: läuft der Steam-Client, startet das Spiel ihn mit der Test-App 480 (Spacewar); „Host“ im Menü öffnet dann eine Lobby nur für Freunde, I öffnet im Spiel eine eigene Freundesliste zum Einladen (das Steam-Overlay hängt sich nur ein, wenn Steam das Spiel startet), angenommene Einladungen treten automatisch bei. `--steam` mit `--host` öffnet die Lobby direkt, `--lobby <id>` tritt einer Lobby bei, `--no-steam` schaltet Steam ab (nur ENet). Headless, Smoke-, Ablauf-Test und Screenshots starten Steam nie.
- `--pos x,y` und `--size w,h` für die Fensterlage
- `--smoke`: verbinden, prüfen, dass jeder beide Blobs sieht, beenden (Exit-Code 0/1)
- `--autotest`: kompletter Ablauf ohne Eingaben (Kiste öffnen, Server tragen, einbauen, GPU einsetzen), danach Wirtschaft im Zeitraffer bis zur Seed-Runde; der Gast nimmt das Angebot per Befehl an
- `--screenshot <pfad>`: nach ein paar Sekunden ein Bild speichern und beenden; `--shot-at <s>` wählt den Zeitpunkt
- `--tools`: alle Werkzeuge ab Start im Inventar (Hotbar prüfen)
- Neues Spiel: leere Garage, nur der Laptop; Werkzeug, Rack (Flachkarton, mit dem Akkuschrauber am abgeklebten Platz aufbauen), Server und GPU kauft man im Tutorial. Vorher spielt ein Intro (Van fährt vor), das jede Taste überspringt; es läuft nur bei neuem Spiel im Fenster ohne Prüf-Optionen. `--intro` erzwingt es, `--no-intro` schaltet es ab.
- `--starter`: altes Startpaket (Rack steht, Werkzeug auf der Werkbank, Kisten im Van und beim Händler); Smoke-, Ablauf-Test und `--minigame` nutzen es immer
- `--kit`: Rack-Bausatz in den Händen und Werkzeug im Inventar, nach 2 s wird E gedrückt (Aufbau prüfen, z. B. mit `--spawn 2.0,0.1,-1.3,0`)
- `--cable coil|plugged|hand|box|plug`: Stromkabel des Garagen-Racks vorführen: aufgerollt, eingesteckt, Stecker in der Hand, um eine Kiste gezogen, zur Leiste am Tor getragen und eingesteckt. Nimmt das Startpaket (`--starter`); danach gehört der Blob wieder dem Spieler
- `--dummy`: zusätzlicher Test-Blob vor der Kamera (Aussehen prüfen)
- `--flop`: eigener Blob fällt nach 1,5 s als Ragdoll um (Third-Person-Kamera prüfen)
- `--time <stunde>`: Uhrzeit beim Start (0–24), z. B. `--time 21.5` für Abenddämmerung
- `--spawn x,y,z[,yaw]`: Startpunkt des eigenen Blobs (yaw in Grad), z. B. `--spawn 6,0.1,16,30`
- `--open trunk,slide,hood` (oder `all`): Heckklappe, Schiebetür und Haube beim Start öffnen; `--explode <0–1>`: Van in der Explosionsansicht zeigen
- `--seat <n>`: im Van starten (0 Fahrer, 1 Beifahrer); `--carcam` mit Außenkamera; `--trunk open|closed` Heckklappe beim Start (Host/offline); `--drive <0–1>` lässt ihn mit diesem Gas von selbst die nächste Straße entlangfahren; `--bail <s>` springt nach s Sekunden heraus (ab 14 km/h als Ragdoll)
- `--perf <s>`: nach 4 s Einschwingen s Sekunden die Frame-Zeiten messen, Zusammenfassung mit `PERF` ausgeben und beenden (z. B. Host mit `--seat 0 --drive 1 --perf 40`, Gast mit `--seat 1 --perf 30`)
- `--load <name>`: Spielstand aus `user://saves/<name>.json` laden (Host/offline); `--save <name>`: in diesen Spielstand speichern. Der Host speichert automatisch bei jedem neuen Spieltag und beim Schließen des Fensters, im Smoke- und Ablauf-Test nur mit `--save`. Namen mit `_` vorn (z. B. `_check` aus `tools/check.sh`) erscheinen nicht im Menü.
- `--laptop [app]`: GaragOS auf der Werkbank sofort öffnen, `--scroll <px>` rollt die App nach unten; `--phone [app]`: Telefon sofort zücken (z. B. `--phone news` oder `--phone map`)
- `--event <id>`: Ereignis sofort auslösen (Host/offline), z. B. `--event heat_wave`; ids in `data/events/`
- `--train <0–1>`: das erste Modell trainiert schon und steht bei diesem Anteil; bei 1 erscheint das Zeugnis (Host/offline)
- `--turnkey full|mix|crate|unpack`: gemietete Halle mit fertigen KI-Racks (alle laufen, jeder Zustand einmal, nur Kisten, eine Kiste geht nach 6 s auf), z. B. mit `--spawn -345,0.2,6.6,0` (Host/offline)
- `--navi`: mit `--seat` die Kamera ans Navi heranholen (wie Tab); `--pause`: Pausenmenü sofort öffnen
- `--footprint <0–3>`: Nachbarschaft der Garage sofort auf diese Stufe setzen (Host/offline): Zettel an der Tür, Schilder im Garten, Protest am Bordstein
- `--minigame server|gpu|<Karten-id>`: Minigame sofort als Probelauf öffnen, z. B. `--minigame gpu_hodler`; `--minigame-bot <0–1>` lässt einen Bot mit diesem Können spielen
- `--hat <id>`: Wunschhut (ids in `data/hats/`; gesperrte Hüte setzt der Host nicht), mit `--dummy` trägt ihn auch der Test-Blob; `--wardrobe`: Kleiderschrank am Spiegel sofort öffnen
- `--friends`: Freundesliste zum Einladen sofort öffnen (ohne Steam, also auch mit `--screenshot`, mit Beispielfreunden)
- `--gas`: Lachgasflasche in der Hand, nach 2,5 s wird eingeatmet (mit `--dummy` macht der Test-Blob mit)
- `--drunk <0–3>`: Bier in der Hand und diese Rauschstufe, nach 2 s ein Schluck (mit `--dummy` macht der Test-Blob mit)
- `--jump`: Van steht am Anlauf der Sprungrampe „Park & Fly“, eigener Blob am Steuer (Host/offline); mit `--drive 1` fährt er selbst an, springt und bremst hinter der Landung

## Steuerung

Zu Fuß: WASD, Leertaste springen, Shift rennen, E benutzen/einsteigen (am Rack mit freien Händen: Server ausbauen), F fallen lassen, G umplumpsen, E am Spiegel Farbe und Hut wählen, LMB Werkzeug (mit der Lachgasflasche: einatmen, mit einem Glas: trinken), am Spielautomaten E drehen und X Einsatz wechseln, am Tresen im Casino E bestellen und X nächstes Getränk, 1–6 Hotbar, I Steam-Freunde einladen.
E hinter dem Van öffnet und schließt die Heckklappe (egal, wohin genau man auf das Heck schaut, auch mit einer Kiste in den Händen; nur eine Kiste direkt im Blick geht mit freien Händen vor), E an der rechten Seite die Schiebetür, E vorn die Motorhaube; geschlossen halten sie die Ladung drin. X vor der Haube zieht den Van zur Explosionsansicht auseinander und wieder zusammen (nur auf dem eigenen Bildschirm). E mit dem Rack-Bausatz am abgeklebten Platz baut das Rack auf (Akkuschrauber im Inventar nötig).
Stromkabel: E auf den Stecker neben dem Rack nimmt ihn (freie Hände nötig), E an einer Steckdosenleiste steckt ihn ein, E auf den eingesteckten Stecker zieht ihn heraus, F lässt ihn fallen.
Im Van (Sitz 0 fährt): W/S Gas, Bremse und Rückwärts, A/D lenken, Leertaste Handbremse, H hupen, V Außenkamera, E aussteigen.
Im Van holt Tab die Navi-Karte groß heran, R tippen richtet ihn auf, R halten stellt ihn zurück auf die Straße (auch zu Fuß neben dem Van). Esc öffnet das Pausenmenü.
Am fertigen KI-Rack in der Halle: E auspacken, einschalten bzw. tote Einschübe tauschen, X halten gibt es in Zahlung.
Am vollen Server tauscht E mit einer GPU in der Hand die ausgefallene oder schwächste Karte aus.
Minigames (E am Rack mit Server in den Händen bzw. GPU in der Hand): Maus ausrichten, LMB halten schieben/absenken, LMB im grünen Bereich schrauben/einrasten, Q/R Stecker drehen, Esc abbrechen.

## Architektur

- Spiellogik ohne Nodes (testbar ohne 3D): `items/inventory.gd`, `building/rack/rack_model.gd`, `actors/blob/carry_model.gd`, `minigames/*_logic.gd`, `minigames/quality_score.gd`.
- Daten als Resources: Werkzeuge in `data/tools/*.tres`, Hardware in `data/hardware/*.tres`, Shop-Angebote je Warengruppe in `data/catalog/*.tres` (`unlock` = Meilenstein oder Forschung, `site` = gemieteter Standort; Preis und Bestand rechnet `core/sim/shop_catalog.gd`).
- Welt: `world/world.gd` baut auf und hält die Verweise, `rack_work.gd` Ein- und Ausbau an den Racks, `deliveries.gd` Pakete, `world_sync.gd` RPCs, `world_saver.gd` Spielstand. Startargumente stehen als Tabellen in `core/args.gd`; was sie in der Welt auslösen, in `world/start_options.gd`.
- Oberfläche: Bausteine in `ui/kit/` (`UiKit`), Laptop in `ui/garagos/` mit einer Datei je App, Telefon in `ui/phone/`, Fenster über dem Spiel erben von `ui/card_overlay.gd`. Texte und Zahlen der Apps rechnet `core/apps/app_views.gd`, Ziele `core/goal_steps.gd`, Meldungen `event_news.gd` und `rival_news.gd`.
- Scharfe Oberfläche: Wer vor dem Laptop sitzt, sieht GaragOS in echter Bildschirmauflösung, ein Bildpunkt je Pixel (`world/screen_fit.gd`); das Layout bleibt in `GaragOS.SIZE`. UI-Icons (`assets/ui/icons/*.svg`) mit dem Importer „SVG“ (`DPITexture`) importieren, nicht als `Texture2D`, und mit `UiKit.icon_tex(name, größe)` in der Zeichengröße holen; `test_sharp_ui.gd` prüft das.
- Steam (`core/steam_lobby.gd`, Hilfen ohne Steam in `core/steam_connect.gd`): GodotSteam 4.24 als GDExtension in `addons/godotsteam/` (nur macOS, Windows 64, Linux 64; Updater weggelassen). Liefert nur den `SteamMultiplayerPeer`, alles darüber bleibt wie bei ENet.
- Netzwerk (`core/net.gd`, `world/world.gd`): Host-autoritativ nach GDD-Tabelle. Eigene Bewegung = Client, getragene Objekte = Träger, lose Objekte = Host, Van und seine Ladung = Fahrer, Minigames = Ausführender schickt Ergebnis, Host prüft und baut ein.
- Gelände (`docs/WELT.md`): Terrain3D, Karte in `world/terrain/valley_layout.gd`, Straßennetz in `world/terrain/road_network.gd` (Meshes und Schilder: `world/road_builder.gd`), Orte und Kulissen-Parzellen in `world/terrain/town_plan.gd` (gebaut von `world/scenery.gd`), Natur in `world/terrain/nature_plan.gd` (gezeichnet von `world/nature.gd`), Wasser in `world/water.gd`, benannte Orte in `world/terrain/places.gd`, Wegweiser-Ziele in `world/terrain/signposts.gd`, Kartenbild der Karten-App aus `world/terrain/map_painter.gd`. Nach Änderungen an der Karte `$GODOT --headless --path . -s tools/build_terrain.gd` laufen lassen und `world/terrain/data/` sowie `assets/map/valley_map.png` mit einchecken (nur das Kartenbild: `tools/build_map.gd`, z. B. nach Änderungen an Parzellen oder Natur).
- Licht und Farben: Tageslauf, Belichtung und Kontaktschatten in `world/day_night.gd` (überschreibt Sky3D von außen), Grundlicht der Innenräume über `RoomLight.add()`. Alle 3D-Farben laufen durch `Palette.mat()` → `Palette.natural()`, Laub und Gras durch `Palette.leaf()`; wer Farben an Shadern oder MultiMesh-Instanzen selbst setzt, muss sie dort auch umrechnen. Die UI nimmt die Palette unverändert.
- Gegenstände, Rack und Strom: `tools/blender/build_items.py`, `build_rack.py`, `build_power.py` (Bausteine in `tech_parts.py`), geladen über `items/model_shelf.gd`. Ein neuer Gegenstand braucht in `items.glb` ein Modell, das wie seine id heißt; sonst erscheint ein Quader und `test_tech_models.gd` schlägt fehl.
- Grafikkarten und ihre Kartons: `tools/blender/build_gpus.py` → `gpus.glb`, Werte in `data/hardware/gpu_*.tres`, Angebote in `data/catalog/gpus.tres`. Eine neue Karte passt in 0,27 × 0,04 × 0,12 m und braucht einen Karton (`CrateData.contents`). `test_gpu_lineup.gd` prüft, dass keine Karte eine andere in allem schlägt. Das Minigame zeigt das Modell über `minigames/card_portrait.gd`.
- Kabel (`world/cable/`): `cable_rope.gd` rechnet das Seil als Punkte mit fester Gesamtlänge (ohne Nodes), `cable_contacts.gd` fragt den Physikraum ab (auch die Strecken zwischen den Punkten), `cable.gd` ist das fertige Kabel für beliebige Geräte (`lay`, `hold`, `pin`, `let_loose`), zeichnet, gibt Kräfte an Gegenstände weiter und schläft, wenn es ruht. `cable_rules.gd` hält Länge, Abreißen, Stolpern und die Wege. Stromkabel der Racks: `rack_cord.gd` (ein Kabel mit Stecker), `cord_state.gd` (lose, gehalten, eingesteckt), `rack_cords.gd` (Bedienung, Netzwerk, Spielstand). Wer den Stecker hält, rechnet das Kabel, sonst der Host; ob und wo es steckt, entscheidet der Host. `Rack.circuit = -1` heißt nicht eingesteckt. Die Ventilatoren zeichnen ihr Kabel weiter nur (`world/cable_shape.gd`).
- Gebäude: Garage, Halle, Händler, Türen und Einrichtung aus `build_garage.py`, `build_hall.py`, `build_shop.py`, `build_door.py`, `build_interior.py` (Wände und Dächer in `swf_house.py`), Kulissenhäuser weiter aus `build_kit.py`.
- Natur und Straßenmöbel: `build_nature.py` → `nature.glb`, `build_street.py` → `street.glb`. Plätze planen `world/terrain/street_plan.gd` und `meadow_plan.gd`, gezeichnet wird gebündelt über `world/instances.gd` (Laub und Gras mit `Instances.foliage()`).
- Deko: `world/decor/`, je Thema eine Klasse auf Basis von `DecorSet`; Plätze draußen vergibt `DecorSpots` aus den Kartendaten, nie feste Weltkoordinaten.
- Gärten im Wohngebiet: `world/decor/garden_plan.gd` stellt je Haus aus dessen Seed einen Bewohnertyp und die Gartenstücke zusammen (ohne Nodes, Plätze relativ zur Parzelle), `homes_decor.gd` verschmilzt sie je Garten zu wenigen Netzen und bewegt Mähroboter, Lichter und umkippende Figuren (`tip_toy.gd`, nur lokal). Modelle aus `tools/blender/build_homes_decor.py`. Ein neues Stück braucht seine Grundfläche in `GardenPlan.SIZE` und, wenn man nicht hindurchlaufen soll, einen Kasten in `HomesDecor.SOLIDS`.
- Grafik aus Primitiven (`core/shapes.gd`, `core/palette.gd`), Stil „Soft Toy Tech“. Ausnahme: Bausatz für Gebäude und Natur `assets/models/kit.glb` aus `tools/blender/build_kit.py` (in Blender ausführen, dann die `.glb` einchecken; Materialnamen → Farben in `world/kit.gd`).
- Modelle aus Blender: `tools/blender/build_*.py` mit der gemeinsamen Bibliothek `tools/blender/swf_lib.py` (Godot-Koordinaten, ein Objekt je Bauteil mit Ursprung am Gelenk) → `assets/models/*.glb`. Ohne offenes Blender: `blender -b --factory-startup -P tools/blender/build_van.py -- --preview <ordner>`. `core/model_lib.gd` lädt sie und ordnet Materialien `swf_<name>` der Palette zu; neue Namen in beiden Dateien eintragen.
- Van (`vehicles/van/`): `van.gd` Fahrphysik und Klappen, `van_body.gd` Kollision und Schilder, `van_model.gd` die 55 Bauteile in sieben Ebenen (Fahrwerk, Federung, Räder, Boden, Innenraum, Karosserie, Anbauteile), `suspension_model.gd` Lenker, Federn und Dämpfer nach Radstellung, `exploded_view.gd` Ablauf der Explosionsansicht. In Blender steuert der Regler „explosion“ am Empty „Van“ dieselbe Ansicht.
- Motorklang: `gearbox.gd` Motor und Automatik, `engine_mix.gd` und `engine_sound.gd` mischen die Aufnahmen aus `assets/audio/engine/` (erzeugt von `tools/build_engine_sound.py`, in Blender ausführen und samt `.import` einchecken).
- Blobs (`actors/blob/`): `blob_model.gd` Teile, Farben und Hut, `blob_mood.gd` Mimik (Stimmung, Lider, Brauen, Blinzeln), `blob_visual.gd` Bewegung, `blob_skin.gdshader` Haut mit Bauchfleck und Wangen. Modell und Hüte aus `tools/blender/build_blob.py`; Maße des Körpers stehen dort und im Shader.
- Lachgas: `items/boost_data.gd` Flasche mit Zügen, `actors/blob/gas_boost.gd` Ablauf und Wirkung (doppeltes Tempo, dreifache Kraft), `gas_gear.gd` Maske, Flasche und Schlauch, `ui/gas_overlay.gd` mit Shader für den Bildschirm. Wirkung rechnet jeder Rechner für seinen Blob, Mitspieler bekommen nur die Phase. Modelle: `boost.glb` aus `tools/blender/build_boost.py` (`lachgas` als Gegenstand, `lachgas_flasche`, `lachgas_maske`, `lachgas_maske_hand` beim Einatmen; „hose“ und „hose_dir“ in den Extras sind der Schlauchanschluss).
- Casino: `core/sim/slot_logic.gd` Walzen und Auszahlung (Erwartungswert genau 0,99, bei Änderungen an Walzen oder Tabelle prüft das `test_slot_logic.gd`), `core/sim/slot_floor.gd` Einsatz und Gewinn auf dem Host (nur Bargeld, kein Kredit), `world/slot_machine.gd` Bedienung, `world/casino_play.gd` Verbindung zur Simulation.
- Tresen und Rausch: `core/sim/bar_tab.gd` Karte und Rechnung (Getränke in `data/items/*.tres`, `items/drink_data.gd`), `world/fun/bar_counter.gd` Bedienung, `world/fun/fun_sync.gd` Bestellung beim Host. `actors/blob/tipsy.gd` rechnet Pegel, Stufen, Torkeln und Lenkfehler (ohne Nodes, jeder für seinen Blob; Mitspieler bekommen nur Stufe und Schluck), `ui/tipsy_overlay.gd` das Bild unter dem HUD. Modelle: `drinks.glb` aus `tools/blender/build_drinks.py`.
- Park & Fly Open (Van-Weitsprung): Regeln ohne Nodes in `minigames/jump/`: `jump_meter.gd` Phasen, Weite, Überschläge und verlorene Mitfahrer, `jump_board.gd` Rekorde und Prüfung der Meldung, `jump_arrows.gd` Schub der Pfeile, `flap_text.gd` Fallblatt-Zeile. `world/fun/jump_course.gd` baut Tafel, Pfeile, Lichtschranke und Schilder auf; jeder Rechner misst für die Anzeige, gemeldet wird vom Rechner, der den Van fährt, gewertet auf dem Host (`fun_sync.gd`). Weite im HUD: `ui/jump_readout.gd`. Die Schneise `TownPlan.JUMP` muss frei bleiben, `street_plan.gd` und `landmarks.gd` prüfen das. Modelle: `jump.glb` aus `tools/blender/build_jump.py`.
- Führung am Anfang: `core/goal_steps.gd` die Schritte, `core/goal_guide.gd` und `world/goal_tracker.gd` Ziel und Wegmarke in der Welt, `core/apps/laptop_guide.gd` welcher Knopf im Laptop dran ist, `ui/garagos/spotlight.gd` der Rahmen darum, `core/starter_keys.gd` die Tastenhinweise.
- Krypto: `core/sim/coin_market.gd` Kurs, `ComputePool` teilt CE auf Inferenz, Training, Forschung und Mining auf, `core/apps/mining_view.gd` rechnet Mining gegen Inferenz.
- Training und Benchmarks: `core/sim/training_run.gd` würfelt das Trainingsglück, `core/sim/bench_suite.gd` rechnet aus Güte, Forschung und Team die Werte je Benchmark (`data/benchmarks/*.tres`) und die der Konkurrenz (`data/rivals/*.tres`); Platz 1 bringt Kundschaft und höhere Preise. Anzeige: `core/apps/bench_view.gd`, `ui/training_bar.gd` (HUD), `ui/bench_card.gd` (Zeugnis).
- Fertige KI-Racks (`&"turnkey"`): Regeln in `core/sim/turnkey_floor.gd` (acht Stellplätze, Kiste → offen → an), Texte in `core/apps/turnkey_view.gd`, Plätze in `world/turnkey_row.gd`, Anzeige und Bedienung in `world/turnkey_rack.gd`. Werte in `data/hardware/airack_*.tres`, Angebote in `data/catalog/turnkey.tres`, Modelle aus `tools/blender/build_ai_racks.py` → `ai_racks.glb`. Sie hängen nicht an Steckdosen, sondern an eigenen Abgängen der Stromschiene (`feeds` und `feed_kw` in `data/sites/hall.tres`).
- Lieferung mit Bote und Postvan: `core/sim/order_book.gd` meldet mit `courier = true` fällige Bestellungen (`order_due`) und wartet auf `Game.sim.order_delivered(id)`; ohne Boten (Tests, `--autotest`, kein Verkehr) kommen sie wie früher von selbst an. `world/courier_service.gd` führt auf dem Host je Standort eine Fahrt: Postvan rufen, halten, Tür, Bote geht je Stück einmal (höchstens fünf Gänge, bei großen Bestellungen stellt er je Gang mehr ab), abfahren. Klappt etwas nicht (kein Verkehr, niemand in der Nähe, Van weg, Zeit um), steht die Ware sofort vor der Tür; verloren gehen darf nie etwas. Halteplatz und Anfahrt plant `vehicles/traffic/errand_route.gd`, den Weg zu Fuß um Wände und geparkte Vans `world/courier_path.gd` (beide ohne Nodes), die Figur ist `world/courier.gd`. Der Van ist ein normales Verkehrsauto mit Auftrag (`TrafficCar.Errand`) und verschwindet nach der Abfahrt erst, wenn niemand hinsieht.
- Pakete: `world/deliveries.gd` packt kleine Ware ohne eigenen Karton gemeinsam in ein `paket` (`extra.inside`), das man mit E ohne Cutter öffnet (`CrateData.by_hand`); der Inhalt bekommt eigene freie Plätze über `world.free_place`.
- Verlorene Gegenstände: `world/prop_rescue.gd` (`PropRescue`) holt zurück, was durchs Gelände gerutscht ist (die Karte ist eine Fläche ohne Dicke). Jeder Rechner prüft nur, was er selbst simuliert. Whiteboard-Stifte unter `BoardSync.LOST_Y` überlässt es `board_sync.gd`, das sie auf die Ablage legt. Neue Gegenstände trotzdem immer über `world.free_place` hinstellen, nie ineinander.
- Navi im Van: `world/terrain/nav_route.gd` Weg über das Straßennetz, `ui/nav_view.gd` Kartenbild, `vehicles/van/dash_nav.gd` Gerät am Armaturenbrett, `nav_zoom.gd` Kamerafahrt. Zurückstellen: `vehicles/van/van_rescue.gd`, Taste halten: `core/hold_press.gd`.
- Pausenmenü `ui/pause_menu.gd`, Tastenliste `core/key_help.gd`. Lampen an Häusern werfen über `world/porch_lights.gd` nachts je ein kleines Licht ohne Schatten, das mit der Entfernung ausblendet.
- Fahrphysik des Vans stammt aus `../road-trip/scripts/vehicle/car.gd` (Raycast-Räder, Pacejka-Reifen).

## Regeln

- Nach jeder Änderung `tools/check.sh` laufen lassen; es muss ohne `ERROR` durchlaufen.
- Neue Werkzeuge oder Hardware als `.tres` anlegen, nicht im Code.
- Logik, die sich ohne Szene testen lässt, gehört in eine RefCounted-Klasse mit GUT-Test in `tests/unit/`.
