# TODO

Alle offenen Punkte, Stand 24.12.2026. Alles Fertige ist auf `main`.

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
| Bürostuhl-Curling „Rolling Release“, Pfannkuchenturm „Full Stack“ | fertig, im Playtest ansehen | `docs/plaene/MINISPIELE.md` |
| Fahrbare Boote, drei Anlegestellen, Bootsverkehr | fertig, im Playtest ansehen | `docs/ARCHITEKTUR.md` |
| Minijob „Slice as a Service“ (Pizza ausliefern) | fertig, im Playtest ansehen | `docs/plaene/MINIJOBS.md` |
| Minijob „Gone Phishing“ (Angeln, fünf Seltenheitsstufen) | fertig, im Playtest ansehen, Klänge noch anhören | `docs/plaene/MINIJOBS.md` |
| Minijob „Human in the Loop“ (Robotaxis helfen) | fertig, im Playtest ansehen, Klänge noch anhören | `docs/plaene/MINIJOBS.md` |
| Kleinere Restpunkte | offen | unten |

Vorgeschlagene Reihenfolge: erst mit Menschen spielen. Neue Funktionen erst nach den Rückmeldungen aus diesem Playtest.

## Auf einem anderen Rechner weitermachen

1. Repo klonen, Godot **4.8 stable** installieren. Der Pfad in `CLAUDE.md` gilt für den Mac; `tools/check.sh` nimmt einen anderen über die Umgebungsvariable `GODOT`.
2. Einmal importieren: `$GODOT --headless --path . --import`. Der erste Lauf dauert länger, weil `.godot/` nicht im Repo liegt.
3. Für Testbuilds die Export-Vorlagen 4.8 stable installieren (im Godot-Editor unter „Manage Export Templates“), für neue Modelle Blender.
4. Alles Fertige liegt auf `main`. `wip/looks`, `wip/rechenzentrum` und `wip/wetter` auf GitHub sind überholt.

Nicht im Repo: Testbuilds (`build/`), Spielstände und Einstellungen (`user://saves`, `fx.cfg`, `profile.cfg`, `controls.cfg`). Spielstände lassen sich von Hand kopieren, auf dem Mac aus `~/Library/Application Support/Godot/app_userdata/Scale with Friends/saves/`.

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
- [ ] Boote: Fahrgefühl der drei Arten von Hand (Werte in `data/boats/`), einsteigen aus dem Wasser, Ladung vom Van aufs Boot, zu viert. Offen: Sind sie kostenlos, oder nimmt die Marina Miete?
- [ ] Pfannkuchenturm: Reichen 16 s je Zug (`StackMatch.TURN_SECONDS`), wenn man zum ersten Mal spielt?

- [ ] Mit Menschen spielen, bisher nur Bots und Skripte: Kraftwerk zu dritt und viert, Bogenplatz und Dart mit mehr als zwei, Billard mit Maus und im Doppel (auch 8-Ball und 9-Ball), Gespräche mit der Tastatur, Karosserieschäden und Reparatur zu zweit

Mit Ton anhören (bisher nur gerechnet):

- [ ] Wetterklänge anhören (Regen, Dachtrommeln, Wind, vier Donner): Pegel, Schleifen und Mischung
- [ ] Stimmen der Figuren anhören und abmischen (`world/talk/talk_voice.gd`)
- [ ] Billard, Dart, Bogen, Kraftwerk, Turbinen und Schlafen anhören

## Strom

Plan in `docs/plaene/STROM.md`. Das Wichtigste daraus: Jedes gebaute oder restaurierte Kraftwerk steht sichtbar in der Welt.

- [ ] Batterien am Solarfeld laden nachts mit voller Leistung und drosseln dabei ein ausgelastetes Rechenzentrum, die am Rechenzentrum nehmen nur, was frei ist (`BatterySource._night_kw`). Nach dem Playtest entscheiden, ob beide so rechnen sollen
- [ ] Der Balancing-Bot kauft keine Batterien am Rechenzentrum
- [ ] Werte des Netzes nach dem ersten Playtest mit eigenen Kraftwerken nachstellen (`data/grid/valley.tres`)
- [ ] Preise von Valley Atomic mit Stromverkauf prüfen: Ohne Verkauf hat sich das Werk im Bot-Lauf erst nach rund 50 Spieltagen bezahlt gemacht

