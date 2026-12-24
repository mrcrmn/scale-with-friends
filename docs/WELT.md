# Etappenplan: 3D-Welt „Valley County“

Ziel laut GDD (Spielwelt und Fortbewegung): eine zusammenhängende, stilisierte Region von etwa
2 × 2 km, die man zu Fuß und mit Fahrzeugen erkundet. Heute steht alles auf einer flachen Kiste von
200 × 200 m mit einer Straße. Die Welt ist fertig, wenn alle sechs Zonen aus dem GDD über Straßen
erreichbar sind, die heutigen Orte (Garage, Händler, Gewerbehalle) darin ihren Platz haben und die
Fahrt zwischen ihnen Spaß macht.

Jede Etappe endet mit grünem `tools/check.sh`, GUT-Tests für die neue Logik und einem Blick ins Spiel.

## Grundsätze

- **Boden mit Terrain3D** (GDExtension, `addons/terrain_3d/`). Höhen und Farben entstehen nicht von
  Hand im Editor, sondern aus einem Generator (`tools/build_terrain.gd`), der aus einer testbaren
  Beschreibung der Karte (`ValleyLayout`, RefCounted) die Terrain-Daten nach `world/terrain/data/`
  schreibt. So bleibt die Karte reproduzierbar und im Git nachvollziehbar.
- **Stil bleibt „Soft Toy Tech“:** Pastellfarben über die Farbkarte von Terrain3D statt
  Fototexturen, weiche Hügel, keine scharfen Kanten.
- **Bebaute Flächen sind exakt eben** (Höhe 0 bzw. eine feste Plateauhöhe), damit Gebäude, Racks und
  lose Kisten nicht rutschen. Gelände formt sich nur dazwischen.
- **Netzwerk:** Das Gelände ist statisch und liegt bei allen Spielern gleich auf der Platte. Es wird
  nichts übertragen.
- **Modelle aus Blender** (per MCP) für größere Gebäude, als `.glb` in `assets/models/`. Kleinkram
  bleibt aus Primitiven (`core/shapes.gd`).

## Karte (erster Entwurf, Ursprung = Garage)

Den heutigen Stand mit Höhen, Straßen und Fahrzeiten beschreibt Etappe 6.

| Zone | Lage | Gelände |
| --- | --- | --- |
| Wohngebiet | Mitte (heutige Straße) | eben, Gärten, Bäume |
| Gewerbegebiet | Westen | eben, große Parkplätze |
| Industriegebiet und Umspannwerk | Nordwesten | Plateau, breite Straßen |
| Logistikzentrum und Hafen | Süden am See | Kaimauer, Hallen |
| See und Fluss | Südosten | Senke mit Wasser, Fluss nach Süden |
| Wüste und Freiflächen | Nordosten | trockenes Hochland, Sandfarben |

Rundherum steigen Hügel an und begrenzen die Karte auf natürliche Weise.

## Etappe 1: Terrain3D als Boden ✅

Erledigt: Terrain3D 1.1.0 (nur Desktop-Binaries), `world/terrain/valley_layout.gd` mit Tests,
`tools/build_terrain.gd` schreibt 16 Regionen à 256 Punkte (2 m Abstand, 2048 m Kantenlänge,
5,4 MB) nach `world/terrain/data/`, Kollision für das ganze Gelände (`FULL_GAME`), Kombi kennt Sand.
Farbkarte wird linear gespeichert, sonst wirken die Pastelltöne ausgewaschen. Export geprüft für
macOS und Windows (Preset „Windows“, D3D12, Gelände und Steam-DLLs im Build).

- Terrain3D installieren, Export (macOS, Windows, Linux) und headless Start prüfen.
- `ValleyLayout`: Höhe und Bodenart für jeden Punkt der Karte (ebener Kern, Hügel, Seesenke,
  Wüstenplateau); GUT-Tests, dass bebaute Flächen eben bleiben und die Ränder ansteigen.
- Generator schreibt Höhen- und Farbkarte, `world.gd` ersetzt die 200-m-Kiste durch das Terrain.
- Kollision mit Jolt prüfen: Blob läuft, Kombi fährt über Hügel, Kisten bleiben liegen.
- `surface_at` kennt Gras, Asphalt und Sand (Kombi rutscht im Sand mehr).

## Etappe 2: Straßennetz ✅

