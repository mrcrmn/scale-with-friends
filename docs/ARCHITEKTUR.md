# Architektur: Welt, Boden, Deko, Verkehr, Griffe, Klang

Ergänzt den Abschnitt „Architektur“ in `CLAUDE.md` um alles, was mit der belebten Welt dazugekommen ist. Karte, Straßen und Orte stehen in `docs/WELT.md`, das Spieldesign in `docs/GDD.md`.

## Was überall gilt

- **Planen und zeichnen sind getrennt.** `*_plan.gd` legt ohne Szene fest, was wo steht (testbar, fest aus Seed und Karte), `*_decor.gd` baut es. Host und Gast rechnen dasselbe, Deko braucht deshalb keinen Netzverkehr.
- **Plätze draußen** vergibt `DecorSpots`, nie feste Weltkoordinaten. Neben Brücken, Tunneln und steilen Böschungen steht nichts.
- **Farben und Material:** Alles läuft durch `Palette.mat()`. Matte Deko teilt sich `Kit.material("tint")` mit Farben an den Ecken; Struktur wie Putz oder Holz bekommen nur Gebäudeteile (`Kit.facade()`).
- **Wenige Zeichenaufrufe:** Stehendes wird je Gruppe verschmolzen (`city_bake.gd`, `shops_batch.gd`, `hall_group.gd`, `merged_mesh.gd`, `outdoor_mesh.gd`). Diese Bausteine ähneln sich und sollen später zu einem werden.
- **Netze verschmelzen:** Was draußen steht und umfahren werden kann, geht über `BreakMark.append()` und `BreakMark.seal()`, sonst weiß niemand mehr, welche Ecken zu welchem Stück gehören.
- **Nie von der Grafikkarte zurücklesen:** `surface_get_arrays()`, `append_from()` und `duplicate()` an einem `ArrayMesh` holen die Ecken jedes Mal von der Grafikkarte zurück, das hat den Aufbau der Welt um gut acht Sekunden verlängert. Stattdessen `MeshSource.read()` und `MeshSource.of()`; Zwischennetze entstehen mit `MeshSource.made()` nur im Speicher, und erst `real()` oder `drawable()` macht daraus etwas zum Zeichnen. Die Felder teilen sich alle: vor dem Ändern `duplicate()`.
- **Was immer gleich herauskommt, wird mitgeliefert** (`world/bake/world_bake.gd`): Pläne mit festem Seed und ihre Bodennetze liegen fertig in `world/bake/world.res`. Ein Plan gibt seine Rechnung an `WorldBake.plan(name, self, felder, rechnung, spots)`; die Felder kommen aus der Datei zurück, und was die Rechnung in `DecorSpots` belegt, gleich mit. Netze aus `GroundMesh` nehmen `WorldBake.nets()`. Das gilt nur, während `world.gd` aufbaut; Tests und Werkzeuge rechnen immer. Ablegen lassen sich Zahlen, Texte, Listen und Wörterbücher, dazu `form`, `data` und `track` (`_freeze()`). Übersetzte Texte (`tr()`) gehören nicht hinein, deshalb rechnet der `ShopsPlan` weiter selbst
- **Nie veraltet:** Aus den Quellen gestartet vergleicht die Welt die Prüfsumme der Skripte in `WorldBake.SOURCES` mit `world.stamp` und rechnet bei jeder Abweichung selbst. Ein fertiges Spiel nimmt die Datei, wie sie ist. Darum rechnet `tools/check.sh` alles nach und schlägt fehl, wenn der Inhalt nicht mehr stimmt, auch wenn die Ursache in keinem dieser Skripte liegt. Wer einen neuen Plan ablegt, trägt sein Skript in `SOURCES` ein. Bei einem Merge-Konflikt in `world/bake/` eine Seite nehmen und `tools/build_world.gd` laufen lassen
- **Die Welt entsteht in einem einzigen Bild** (`world.gd`, `_ready()`). Den Ladebildschirm hält `core/build_pulse.gd` dabei in Bewegung, Anlass ist jeder neue Knoten. Lange Rechnungen ohne neue Knoten rufen in ihrer Schleife `BuildPulse.beat()` auf. Was der Ladebildschirm dabei ändert, muss sofort wirken (`paint_now()`), denn Godot ordnet und malt erst nach dem Aufbau wieder selbst.
- **Ein Gast antwortet auch beim Aufbau:** Über dieselben Gelegenheiten bestätigt er dem Host, was ankommt (`BuildPulse.listen()`, `Net._answer_host()`); ausgewertet wird es erst danach. Schweigt er 15 s, hält ENet das für die Laufzeit der Leitung und schickt ein verlorenes Paket erst nach 45 s noch einmal, da ist die Verbindung schon getrennt. Lange Rechnungen ohne `beat()` schaden deshalb auch dem Beitreten.
- **Nie zwei Farben in derselben Ebene:** Deckungsgleiche Flächen flimmern. `FaceOverlap.find()` (`tests/support/face_overlap.gd`) sucht sie; geprüft werden `power.glb` (`test_power_models.gd`), Rückseiten, Mauern, Hof und Casino-Fassade (`test_decor_overlap.gd`).
- **Modelle** entstehen aus `tools/blender/build_*.py`. Nach Änderungen Skript laufen lassen und die `.glb` einchecken.

## Startargumente zum Prüfen

