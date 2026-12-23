# TODO

Alle offenen Punkte, Stand 23.12.2026. Alles Fertige ist auf `main`.

## Überblick

| Aufgabe | Stand | Wo |
|---|---|---|
| Paketbote mit eigenem Postvan | fertig, im Playtest ansehen | unten |
| Spiegelungen, Raytracing | fertig, Entscheidung zu Vulkan offen | unten |
| Wetter | fertig, Klänge noch anhören | unten |
| Wind in Bäumen und Gräsern | fertig, im Playtest ansehen | `CLAUDE.md` |
| Ideen aus dem Playtest: Schlafen, Nr. 42, Funde, Gespräche, Umfahren, Schäden | fertig, im Playtest ansehen | `docs/plaene/PLAYTEST.md` |
| Strom, Etappen 1 bis 3: Rechenzentrum, Netz, Gasturbinen | fertig, im Playtest ansehen | `docs/plaene/STROM.md` |
| Strom, Etappe 4: Sonne, Wind, Batterien | fertig, im Playtest ansehen | `docs/plaene/STROM.md` |
| Strom, Etappe 5: Gebäude „Valley Atomic“ | fertig | `docs/plaene/STROM.md` |
| Strom, Etappe 5: Kraftwerk kaufen und hochfahren | fertig, im Playtest ansehen | `docs/plaene/STROM.md` |
| Strom: Zahlen aller Etappen nachstellen | nach dem Playtest | unten |
| Strom, Etappe 6: an die Stadt verkaufen | fertig, im Playtest ansehen | `docs/plaene/STROM.md` |
| Bar mit Dart, Pitch & Guess | fertig, im Playtest ansehen | `docs/plaene/MINISPIELE.md` |
| Billard | fertig, im Playtest ansehen | `docs/plaene/MINISPIELE.md` |
| Grafik-Looks | verworfen, Classic bleibt | unten |
| Bogenplatz „Moving Targets“ | fertig, im Playtest ansehen | `docs/plaene/MINISPIELE.md` |
| Kleinere Restpunkte | offen | unten |

Vorgeschlagene Reihenfolge: erst mit Menschen spielen. Neue Funktionen erst nach den Rückmeldungen aus diesem Playtest.

## Auf einem anderen Rechner weitermachen

1. Repo klonen, Godot **4.8 stable** installieren. Der Pfad in `CLAUDE.md` gilt für den Mac; `tools/check.sh` nimmt einen anderen über die Umgebungsvariable `GODOT`.
2. Einmal importieren: `$GODOT --headless --path . --import`. Der erste Lauf dauert länger, weil `.godot/` nicht im Repo liegt.
3. Für Testbuilds die Export-Vorlagen 4.8 stable installieren (im Godot-Editor unter „Manage Export Templates“), für neue Modelle Blender.
4. Alles Fertige liegt auf `main`. `wip/looks`, `wip/rechenzentrum` und `wip/wetter` auf GitHub sind überholt.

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

## Im Playtest ansehen

- [ ] Rechenzentrum: Stimmt die Bauzeit (48 Spielstunden)? Findet man das Gebäude?
- [ ] Umfahren: Mindesttempo, Tempoverlust und Bruchstücke je Art (Werte in `data/breakage/`)
- [ ] Hilft Schlafen, Suchen und Reden wirklich gegen den Leerlauf beim ersten Training?

- [ ] Mit Menschen spielen, bisher nur Bots und Skripte: Kraftwerk zu dritt und viert, Bogenplatz und Dart mit mehr als zwei, Billard mit Maus und im Doppel, Gespräche mit der Tastatur, Karosserieschäden und Reparatur zu zweit

Mit Ton anhören (bisher nur gerechnet):

- [ ] Wetterklänge anhören (Regen, Dachtrommeln, Wind, vier Donner): Pegel, Schleifen und Mischung
- [ ] Stimmen der Figuren anhören und abmischen (`world/talk/talk_voice.gd`)
- [ ] Billard, Dart, Bogen, Kraftwerk, Turbinen und Schlafen anhören

## Strom

Plan in `docs/plaene/STROM.md`. Das Wichtigste daraus: Jedes gebaute oder restaurierte Kraftwerk steht sichtbar in der Welt.

- [ ] Sichtbare Leitung vom Solarfeld zum Umspannwerk
- [ ] Batterien auch am Rechenzentrum
- [ ] Werte des Netzes nach dem ersten Playtest mit eigenen Kraftwerken nachstellen (`data/grid/valley.tres`)
- [ ] Ampeln fallen im dunklen Viertel noch nicht aus
- [ ] Preise von Valley Atomic mit Stromverkauf prüfen: Ohne Verkauf hat sich das Werk im Bot-Lauf erst nach rund 50 Spieltagen bezahlt gemacht

## Paketbote mit Postvan

Aufbau: siehe „Lieferung mit Bote und Postvan“ in `CLAUDE.md`.

- [ ] Große Bestellung: Kommt der Bote beim letzten Stück nicht bis an den freien Platz (Ware oder Spieler im Weg), wartet er 8 Sekunden (`STUCK_S`), bevor er es abstellt. Schöner wäre, gleich eine erreichbare Stelle zu nehmen

## Erkunden und Fahren

- [ ] Weitere Fundstellen (zweite Runde aus `docs/plaene/PLAYTEST.md`, Punkt 2); `FindPlan.MAX_CE` und der Bot-Lauf halten die Obergrenze fest
- [ ] Umfahren: Protestschilder der Nachbarn und Vorgarten-Schilder (`world/neighbors.gd`) sind eigene Knoten und halten noch; Gartenzwerge und Flamingos kippen wie bisher nur um

## Bar und Minispiele