Erledigt: `world/terrain/road_network.gd` (RoadNetwork, RefCounted, mit Tests) beschreibt fünf
Straßen als Punktlisten: Main Street (Gewerbegebiet bis Ortsausgang Ost, auf der Linie der alten
Straße), Birch Road (kreuzt sie, Vierer-Kreuzung), Lakeshore Road (Fortsetzung zum Hafen am
Westufer des Sees), Mesa Road (aufs Wüstenplateau) und Mill Road (zum Industrie-Plateau). Ecken
werden mit Chaikin gerundet, das Höhenprofil folgt dem Gelände geglättet, bleibt in ebenen
Flächen exakt auf deren Höhe, steigt höchstens 8 % (davor ein Damm) und trifft an Kreuzungen die
Höhe der Hauptstraße. `ValleyLayout.height` ebnet das Gelände darunter und rundet die Böschung ab
(breiter, je größer der Höhenunterschied); Landstraßen bekommen einen Kiesstreifen in der
Farbkarte. `world/road_builder.gd` baut Fahrbahn, Mittel- und Randlinien, Bordsteine (Ort) und
Schilder: Straßennamen oben auf dem Mast, gelbe Wegweiser mit Ziel und Entfernung, Text über
`Label3D` und `tr()`. Die Reifen erkennen Asphalt über `RoadNetwork.on_road`.
Neue Straßen: Eintrag in `RoadNetwork.ROADS` (nach der Straße, an der sie beginnt), dann
`tools/build_terrain.gd` laufen lassen.

- Straßen als Daten (Punkte und Breiten), daraus Fahrbahn-Meshes, Bordsteine und Mittellinien.
- Der Generator ebnet das Gelände unter jeder Straße und rundet die Böschungen ab.
- Kreuzungen, Kurven, eine Landstraße zum See und eine zur Wüste.
- Straßenschilder ohne eingebackenen Text (Text über `Label3D` und `tr()`).

## Etappe 3: Zonen und Orte ✅

Erledigt: `world/terrain/town_plan.gd` (TownPlan, RefCounted, mit Tests) legt fest, wo was steht.
Der Händler „Blitzbyte“ steht im Gewerbegebiet an der Südseite der Main Street (x -300), die
Gewerbehalle gegenüber auf eigener Parzelle (x -345); von der Garage sind es rund 300 m Fahrt.
Dazu kommen 78 Kulissen-Parzellen: Häuserzeilen an Main Street und Birch Road, im Gewerbegebiet
leere Hallen, Büros und das Café „Bean There“, auf dem Industrie-Plateau Fabriken, Schornsteine
und das Umspannwerk mit Strommasten bis ins Gewerbegebiet, am Hafen drei Containerbrücken,
Containerstapel und Lagerhallen, in der Wüste ein Diner mit Wasserturm. Die Tests prüfen, dass
jede Parzelle eben steht, keine Straße berührt und sich nichts überlappt.
Drei Parzellen haben die Art `store`: Trattoria RackLord (Main Street, x -268), Frostbyte (Main Street,
x -308) und DIY Bliss (Birch Road, x -386). Dort baut `world/stores/store.gd` ein begehbares Haus statt der
Kulisse; `_store()` in `town_plan.gd` würfelt trotzdem weiter mit, damit alles andere stehen bleibt.

Gebäude entstehen aus einem Bausatz in Blender (`tools/blender/build_kit.py`, über das
Blender-MCP oder `blender -b -P` ausführen) mit 19 Teilen im 3-m-Raster: Wände mit Fenster, Tür und
Schaufenster, Satteldach, Giebel, Markise, Hallenwände mit Rolltor, Container, Kran, Trafo,
Strommast, Zaun, Wasserturm, Schornstein. Export nach `assets/models/kit.glb`. `world/kit.gd` ordnet
die Blender-Materialien der Palette zu; Flächen mit „tint“ nehmen die Farbe je Gebäude.
`world/scenery.gd` setzt die Teile zusammen und zeichnet gleiche Teile einer Zone als eine
MultiMesh; jedes Gebäude hat eine einfache Kastenkollision.

Lieferungen: Pakete aus dem Großhandel der Halle stellt der Kurier jetzt vor das Hallentor (die
Bestellung merkt sich ihren Standort). Abholware wartet beim Händler auf 32 Plätzen in der
Abholzone; vorher landete sie ab dem zehnten Stück im Laden. Lieferzeiten bleiben in Spielstunden
(Katalog in `data/sites/`), unabhängig von der Strecke; neu ist die Fahrt selbst (rund 300 m).
Alte Spielstände ziehen beim Laden mit um: Gegenstände in der alten Halle oder beim alten Händler
wandern an den neuen Ort (`TownPlan.moved`).