| Argument | Wirkung |
| --- | --- |
| `--offline` | Welt ohne Netzwerk laden |
| `--no-traffic`, `--traffic <0–2>` | Verkehr aus bzw. Dichte (1 = normal). Für Messungen mit `--drive` immer `--no-traffic`: Der Autopilot bremst nicht für Autos |
| `--cars [typ]` | alle 13 Fahrzeugtypen aufstellen, mit Typ acht Lackierungen davon (freie Sicht: `--spawn -190,0.1,19,0`) |
| `--damage <0–1>` | Van und Verkehrsautos so stark verbeult, auch in der Aufstellung, z. B. `--cars compact --damage 0.8 --spawn -190,0.1,19,0` |
| `--ram <modell\|art>[,…]` | der Van fährt mit Anlauf das nächste Stück um, mehrere nacheinander (`--ram hydrant,post,mailbox`), auch beim Gast. Mit `--screenshot` ohne `--carcam` schaut eine Kamera von der Seite zu, `--drive` bestimmt das Gas nach dem Treffer. `--ram zusehen` schreibt nur mit, was kaputt ist (zweiter Spieler) |
| `--tune <a=1,b=2>` | Fahrwerte des Vans ändern, Namen in `vehicles/van/van_tuning.gd` |
| `--music <stimmung>` | Musik dieser Stimmung erzwingen, `off` schaltet sie ab. Headless und in den Prüfungen spielt nie Musik, bei Screenshots nur mit diesem Argument |
| `--fx-demo [name]` | alle Effekte der Reihe nach vorführen oder nur einen (Namen in `effects/fx_demo.gd`) |
| `--calm`, `--no-fx` | ohne Wackeln, Blitze und Kamerabewegung im Van bzw. ganz ohne Effekte |
| `--plain` | ohne gemalte Oberflächen und Abziehbilder (Vergleich, Leistung messen) |
| `--reflect-lab <ordner>[,station,…]` | alle Spiegelungen an neun Stellen (oder nur den genannten, Namen in `reflect_lab.gd`) vergleichen: Bilder in den Ordner, Bildzeiten (Median) und Zeichenaufrufe als `REFLECT …`, danach beenden. `whole` ist die zweite Kamera ohne alles, was ihr Arbeit erspart. Dauert gut zwei Minuten. Am besten mit `--offline --starter --no-traffic`, Raytracing nur mit `--rendering-driver vulkan` vor dem `--` |
| `--minigame <geräte-id>` | auch einzelne Geräte, z. B. `--minigame server_octet_4u` |
| `--whiteboard [draw\|full\|wipe\|clear\|tray\|hold\|hall]` | am Whiteboard beginnen, ein Bot malt oder wischt |
| `--boardtest` | Host und Gast malen und wischen gleichzeitig und vergleichen (Teil von `tools/check.sh`) |
| `--bartest` | Host und Gast in der Bar: Tresen, Dart, Beitritt, Bestmarken nach dem Laden (Teil von `tools/check.sh`) |
| `--pooltest` | Billard zu zweit: Beitritt mitten im Stoß, gleiche Endpositionen, der Gast wählt 8-Ball, Revanche darin, Aussteigen (Teil von `tools/check.sh`) |
| `--pitchtest` | Pitch & Guess zu zweit: Beitritt mitten im Zug, der Begriff bleibt geheim, das alte Bild kommt zurück (Teil von `tools/check.sh`). `--pitch` mit `--screenshot` lässt auch den eigenen Blob von selbst spielen |
| `--sleeptest` | Host und Gast schlafen zwei Nächte: besetztes Sofa, Aufstehen mitten in der Nacht, Stromausfall (Teil von `tools/check.sh`) |
| `--talk <a>:<Tasten>,find,<b>:<Tasten>` | mehrere Gespräche nacheinander, `find` sammelt ein, was gesucht wird, z. B. `--talk cats:eee1e,find,cats:eee`. Jeder Satz erscheint als `TALK …`, auch headless und als Gast. Bewohner sind nur zu ihren Zeiten draußen (`Stories.TABLE`, „acts“); mit `--save` wird am Ende gespeichert |
| `--finds <Stelle>[,dig[,wait]\|,<Schritte>]` | `wait` wartet mit dem Fund auf einen Mitspieler, eine Zahl setzt den Fortschritt (0–8 Stiche, 0–4 Schrauben, 0–10 Kurbelumdrehungen, 0–5 Pakete, 0–3 Zahlen, 0–4 Äste, nur Host), mit `--dummy` gräbt der Test-Blob mit. Gibt den Stand als `FINDS …` aus |
| `--turbine test\|save\|load\|late` | prüft die Gasturbinen ohne Eingaben, mit Exit-Code: `test` spielt Ankuppeln, Fahren, Abstellen, Anschließen und Tanken durch (offline oder mit `--host`/`--join`), `save` und `load` mit `--save` bzw. `--load <name>`, `late` das späte Beitreten |
| `--reactor <Stand>` | `sale`, `ruin`, `building` am Aushang neben dem Tor, `idle`, `running`, `fault` am Pult, `sync` kurz vor den drei Schaltern, `valve` am Ventil mit einem Bot am Pult; Rechenzentrum gemietet und 20 Mio. € in der Kasse |
| `--reactortest` | Netzwerktest zum Hochfahren (läuft in `tools/check.sh` mit, gut eine Minute), mit `--offline` nur der Teil des Hosts |
| `--datacenter 1` | drinnen ansehen: `--spawn -448,12.2,-517,0` (Gasse) |

Zusätzliche Tasten: F10 öffnet die Einstellungen. Am Whiteboard nimmt E an der Ablage Stift oder Schwamm und steckt ihn zurück, LMB halten malt oder wischt, E mit dem Schwamm auf der Fläche halten wischt alles.

## Prüfwerkzeuge

Ergänzend zu `tools/check.sh`. Bilder und Bildzeiten brauchen ein Fenster, der Rest läuft mit `--headless`.

| Aufruf | Zweck |
| --- | --- |
| `$GODOT --headless --path . -s tools/balance_check.gd -- --save vorher.json` | Balancing: Bot spielt mehrere Seeds und Spielweisen zugleich, Tabelle mit Meilensteinen, tiefstem Kassenstand und Leerlauf beim ersten Training. `--against <datei>` vergleicht, auch mit dem Ordner eines anderen Arbeitsverzeichnisses. `--pickup` spielt eine Gruppe, die bis zur Halle alles selbst in den Läden holt. Kurven zeigt `tools/measure_balance.gd` |
| `$GODOT --headless --path . -s tools/measure_turbines.gd -- --style normal --seed 1 --hours 760` | Kampagnen-Bot ohne Turbinen, mit ihnen als Brücke und auf die faule Art (einige Minuten) |
| `$GODOT --path . -s tools/weather_review.gd -- --offline --no-steam --no-intro --size 1280,720 --out <ordner> --shots all:13:street,storm!:22:road --sheet 3` | Wetterbilder `<lage>:<stunde>:<ort>` in einem Lauf (Orte in `tools/weather_sheet.gd`, `!` löst einen Blitz aus). `--ab clear,rain --at street:13` misst stattdessen die Bildzeit der Lagen im Wechsel; nur die Unterschiede zählen |
| `$GODOT --path . -s tools/puddle_review.gd -- --offline --no-steam --no-intro --no-traffic --starter --size 1920,1080 --out <ordner> --shots rain:22:yard,after:14:road:off --sheet 2` | Pfützen: Bilder `<lage>:<stunde>:<ort>[:off]` in einem Lauf, `after` = Sonne nach dem Regen, Ort auch als `x/z/blick_x/blick_z[/augenhöhe]`. `--ab rain:22:road,…` misst Off und Simple im Wechsel (`PUDDLE …`) |
| `tools/weather_pair.sh [port] [lage]` | Wetter bei Host, Gast, spätem Gast und nach dem Laden vergleichen |
| `$GODOT --path . -s tools/courier_check.gd -- --offline --starter --no-intro --measure` | eine Lieferung mit Bote und Postvan von Anfang bis Ende; weitere Optionen stehen im Kopf der Datei, z. B. `--crowd <n>` (n Kisten stehen schon am Abstellpunkt, und der eigene Blob stellt sich in den Weg). Mit Gast den zweiten Lauf erst starten, wenn der Host „NET Host auf Port“ meldet |
| `$GODOT --headless --fixed-fps 120 --path . -s tools/tow_bench.gd` | Fahrwerte mit Anhänger, Grenzen in `test_trailer.gd`; Strecken fährt `tools/drive_test.gd … --trailer` |
| `tools/drive_bench.gd`, `tools/ground_check.gd`, `tools/grip_review.gd` | siehe „Van und Verkehr“, „Boden“ und „Griffe“ |

## Zeichenebenen

Belegte Ebenen für Netze und Lichter, damit sich niemand in die Quere kommt:

