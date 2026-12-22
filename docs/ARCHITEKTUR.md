# Architektur: Welt, Boden, Deko, Verkehr, Griffe, Klang

Ergänzt den Abschnitt „Architektur“ in `CLAUDE.md` um alles, was mit der belebten Welt dazugekommen ist. Karte, Straßen und Orte stehen in `docs/WELT.md`, das Spieldesign in `docs/GDD.md`.

## Was überall gilt

- **Planen und zeichnen sind getrennt.** `*_plan.gd` legt ohne Szene fest, was wo steht (testbar, fest aus Seed und Karte), `*_decor.gd` baut es. Host und Gast rechnen dasselbe, Deko braucht deshalb keinen Netzverkehr.
- **Plätze draußen** vergibt `DecorSpots`, nie feste Weltkoordinaten. Neben Brücken, Tunneln und steilen Böschungen steht nichts.
- **Farben und Material:** Alles läuft durch `Palette.mat()`. Matte Deko teilt sich `Kit.material("tint")` mit Farben an den Ecken; Struktur wie Putz oder Holz bekommen nur Gebäudeteile (`Kit.facade()`).
- **Wenige Zeichenaufrufe:** Stehendes wird je Gruppe verschmolzen (`city_bake.gd`, `shops_batch.gd`, `hall_group.gd`, `merged_mesh.gd`, `outdoor_mesh.gd`). Diese Bausteine ähneln sich und sollen später zu einem werden.
- **Modelle** entstehen aus `tools/blender/build_*.py`. Nach Änderungen Skript laufen lassen und die `.glb` einchecken.

## Startargumente zum Prüfen

| Argument | Wirkung |
| --- | --- |
| `--offline` | Welt ohne Netzwerk laden |
| `--no-traffic`, `--traffic <0–2>` | Verkehr aus bzw. Dichte (1 = normal). Für Messungen mit `--drive` immer `--no-traffic`: Der Autopilot bremst nicht für Autos |
| `--cars [typ]` | alle 13 Fahrzeugtypen aufstellen, mit Typ acht Lackierungen davon (freie Sicht: `--spawn -190,0.1,19,0`) |
| `--tune <a=1,b=2>` | Fahrwerte des Vans ändern, Namen in `vehicles/van/van_tuning.gd` |
| `--music <stimmung>` | Musik dieser Stimmung erzwingen, `off` schaltet sie ab. Headless und in den Prüfungen spielt nie Musik, bei Screenshots nur mit diesem Argument |
| `--fx-demo [name]` | alle Effekte der Reihe nach vorführen oder nur einen (Namen in `effects/fx_demo.gd`) |
| `--calm`, `--no-fx` | ohne Wackeln, Blitze und Kamerabewegung im Van bzw. ganz ohne Effekte |
| `--plain` | ohne gemalte Oberflächen und Abziehbilder (Vergleich, Leistung messen) |
| `--minigame <geräte-id>` | auch einzelne Geräte, z. B. `--minigame server_octet_4u` |
| `--whiteboard [draw\|full\|wipe\|clear\|tray\|hold\|hall]` | am Whiteboard beginnen, ein Bot malt oder wischt |
| `--boardtest` | Host und Gast malen und wischen gleichzeitig und vergleichen (Teil von `tools/check.sh`) |

Zusätzliche Tasten: F10 stellt Ton und Effekte ein. Am Whiteboard nimmt E an der Ablage Stift oder Schwamm und steckt ihn zurück, LMB halten malt oder wischt, E mit dem Schwamm auf der Fläche halten wischt alles.

## Van und Verkehr