- Heutige Orte bekommen ihren Platz: Händler ins Gewerbegebiet, die Gewerbehalle an eine eigene
  Parzelle. Fahrtzeiten für Lieferungen und Kurier neu abstimmen.
- Kulissen für jede Zone: Nachbarhäuser, Café, leere Hallen, Umspannwerk, Kräne am Hafen.
- Gebäude aus Blender, gemeinsamer Bausatz (Wände, Dächer, Fenster) für Abwechslung.

## Etappe 4: Natur und Wasser ✅

- Bäume, Büsche, Steine und Kakteen über den Instancer von Terrain3D (MultiMesh, schnell).
- See und Fluss mit Wasseroberfläche (Terrain3D bringt ab 1.1 ein Wasser-Mesh mit).
- Weite Sicht: Nebel, Detailstufen, Schatten auf Distanz abgestimmt.

Umgesetzt:

- `world/terrain/nature_plan.gd` verteilt rund 8 600 Stück Natur reproduzierbar per Seed, also
  ohne Netzwerkverkehr: Wäldchen nach Rauschen auf den Wiesen, Nadelwald und Felsen am Rand,
  Kakteen und Sandstein in der Wüste. Frei bleiben Straßen, Wasser, Parzellen, Gewerbe,
  Industrie und Hafen; im Wohngebiet stehen nur vereinzelte Gartenbäume.
- Abweichung vom Plan: Statt des Terrain3D-Instancers zeichnet `world/nature.gd` eigene
  MultiMeshes je 256-m-Kachel und Art. Die Verteilung liegt so als testbare Daten vor, und jede
  Art hat eine eigene Sichtweite (Büsche 320 m, Bäume bis 1 100 m, weich ausgeblendet).
  Stämme, Kakteen und große Steine haben Kollision über den PhysicsServer (ein Körper je Kachel).
- Die Modelle (Laub- und Nadelbaum, Busch, Stein, Kaktus) gehören zum Blender-Bausatz
  `kit.glb`; Laub und Steine färbt jede Instanz selbst ein, Stämme nutzen das neue Material `wood`.
- Hafenbecken (`ValleyLayout.BASIN`): Bucht vom See bis an die Nordkante des Hafens, 6 m tief,
  mit Kaimauer und Pollern aus `Scenery._quay`. `water_weight` fasst See, Fluss und Becken zusammen.
- `world/water.gd` legt ein Netz aus 8-m-Zellen nur über das Wasser (das installierte Terrain3D 1.1
  bringt kein Wasser-Mesh mit). Der Shader `water.gdshader` färbt nach Tiefe, malt Schaum am Ufer und bewegt
  Wellen und Glanz. Rund um die Kamera hebt er die Fläche wirklich: Die Höhe rechnet `world/boats/waves.gdshaderinc`,
  dieselbe Funktion wie `waves.gd` für Boote und Schwimmer. Vier Anteile je Ort (See, Fluss, Hafen, Ufer) dämpfen sie.
- Anlegestellen (`world/boats/harbor_plan.gd`): „Moor's Law Marina“ (x 634, z 592 bis 662, mit dem Van bis an die Kaimauer),
  „Peer-to-Pier“ am Westufer des Sees (334, 376) und „Upstream Landing“ am Fluss (12, 326). Deko und Natur halten
  `HarborPlan.LAND` frei. Tonnen, Ankerplätze und die Strecken des Bootsverkehrs stehen in `fleet_plan.gd`.
- Ferne: Tiefennebel der Umgebung ab 180 m mit Luftperspektive (nimmt die Himmelsfarbe an, auch
  in der Dämmerung). Der Sonnenschatten hat vier Kaskaden bis 220 m.

## Etappe 5: Orientierung ✅

- Karten-App im Telefon mit eigenem Standort, Mitspielern und Zielen.
- Wegweiser an Kreuzungen, Markierung für Lieferungen.
- Leistung prüfen: zwei Spieler, Kombi in voller Fahrt, keine Ruckler beim Nachladen.

Umgesetzt:

- `world/terrain/places.gd` sammelt die benannten Orte (Garage, die vier Läden, Unit 7, Bean There,
  Mesa Diner, dazu die drei Anlegestellen) und Gebiete (Residential, Business Park, Industrial Park, Harbor, Desert, Lake).
