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

## Karte (Entwurf, Ursprung = Garage)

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
  Wellen und Glanz.
- Ferne: Tiefennebel der Umgebung ab 180 m mit Luftperspektive (nimmt die Himmelsfarbe an, auch
  in der Dämmerung). Der Sonnenschatten hat vier Kaskaden bis 220 m.

## Etappe 5: Orientierung ✅

- Karten-App im Telefon mit eigenem Standort, Mitspielern und Zielen.
- Wegweiser an Kreuzungen, Markierung für Lieferungen.
- Leistung prüfen: zwei Spieler, Kombi in voller Fahrt, keine Ruckler beim Nachladen.

Umgesetzt:

- `world/terrain/places.gd` sammelt die benannten Orte (Garage, Blitzbyte, Unit 7, Bean There,
  Mesa Diner) und Gebiete (Residential, Business Park, Industrial Park, Harbor, Desert, Lake).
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