| Ebene | Wofür |
| --- | --- |
| 1 | alles Übliche |
| 2 | `BlobModel.LAYER_SELF`: eigener Körper vor einem Spiegel, die eigene Kamera zeigt ihn nicht |
| 3 | `BlobModel.LAYER_HANDS`: Arme der Ich-Ansicht, der Spiegel zeigt sie nicht |
| 4, 5 | `MirrorSun.LAYER` (Zwillinge von Sonne, Mond und Lampen für die Spiegelkamera) und `LAYER_REAL` (die echte Sonne und der echte Mond) |
| 6 | `PuddleView.LAYER_SUN`: Zwillinge von Sonne und Mond ohne Schatten für das Bild in den Pfützen, alle anderen Kameras lassen sie weg |
| 7 | `PuddlePlane.LAYER_SKIP`: was in Pfützen fehlen darf (Gras, Regen); die eigene Kamera und Spiegel zeigen es |
| 8 | `MirrorLamps.LAYER_REAL`: Lampen, die der Spiegel gerade durch einen Zwilling ersetzt oder weglässt. Nur die Spiegelkamera lässt sie aus, die der Pfützen zeigt sie |
| 11–16 | Möbel je Zimmer in Nr. 42 (`House42.LAYER`), Schatten nur im eigenen Zimmer |
| 17 | `House42.SHADE_LAYER`: was im Lampenlicht der WG Schatten wirft (Wände, Türen, Blobs im Haus) |
| 25, 26 | nur auf dem RenderingServer, für keine Kamera: Boden der Strahlen (`RayGround.LAYER`), Blobs und Wände mit Lampenschatten im Spiegel (`MirrorLamps.CASTER`) |
| 18, 19 | `DatacenterLife.HOUSE_LAYER` (Schattennetz der Halle) und `ACTOR_LAYER` (Blobs und Van) |
| 20 | Nebel von Sky3D |

## Van und Verkehr

- **Fahrverhalten:** alle Stellschrauben mit Erklärung in `vehicles/van/van_tuning.gd`. `steering_model.gd` Lenkung, `cargo_load.gd` Gewicht der Ladung, `van_feel.gd` was man spürt, `van_cam.gd` Kameras, `skid_marks.gd` Reifenspuren, `dash_figure.gd` Wackelblob. Den Belag liest nur `Van._read_ground()`; `surface_provider` bekommt eine Position und liefert eine Zahl oder eine Resource mit `grip`, `roll`, `bump`.
- **Messen:** `$GODOT --headless --fixed-fps 120 --path . -s tools/drive_bench.gd` (Prüfstand, mit `-- --only bremsen,kreis` in Teilen); Grenzen in `tests/unit/test_van_handling.gd`. `$GODOT --headless --fixed-fps 60 --path . -s tools/drive_test.gd -- "garage>harbor!" --cargo` fährt Strecken der Karte ab, `-- climb` alle Steigungen.
- **Ladung** im fahrenden Van geht relativ zum Laderaum übers Netz (`world/world_sync.gd`), sonst wandert sie bei Mitspielern.
- **Ohne Fahrer** bremst der Van sanft bis zum Stand und hält auch am Hang (`park_brake`, `park_soft` in `van_tuning.gd`, `Van._park_torque()`). Über „Park & Fly“ rollt er frei weiter (`free_roll`, gesetzt von `world/fun/jump_course.gd`). Messen: Prüfstand mit `-- --only aussteigen`.
- **Schäden** (`vehicles/damage/`): Die Trefferliste hält höchstens 10 Treffer, nahe verschmelzen; wer den Van rechnet, meldet, der Host trägt ein. Netze aus Blender sind für Dellen zu grob, deshalb teilt `MeshShaping.refine` im Nebenfaden nur die Kanten rund um einen Treffer. `dents.gdshaderinc` malt Dellen, Kratzer und Risse für `dented_panel`, `dented_glass` und `car_paint`, dieselben Maße stehen in `CarDamage`. Heile Autos behalten ihr gemeinsames Material, verbeulte bekommen eine eigene Fassung (`DentSkin`). Wer eine Scheibe kurz mit einem anderen Material belegt, nimmt `DentSkin.twin()`: So sieht man Risse auch unter Regentropfen (`world/weather/windscreen.gd`).
- **Kosten der Schäden** (1280 × 720, RTX 3080, Median GPU): 28 heile Autos 1,63 ms, alle 28 schwer verbeult 2,31 ms; Van nah heil 2,33 ms, verbeult 2,51 ms.
- **Umfahren** (`world/breakage/`): Bruchstücke (`break_debris.gd`) rechnet jeder für sich. Sie liegen in keiner Kollisionsebene, deshalb bemerken Van, Verkehr und Paketbote sie nicht. Nachzügler und Spielstand bekommen das Buch des Hosts (`break_log.gd`). Der Van bekommt je nach Gewicht des Stücks eine Beule (`BreakHit.dent()`); beim Fahrer meldet `world.wreck.van_struck(point, direction, strength)` jeden Treffer. Effekte `effects/fx_break.gd`, Klänge `tools/build_break_sfx.py`. Die Schilder der Nachbarn haben keine Kollision, sie bremsen den Van nur über `BreakKind.loss`. Die Anwohner sind Deko: Jeder Rechner lässt sie nach Lage und Tempo des Vans springen, nur welches Schild kaputt ist, steht im Buch des Hosts.
- **Anhänger** (`vehicles/trailer/trailer.gd`): Knickwinkel als eigene Drehung, Räder federn. Gerechnet wird nur beim Fahrer, alle anderen folgen dem gesendeten Winkel.
- **Verkehrsautos** (`vehicles/cars/`): 14 Typen in `data/cars/*.tres`, Lacke in `data/paints/*.tres`. Das Aussehen folgt allein aus Typ und Seed (`car_looks.gd`), Schmutz, Beulen und Muster malt `car_paint.gdshader`. Modelle aus `build_cars.py`, `cars_special.py` und `cars_delivery.py` (Postvan) (einzeln mit `--only wagon,tow`), Bausteine in `car_kit.py`, `car_parts.py`, `car_extras.py`. Zubehör steht in `extras` in derselben Reihenfolge wie die `c.extra()`-Aufrufe in Blender. Tagesplan, Höchstzahl, Abstand und Arbeitshalt sind Werte in der `.tres`. Das Netzformat fasst 16 Typen.
- **Verkehr** (`vehicles/traffic/`): `lane_graph.gd` baut Spuren nur aus `RoadNetwork`, `traffic_sim.gd` fährt, `traffic_spawner.gd` verteilt (ohne Szene). `traffic.gd` rechnet beim Host und schickt 15 Byte je Auto fünfmal je Sekunde; `traffic_visual.gd` zeichnet. Einen Wagen mit Ziel schickt `traffic_spawner.send()` los (Weg aus `errand_route.gd`); so kommt der Postvan, siehe „Lieferung“ in `CLAUDE.md`.

## Häuser und Bewohner

- **Leben in den Häusern** (`world/life/`): `story_plan.gd` gibt jedem Gebäude aus dem Seed der Parzelle Haushalt, Hausnummer, Fassade und Fenster. Texte und Merkmale stehen in `stories.gd`, Tagesablauf in `household.gd`, Wege der Bewohner in `errands.gd`. `town_life.gd` zeichnet Fassadenteile, Rauch und Bewohner. Alles ist reine Funktion von Spieluhr und Seed.
- **Fenster** lesen Zimmer und Lichtzeiten aus `window_table.gd` (Shader `room_window.gdshader`, Bilder in `assets/rooms/` aus `build_rooms.py`). Wände zeichnet `house_wall.gdshader`: Putz, Schalung, Klinker oder Schindeln.
- **Neue Geschichte:** Eintrag in `Stories.TABLE` und Zweig in `facade_plan.gd`, Modelle in `build_stories.py`.
- **Gärten:** `world/decor/garden_plan.gd` und `homes_decor.gd`, siehe `CLAUDE.md`.

## Nr. 42 und Schlafen