- Kartenbild `assets/map/valley_map.png` (1024², 2 m je Pixel) aus `world/terrain/map_painter.gd`:
  ruhige Flächenfarben mit Schummerung, Wasser, Bäume als Tupfer, Straßen und Gebäude. Es wird
  gebacken, weil eine Million Höhenabfragen den Spielstart um 15 s verlängern würden:
  `tools/build_terrain.gd` malt es am Ende mit, `tools/build_map.gd` nur das Bild.
- Karten-App im Telefon (`ui/phone/map_view.gd`): folgt dem eigenen Blob (Pfeil in
  Blickrichtung), zeigt Mitspieler in ihrer Farbe mit Namen, den Kombi, das Ziel des nächsten
  Schritts und angekommene Lieferungen, dazu Maßstab und Nordpfeil. Drei Zoomstufen über Mausrad
  oder Knöpfe; darunter eine Liste mit Ziel, Lieferungen und Orten nach Entfernung.
- Wegweiser (`world/terrain/signposts.gd`): Das Straßennetz wird zum Graphen aus Kreuzungen,
  Straßenenden und Zielpunkten. Jede Ausfahrt einer Kreuzung zeigt die Ziele, die man über sie
  am schnellsten erreicht, mit Entfernung auf der Straße (bis zu zwei je Richtung, alle an
  einem Mast). Ziele unter 60 m stehen nicht drauf.
- Lieferungen: `AppViews.arrived` fasst angekommene Bestellungen je Ort zusammen (Abholzone bei
  Blitzbyte, vor der Garage, vor Unit 7). Der GoalTracker löst sie auf Weltpunkte auf; das HUD
  zeigt dort einen blauen Marker (Paket bzw. Auto für Abholungen), die Karte ebenso.
- Leistung: `--perf <s>` misst die Frame-Zeiten (FrameStats) und nennt die längsten Frames mit
  Ort. `--drive` lenkt jetzt mit einem Autopiloten (`vehicles/kombi/road_pilot.gd`) die nächste
  Straße entlang. Messung auf dem Entwicklungsrechner, zwei Instanzen (960×540), Host fährt
  von der Garage über Main Street und Lakeshore Road bis zum Hafen (bis 86 km/h), Gast als
  Beifahrer: beide 75 fps (Bildwiederholrate), längster Frame 19 ms, kein Ruckler über 33 ms.
  Nachgeladen wird nichts: Terrain3D, Natur und Kulissen liegen ab Start im Speicher, die
  Natur blendet nur über Sichtweiten ein und aus.

## Etappe 6: Karte mit Höhen ✅

Aus der flachen Ebene ist eine Stadt am Hang geworden, dazu ein Straßennetz aus Rundkursen und je
Zone eine eigene Silhouette. Kartenbild: `assets/map/valley_map.png`. Garage, Main Street davor,
Blitzbyte und Unit 7 stehen unverändert auf Höhe 0.

### Zonen

| Zone | Höhe | Charakter | Wahrzeichen |
| --- | --- | --- | --- |
| Unterstadt (Garage, Main Street, Birch Road) | 0 m | Gärten, Park mit Teich und Pavillon | Freitreppe „The Hundred Steps“ genau gegenüber der Garage |
| Altstadt | 7, 14 und 21 m | drei Terrassen mit Stützmauern, enge Zeilen, Marktplatz | Rathaus mit Uhrturm (die Uhr geht), Aussichtsplatz mit Fernrohren |
| Gewerbegebiet | 0 m | Hallen, Büros, Café, Tankstelle | Blitzbyte und Unit 7 |
| Industrie | 12 m | Plateau, Fabriken, Umspannwerk, Rechenzentrum | Kraftwerk „Valley Atomic“ mit Kühltürmen, Schornsteine |
| Stausee und Kamm | 21 bis 36 m | Memory Leak Dam mit Wasserfall, Ridge Road | Staumauer, fünf Windräder |
| Wüste | 32 m | Tafelberg mit Schlucht, Solarfeld, Diner | Felsbogen über der Mesa Road |
| Hafen und See | 1 m | Kai, Container, Mole | Leuchtturm (dreht nachts), Schrägseilbrücke |
| Forst im Südwesten | 0 bis 11 m | dichter Wald, Schotter | Timber Trail |

### Straßen

Von 31 Kreuzungen haben drei eine Ampel, eine ist ein Kreisverkehr. Im Wohnhang gilt rechts vor links,
sonst Vorfahrt achten oder Stopp. Kleinere Ampelkreuzungen blinken von 23:00 bis 5:30 gelb.