## Paketbote mit Postvan

Aufbau: siehe „Lieferung mit Bote und Postvan“ in `CLAUDE.md`.

Offen ist nur der Playtest: eine große Lieferung zu zweit ansehen.

## Erkunden und Fahren

- [ ] Neue Fundstellen (Winde am See, Postvan im Wald, Tresor, piepsender Baumstumpf) von Hand spielen, bisher nur mit der Automatik (`--finds tour,dig`). Das Piepsen anhören

## Bar und Minispiele

Plan in `docs/plaene/MINISPIELE.md`.

- [ ] Kneipenmusik anhören und die Lautstärke gegen Geräusche und Gespräche beurteilen (`gain_db` in `data/music/pub_*.tres`), bisher nur gerechnet und gemessen
- [ ] Die Dateien der 14 übrigen Musikstücke fehlen im Repo (`assets/audio/music/`): Ohne sie bleibt es überall außer in der Bar still. Titel und Quellen (CC0) stehen in `data/music/*.tres`

## Spiegelungen

Garagenspiegel und Planschbecken spiegeln wirklich (`world/reflect/`), einstellbar unter F10: Off, Simple (zweite Kamera, Standard), Raytraced (nur Vulkan und eine Karte mit Raytracing; unter D3D12 und auf dem Mac grau).

- [ ] Entscheiden, ob Windows auf Vulkan umsteigt. Nur dann ist Raytracing ohne Startargument wählbar. Stand (RTX 3080, neben anderer Last gemessen): Rundreise durch sieben Orte und Fahrt unter beiden Treibern ohne Fehler und mit gleichem Bild; Fahrt mit beiden 75 fps (Grenze des Monitors), Rundreise ohne Grenze je Ort 8 bis 18 ms, D3D12 draußen meist etwas schneller. Ungeprüft: AMD, Intel, Mehrspieler und lange Runden unter Vulkan
- [ ] Raytracing: Es fehlen Risse, Teernähte und Schotter auf der Straße (hängen am Rauschbild des Shaders), Reifenspuren, Rauch und Lichthöfe, alles, was sich zur Kamera dreht (Namensschilder, Sprechblasen), und sehr kleine oder ferne Schrift. Eigene Shader kennt es nur über `ray_materials.gd`
- [ ] Raytracing: Im Badspiegel von Nr. 42 liegt abends ein heller Strich quer über der Wand. Vermutlich fällt Garagenlicht durch einen schmalen Spalt zwischen Wand und Decke im Modell; Schattenkarten verschlucken ihn, Strahlen nicht
- [ ] Pfützen und nasse Straßen spiegeln (`world/reflect/puddle_*.gd`), im Playtest ansehen. Kosten auf der RTX 3080 in 1080p: 1,5 bis 1,6 ms je Bild bei Nässe, trocken nichts. Auf Brücken bleibt es beim Himmelsglanz. Bilder und Messung: `tools/puddle_review.gd`

## Leistung und Ladezeit

Gemessen am 23.12.2026 ohne andere Last (Ryzen 9 5900X, RTX 3080, 1920×1080, D3D12, ohne Bildgrenze): Garage 117 (vorher 92, seit der Spiegel weniger kostet), Bar 87, Sturm 95, Turbinen 101, Flur von Nr. 42 106, Kraftwerk 108, Rechenzentrum mit 24 laufenden Reihen 110 Bilder pro Sekunde.

Am 24.12.2026 auf einem MacBook (M4 Pro, 3600 × 2196 Bildpunkte, `--perf-tour all`), Bilder pro Sekunde mit „Sharp“ (so viele Bildpunkte wie früher immer) / „Balanced“ (Vorgabe): Garage 56 / 79, mit offenem Tor 52 / 71, Straße 66 / 89, Wohngebiet 73 / 102, Altstadt 70 / 94, Halle 69 / 98, Rechenzentrum 78 / 105, Aussicht 83 / 118, Kreuzung bei Nacht 74 / 104. „Fast“ liegt überall bei 109 oder mehr, meist am Takt des Bildschirms (120).

