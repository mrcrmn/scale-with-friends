# TODO

Alle offenen Punkte, Stand 22.12.2026. Neue Funktionen sind bis zum nächsten Playtest pausiert. Was davon schon angefangen ist, liegt in eigenen Branches, damit `main` immer spielbar bleibt.

## Überblick

| Aufgabe | Stand | Wo |
|---|---|---|
| Paketbote mit eigenem Postvan | fertig, im Playtest ansehen | unten |
| Grafik-Looks zur Auswahl | fast fertig, Auswahl offen | Branch `wip/looks` |
| Rechenzentrum (Strom, Etappe 1) | Regeln fertig, Gebäude fehlt | Branch `wip/rechenzentrum` |
| Wetter | Regeln fertig, Darstellung nie angesehen | Branch `wip/wetter` |
| Wind in Bäumen und Gräsern | nur Entwurf | unten |
| Strom, Etappen 2 bis 6 | geplant | `docs/plaene/STROM.md` |
| Bar, Dart, Pitch & Guess, Billard, Bogenplatz | geplant | `docs/plaene/MINISPIELE.md` |
| Ideen aus dem Playtest: Schlafen, Erkunden, Gespräche, Fahren | geplant | `docs/plaene/PLAYTEST.md` |
| Raytracing für Spiegel und Pfützen | erst auf der RTX 3080 prüfen | unten |
| Kleinere Restpunkte | offen | unten |

Vorgeschlagene Reihenfolge: Rückmeldungen aus dem Playtest, Look auswählen, Ideen aus dem Playtest 1 bis 4 (sie helfen gegen den Leerlauf am Anfang), Rechenzentrum, Wetter, Wind, Strom bis Etappe 3, Bar mit Dart, danach der Rest.

## Auf einem anderen Rechner weitermachen

1. Repo klonen, Godot **4.8 stable** installieren. Der Pfad in `CLAUDE.md` gilt für den Mac; `tools/check.sh` nimmt einen anderen über die Umgebungsvariable `GODOT`.
2. Einmal importieren: `$GODOT --headless --path . --import`. Der erste Lauf dauert länger, weil `.godot/` nicht im Repo liegt.
3. Für Testbuilds die Export-Vorlagen 4.8 stable installieren (im Godot-Editor unter „Manage Export Templates“), für neue Modelle Blender.
4. Einen angefangenen Stand holen: `git switch wip/looks` (ebenso die anderen), danach wieder importieren.

Nicht im Repo: Testbuilds (`build/`), Spielstände und Einstellungen (`user://saves`, `fx.cfg`, `profile.cfg`). Spielstände lassen sich von Hand kopieren, auf dem Mac aus `~/Library/Application Support/Godot/app_userdata/Scale with Friends/saves/`.

Mac-Testbuild, nach dem Export neu signieren:

```bash
APP=build/mac/ScaleWithFriends.app; mkdir -p build/mac
$GODOT --headless --path . --export-release "macOS" "$APP"
codesign --force --sign - --preserve-metadata=entitlements,identifier,flags "$APP"
codesign --verify --deep --strict "$APP"
ditto -c -k --keepParent "$APP" build/ScaleWithFriends-mac.zip
```

Absprache, die sonst nirgends steht: Spieltexte sind englisch, eine deutsche Übersetzung kommt später. Deshalb keine Texte in Grafiken backen und in Layouts etwa 30 % Platz lassen.

## Paketbote mit Postvan

Der Bote kommt mit seinem Postvan, trägt das Paket zur Tür, geht dabei um den geparkten Van herum, fährt wieder weg und verschwindet erst außerhalb des Blickfelds. Kleine Ware ohne eigenen Karton kommt zusammen in einem Paket, das man mit E ohne Cutter öffnet. Klappt etwas nicht, steht die Ware direkt vor der Tür. Aufbau: siehe „Lieferung mit Bote und Postvan“ in `CLAUDE.md`.

Noch nicht geprüft:

- [ ] Bildrate, während der Postvan liefert
- [ ] Große Bestellung (ab sechs Stücken) im Fenster und mit einem Gast ansehen, bisher nur ohne Bild gelaufen
- [ ] Lieferung über Steam und unter Windows