Zwanzig Straßen, 31 Kreuzungen; jedes Straßenende mündet in eine andere Straße (Ausnahme: die Mole
am Leuchtturm). Hauptwege steigen höchstens 8 % (Viaduct Road 9 %), Abkürzungen beißen mehr:

- **Easy Street** (16 %): gerade den Berg hinauf, über alle drei Terrassen. „It isn't.“
- **Winding Way** (7 %): dieselbe Höhe in weiten Bögen, führt über den Tunnel der Lakeshore Road.
- **Snake Lane** (9 %): Serpentine von der Altstadt hinunter zum Fluss, Anschluss an den Towpath.
- **Viaduct Road** (9 %): vom Marktplatz auf sechs Bögen über Fluss und Towpath zum See.
- **Dam Road** (11 %) über die Staumauer, **Ridge Road** (11 %) auf dem Kamm bis zur Wüste.
- **Rattlesnake Trail** (15 %, Schotter): Abkürzung auf den Tafelberg. **Timber Trail** (13 %, Schotter):
  durch den Forst vom Gewerbegebiet zum Viadukt. Auf Schotter ist der Grip schlechter.
- **Sunrise Road** (8 %): östlicher Bogen zwischen Wüste und Hafen mit Schrägseilbrücke.
- Auf der zweiten Terrasse steht „Park & Fly“: eine Sprungrampe, die ihren Namen verdient. Gemessen wird bei der
  „Park & Fly Open“; die Schneise dahinter (`TownPlan.JUMP`) bleibt frei von Laternen und Möbeln.
- Am Westufer des Sees liegt der Bogenplatz „Moving Targets“ (`TownPlan.ARCHERY`, Zufahrt von der Lakeshore Road):
  Geschossen wird nach Osten auf den See hinaus, die Schussbahn bleibt frei von Natur und Möbeln.
- Zwischen den Lagerhallen am Business Park rollt der Verein der Entlassenen Bürostühle („Rolling Release“,
  `TownPlan.CURLING`): Unterstand mit 15 m langer Bahn, Zufahrt von Norden, Container am Ende im Süden. Die Parzelle ist `CURLING_LOT`.
- Vor dem Mesa Diner steht der Pfannkuchenturm „Full Stack“ (`TownPlan.STACK`): Podest mit Drehteller, Gittermast und
  Rekordtafel, zur Straße hin Hocker und Lichterketten. Die Parzelle ist `STACK_LOT`, der Weg zur Tür des Diners bleibt frei.

### Fahrzeiten

Gemessen mit `tools/drive_test.gd`: echter Van mit Fahrphysik, Gelände und Brücken, Autopilot mit etwa
45 km/h im Ort und 60 km/h über Land, vom Stand bis zum Stand. „Beladen“ = acht Serverkisten (264 kg);
auf allen Fahrten blieben alle acht an Bord.

| Strecke | Soll | Weg | leer | beladen | anderer Weg | leer |
| --- | --- | --- | --- | --- | --- | --- |
| Garage → Blitzbyte | 30–50 s | Main Street | 26 s | 26 s | Birch Road, Depot Lane | 43 s |
| Garage → Unit 7 | 30–50 s | Main Street | 29 s | 30 s | Birch Road, Depot Lane | 47 s |
| Garage → Industrie | 60–90 s | Main Street, Mill Road | 72 s | 73 s | Dam Road | 89 s |
| Garage → Rechenzentrum | 60–90 s | Dam Road | 78 s | 79 s | Mill Road | 79 s |
| Garage → Hafen | 80–110 s | Lakeshore Road (Tunnel) | 80 s | 81 s | Easy Street, Viaduct Road | 82 s |
| Garage → Logistik | 80–110 s | Lakeshore Road (Tunnel) | 82 s | 83 s | Easy Street, Viaduct Road | 83 s |
| Garage → Campus | 100–140 s | Mesa Road | 101 s | 102 s | Rattlesnake Trail 104 s, Ridge Road | 129 s |
| Garage → Uferplatz | – | Lakeshore Road | 55 s | 56 s | Easy Street, Viaduct Road | 58 s |
| Garage → Altstadt | – | Easy Street | 25 s | 26 s | Winding Way | 47–93 s |
| Industrie → Hafen | – | Mill Road, Main Street | 150 s | 151 s | Ridge Road, Sunrise Road | 208 s |
| Industrie → Campus | – | Dam Road, Ridge Road | 106 s | 108 s | Mesa Road | 171 s |
| Hafen → Campus | – | Sunrise Road | 114 s | 115 s | Lakeshore Road, Mesa Road | 159 s |