- **Fahrverhalten:** alle Stellschrauben mit Erklärung in `vehicles/van/van_tuning.gd`. `steering_model.gd` Lenkung, `cargo_load.gd` Gewicht der Ladung, `van_feel.gd` was man spürt, `van_cam.gd` Kameras, `skid_marks.gd` Reifenspuren, `dash_figure.gd` Wackelblob. Den Belag liest nur `Van._read_ground()`; `surface_provider` bekommt eine Position und liefert eine Zahl oder eine Resource mit `grip`, `roll`, `bump`.
- **Messen:** `$GODOT --headless --fixed-fps 120 --path . -s tools/drive_bench.gd` (Prüfstand, mit `-- --only bremsen,kreis` in Teilen); Grenzen in `tests/unit/test_van_handling.gd`. `$GODOT --headless --fixed-fps 60 --path . -s tools/drive_test.gd -- "garage>harbor!" --cargo` fährt Strecken der Karte ab, `-- climb` alle Steigungen.
- **Ladung** im fahrenden Van geht relativ zum Laderaum übers Netz (`world/world_sync.gd`), sonst wandert sie bei Mitspielern.
- **Verkehrsautos** (`vehicles/cars/`): 14 Typen in `data/cars/*.tres`, Lacke in `data/paints/*.tres`. Das Aussehen folgt allein aus Typ und Seed (`car_looks.gd`), Schmutz, Beulen und Muster malt `car_paint.gdshader`. Modelle aus `build_cars.py`, `cars_special.py` und `cars_delivery.py` (Postvan) (einzeln mit `--only wagon,tow`), Bausteine in `car_kit.py`, `car_parts.py`, `car_extras.py`. Zubehör steht in `extras` in derselben Reihenfolge wie die `c.extra()`-Aufrufe in Blender. Tagesplan, Höchstzahl, Abstand und Arbeitshalt sind Werte in der `.tres`. Das Netzformat fasst 16 Typen.
- **Verkehr** (`vehicles/traffic/`): `lane_graph.gd` baut Spuren nur aus `RoadNetwork`, `traffic_sim.gd` fährt, `traffic_spawner.gd` verteilt (ohne Szene). `traffic.gd` rechnet beim Host und schickt 15 Byte je Auto fünfmal je Sekunde; `traffic_visual.gd` zeichnet. Einen Wagen mit Ziel schickt `traffic_spawner.send()` los (Weg aus `errand_route.gd`); so kommt der Postvan, siehe „Lieferung“ in `CLAUDE.md`.

## Häuser und Bewohner

- **Leben in den Häusern** (`world/life/`): `story_plan.gd` gibt jedem Gebäude aus dem Seed der Parzelle Haushalt, Hausnummer, Fassade und Fenster. Texte und Merkmale stehen in `stories.gd`, Tagesablauf in `household.gd`, Wege der Bewohner in `errands.gd`. `town_life.gd` zeichnet Fassadenteile, Rauch und Bewohner. Alles ist reine Funktion von Spieluhr und Seed.
- **Fenster** lesen Zimmer und Lichtzeiten aus `window_table.gd` (Shader `room_window.gdshader`, Bilder in `assets/rooms/` aus `build_rooms.py`). Wände zeichnet `house_wall.gdshader`: Putz, Schalung, Klinker oder Schindeln.
- **Neue Geschichte:** Eintrag in `Stories.TABLE` und Zweig in `facade_plan.gd`, Modelle in `build_stories.py`.
- **Gärten:** `world/decor/garden_plan.gd` und `homes_decor.gd`, siehe `CLAUDE.md`.

## Varianten

`world/variants/` sucht für alles, was oft vorkommt, Form, Farbe und Größe aus (fest aus Platz und Seed, Nachbarn verschieden, je Umgebung gewichtet). Planer rufen als **letzten** Schritt `Variants.dress()` (Bausatzteile) oder `disguise()` (Deko: `look` wird gezeichnet, `model` behält Maße und Kollision). Neue Variante: Modell in `build_variants.py` oder `build_variants_props.py` und Eintrag in `data/variants/<familie>.tres`. Seltene Formen in der Natur brauchen `far` (Grundform in der Ferne), sonst kosten sie Zeichenaufrufe.