Bekannte Schwächen, bei Bedarf nach dem Playtest:

- [ ] Durch den Boten kann man hindurchlaufen, er selbst weicht aus
- [ ] Um Deko ohne Kollision (Büsche, Zwerge) geht er nicht herum
- [ ] Steckt er auf dem Rückweg länger als 8 Sekunden fest, verschwindet er dort statt am Van

## Ideen aus dem Playtest

Plan in `docs/plaene/PLAYTEST.md`, noch nichts umgesetzt. Anlass ist der Leerlauf, während das erste Modell trainiert.

- [ ] Van kommt nach dem Aussteigen zügig zum Stehen, statt lange weiterzurollen (klein, zuerst)
- [ ] Schlafen bis zum Morgen auf dem Sofa oder im Bett, sobald alle in der Lobby liegen
- [ ] Wohnhaus Nr. 42 begehbar machen, mit Schlafzimmern und Betten
- [ ] Gespräche mit allen Leuten, als Untertitel am unteren Bildschirmrand
- [ ] Gefallen für Bewohner (Bier, Kuchen, Werkzeug); Belohnung: Geld, nützliche Dinge oder gute, günstige Mitarbeiter
- [ ] Alte Grafikkarten finden: mit der Schaufel ausgraben, in der Wüste aus einem alten Rack ausbauen
- [ ] Zerbrechliches am Straßenrand umfahren: Ein Agent sieht alle Modelle durch und macht Passendes zerstörbar
- [ ] Schäden an allen Autos: eingedelltes Blech, Schrammen und Beulen
- [ ] `docs/GDD.md` anpassen: Bewohner sind dann nicht mehr nur Kulisse

## Grafik-Looks (`wip/looks`)

Vier Looks, umschaltbar mit F9, im Fenster F10 oder mit `--look <id>`:

| | Look | id | Idee | Mehrkosten GPU (M4 Pro, 1600 × 1000) |
|---|---|---|---|---|
| A | Classic | `classic` | heutiger Look, bleibt Standard | – |
| B | Ink Pop | `comic` | Comic mit Tuschelinien, zwei Lichtstufen und Rasterpunkten | etwa 1,3 ms |
| C | Clay Set | `clay` | Knete auf einem Filmset, weiches Licht, unscharfe Ferne | etwa 1,5 ms |
| D | Gouache | `gouache` | gemaltes Bilderbuch mit Pinselstrichen | etwa 0,9 ms |

Der Branch baut auf dem Stand vom 22.12. auf, alle Unit-Tests sind dort grün. Vorläufige Empfehlung ist B. Bekannte Schwächen: B zeigt abends Ringe im Himmel um die Sonne, C ist am unauffälligsten und das Gras etwas blass, D verwischt sehr kleine Schrift und dünne Kabel.

Offen:

- [ ] Einen Look auswählen (Vergleichsbilder A bis D liegen auf dem Mac im Download-Ordner unter `Scale with Friends Looks`)
- [ ] Ein Testlauf mit F9, F10 und Esc blieb einmal hängen. Vermutlich lag es am Testskript bei verdecktem Fenster, belegt ist das nicht
- [ ] Leistung in Innenräumen und unter Windows messen
- [ ] `tools/check.sh --parallel`, dann nach `main` übernehmen

## Rechenzentrum (`wip/rechenzentrum`)

Etappe 1 aus `docs/plaene/STROM.md`. Fertig sind Simulation, Laptop, Ziele, Balancing und die Modelle der Rack-Reihen (`ai_rows.glb`). Alle Unit-Tests sind grün.

Offen:

- [ ] Stellplätze ansehen: `world/turnkey_plan.gd`, `turnkey_row.gd`, `turnkey_rack.gd` und `datacenter_plan.gd` bestehen ihre Tests, liefen aber noch nicht sichtbar im Spiel
- [ ] Gebäude: `tools/blender/build_datacenter.py` → `datacenter.glb`, mit Trafo, Kühlanlage, Leitstand, Baustellenschild und Firmenlogo
- [ ] `world/datacenter.gd` nach dem Vorbild von `world/hall.gd`, dazu die Bauphase, die man von außen sieht
- [ ] Einbinden in `world/world.gd`, `world_sync.gd`, `garage_devices.gd`, `goal_tracker.gd`, `landmarks.gd`, `effects/fx_watch.gd`, `ground/way_plan.gd`, `ground/ground_plan.gd` und `terrain/places.gd` (Karte und Navi)
- [ ] Startargument `--datacenter <0–1>` mit Test und Zeile in `CLAUDE.md`
- [ ] Bilder ansehen, mit zwei Spielern prüfen, `tools/check.sh --parallel`