- **Haus:** `world/house_sync.gd` hält ein Bit je Tür und Lampe, auch im Spielstand. `world.house.beds()` liefert die vier Bettplätze, `world.house.bed_exit(i)` den Platz zum Aufstehen. Einrichtung in `house42_rooms.py`, Bausteine in `house42_kit.py`. Weiter weg als 26 m zeigt `house_panes.gd` flache Zimmer in den Fenstern; viele kleine Farbflächen fasst `HouseMesh.bake()` je Oberfläche zusammen.
- **Doris** ist nur über ihre Tür zu sprechen: Ist sie wach, startet jedes zweite Anklopfen das Gespräch `doris`, sonst kommt eine kurze Antwort.
- **Schlafen** (`world/sleep/`): `sleep_roster.gd` entscheidet, wer liegt, wer zählt und was weckt, `sleep_lapse.gd` den Zeitraffer, `sleep_report.gd` die Zahlen der Karte am Morgen. `blob_sleep.gd` legt den Blob hin (Decke, Mütze, Kamera), `cot_plan.gd` und `cot_stand.gd` stellen die Feldbetten auf, `sleep_view.gd` mit `night_window.gdshader` zeigt den Blick aus dem Fenster, `ui/sleep/` Lider, Uhr und Karte. Modelle: `sleep.glb` aus `build_sleep.py`; die Maße des liegenden Körpers stehen dort und in `blob_sleep.gd`.

## Gespräche und Gefallen

- **Dialoge:** `DialogData` mit Sätzen nach Uhrzeit, Ärger-Stufe und Bedingung. Bewohner heißen wie ihre Geschichte, Leute an Läden `<Ort>_<Tätigkeit>`, in der Stadt `city_<Rolle>`. Gefallen (`FavorData`) stehen als feste Liste in `FavorBook.FILES`.
- **Ablauf** (`core/talk/`): `conversation.gd` Sätze und Antworten, `favor_book.gd` Stand der Gefallen, `favor_views.gd` Telefon und Karte. Der Host führt jedes Gespräch und schickt allen nur den aktuellen Satz (englischer Schlüssel und Werte, übersetzt wird auf jedem Rechner).
- **Uhr:** Bewohner folgen weiter aus der Spieluhr. `TalkClock` hält nur die Uhr der angesprochenen Person an und lässt sie danach 3,5-mal so schnell aufholen, ohne Nachricht und ohne Sprung.
- **Übergabe:** Der Host fragt den Träger (`_hand_over`), der nimmt den Gegenstand aus der Tasche und bestätigt, erst dann gibt es den Dank.
- **Bedingte Sätze:** `kind = HINT` und `need = &"name"` im Dialog, die Bedingung mit `world.talk.conditions[&"name"] = func() -> bool: …` anmelden (eingebaut: `training`, `released`). Der Host prüft sie.
- **Figuren:** `spot.facing(…)` dreht eine Figur zum Spieler. Barkeeper im Casino und Wirt der Bar (`landlord`) schließt `TalkSync._attach_keeper` an. Verkauft wird im Gespräch (`wares` im Dialog `cafe_serve`), gebucht als `cafe`; Kuchen aus `build_treats.py` → `treats.glb`.
- **Katze Nr. 11** ist die Katze aus dem Körbchen in der Garage (Gruppe `FavorFind.PET`): Solange der Gefallen läuft, ist das Körbchen leer und sie sitzt auf dem Rack (`world/talk/favor_find.gd`).
## Varianten

`world/variants/` sucht für alles, was oft vorkommt, Form, Farbe und Größe aus (fest aus Platz und Seed, Nachbarn verschieden, je Umgebung gewichtet). Planer rufen als **letzten** Schritt `Variants.dress()` (Bausatzteile) oder `disguise()` (Deko: `look` wird gezeichnet, `model` behält Maße und Kollision). Neue Variante: Modell in `build_variants.py` oder `build_variants_props.py` und Eintrag in `data/variants/<familie>.tres`. Seltene Formen in der Natur brauchen `far` (Grundform in der Ferne), sonst kosten sie Zeichenaufrufe.

## Stadt, Läden, Land

- **Stadt** (`city_plan.gd`, `city_decor.gd`): Haltestellen, Plätze, Spielplatz, Baustelle, Kleinteile. Nach Kartenänderungen `test_city_plan.gd` laufen lassen.
- **Läden und Stände** (`shops_plan.gd`, `shops_decor.gd`, `shops_life.gd`): Rahmen je Ort mit +Z zur Straße und +X nach rechts. Neue Modelle in `BUILD` der jeweiligen `shops_*.py` eintragen, höchstens 8.000 Dreiecke.
- **Freizeit und Natur** (`outdoor_plan.gd`, `outdoor_decor.gd`, `outdoor_life.gd`, `outdoor_motion.gd`): Schauplätze in `KINDS`, Fundstücke in `FINDS`; ein neuer Schauplatz braucht dort einen Eintrag und in `outdoor_decor.gd` seine Funktion `_<id>`.
- **Industrie und Kühlung** (`industry_plan.gd`, `industry_decor.gd`, `cooling_decor.gd`, `tech_decor.gd`): Höfe, Kühltürme, Notstrom.
- **Rückseiten, Mauern, Parkplätze, Höfe:** `backs_plan.gd` und `backs_decor.gd` Rückseiten von Halle, Händler und Casino, angegeben je Wand als Abstand nach rechts, von der Wand weg und Höhe. `walls_plan.gd` und `walls_decor.gd` Stützmauern (ein Netz je Mauerfeld, Maße aus `RoadStructures.WALLS`) und Staumauer. `parking_plan.gd` und `parking_decor.gd` Stellplätze auf den Pflasterflächen (`ValleyLayout.PAVED`) mit Autos aus dem Verkehr. `yard_plan.gd` und `yard_decor.gd` Außenwände der Garage und Garten hinter Nr. 42. Modelle aus `build_backs.py`, `build_walls.py`, `build_yard.py` und `build_substation.py`. Strahler über Schildern (`SignLamps`) schalten mit den übrigen Außenlampen (`PorchLights.ON` bis `OFF`).
- **Land und Landstraße** (`country_plan.gd`, `country_decor.gd`, `country_life.gd`): Szenen in `SCENES` und `ORDER`, je Szene eine Funktion `_<id>` mit ihren Teilen und bei Bedarf `_more_<id>` für Bewegung, Licht und Boden. Neue Teile brauchen ein Maß in `SIZES` (oder `RUNS`, wenn sie dem Gelände folgen). Modelle aus `build_country_decor.py`, höchstens 8.000 Dreiecke. Die Gruppe sucht als letzte und hält Abstand zu Brücken, Tunneln, Böschungen und fremden Szenen; `test_country_decor.gd` prüft das. Ausgetretenen Boden malt `_patch(…, &"earth")` mit dem Material der Wege (`DecorSpots.paving`).
- **Bauwerke der Karte:** `world/landmarks.gd` (Rathaus, Leuchtturm, Staudamm und Ähnliches), `world/road_structures.gd` (Brücken, Tunnel, Mauern, Treppen), Modelle aus `build_town.py`.
- **Funde** (`world/finds/`): Plätze rechnet jeder Rechner selbst aus Seed und Karte, übers Netz gehen nur Stiche, Schrauben und Entnahmen. Der Host zählt höchstens einen Stich je Spieler alle 0,4 s, mehrere Spieler graben gemeinsam schneller. Die Karte bekommt, wer zuerst E drückt; ist die Hotbar voll, liegt sie vor den Füßen. `world.finds.places()` nennt Orte und Hinweise, `world.finds.hint(n)` einen fertigen Satz; bei jedem zweiten Besuch erzählt ihn ein Bewohner als Gerücht (`TalkSync.rumor_for`). Schwung beim Graben: `actors/blob/dig_swing.gd`, Modelle aus `build_finds.py`. Jeder Schritt außer dem Graben läuft über `FindSync._labor()` (Taste halten, Dauer aus `work_time()`) und zählt auf dem Host. Die Zahlen des Tresors ergeben sich aus dem Seed (`FindLog.digit(i)`), welche schon verraten sind, steht als Bitmaske `known` im Spielstand; wer sie kennt, steht in `FindSync.SECRETS`. Bedingungen für Dialogsätze: `find_<Stelle>` gilt, solange dort noch etwas liegt. Bargeld bucht der Host unter `&"fund"`.
- **Klang im Tunnel:** `world/terrain/tunnel_tube.gd` rechnet, wie tief ein Punkt in der Röhre steckt, `world/tunnel_air.gd` blendet danach einen Hall auf dem Bus „World“ ein und aus. Der direkte Klang bleibt unverändert; es zählt, wo die Kamera steht.