Aufbau der Welt im fertigen Spiel, derselbe Rechner: 9 s (anfangs 25 s), auch beim allerersten Start (anfangs 32 s), weil `tools/export_windows.sh` die übersetzten Shader mitliefert.

- [ ] Rest des Aufbaus: Pläne und Bodennetze sind vorberechnet (`world/bake/`), übrig sind viele Posten bis 0,7 s, vor allem das Verschmelzen der Deko (Gärten, Läden, Land) und das Aufstellen der Natur. Fertige Netze mitzuliefern ginge nur zusammen mit dem Verzeichnis, welche Ecken zu welchem umfahrbaren Stück gehören (`BreakIndex`)
- [ ] Erststart auf fremden Karten: `tools/export_windows.sh` liefert die übersetzten Shader eines Probelaufs mit, auf der RTX 3080 übersetzt das Spiel beim ersten Start keinen mehr selbst. Auf AMD und Intel ungeprüft; passt die Prüfsumme dort nicht, übersetzt es wie bisher selbst. Für macOS fehlt derselbe Schritt noch
- [ ] Unter D3D12 belegt das Spiel 5 bis 6 GB Grafikspeicher, mit Vulkan unter 1 GB (schon vor den Neuerungen so). Auf Karten mit 4 bis 6 GB prüfen; spricht für den Umstieg auf Vulkan
- [ ] Lampenschatten in der Garage: Solange man darin steht, malt jede der zwei Lampen noch rund 650 Zeichenaufrufe je Bild (Rack, Laptop, Kleinkram, Blob). Auf dem M4 Pro kostet das kaum Zeit. Auf einem Windows-Rechner mit D3D12 nachmessen (`--perf-tour lamps:garage`), bevor daran weitergearbeitet wird
- [ ] „Balanced“ und „Fast“ auf Windows ansehen: Dort rechnet FSR statt MetalFX hoch, geprüft ist bisher nur der Mac

## Grafik-Looks: verworfen, Classic bleibt

Ink Pop, Clay Set und Gouache werden nicht weiterverfolgt. `agents/looks` und `wip/looks` nicht zusammenführen.

## Kleinere Restpunkte

Testbuilds:

- [ ] Windows-Build auf einem Windows-Rechner starten (bisher nur gebaut), dabei eine Lieferung mit Bote ansehen
- [ ] Steam-Lobby, Einladungen und Lieferung mit den Testbuilds prüfen, auch mit einem langsam ladenden Gast: Die lange Wartezeit beim Beitritt (`LOADING_MS` in `core/net.gd`) gilt nur für ENet

Sonstiges:

- [ ] Trackpad auf einem echten Mac ausprobieren: Rollweg (`WheelScroll.GESTURE` und `glide()`, im Dezember 2026 auf die Hälfte gedämpft) und Spreizen auf der Karte, bisher nur mit erzeugten Eingaben geprüft
- [ ] Läden: von Hand spielen (Regal, Kasse, laden, fahren, ausladen, auch zu zweit) und fühlen, ob 15 % (`StoreShelf.SHARE`) die Fahrt durch bis zu vier Läden wert sind
- [ ] Einkaufswagen, in den mehrere Kartons passen; heute läuft man für jeden Karton einzeln zur Kasse
- [x] Adaptive Trigger im Van (Kickdown, ABS, Begrenzer), am Akkuschrauber und beim Billardstoß, Regler unter „Controls“, Modul im Mac-Build
- [ ] Adaptive Trigger: Stärken in `pedal_feel.gd`, `Rumble.drill()` und `pool_player.gd` sowie `TriggerPull.SNAP` mit echtem DualSense abstimmen; weitere Stellen aus Marcos Demos (Bogen, Ventilräder); für Windows eigener Weg (Datenpakete)
- [ ] Controller mit einem echten DualSense ausprobieren (Kabel und Bluetooth): neue Belegung nach GTA 6 (△ benutzen, L3 Hupe, R3 halten nach hinten, Touchpad Karte), Tempo beim Umsehen, Vibration, Auswahl mit dem Steuerkreuz, umgelegte Tasten, Touchpad nach dem Wiederanstecken und ob Steam Input Eingaben doppelt schickt, bisher nur mit erzeugten Eingaben geprüft