## Stadt, Läden, Land

- **Stadt** (`city_plan.gd`, `city_decor.gd`): Haltestellen, Plätze, Spielplatz, Baustelle, Kleinteile. Nach Kartenänderungen `test_city_plan.gd` laufen lassen.
- **Läden und Stände** (`shops_plan.gd`, `shops_decor.gd`, `shops_life.gd`): Rahmen je Ort mit +Z zur Straße und +X nach rechts. Neue Modelle in `BUILD` der jeweiligen `shops_*.py` eintragen, höchstens 8.000 Dreiecke.
- **Freizeit und Natur** (`outdoor_plan.gd`, `outdoor_decor.gd`, `outdoor_life.gd`, `outdoor_motion.gd`): Schauplätze in `KINDS`, Fundstücke in `FINDS`; ein neuer Schauplatz braucht dort einen Eintrag und in `outdoor_decor.gd` seine Funktion `_<id>`.
- **Industrie und Kühlung** (`industry_plan.gd`, `industry_decor.gd`, `cooling_decor.gd`, `tech_decor.gd`): Höfe, Kühltürme, Notstrom.
- **Land und Landstraße** (`country_plan.gd`, `country_decor.gd`, `country_life.gd`): Szenen in `SCENES` und `ORDER`, je Szene eine Funktion `_<id>` mit ihren Teilen und bei Bedarf `_more_<id>` für Bewegung, Licht und Boden. Neue Teile brauchen ein Maß in `SIZES` (oder `RUNS`, wenn sie dem Gelände folgen). Modelle aus `build_country_decor.py`, höchstens 8.000 Dreiecke. Die Gruppe sucht als letzte und hält Abstand zu Brücken, Tunneln, Böschungen und fremden Szenen; `test_country_decor.gd` prüft das. Ausgetretenen Boden malt `_patch(…, &"earth")` mit dem Material der Wege (`DecorSpots.paving`).
- **Bauwerke der Karte:** `world/landmarks.gd` (Rathaus, Leuchtturm, Staudamm und Ähnliches), `world/road_structures.gd` (Brücken, Tunnel, Mauern, Treppen), Modelle aus `build_town.py`.
- **Klang im Tunnel:** `world/terrain/tunnel_tube.gd` rechnet, wie tief ein Punkt in der Röhre steckt, `world/tunnel_air.gd` blendet danach einen Hall auf dem Bus „World“ ein und aus. Der direkte Klang bleibt unverändert; es zählt, wo die Kamera steht.

## Boden

- **Planung** (`world/ground/`, ohne Nodes): `GroundPlan` beantwortet, welcher Belag wo liegt (`surface_at`) und wie tief ein Schlagloch ist (`dip`); der Van fragt beides ab. `WayPlan` plant Auffahrten, Haus- und Treppenwege und ist die einzige Quelle für die Fahrbahnbreite (`road_half`), `RoadWear` Belagwechsel, Flicken, Risse und Schlaglöcher.
- **Beläge:** `data/surfaces/*.tres` (Farbe, Muster, Haftung), Reihenfolge in `Surfaces.IDS`; neue hinten anhängen.
- **Aussehen:** Gelände (`terrain.gdshader`), Beläge (`paved.gdshader`) und Markierungen (`marks.gdshader`) teilen sich `natural()` in `ground.gdshaderinc`. Deshalb sieht man nicht, wo ein Weg endet und die Wiese anfängt. Neue Flächen im Freien immer als `GroundMesh` mit `GroundLook.paved` bauen, nie einfarbig. Rauschbilder erzeugt `tools/build_ground_textures.gd`.
- **Höhe:** Alles, was auf dem Gelände liegt, fragt `GroundProbe.height`, nie `Terrain3DData.get_height` direkt; das liefert je 2-m-Zelle nur den Wert einer Ecke.
- **Markierungen:** `JunctionPlan.lines(road)` baut die Liste, `RoadBuilder._draw_lines()` malt sie. Wo Schotter auf Asphalt trifft, legt `_spill()` den Auslauf darüber.
- **Prüfen:** `test_ground_plan.gd`, im Prüfstand `tools/drive_bench.gd` das Manöver `schlagloch`. `$GODOT --headless --path . -s tools/ground_check.gd -- --host --no-steam` meldet, wo Gelände durch Straße oder Gehweg ragt.