Plan in `docs/plaene/MINISPIELE.md`.

- [ ] Bar: Verlierer trägt für eine Weile einen Praktikanten-Hut (bisher steht nur auf der Tafel, wer die Runde holt)
- [ ] Bar: eigene Kneipenmusik (bisher läuft dort die Casino-Stimmung)

## Spiegelungen

Garagenspiegel und Planschbecken spiegeln wirklich (`world/reflect/`), einstellbar unter F10: Off, Simple (zweite Kamera, Standard), Raytraced (nur Vulkan und eine Karte mit Raytracing; unter D3D12 und auf dem Mac grau).

- [ ] Entscheiden, ob Windows auf Vulkan umsteigt. Nur dann ist Raytracing ohne Startargument wählbar. Stand (RTX 3080, neben anderer Last gemessen): Rundreise durch sieben Orte und Fahrt unter beiden Treibern ohne Fehler und mit gleichem Bild; Fahrt mit beiden 75 fps (Grenze des Monitors), Rundreise ohne Grenze je Ort 8 bis 18 ms, D3D12 draußen meist etwas schneller. Ungeprüft: AMD, Intel, Mehrspieler und lange Runden unter Vulkan
- [ ] Im Raytracing-Becken sitzen die Wolken leicht versetzt zur zweiten Kamera; Ursache offen
- [ ] Raytracing zeigt keine Kabel, 3D-Schrift und Fahrbahnmarkierungen und kennt eigene Shader nur über `ray_materials.gd`
- [ ] Pfützen und nasse Straßen. Vorschlag: `soak()` in `wet.gdshaderinc` rechnet die Pfützenmaske `pool` schon aus. Dazu eine waagerechte `MirrorSurface` auf Höhe der Straße vor der Kamera, die mitwandert und nur bei `weather_ground.y > 0` läuft. Bild und Lage gehen als globale Shader-Werte an Straße und Boden und ersetzen dort in der Pfütze den Himmelsglanz, gewichtet mit `pool` und Fresnel, UV wie in `MirrorView.uv`, verschoben um die Regenringe. Pfützen, die mehr als ein paar Zentimeter über oder unter dieser Ebene liegen (Gefälle), blenden auf den Himmelsglanz zurück. Für die zweite Kamera heißt das: die Welt draußen ein zweites Mal zeichnen, also mit kurzer Sichtweite anfangen und messen

## Leistung und Ladezeit

Gemessen am 23.12.2026 ohne andere Last (Ryzen 9 5900X, RTX 3080, 1920×1080, D3D12, ohne Bildgrenze): Garage 83, Bar 87, Sturm 95, Turbinen 101, Flur von Nr. 42 106, Kraftwerk 108, Rechenzentrum mit 24 laufenden Reihen 110 Bilder pro Sekunde.

Aufbau der Welt im fertigen Spiel, derselbe Rechner: 8 s (anfangs 25 s), beim allerersten Start 15 s (anfangs 32 s), weil die Grafikkarte dann noch Shader übersetzt.

- [ ] Rest des Aufbaus: Pläne und Bodennetze sind vorberechnet (`world/bake/`), übrig sind viele Posten bis 0,7 s, vor allem das Verschmelzen der Deko (Gärten, Läden, Land) und das Aufstellen der Natur. Fertige Netze mitzuliefern ginge nur zusammen mit dem Verzeichnis, welche Ecken zu welchem umfahrbaren Stück gehören (`BreakIndex`)
- [ ] Erststart: Der Shader-Baker im Export (`shader_baker/enabled`) spart nur 0,7 von 6 s und macht das Paket 13 MB größer, weil die Materialien erst im Code entstehen. Deshalb aus. Besser wäre, den Zwischenspeicher eines Probelaufs mitzuliefern
- [ ] Unter D3D12 belegt das Spiel 5 bis 6 GB Grafikspeicher, mit Vulkan unter 1 GB (schon vor den Neuerungen so). Auf Karten mit 4 bis 6 GB prüfen; spricht für den Umstieg auf Vulkan
- [ ] Der Garagenspiegel kostet mit der zweiten Kamera rund 4 ms, solange er im Bild ist (F10 → Reflections)

## Grafik-Looks: verworfen, Classic bleibt

Ink Pop, Clay Set und Gouache werden nicht weiterverfolgt. `agents/looks` und `wip/looks` nicht zusammenführen.

## Kleinere Restpunkte

Testbuilds:

- [ ] Windows-Build auf einem Windows-Rechner starten (bisher nur gebaut), dabei eine Lieferung mit Bote ansehen
- [ ] Steam-Lobby, Einladungen und Lieferung mit den Testbuilds prüfen, auch mit einem langsam ladenden Gast: Die lange Wartezeit beim Beitritt (`LOADING_MS` in `core/net.gd`) gilt nur für ENet

Sonstiges:

- [ ] Trackpad auf einem echten Mac ausprobieren: Rollweg (`WheelScroll.GESTURE`) und Spreizen auf der Karte, bisher nur mit erzeugten Eingaben geprüft
- [ ] Kampagnen-Bot bleibt manchmal hängen: `_better()` in `tests/unit/sim/campaign_bot.gd` kennt den gefundenen Makel eines geprüften Modells nicht. `release_model()` lehnt dann ab, und der Bot versucht es alle 2 h wieder, statt die nächste Version zu trainieren (gesehen mit `tools/measure_balance.gd`, Seed 1, `--sell`, 194 bis 400 h)
- [ ] Deckungsgleiche Flächen verschiedener Farbe in älteren Modellen: `shops_decor.glb` (`mascot`, `coffee_bar`, `display_pc`, `ad_grokk`), `items.glb` (`server_racklord_2u`), Prüfung mit `FaceOverlap.find()`