## Begehbare Läden

- **Ablauf:** `StoreSync` (`world.stores`) auf dem Host: `take()` bucht das Stück aus dem gemeinsamen Bestand in den Korb (`StoreShelf.cart`, Preis gilt ab dem Griff) und legt es in Hotbar oder Hände, `put_back()` macht das rückgängig, `pay()` bezahlt alles aus einem Laden auf einmal. Alle 0,2 s schaut der Host nach jedem unbezahlten Stück: in der Schranke piept es, außerhalb von `StorePlan.holds()` geht es zurück ins Regal, ebenso, wenn es verschwunden ist oder alle weggefahren sind. Jede Bitte prüft er auf Abstand (`REACH`).
- **Raumsystem:** Ursprung am Boden in der Mitte der Fassade, innen ist −Z, die Straße liegt bei +Z, Fußboden 5 cm über der Straße. Ein Laden besteht aus `Room` (Wände), `Inside` (Einrichtung), `Lamps`, `Hat` und `Apron` (Verkäufer), die neuen dazu aus `Shell`, `Roof`, `Sign`, `Panes` und `Glow` (ferner Schein hinter den Scheiben). Einrichtung, Schilder, Ware und Lampen blendet `store.gd` aus der Ferne aus.
- **Neue Ware:** `store` am Angebot setzen, id in `StorePlan.GOODS` an die richtige Stelle, Fach mit `s.bay()` in `tools/blender/store_<laden>.py`. Ein Fach ohne freigeschaltete Ware zeigt den Karton „Soon“. `test_store_plan.gd` prüft Fach, Maße, Beschriftung und mit einem Raster, dass ein Blob jedes Fach und die Kasse erreicht.
- **Neuer Laden:** id, Name und Ort in `StoreShelf`, Datei und Waren in `StorePlan`, Verkäufer in `Store.CLERKS` samt `data/dialogs/clerk_<laden>.tres`, Texte in `StoreTexts`, Parzelle mit `_store()` in `town_plan.gd`, Ort in `places.gd`; danach `tools/build_world.gd` und `tools/build_map.gd`.
- **Abziehbilder:** `s.on_floor()` und `s.on_wall()` in den Blender-Skripten nennen Bild, Ort, Größe und Deckkraft, gezeichnet werden sie im Spiel über `Wear.add_all()`. Die Bilder `assets/decals/shop_*.svg` erzeugt `python3 tools/build_store_decals.py`.
- **Bilder:** `--store racklord`, `--store bliss:till`, `--store frostbyte:shelf:2` und `--store blitzbyte:street` stellen den Blob gleich an die richtige Stelle.

## Spiegelungen

- **Zwei Verfahren, eine Textur** (`world/reflect/`): Zweite Kamera und Raytracing füllen dieselbe Textur, die Shader der Flächen (`mirror_glass.gdshader`, `pool_water.gdshader`) merken keinen Unterschied. Geometrie in `mirror_view.gd`, Auswahl und Bildgröße in `reflect_choice.gd` (beide ohne Nodes).
- **Raytracing:** `ray_scene.gd` hält Netze (`ray_mesh.gd`, Arme mit Knochen `ray_skin.gd`, Kabel `ray_cable.gd`, Schrift `ray_words.gd`), Lage und Materialien rund um den Spiegel auf der Grafikkarte, `ray_mirror.glsl` verfolgt die Strahlen und beleuchtet.
- **Schrift und Markierungen im Raytracing:** `Label3D` wird mit `TextMesh` zu Dreiecken (nur nah und groß genug, nichts, was sich zur Kamera dreht). Fahrbahnmarkierungen rechnet `mark()` in `ray_mirror.glsl` ohne das Rauschen des Originals; sie dürfen durchscheinen, dann geht der Strahl dahinter weiter (`cover`). Was fehlt, steht in `RayMaterials.LEFT_OUT`.
- **Himmel im Raytracing:** `ray_sky.gd` ist eine zweite Kamera, die nur den Himmel zeichnet, aus demselben Blick wie die Strahlen. Ein abgelesenes Rundumbild taugt dafür nicht: Die Wolken ziehen im Zenit gut zwei Grad je Sekunde.
- **Was die zweite Kamera spart:** Teuer war nicht das Bild, sondern die Lampenschatten: Jede Kamera malt sie für sich neu. `mirror_lamps.gd` gibt den Lampen im Raum Zwillinge, für die nur Blobs und die Wände Schatten werfen; Lampen nebenan sind aus, solange der Raum zu ist. `mirror_room.gd` begrenzt die Sicht auf den Raum, solange kein offenes Tor und kein Fenster im Spiegelbild liegt, `mirror_pace.gd` lässt jedes zweite Bild aus, wenn man weit weg still steht. Der Aufpreis des Garagenspiegels sank damit von 4,7 bis 6,1 auf 2,2 bis 2,6 ms (D3D12, neben anderer Last). Ein neuer Spiegel in einem Haus setzt `surface.room = MirrorRoom.new(kasten).hole(öffnung, ist_zu)`.
- **Sonne im Spiegel:** Die Engine legt Sonnenschatten um die gerade Blickachse, das schiefe Sichtfeld eines Spiegels liegt daneben. Deshalb hat die Spiegelkamera eigene Zwillinge von Sonne und Mond (`mirror_sun.gd`).
- **Pfützen und nasse Straßen:** `puddle_mirror.gd` legt eine waagerechte Ebene auf die Straße vor der Kamera (Höhe, Ausblenden und Brücken in `puddle_plane.gd`, ohne Nodes), `puddle_view.gd` rendert die Welt von der gespiegelten Kamera darunter und verwischt das Bild ein zweites Mal senkrecht (`puddle_smear.gdshader`). Beides geht als `puddle_sharp`, `puddle_soft`, `puddle_eye` und `puddle_height` an die Böden; `water_image()` in `wet.gdshaderinc` schlägt nach der Richtung des gespiegelten Sehstrahls nach und ersetzt über `RADIANCE` den Himmelsglanz. Pfützen zu weit über oder unter der Ebene und alle anderen Kameras behalten den Himmel. Läuft nur bei Nässe und freiem Blick auf Boden im Freien; `Off` schaltet es ab, `Raytraced` nimmt hier dieselbe zweite Kamera.
## Boden