## Kreuzungen

- **Planung** (`world/terrain/`, ohne Nodes): `junction_plan.gd` legt je Kreuzung Art, Vorfahrt, Spuren, Breite und Ecken fest, `road_marks.gd` die Linien, `signal_plan.gd` die Ampelphasen aus der Spieluhr, `sign_plan.gd` die Verkehrszeichen. Host und Gast rechnen dasselbe, übertragen wird nichts.
- **Bau:** `world/signals.gd` und `world/road_signs.gd`, Modelle aus `build_signals.py` → `signals.glb`.
- **Breite und Flächen:** Fahrbahnbreite immer über `RoadNetwork.half_at` oder `WayPlan.road_half`, Eckflächen über `on_patch`. An der Naht zwischen Straße und Einmündung teilen sich beide Netze jede Ecke (`mouth_area(m, rows)`), am Hang hebt `_rise()` den Rand mitsamt den Linien an.
- **Sicht:** `StreetPlan` hält den Blick auf jedes Schild frei (`_sight`).
- **Prüfen:** `test_junction_plan.gd`, `test_sign_plan.gd`, `test_road_builder.gd`.

## Griffe

- **Hand** (`actors/blob/`): `blob_arm.gd` Arm mit beweglichen Fingern (gleich für Ich- und Außenansicht), `hand_shape.gd` Maße der Hand, `grip_solver.gd` schließt die Finger bis zum Kontakt, `grips.gd` merkt sich das Ergebnis je Gegenstand, `load_grip.gd` legt beide Hände an große Lasten. Was jemand in der Hand hält, geht über `world_sync.gd` (`_held_changed`, `held` im Snapshot) an alle.
- **Neuer Gegenstand:** `data/grips/<id>.tres` (`GripData`: Griffart, Stelle, Daumenrichtung, Handtellerseite, Größe; `curl` beugt einzelne Finger vor). Eine Datei mit dem Namen der Art (`tool_kind`, `hardware_kind`, `kind()`) gilt für alle dieser Art. Große Lasten brauchen keinen Eintrag.
- **Prüfen:** `$GODOT --path . -s tools/grip_review.gd -- <ordner> [hand|load|pose] [ids]` macht Bilder in beiden Ansichten, `test_grips.gd` meldet fehlende und schlechte Griffe.

## Garage und Halle