Blitzbyte und Unit 7 stehen fest und liegen deshalb knapp unter dem Soll.

Der beladene Van kommt überall aus dem Stand den Berg hinauf, am langsamsten auf dem Schotter des
Rattlesnake Trail (7 m in den ersten vier Sekunden, Easy Street 15 m). Die Soll-Zeiten des Tests stehen
in `RoadRoutes.GOALS`.

### Bauplätze

Abgesteckt, eben, mit Zufahrt (`TownPlan.PLOTS`). Bebaut ist bisher `datacenter`, der Rest ist für spätere Etappen reserviert:

| id | Zone | Größe |
| --- | --- | --- |
| `datacenter` | Industrie, neben dem Umspannwerk: hier entsteht das Rechenzentrum | 90 × 60 m |
| `logistics` | Hafen, am Kai | 80 × 50 m |
| `campus` | Wüste | 150 × 100 m |
| `terrace_lot` | zweite Terrasse | 30 × 13 m |

Dazugekommene Orte, alle auf Karte und Navi (`Places`):

- Bar „The Stand-up“ an der Birch Road auf dem früheren Bauplatz `birch_lot` (`TownPlan.BAR`): Eingang nach Westen zur Straße, Schotterparkplatz mit abgesenktem Bordstein.
- Kraftwerk „Valley Atomic“ hinter dem Umspannwerk (`TownPlan.POWER_STATION`).
- Verleih „Megawatt Mike“ an der Mill Road (`TurbinePlan.YARD`).
- Solarfeld „Sunk Cost Solar“ in der Wüste mit Hof an der Westseite und Windpark „Hot Air Ridge“ auf dem Kamm (`RenewablesPlan`).
### Aufbau

- `ValleyLayout`: Terrassen und Plateaus in `FLATS` (`edge` = Breite des Übergangs je Seite; an einer
  Stützmauer genau eine Zelle von 2 m), Landformen (Stadtberg, Kamm, Talschultern, Tafelberg), stehendes
  Wasser mit eigenem Spiegel in `POOLS`, Pflaster in `PAVED`.
- `RoadNetwork.ROADS`: Höhen über `keys`, Bauwerke über `spans` (Brücke, Damm, Tunnel, Mole). `nearest`,
  `on_road` und `road_height` nehmen wahlweise die Höhe des Fragenden: Unter einer Brücke zählt nur die
  untere Straße.
- `world/road_structures.gd` baut Brücken, Staumauer, Tunnel, Stützmauern und Treppen aus denselben Höhen
  (`world/solid_builder.gd`, alle matten Farben eines Bauwerks in einem Zeichenaufruf), Kollision inklusive. Am Tunnelmund hat das Gelände ein Loch
  (`ValleyLayout.portals`); die Münder liegen auf einem Raster von 8 m, damit auch grobe Stufen des
  Geländes das Loch zeigen.
- `world/landmarks.gd` setzt Wahrzeichen, Laternen, Tafeln und Schilder; Modelle aus
  `tools/blender/build_town.py` → `assets/models/town.glb` (32 000 Dreiecke für 16 Teile). Schilder verschwinden ab 180 m, ihre Schrift ab 90 m.
- `world/terrain/road_routes.gd` sucht schnellste und zweite Wege und schätzt die Fahrzeit.
- `world/terrain/layout_migration.gd`: Spielstände der alten Karte kommen beim Laden auf den heutigen
  Boden; der Van rollt notfalls auf die nächste Straße und nimmt seine Ladung mit.

Nach Änderungen an der Karte: `tools/build_terrain.gd`, dann `tools/drive_test.gd` (Aufruf steht im Kopf von
`tools/drive_run.gd`).

## Boden ✅

Jede Straße besteht aus Abschnitten mit eigenem Belag und Alter, Kreuzungen sind immer in einem Zug
asphaltiert. Auffahrten laufen von der Fahrbahnkante über den abgesenkten Bordstein bis vors Haus.
Schlaglöcher gibt es nur auf altem Asphalt, mit Abstand zu Kreuzungen und Toren und nie im Startbereich.
Gewerbehöfe und Plätze aus `ValleyLayout.PAVED` bekommen Platten. Alles hängt an festen Seeds, Host und
Gast fahren über denselben Boden. Aufbau: `docs/ARCHITEKTUR.md`, Abschnitt „Boden“.