- **Planung** (`world/ground/`, ohne Nodes): `GroundPlan` beantwortet, welcher Belag wo liegt (`surface_at`) und wie tief ein Schlagloch ist (`dip`); der Van fragt beides ab. `WayPlan` plant Auffahrten, Haus- und Treppenwege und ist die einzige Quelle für die Fahrbahnbreite (`road_half`), `RoadWear` Belagwechsel, Flicken, Risse und Schlaglöcher.
- **Beläge:** `data/surfaces/*.tres` (Farbe, Muster, Haftung), Reihenfolge in `Surfaces.IDS`; neue hinten anhängen.
- **Aussehen:** Gelände (`terrain.gdshader`), Beläge (`paved.gdshader`) und Markierungen (`marks.gdshader`) teilen sich `natural()` in `ground.gdshaderinc`. Deshalb sieht man nicht, wo ein Weg endet und die Wiese anfängt. Neue Flächen im Freien immer als `GroundMesh` mit `GroundLook.paved` bauen, nie einfarbig. Rauschbilder erzeugt `tools/build_ground_textures.gd`.
- **Höhe:** Alles, was auf dem Gelände liegt, fragt `GroundProbe.height`, nie `Terrain3DData.get_height` direkt; das liefert je 2-m-Zelle nur den Wert einer Ecke.
- **Markierungen:** `JunctionPlan.lines(road)` baut die Liste, `RoadBuilder._draw_lines()` malt sie. Wo Schotter auf Asphalt trifft, legt `_spill()` den Auslauf darüber.
- **Prüfen:** `test_ground_plan.gd`, im Prüfstand `tools/drive_bench.gd` das Manöver `schlagloch`. `$GODOT --headless --path . -s tools/ground_check.gd -- --host --no-steam` meldet, wo Gelände durch Straße oder Gehweg ragt.

## Wetter

- **Darstellung** (`world/weather/`): `weather_view.gd` verteilt die Lage an `sky_weather.gd` (Himmel, Dunst, Licht; von `DayNight` aufgerufen), `rain.gd` (Regen und Spritzer), `lightning.gd`, `weather_sound.gd` und `windscreen.gd` (Tropfen und Wischer am Van). Die Haftung bekommt der Van über `van.wet_grip`. Übertragen und gespeichert werden nur Startwert, Hitzewelle und Nässe; eine mit `--weather` festgehaltene Lage kommt nie in den Spielstand.
- **Was trocken bleibt**, messen zwei `ShelterMap`s (nah und fern) mit Strahlen von oben auf Kollisionsebene 1. Ein neues Haus braucht dafür nur ein Dach mit Kollision.
- **Globale Shader-Werte:** `weather_ground` = Nässe, Pfützen, Regen, Wolkendecke (je 0–1); `weather_wind` = Ausschlag (1 = normal), Zusatzzeit, Neigung, vierter Wert frei; `weather_roof`, `weather_roof_far` und `weather_roof_at` = Dachkarten.
- **Wind in Pflanzen:** Böen laufen als Wellen in Windrichtung (5 m/s), nah (bis 60 m) zittert das Laub. Die Verschiebung hängt nur vom Ort ab, damit an verschmolzenen Netzen nichts aufreißt. `wind_sheen()` hellt Gras in der Böe auf, auf dem Boden (`natural()` in `ground.gdshaderinc`) und an den Büscheln; daran sieht man die Wellen ziehen. MultiMeshes bekommen ihre Werte über `Instances.material.callv(PlantWind.material_args(teil))`, verschmolzene Netze je Ecke im UV2 (`PlantWind.weights`) mit dem Material `PlantWind.material()`, das wie „tint“ aussieht. Wer Code auf `Kit.material("tint")` prüft, muss es mitzählen (so in `city_decor.gd`).
- **Wischer:** `WiperL` und `WiperR` sind eigene Teile mit Ursprung am Gelenk, ihre Länge steht auch als `REACH` in `windscreen.gdshader`.
- **Klänge** `assets/audio/weather/` erzeugt `tools/build_weather_sound.py` (in Blender, `-- --check` misst Pegel, Naht und Übersteuern).
## Kreuzungen

- **Planung** (`world/terrain/`, ohne Nodes): `junction_plan.gd` legt je Kreuzung Art, Vorfahrt, Spuren, Breite und Ecken fest, `road_marks.gd` die Linien, `signal_plan.gd` die Ampelphasen aus der Spieluhr, `sign_plan.gd` die Verkehrszeichen. Host und Gast rechnen dasselbe, übertragen wird nichts.
- **Ampeln ohne Strom:** `ValleyLights` meldet dem `SignalPlan` je Kreuzung, ob ihr Ort Strom hat (`set_power()`): dunkles Viertel und Notabschaltung, nicht das Flackern bei Engpass. Ohne Strom sind alle Lampen aus, danach haben erst alle Rot (`RESTART`), dann gilt wieder der gemeinsame Takt. `TrafficSim` behandelt die Kreuzung solange wie vier Stoppschilder: Jeder hält, wer zuerst stand, fährt zuerst (`_is_next()`), wer dahinter keinen Platz hat, hält niemanden auf, und nach `YIELD_MAX` gilt wie überall das Reinlassen.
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

## Strom und Rechenzentrum