- **Garage** (`garage_plan.gd`, `garage_decor.gd`): Ein Teil der Deko kommt mit Meilensteinen dazu. `test_garage_decor.gd` hält Wege und Arbeitsplätze frei (`KEEP_FREE`).
- **Halle** (`hall_plan.gd`, `hall_decor.gd`, `hall_group.gd`): Einrichtung in vier Schüben (Vormieter, eingezogen, ab 2 Angestellten oder 3 Firmenverträgen, Series A). Umgestellt wird nur, wenn niemand in der Halle ist. `test_hall_decor.gd` prüft Plätze und Dreiecke.
- **Whiteboards** (`world/board/`): `board_log.gd` Protokoll der Striche (gepackt, für Netz und Spielstand), `board_feed.gd` eigene Striche bis zur Antwort des Hosts, `board_gate.gd` Prüfung auf dem Host, `board_tray.gd` Ablage, `board_script.gd` Startbilder (ohne Nodes); `board_sync.gd` RPCs, `board_canvas.gd` und `board_ink.gd` Leinwand, `board_hand.gd` Malen in der Ich-Ansicht, `board_arm.gd` streckt den Arm von außen zum Strich (wer was hält, zeigt `world_sync.gd`). Plätze: `Garage.BOARD`, `Hall.BOARD`. Stifte gibt es nur, solange ihre uid in einer Ablage eingetragen ist.
- **Bogenplatz** (`world/archery/`): Regeln ohne Nodes in `minigames/archery/` (`archery_round.gd` Partie und Wertung, `arrow_flight.gd` Flugbahn, `range_wind.gd` Wind mit Anschluss `source` fürs Wetter, `target_walk.gd` Ziele allein aus der Rundenzeit, `bow_draw.gd` Spannen und Zittern). `archery_sync.gd` RPCs und Zustand: Der Schütze schickt Startpunkt, Richtung, Zug und Rundenzeit, der Host rechnet den Treffer nach. `archery_range.gd` Ort und Hindernisse, `archer_hand.gd` eigene Bogenhand, `bow_view.gd` und `bow_arm.gd` Bogen in Ich- und Außenansicht (`bow_rig.gd`), `arrow_view.gd` Pfeile.
- **Server und Strom:** `build_servers.py` → `servers.glb`. Ein Server nennt die Stellen seiner GPU-Leuchten im Modell (Extra `leds`). `building/rack/rack_top.gd` zeigt die Technik auf dem Rack.
- **Grafikkarten:** `build_gpus.py` (Gaming) mit `gpu_enterprise.py` (Rechenzentrum) und `gpu_parts.py`. `enterprise = true` in `data/catalog/gpus.tres` gibt im Shop das Etikett. Beschreibungen höchstens etwa 90 Zeichen.
- **Werkzeugstufen:** Baumarkt, Profi und Industrie als eigene `.tres` in `data/tools/` (`tier`, `speed_factor`), Modelle aus `build_tools.py`.

## Casino

`world/casino.gd` (Raum, Licht, Kollision, Barkeeper) steht auf `TownPlan.CASINO`, `casino/slot_machine_visual.gd` animiert einen Automaten und kennt keine Regeln: `spin(stops, win)` bekommt das fertige Ergebnis vom Host. Modelle aus `build_casino.py`. `casino/baked_mesh.gd` fasst Farbflächen zusammen; Teile, die ihr Material wechseln, davon ausnehmen.

## Oberflächen

Struktur (Putz, Holz, Beton, Metall, Stoff) liegt als graue, nahtlose Kachel in `assets/surfaces/` (erzeugt von `tools/build_surfaces.gd`) und als `SurfaceData` in `data/finishes/`. `ModelLib.surface()` legt sie über die Farbe eines Materials. Gebrauchsspuren sind Abziehbilder aus `assets/decals/`, gesetzt über `world/decor/wear.gd`.

## Effekte, Klang, Musik

- **Effekte** (`effects/`): auslösen mit einer Zeile `Fx.…` (`fx.gd`), Bausteine in `fx_stage.gd`, Teilchen in `fx_particles.gd`, Bildschirmebene `fx_overlay.gd`. `fx_watch.gd` erkennt Schritte, Aufprall, Rack, Tore und Strom aus gespiegelten Zuständen, ohne Netzbefehle. Wie groß ein Ereignis gefeiert wird, steht in `milestones.gd`. Effekte ändern nie den Spielzustand; headless gibt es sie nicht.
- **Klänge** (`core/sfx.gd`): `assets/audio/<name>[_2…].ogg` geht vor `.wav`. Die `.wav` rechnet `tools/build_sfx.py` (in Blender).
- **Musik:** `core/music_director.gd` wählt die Stimmung, `core/music_facts.gd` liefert die Fakten aus der Welt, Autoload `core/music.gd` spielt. Läuft auf jedem Rechner für sich. Neues Stück: Datei nach `assets/audio/music/`, Eintrag in `data/music/`. Fehlende Dateien werden übergangen; im Moment liegt noch keine Musik bei.