## Strom, Etappen 2 bis 6

Plan in `docs/plaene/STROM.md`. Das Wichtigste daraus: Jedes gebaute oder restaurierte Kraftwerk steht sichtbar in der Welt. Nach Etappe 3 erst spielen, dann weiterbauen.

- [ ] Etappe 2: begrenztes Netz im Tal, Laptop-App „Power“
- [ ] Etappe 3: Gasturbinen auf Anhängern, Anhängerkupplung am Van
- [ ] Etappe 4: Solarfeld, Windräder, Batterien (nutzt `sun_share` und `wind_share` aus dem Wetter)
- [ ] Etappe 5: altes Kraftwerk restaurieren und gemeinsam hochfahren
- [ ] Etappe 6: Strom an die Stadt verkaufen

## Wetter (`wip/wetter`)

- **Commit „Wetter in der Simulation“:** neun Lagen, acht Tagesabläufe, Nässe, Hitzewelle, Außentemperatur für die Kühlung, Speichern und Laden, Vorhersage im Telefon, `--weather <id>`. Die betroffenen Tests waren grün, `tools/check.sh` lief noch nicht.
- **Commit „Zwischenstand“:** Himmel, Regen, nasse Böden, Pfützen, Blitze, Tropfen und Wischer am Van, weniger Haftung bei Nässe, sieben Klänge. Geschrieben und importiert, aber **noch nie auf dem Bildschirm angesehen oder angehört**.

Offen:

- [ ] Alle Lagen ansehen und abstimmen, auch nachts, in Gebäuden und im Van; Klänge anhören
- [ ] Van-Tests laufen lassen (`van.glb` ist dort neu gebaut und hat 57 statt 55 Teile), Tests für die Darstellung schreiben
- [ ] Leistung vorher und nachher messen
- [ ] Mit zwei Spielern prüfen: gleiches Wetter, spätes Beitreten, Laden
- [ ] `CLAUDE.md` und `docs/GDD.md` ergänzen, `tools/check.sh --parallel`

## Wind in Bäumen, Gräsern und Pflanzen

Noch kein Code, nach dem Wetter beginnen. Das Wetter liefert die Windstärke als globalen Shader-Wert `weather_wind` (Vorgabe `Vector4(1, 0, 0, 0)`, `x` Stärke von etwa 0,7 bei Nebel bis 2,5 bei Sturm, `z` Neigung).

Heute bewegt sich nur, was über `world/instanced.gdshader` läuft: Natur, Wiese, Straßenbäume. Dabei schwanken auch Pilze und der Pfahl am angebundenen Baum mit. Still steht alles Verschmolzene: Hecken, Büsche und Kübel (`Instances.merged`), Gärten (`HomesDecor.baked`), Efeu und Formschnitt (`town_life.gd`), Höfe und Mauern (`MergedMesh`), Stadt-Deko (`city_bake.gd`).

Entwurf:

- `world/wind.gdshaderinc`: Böen laufen als Wellen in Windrichtung (etwa 5 m/s), dazu feines Zittern im Laub, das ab etwa 60 m ausblendet. Die Verschiebung hängt nur von der Position ab, damit keine Kanten aufreißen.
- Eine Klasse ohne Nodes ordnet jeder Pflanzenart Ausschlag, ruhige Höhe (Topfrand, Pfahl) und Zittern zu. Kletterpflanzen zittern nur entlang der Wand, Innenräume bekommen nichts.
- UV2 je Vertex trägt Ausschlag und Zittern in Metern und wird beim Verschmelzen gesetzt. Der Kanal ist frei, fehlende Werte sind 0, feste Teile bleiben also still. Netze mit UV2 bekommen ein Windmaterial, das wie „tint“ aussieht; `Kit.material("tint")` bleibt unverändert, `test_surfaces.gd` baut darauf auf.
- `--wind <stärke>` zum Ausprobieren, Neigung `z = max(x − 1, 0) · 0,43`.
- Beim Zusammenführen gilt für `world/instanced.gdshader` die Wind-Fassung, nicht die aus dem Wetter-Branch.