- **Netz des Tals** (`ValleyGrid`): Texte der App „Power“ in `core/apps/power_view.gd`. Neue leuchtende Dinge der Stadt brauchen nichts weiter, solange sie Light3D oder Materialien mit Emission nutzen; Ausnahmen mit eigenem Aggregat stehen in `GridGlow.OWN`.
- **Stromverkauf:** Einnahmen `stromverkauf` zählen für Burn und Runway, Strafen `stadtstrafe` nicht. Befehle über `AppCommands.town_power`, Karte „Sell power“ in `ui/garagos/apps/power_sale.gd`, Zahlen dazu `core/apps/town_power_view.gd`, Meldungen `core/apps/town_news.gd`. Stufen in der Welt (`world/town_power/`): 1 Tafel am Umspannwerk, 2 Banner an den Laternen, 3 Tücher am Rathaus, 4 Bühne; Plätze plant `town_party_plan.gd` ohne Szene aus Kartendaten und `DecorSpots`. Schalter `power_switch.gd`, Publikum `party_crowd.gd`, Feuerwerk `fireworks.gd`. Modelle aus `build_town_power.py` → `town_power.glb` („tint“ und „tint_light“ sind Firmen- und Akzentfarbe).
- **Rechenzentrum:** Baustufen `STAGES`, Teile je Stufe `PARTS` und `SITE_PARTS`, Kollision `SOLIDS`, Anhängerplätze `TRAILER_PADS` und Anschluss `FEED_POINT` in `world/datacenter_plan.gd`. Betrieb und Baustellenleben in `datacenter_life.gd`, Leute in `datacenter_crew.gd`, Logo, Bauschild und Lagetafel in `datacenter_signs.gd`. Die Materialien `dc_brand` und `dc_brand2` nehmen die Firmenfarben an. Bilder: `build_datacenter.py -- --bilder <ordner> [name …]`.
- **Schatten in der Halle** wirft nur das unsichtbare Schattennetz (`DatacenterLife.CASTERS` und `DatacenterPlan.shell()`), dazu an der nächsten Lampe Blobs und Van. Jede Bewegung in Reichweite ließe sonst die Schattenwürfel aller vier Lampen neu zeichnen.
- **Gasturbinen** (`world/turbines/`): `turbine_sync.gd` Netz (Knoten „Turbines“), `turbine_unit.gd` ein Stück, `turbine_line.gd` Kabel und Schlauch auf der Federtrommel (Unterklasse von `RackCord`), `fuel_station.gd` Zapfstelle, `turbine_yard.gd` Verleih, `turbine_plan.gd` alle Plätze. Karte im Laptop `ui/garagos/apps/power_turbines.gd`, Texte `core/apps/turbine_view.gd`. Modelle aus `build_turbines.py`, Klang aus `tools/build_turbine_sound.py` (beide in Blender).
- **Sonne, Wind, Batterien** (`world/renewables/`): `solar_farm.gd`, `wind_park.gd`, `battery_yard.gd` und `mop_hand.gd` (Fensterwischer). Karte der App „Power“ `ui/garagos/apps/power_renewables.gd`, Texte `core/apps/renewables_view.gd`. Modelle aus `build_renewables.py` → `renewables.glb` und `mop.glb`. Balancing mit eigenem Strom: `tools/measure_balance.gd -- --green`.
- **Leitung vom Solarfeld** (`solar_line_plan.gd` ohne Nodes, `solar_line.gd`): Umspannplatz am Nordzaun, 20 Masten aus dem Bausatz, Seile bis zum mittleren Portal des Umspannwerks. Sie steht von Anfang an bereit und wird sichtbar und fest, sobald die Quelle „solar“ Reihen hat; ein Mast wartet mit der Kollision, solange dort jemand steht. Neue Masten am Weg: Ecken in `WAY` ändern, `test_solar_line.gd` prüft Straßen, Bäume, Wasser, Rotoren und Durchhang.
- **Batterien am Rechenzentrum:** eigene Quelle `core/sim/sources/battery_dc.gd` (dieselben Container, Zahl der Plätze `dc_units` in `renewables.tres`), Plätze in `dc_battery_plan.gd`, gezeichnet von einem zweiten `BatteryYard`. Nachts laden sie nur mit dem, was das Umspannwerk frei hat (`ValleyLink.spare_kw()`): Acht Container zögen sonst so viel wie das ganze Tal.
- **Kraftwerk „Valley Atomic“:** Maße, Kollision, Zaun und Gerüst in `power_station_plan.gd`, Farben und Zustände in `power_station_look.gd`, Schriften in `power_station_signs.gd`, Klang in `power_station_sound.gd` (Schleifen aus `tools/build_power_station_sound.py`). Alle Teile teilen sich einen Shader mit der Farbnummer im UV, alt und neu mischt der Regler `fresh` je Bauabschnitt. `test_power_station.gd` läuft alle Wege in Ruine, Baustelle und Betrieb ab.
- **Kraftwerk hochfahren:** Karte `core/apps/plant_view.gd` und `ui/garagos/apps/plant_card.gd` (App „Power“ und Aushang am Tor), Meldungen `core/apps/plant_news.gd`, Ereignisse `plant_*`. Bots `minigames/reactor/startup_bot.gd`, Anzeigen `ui/reactor/`. Ein laufender Versuch wird nicht gespeichert.
## Casino

`world/casino.gd` (Raum, Licht, Kollision, Barkeeper) steht auf `TownPlan.CASINO`, `casino/slot_machine_visual.gd` animiert einen Automaten und kennt keine Regeln: `spin(stops, win)` bekommt das fertige Ergebnis vom Host. Modelle aus `build_casino.py`. `casino/baked_mesh.gd` fasst Farbflächen zusammen; Teile, die ihr Material wechseln, davon ausnehmen.

## Bar und Minispiele

- **Bar „The Stand-up“** (`world/bar.gd`): Modell aus `bar_house.py`, `bar_room.py` und `bar_darts.py` → `bar.glb`. `BarCounter` nimmt die Kästen für Theke und Barkeeper; der Host bedient am nächsten Tresen in Reichweite (`BarCounter.serving`). Drittes Whiteboard: `Bar.BOARD`.
- **Dart** (`minigames/darts/`): `dart_board.gd` Felder, `dart_match.gd` 301 auf `MatchState`, `dart_aim.gd` Schwanken und Atem, `dart_lane.gd` Bahn und Flug, `dart_records.gd` Bestmarken. In der Welt `darts_corner.gd` Bild, `dart_hand.gd` Wurfhand, `dart_item.gd` Pfeil in der Hand (kein Gegenstand im Inventar), `dart_bot.gd` Bot, HUD `ui/dart_readout.gd`. Der Host prüft Zug, Abstand und Takt; Tafel und Scheibe zeigen den Stand erst, wenn der Pfeil angekommen ist. Die Ringe stehen in `dart_board.gd` und `bar_darts.py`, ein Test vergleicht sie.
- **Praktikanten-Hut** (`world/fun/intern_sync.gd`, `world.intern`): Wer beim Dart oder Billard verliert oder mitten in der Partie aussteigt, trägt ihn fünf Minuten, eine gewonnene Partie erlöst früher. `LoserWatch` liest den Verlierer aus dem `MatchState`, `InternRoster` führt die Uhr (beide in `minigames/`, ohne Nodes). Er liegt nur über dem eigenen Hut: Was ein Blob aufhat, sagt `world.intern.hat_of(id)`, was er sich ausgesucht hat, weiter `Net.player_hat(id)`. Hüte in `data/hats/given/` stehen nicht im Kleiderschrank. Modell aus `build_intern_hat.py`, Schrift und Schwanken `actors/blob/intern_hat.gd`. Ansehen: `--hat intern` (mit `--dummy` auch der Test-Blob).
- **Billard** (`minigames/pool/`): `pool_table.gd` Kugeln, Banden, Taschen und die Spielarten (`GAMES`: `short`, `eight`, `nine` mit Kugelzahl, Aufbau und entscheidender Kugel; sie steht samt Volle/Halbe im übertragenen Stand), `pool_rules.gd` Wertung je Spielart, `pool_bot.gd` Gegner, `pool_match.gd` Partie auf `MatchState`. In der Welt (`world/fun/`) `pool_view.gd` Tisch (Ursprung am Boden in der Mitte, lange Seite entlang X), `pool_player.gd` Kamera und Eingabe, `pool_arms.gd` Hände am Queue, `pool_regular.gd` Figuren der Stammgäste, Anzeige `ui/pool_panel.gd`. Modell aus `build_pool.py` → `pool.glb`, Klänge sind echte Aufnahmen (`pool_*.ogg`, geschnitten von `tools/cut_pool_sfx.py`, Quellen in `assets/audio/CREDITS.md`); fehlt eine, spielt der gerechnete Klang aus `tools/build_pool_sfx.py`.
- **Pitch & Guess** (`minigames/pitch/`, `world/fun/`): je Thema mindestens acht Begriffe mit höchstens 20 Zeichen (`PitchDeck`), Skizzen des Bots in `pitch_sketches.gd`. Läuft an jedem Board aus `BoardSync.boards`; `Whiteboard.artist` sagt, wer gerade malen darf, `PitchTable.original()` liefert dem Spielstand das alte Bild. `pitch_fest.gd` Klang und Konfetti, `pitch_ghost.gd` macht den Zeichner vor dem Board durchscheinend, Karte `ui/pitch_card.gd`.
## Oberflächen

