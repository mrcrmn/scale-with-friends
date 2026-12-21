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
- `--footprint <0–3>`: Nachbarschaft der Garage sofort auf diese Stufe setzen (Host/offline): Zettel an der Tür, Schilder im Garten, Protest am Bordstein
- `--minigame server|gpu`: Minigame sofort als Probelauf öffnen; `--minigame-bot <0–1>` lässt einen Bot mit diesem Können spielen
- `--hat <id>`: Wunschhut (ids in `data/hats/`; gesperrte Hüte setzt der Host nicht), mit `--dummy` trägt ihn auch der Test-Blob; `--wardrobe`: Kleiderschrank am Spiegel sofort öffnen
- `--friends`: Freundesliste zum Einladen sofort öffnen (ohne Steam, also auch mit `--screenshot`, mit Beispielfreunden)

## Steuerung

Zu Fuß: WASD, Leertaste springen, Shift rennen, E benutzen/einsteigen (am Rack mit freien Händen: Server ausbauen), F fallen lassen, G umplumpsen, E am Spiegel Farbe und Hut wählen, LMB Werkzeug, 1–6 Hotbar, I Steam-Freunde einladen.
E hinter dem Van öffnet und schließt die Heckklappe (egal, wohin genau man auf das Heck schaut, auch mit einer Kiste in den Händen; nur eine Kiste direkt im Blick geht mit freien Händen vor), E an der rechten Seite die Schiebetür, E vorn die Motorhaube; geschlossen halten sie die Ladung drin. X vor der Haube zieht den Van zur Explosionsansicht auseinander und wieder zusammen (nur auf dem eigenen Bildschirm). E mit dem Rack-Bausatz am abgeklebten Platz baut das Rack auf (Akkuschrauber im Inventar nötig).
Im Van (Sitz 0 fährt): W/S Gas, Bremse und Rückwärts, A/D lenken, Leertaste Handbremse, R aufrichten, H hupen, V Außenkamera, E aussteigen.
Minigames (E am Rack mit Server in den Händen bzw. GPU in der Hand): Maus ausrichten, LMB halten schieben/absenken, LMB im grünen Bereich schrauben/einrasten, Q/R Stecker drehen, Esc abbrechen.

## Architektur

- Spiellogik ohne Nodes (testbar ohne 3D): `items/inventory.gd`, `building/rack_model.gd`, `actors/blob/carry_model.gd`, `minigames/*_logic.gd`, `minigames/quality_score.gd`.
- Daten als Resources: Werkzeuge in `data/tools/*.tres`, Hardware in `data/hardware/*.tres`.
- Steam (`core/steam_lobby.gd`, Hilfen ohne Steam in `core/steam_connect.gd`): GodotSteam 4.24 als GDExtension in `addons/godotsteam/` (nur macOS, Windows 64, Linux 64; Updater weggelassen). Liefert nur den `SteamMultiplayerPeer`, alles darüber bleibt wie bei ENet.
- Netzwerk (`core/net.gd`, `world/world.gd`): Host-autoritativ nach GDD-Tabelle. Eigene Bewegung = Client, getragene Objekte = Träger, lose Objekte = Host, Van und seine Ladung = Fahrer, Minigames = Ausführender schickt Ergebnis, Host prüft und baut ein.
- Gelände (`docs/WELT.md`): Terrain3D, Karte in `world/terrain/valley_layout.gd`, Straßennetz in `world/terrain/road_network.gd` (Meshes und Schilder: `world/road_builder.gd`), Orte und Kulissen-Parzellen in `world/terrain/town_plan.gd` (gebaut von `world/scenery.gd`), Natur in `world/terrain/nature_plan.gd` (gezeichnet von `world/nature.gd`), Wasser in `world/water.gd`, benannte Orte in `world/terrain/places.gd`, Wegweiser-Ziele in `world/terrain/signposts.gd`, Kartenbild der Karten-App aus `world/terrain/map_painter.gd`. Nach Änderungen an der Karte `$GODOT --headless --path . -s tools/build_terrain.gd` laufen lassen und `world/terrain/data/` sowie `assets/map/valley_map.png` mit einchecken (nur das Kartenbild: `tools/build_map.gd`, z. B. nach Änderungen an Parzellen oder Natur).
- Grafik aus Primitiven (`core/shapes.gd`, `core/palette.gd`), Stil „Soft Toy Tech“. Ausnahme: Bausatz für Gebäude und Natur `assets/models/kit.glb` aus `tools/blender/build_kit.py` (in Blender ausführen, dann die `.glb` einchecken; Materialnamen → Farben in `world/kit.gd`).
- Modelle aus Blender: `tools/blender/build_*.py` mit der gemeinsamen Bibliothek `tools/blender/swf_lib.py` (Godot-Koordinaten, ein Objekt je Bauteil mit Ursprung am Gelenk) → `assets/models/*.glb`. Ohne offenes Blender: `blender -b --factory-startup -P tools/blender/build_van.py -- --preview <ordner>`. `core/model_lib.gd` lädt sie und ordnet Materialien `swf_<name>` der Palette zu; neue Namen in beiden Dateien eintragen.
- Van (`vehicles/van/`): `van.gd` Fahrphysik und Klappen, `van_body.gd` Kollision und Schilder, `van_model.gd` die 55 Bauteile in sieben Ebenen (Fahrwerk, Federung, Räder, Boden, Innenraum, Karosserie, Anbauteile), `suspension_model.gd` Lenker, Federn und Dämpfer nach Radstellung, `exploded_view.gd` Ablauf der Explosionsansicht. In Blender steuert der Regler „explosion“ am Empty „Van“ dieselbe Ansicht.
- Blobs (`actors/blob/`): `blob_model.gd` Teile, Farben und Hut, `blob_mood.gd` Mimik (Stimmung, Lider, Brauen, Blinzeln), `blob_visual.gd` Bewegung, `blob_skin.gdshader` Haut mit Bauchfleck und Wangen. Modell und Hüte aus `tools/blender/build_blob.py`; Maße des Körpers stehen dort und im Shader.
- Fahrphysik des Vans stammt aus `../road-trip/scripts/vehicle/car.gd` (Raycast-Räder, Pacejka-Reifen).

## Regeln

- Nach jeder Änderung `tools/check.sh` laufen lassen; es muss ohne `ERROR` durchlaufen.
- Neue Werkzeuge oder Hardware als `.tres` anlegen, nicht im Code.
- Logik, die sich ohne Szene testen lässt, gehört in eine RefCounted-Klasse mit GUT-Test in `tests/unit/`.