## Bar, Minispiele und Bogenplatz

Plan und technische Grundlage in `docs/plaene/MINISPIELE.md`. Bier und Van-Sprung sind fertig. Beginn nach dem Rechenzentrum.

- [ ] Bar „The Stand-up“ an der Birch Road mit Dart
- [ ] Pitch & Guess am Whiteboard
- [ ] Billard
- [ ] Bogenplatz „Moving Targets“ am See
- [ ] `docs/GDD.md` anpassen: Freunde dürfen gegeneinander spielen, aber nur um die Ehre

## Raytracing für spiegelnde Oberflächen

Wunsch: Spiegel in der Garage und Planschbecken spiegeln wirklich, bei Regen auch nasse Straßen und Pfützen. In den Optionen abschaltbar.

Stand 22.12.2026, abgefragt in Godot 4.8 auf dem Mac (M4 Pro, Metal):

- Die Engine bringt die Bausteine mit (`RenderingDevice.raytracing_pipeline_create`, `blas_create`, `tlas_create`), aber keine fertigen Raytracing-Spiegelungen zum Einschalten. `Environment` kennt nur Screen-Space-Reflexionen (`ssr_enabled`).
- Auf dem Mac geht es nicht: `SUPPORTS_RAYTRACING_PIPELINE` und `SUPPORTS_RAY_QUERY` sind dort beide `false`.

Zuerst auf dem Windows-Rechner mit der RTX 3080 prüfen, einmal mit `--rendering-driver d3d12` (so startet das Spiel unter Windows) und einmal mit `--rendering-driver vulkan`:

```gdscript
var rd := RenderingServer.get_rendering_device()
print(rd.has_feature(RenderingDevice.SUPPORTS_RAYTRACING_PIPELINE))
print(rd.has_feature(RenderingDevice.SUPPORTS_RAY_QUERY))
```

Danach entscheiden:

- Meldet ein Treiber `true`: kleiner Versuch nur mit dem Garagenspiegel, Bildzeit messen, dann erst Becken und Pfützen.
- Für den Mac und Karten ohne Raytracing braucht es einen Ersatz: zweite Kamera für Spiegel und Becken, Screen-Space-Reflexionen für nasse Böden.
- Die Nässe liefert das Wettersystem als globalen Shader-Wert `weather_ground` (Nässe, Pfützen, Regen), sobald es übernommen ist.

## Kleinere Restpunkte

Testbuilds:

- [ ] Windows-Build auf einem Windows-Rechner starten (bisher nur gebaut)
- [ ] Steam-Lobby und Einladungen mit den Testbuilds prüfen

Aus der Weltprüfung:

- [ ] Zwei ungeklärte Ruckler beim Fahren um x = 183, z = 191 bis 217
- [ ] Neue Deko: Kollision und Durchgänge ablaufen, auf Flimmern achten, Ostseite des Casinos ansehen
- [ ] Mit `--starter`: Ventilator steckt in einem Gerät (2.8, 0, −1.9), Akkuschrauber im Lampenfuß (−3.1, 0.9, −1.8)
- [ ] Kabel der Halle reichen als Netz bis auf die Straße
- [ ] `power.glb` hat deckungsgleiche Flächen
- [ ] Scheinwerfer des Vans nachts ansehen
- [ ] Gepunktete Linien am Bauch der Blobs
- [ ] `CLAUDE.md` um die neuen Deko-Klassen ergänzen
- [ ] `docs/WELT.md` nennt noch das Grundstück `market_lot`, das es nicht mehr gibt

Ideen:

- [ ] Führung am Anfang: bei offenem Überbrückungsangebot auf „Messages“ lenken
- [ ] Laptop mit Trackpad-Gesten scrollen
- [ ] Mögliche nächste Arbeitspakete: Geräusche, Regeln der Kneipenspiele vorab, 3D-Modelle für Bar und Bogenplatz, 3D-Modelle für Strom und Rechenzentrum, Balancing-Prüfer