Struktur (Putz, Holz, Beton, Metall, Stoff) liegt als graue, nahtlose Kachel in `assets/surfaces/` (erzeugt von `tools/build_surfaces.gd`) und als `SurfaceData` in `data/finishes/`. `ModelLib.surface()` legt sie über die Farbe eines Materials. Gebrauchsspuren sind Abziehbilder aus `assets/decals/`, gesetzt über `world/decor/wear.gd`.

## Paketbote und Rollen

- **Bote:** hält den eigenen Blob auf und schiebt ihn, gibt aber nach, wenn man mit dem Rücken zu Wand oder Auto steht. Deko ohne Kollision macht seinen Weg teuer statt zu (`CourierPath.soften`); neue Stücke ohne Kasten in `SOLIDS` melden `HomesDecor` und `YardDecor` von selbst. Zurück steigt er an der ersten erreichbaren Tür ein (`world/courier_exit.gd`); kommt er nirgends hin, verschwindet er erst, wenn niemand hinsieht. Ob er irgendwo hinkommt, sagt `CourierPath.reachable()` für alle Zellen auf einmal; das ist billiger als eine Wegsuche je Platz.
- **Rollen:** `ui/kit/wheel_scroll.gd` versteht Mausrad, feine Räder unter Windows und Trackpad-Gesten vom Mac, waagerecht, sobald `horizontal_scroll_mode` an ist. Gesten im Laptop reicht `world/laptop.gd` weiter. Die Karte (`ui/phone/map_view.gd`) verschiebt man mit zwei Fingern oder gedrückter Maus.
## Gamepad

Alles in `core/pad/`. Die Spiellogik kennt nur Eingaben (`use`, `interact` …), nie Knöpfe eines Pads.

- **Belegung:** `pad_map.gd` hält Knopf und Achse je Eingabe, dazu Namen (Xbox) und Icons (PlayStation), ohne Nodes. `CONTEXTS` sagt, welche Eingaben gleichzeitig gelten; ein Test prüft, dass sich darin nichts doppelt.
- **Gerät:** `input_device.gd` merkt sich das zuletzt benutzte Gerät, seine Nummer und Marke und meldet jeden Wechsel mit `changed`. Drift und Zittern schalten nicht um (`STICK_WAKE`, `MOUSE_WAKE`).
- **Verbindung:** `pad_rig.gd` ist das letzte Kind der Wurzel und sieht jedes Ereignis zuerst. Gehört die Maus dem Spiel, werden R2 und L2 zu `use` und `aim` (`pad_latch.gd`); ist sie frei, ist immer genau ein Knopf ausgewählt. Für die Oberfläche ist die Auswahl eine unsichtbare Maus: Sie bekommt gewöhnliche Mausereignisse mit der Gerätenummer `InputDevice.OWN`. Gesten gehen direkt an das Fenster, denn über `Input.parse_input_event` stellt Godot 4.8 sie zweimal zu. Wird ein benutztes Pad abgesteckt, öffnet sich die Pause.
- **Umsehen:** `pad_look.gd` rechnet Totzone, Kurve und Beschleunigung, `Blob` nimmt das Ergebnis wie eine Mausbewegung.
- **Auswahl:** `pad_frame.gd` zeichnet den Rahmen, `pad_targets.gd` sammelt, was anklickbar und nicht verdeckt ist, `pad_nav.gd` sucht das Ziel des Steuerkreuzes, `pad_repeat.gd` wiederholt gehaltene Richtungen. Ein neues Fenster braucht dafür nichts; will es ○ selbst behandeln, kommt es in die Gruppe `PadRig.BACK` und bekommt `pad_back()`, ein eigener Viewport wie der Laptop in `PadRig.AREA`, ein Fenster mit Reitern in `PadRig.TABS` (`pad_tab()`). Kommt in einer Richtung kein Knopf mehr, rollt das Steuerkreuz weiter. Der rechte Stick rollt die Seite um die Auswahl, von einer Leiste ohne Balken aus (Apps im Laptop) die größte.
- **Umlegen:** `core/key_binds.gd` hält die eigenen Tasten, `PadMap.remapped` und die InputMap folgen daraus. In Menüs gelten fest `PadMap.MENU` und `MENU_ACTIONS`. Für die Aufnahme einer Taste bekommt `PadRig.catch` jedes Ereignis zuerst.
- **Texteingabe:** `pad_keyboard.gd` (Anzeige) und `pad_keys.gd` (ohne Nodes) öffnen sich, wenn man mit dem Pad ein `LineEdit` anklickt.
- **Hinweise:** `key_text.gd` ersetzt Tasten in fertigen Sätzen, Ausnahmen stehen in `SENTENCES`. `pad_font.gd` baut beim ersten Gebrauch aus den SVG-Dateien eine Schrift mit farbigen Glyphen, deshalb stehen die Icons in jedem Label und in `draw_string`. Jedes Icon gibt es darin zweimal, das zweite Mal mit hellem Rand für dunklen Grund (`ON_DARK`). `ui/kit/key_cap.gd` zeichnet einzelne Tasten.
- **Trigger:** `trigger_modes.gd` beschreibt sieben Modi (ohne Nodes), `trigger_feel.gd` schickt sie an das Modul `addons/dualsense_triggers/` (nur macOS). Bisher nutzt sie nur die Demo „Trigger lab“ (Hauptmenü oder `--trigger-lab`); sie bekommt die Knöpfe roh, solange ruht `PadRig` (`PadRig.raw`).
- **Ansicht im Van:** `van_outside` in `fx_settings.gd` merkt sich, ob man zuletzt von außen geschaut hat; `Blob._look_behind()` unterscheidet R3 antippen und halten.
- **Vibration:** `rumble.gd` (`tick`, `thump`, `hit`), Stärke in den Einstellungen (`rumble` in `fx_settings.gd`), `Fx` löst sie beim Kamerawackeln mit aus.
- **Ansehen ohne Gerät:** `--pad ps` oder `--pad xbox`.

## Effekte, Klang, Musik

- **Effekte** (`effects/`): auslösen mit einer Zeile `Fx.…` (`fx.gd`), Bausteine in `fx_stage.gd`, Teilchen in `fx_particles.gd`, Bildschirmebene `fx_overlay.gd`. `fx_watch.gd` erkennt Schritte, Aufprall, Rack, Tore und Strom aus gespiegelten Zuständen, ohne Netzbefehle. Wie groß ein Ereignis gefeiert wird, steht in `milestones.gd`. Effekte ändern nie den Spielzustand; headless gibt es sie nicht.
- **Klänge** (`core/sfx.gd`): `assets/audio/<name>[_2…].ogg` geht vor `.wav`. Die `.wav` rechnet `tools/build_sfx.py` (in Blender).
- **Musik:** `core/music_director.gd` wählt die Stimmung, `core/music_facts.gd` liefert die Fakten aus der Welt, Autoload `core/music.gd` spielt. Läuft auf jedem Rechner für sich. Neues Stück: Datei nach `assets/audio/music/`, Eintrag in `data/music/`. Fehlende Dateien werden übergangen; `enabled = false` im Eintrag nimmt ein Stück heraus, ohne die Datei zu löschen. Bisher liegt nur die Kneipenmusik der Bar bei: zwei Stücke aus `tools/build_pub_music.py` (Noten im Skript, Instrumente gerechnet, `-- --check` misst Lautheit, Spitzen und Naht). Sie hört auf, wenn man die Bar verlässt (`MusicDirector.INDOORS`); ohne eigenes Stück gilt dort die Stimmung des Casinos.
