# Feierabend im Tal: Bar, Bogenplatz und Minispiele

Stand und Reihenfolge stehen in `docs/TODO.md`, umgesetzte Etappen tragen im Abschnitt „5. Etappen“ ein ✅.

**Ziel:** Neue Orte und Minispiele für 1 bis 4 Freunde, unabhängig vom Stromplan. Jeder Schritt ist für sich spielbar.

## Neue Orte
- **Bar „The Stand-up“** auf dem freien Grundstück an der Birch Road, nahe der Garage: Tresen, Dart, Billard, Whiteboard.
- **Bogenplatz „Moving Targets“** am Westufer des Sees, knapp eine Minute mit dem Van. Beide erscheinen auf Karte und Navi.

## Bier und Rausch
- Drei Stufen, danach Filmriss: Der Blob kippt um und wacht etwas nüchterner wieder auf.
- Das Bild schwankt und verdoppelt sich, man läuft Schlangenlinien und fällt hin. Der Van lenkt verzögert und zieht zur Seite.
- Nüchtern wird man mit der Zeit, schneller mit Kaffee und Wasser. Mitspieler sehen Torkeln und Schluckauf.
- Leicht angetrunken zielt man kurz besser als nüchtern, danach deutlich schlechter.
- Ein Regler dämpft das Schwanken im Bild, falls jemandem übel wird.

## Reihenfolge
1. **Bier und Rausch** am Tresen, den es im Casino schon gibt.
2. **Park & Fly Open:** Weitsprung mit dem Van über die vorhandene Rampe, die Freunde fliegen als Ladung mit.
3. **Bar mit Dart:** 301 für 1 bis 4 Spieler. Wer im Weg steht, bekommt den Pfeil ab.
4. **Pitch & Guess:** Startup-Begriffe aufs Whiteboard malen, die anderen raten.
5. **Billard:** kurze Runden, eins gegen eins oder zwei gegen zwei.
6. **Bogenschießen:** drei Pfeile je Runde, Wind und Ziele, die weglaufen, weil sich die KPIs ständig ändern.
7. **Rolling Release:** Curling mit Bürostühlen, Mitspieler wischen. Gegeneinander oder gemeinsam gegen den Rekord.
8. **Full Stack:** Pfannkuchenturm am Mesa Diner. Gemeinsam so hoch wie möglich, oder wer ihn umwirft, verliert.

## Ideen für später
- Bowling mit einem Freund als Kugel, Rodeo auf dem Einhorn, „Phishing“ am See, Automat „DDoS Defense“ für alle gemeinsam.
- Staffellauf mit Serverkisten am Hafen, Minigolf, Kicker in der Halle, Sternegucken am Fernrohr.

## Geld und Prüfung
- Getränke kosten 5 bis 15 € aus der Firmenkasse, Spielen ist gratis. Boni gibt es keine, das Balancing bleibt unverändert.
- Nach jedem Schritt alle Tests, Probe mit zwei Spielern, eigener Commit.

## Entschieden (22.12.2026: alles wie vorgeschlagen)
- Dürfen Freunde gegeneinander spielen? Im Konzept steht noch „nur Koop“ (`docs/GDD.md`, beim Bau anpassen). Ja, nur um die Ehre, der Verlierer holt die nächste Runde.
- Darf der Bogenplatz auf das reservierte Seegrundstück? Ja, für spätere Bauten bleiben andere Flächen.
- Zuerst Schritt 1 und 2 hier, dann das Rechenzentrum, danach die Bar. Feinschliff folgt nach einem späteren Playtest mit Menschen, gebaut wird ohne darauf zu warten.

---

# Technische Grundlage

Kennzeichnung: **[G]** im Code oder in den Docs gelesen, **[R]** von mir gerechnet, **[A]** Annahme, alles andere ist Entwurf. Die Zeilennummern stammen vom Stand 1884b9a (vor Bier und Van-Sprung) und haben sich seitdem verschoben.

## 1. Orte, Weg, Gelände

**Bar auf `birch_lot`**
- [G] `world/terrain/town_plan.gd:48`: Mitte (-38, -44), 28 × 24 m, Zufahrt (-64, -44), eben auf Höhe 0. Die Kiesfläche der Zufahrt steht in `valley_layout.gd` (PAVED).
- Gebäude etwa 14 × 11 m, Rest Parkplatz. Der Eingang zeigt nach Westen zur Birch Road, bei Aufbau wie im Casino (Eingang −Z) also Drehung um +90° [R].
- Vorlage ist `world/casino.gd`: Kollision 261 ff., Barkeeper 189 ff., Teile über `ModelShelf`/`BakedMesh`, Sichtweiten für innen und außen. Der Casino-Innenraum ist voll [G], Dart und Billard brauchen deshalb ein eigenes Haus.
- Der dritte Whiteboard-Platz ist eine Zeile in `world/board/board_sync.gd:36–37`. Alte Spielstände vertragen das, ein fehlendes Board bleibt beim Startbild (526–541) [G].

**Bogenplatz auf `lakeside`**
- [G] `town_plan.gd:44`: Mitte (334, 470), 36 × 48 m, Höhe 1, Zufahrt von Westen über die Lakeshore Road. Fahrzeit laut `docs/WELT.md` 55 s.
- Stand am Westrand, Schussrichtung Osten zum See, Ziele auf 12, 20 und 30 m, dazu eine Boje als bewegliche „North Star Metric“. So läuft niemand von der Zufahrt in die Schussbahn.

**Arbeitsschritte je Ort**
- Grundstück aus `PLOTS` nach `RESERVED` verschieben (`town_plan.gd:25/39`). Pflöcke und Schild verschwinden dann von selbst (`world/landmarks.gd:331`) [G].
- Rechteck in `world/terrain/street_plan.gd:37` ergänzen. `world/ground/way_plan.gd:271` liest `RESERVED` schon.
- Eintrag in den SITES von `way_plan.gd` (Einfahrt mit abgesenktem Bordstein) und in `world/terrain/places.gd:17 ff.` (Karte, Navi; `sign = true` für Wegweiser).
- `tests/unit/test_town_plan.gd` erwartet genau 6 Grundstücke (106–125) [G], also 5 und später 4.
- Die Höhen bleiben. `tools/build_terrain.gd` muss trotzdem einmal laufen, weil Bodenfarbe und Kartenbild die Grundstücke enthalten (`valley_layout.gd:317`, `map_painter.gd:120`) [G]. Dass die Höhendaten dabei gleich bleiben, ist [A].
- Korrekturfund: `docs/WELT.md:241` nennt noch `market_lot`, das es im Code nicht mehr gibt.

**Park & Fly**
- [G] Rampe bei (70, 128), 18 m lang, 2,9 m hoch, Absprung bei z ≈ 119 nach Norden. Freie Bahn: `Rect2(62, 60, 16, 101)`.
- [R] Rund 10 m Höhenunterschied. Bei 15 m/s etwa 25 m Flug, bei 25 m/s etwa 47 m; ab ungefähr 30 m/s fliegt man über das Bahnende hinaus (ohne Luftwiderstand).
- [G] Die Winding Way kreuzt bei z = 142 (Anlauf) und z = 84 (Landezone). Verkehr kann also im Weg stehen: als Gag lassen, aber vor der Abnahme prüfen.

## 2. Minispiele der ersten Etappen

**Gemeinsame Basis**
- `minigames/match_state.gd` (ohne Nodes): Mitspieler, Reihenfolge, Punkte, Zeitlimit, Aussteigen, Revanche. Mitmachen mit E, Zug-Limit 25 s; wer geht, wird übersprungen.
- `world/fun/fun_sync.gd`: ein benannter Kindknoten der Welt nach dem Muster von `BoardSync` (Anfrage an Host → Prüfung → Verteilung an alle), mit `snapshot/apply_snapshot`, `to_save/apply_save`, `host_player_left`.
- LMB ist „use“. „aim“ auf RMB ist in `core/controls.gd` belegt, wird aber nirgends benutzt [G] und ist frei.
- `minigames/minigame_logic.gd` (`bot_input`, Zeitring) dient als Muster für Bots und Timing.

**Dart** (1–4 Spieler, reihum, je 3 Pfeile)
- Regel: von 301 genau auf 0, überworfen zählt nicht, nach 10 Runden gewinnt der niedrigste Stand.
- Steuerung: LMB halten und loslassen wirft, RMB beruhigt die Hand für etwa 2 s.
- Zuschauer sehen Werfer, fliegenden Pfeil und die Tafel. Wer in der Bahn steht, bekommt den Pfeil nur kosmetisch ab.
- Netz: Der Werfer schickt den Zielpunkt inklusive Schwanken. Der Host prüft Zug, Abstand und Takt und zählt.
- Testbar ohne Nodes: `minigames/darts/dart_board.gd` (Punkt → Feld, Überwerfen, Rundenende).

**Billard** (2 Spieler oder 2 gegen 2, abwechselnd)
- Drei Spielarten, gewählt am Tisch vor dem Anstoß (F). Nach einem Foul kommt die weiße immer auf den Startpunkt, Taschen sagt niemand an, und dass nach dem Treffer eine Bande berührt werden muss, prüft auch niemand.
  - Quick Pool: drei eigene Kugeln, dann die schwarze.
  - 8-Ball: 15 Kugeln, nach dem Anstoß entscheidet die erste sauber versenkte über Volle und Halbe, danach die 8. Fällt die 8 schon beim Anstoß, kommt sie zurück.
  - 9-Ball: Die kleinste Kugel muss zuerst getroffen werden, fallen darf jede; wer die 9 sauber versenkt, gewinnt, auch beim Anstoß. Mit Foul kommt sie zurück.
- Steuerung: Maus dreht den Queue, LMB halten lädt die Stärke, RMB schaut von oben.
- **Entscheidung: eigene 2D-Rechnung mit festem Zeitschritt, nicht Jolt.** Gründe:
  - Jolt liefert nicht garantiert auf jedem Rechner dasselbe, kleine schnelle Kugeln können tunneln, und alle Kugeln müssten dauernd übertragen werden.
  - Mit eigener Rechnung reichen Winkel und Stärke. Alle spielen den Stoß lokal in Echtzeit ab, der Host schickt am Ende die gültigen Positionen und gleicht so Rundungsfehler aus.
  - Acht bis 16 Kugeln in Echtzeit kosten kaum Leistung (Anstoß im 8-Ball: höchstens 0,4 ms je Schritt). Runway Golf kann die Rechnung später mitnutzen.
- Testbar: `minigames/pool/pool_table.gd` (gleicher Stoß → gleicher Endstand, Energie nimmt nur ab, keine Überlappung, Taschen).

**Bogenschießen** (1–4 Spieler, reihum, je 3 Pfeile)
- Regel: Punkte nach Ring mal Entfernung, höchste Summe nach drei Runden gewinnt.
- Steuerung: LMB spannen und loslassen, RMB zoomt. Zu langes Spannen zittert. Der Wind ist an einer Fahne ablesbar.
- Saugnapfpfeile bleiben an allem kleben, auch an Freunden.
- Netz: Der Schütze schickt Startpunkt, Richtung, Spannung und Rundenzeit. Die Ziele bewegen sich nur nach der Rundenzeit, deshalb rechnet der Host den Treffer selbst nach.
- Testbar: `minigames/archery/archery_round.gd`.

**Park & Fly Open** (1 Fahrer, Rest Ladung oder Publikum, reihum)
- Regel: Weite vom Absprung bis zum ersten Bodenkontakt, Zusatzwertungen für Überschlag und verlorene Mitfahrer.
- Es gibt nichts zu bedienen: Eine Lichtschranke startet, eine Tafel zeigt Weite und Tagesrekord.
- Netz: Der Fahrer simuliert den Van ohnehin und meldet die Weite, der Host vergleicht mit den empfangenen Van-Positionen.
- Testbar: `minigames/jump/jump_meter.gd` (Folge aus Position und Bodenkontakt → Weite).

**Pitch & Guess** (2–4 Spieler, der Zeichner wechselt)
- Regel: 75 s zeichnen, die anderen wählen aus sechs Begriffen. Schnelles Raten bringt mehr, der Zeichner punktet mit.
- Raten über Karte und Tasten 1–6, damit es ohne Sprachchat funktioniert.
- Netz: Der Host zieht den Begriff und schickt ihn nur dem Zeichner. Das Zeichnen läuft über die vorhandene Whiteboard-Technik.
- Geht in Garage und Halle schon ohne Bar. Testbar: `minigames/pitch/pitch_round.gd`.

## 3. Rausch

**Kern:** `actors/blob/tipsy.gd` ohne Nodes, nach dem Muster von `gas_boost.gd`. Pegel 0–1, Startwerte zum Einstellen:
- Ein Bier hat 4 Schlucke und bringt etwa +0,25, verteilt über 20 s, damit man sich verschätzt.
- Stufe 1 ab 0,2, Stufe 2 ab 0,5, Stufe 3 ab 0,8, Filmriss ab 1,0 (danach 0,45).
- Von voll auf nüchtern in etwa 6 Minuten. Kaffee −0,35, Wasser verdoppelt den Abbau für eine Minute.

**Eingriffe**
- **Laufen:** Wunschrichtung und Tempofaktor direkt vor `motor.step` ändern (`actors/blob/blob.gd:293–299`): etwa ±6°/18°/35° Schlingern, in Stufe 3 beim Gehen gelegentlich `flop()` (499), nie im Van.
- **Van:** eine Zeile zwischen Einlesen und `steering.step` (`vehicles/van/van.gd:462–479`): Verzögerung etwa 0,08/0,18/0,3 s plus langsames Ziehen, immer schwächer als volles Gegenlenken. Es zählt nur der Fahrer; weil er simuliert, ist kein Netzcode nötig.
- **Bild:** `ui/tipsy_overlay.gd` und Shader nach `ui/gas_overlay.gd` (dort Ebene 4, hier 5), Kamerarollen in `_first_person_transform` (848), Sichtfeld bei 841.
- **Zielen:** gemeinsame Funktion `aim_sway(t)` für Dart, Bogen und Billard. In Stufe 1 kleiner als nüchtern („The Peak“), danach deutlich größer.

**Sichtbar für andere:** die Stufe in `_blob_state` (`world/world_sync.gd:158/230`) in dieselbe Zahl wie die Gasphase packen, dann bleibt die Signatur gleich. Gesicht DIZZY aus `blob_mood.gd`, Schwanken über die Federn in `blob_visual.gd`, Schluckauf über `fx_any` (640).

**Verträglichkeit**
- Lachgas: Tempofaktoren multiplizieren sich, beide Bildeffekte laufen parallel, Gas macht nicht nüchtern.
- Ragdoll bricht das Trinken ab, der Pegel bleibt. [G] `ragdoll_state.gd` steht nach höchstens 6 s auf, für den Filmriss reicht das.

**Regler:** Schlüssel `sway` in `effects/fx_settings.gd:9/18` und eine Zeile in `EFFECTS` von `ui/settings/settings_panel.gd`; mit `--calm` fast aus. Er dämpft nur das Bild, Laufen und Lenken bleiben.

**Bierglas:** `items/drink_data.gd` als eigener Typ, nicht als `BoostData`, sonst löst `use()` (708) das Inhalieren aus. `held_state/held_item` (`world_sync.gd:239–255`) kennt Restmengen nur für `BoostData` und braucht dafür eine kleine Erweiterung [G].

## 4. Wirtschaft
- `core/sim/bar_tab.gd` nach dem Muster von `slot_floor.gd`: 5–15 € wie auf der Casino-Karte, nur bei vorhandenem Bargeld, also kein Kredit für Bier.
- Kategorie `&"bar"` in `Ledger.MERGED` (`core/sim/ledger.gd:11`): Kleinbeträge werden je Spielstunde zusammengefasst und zählen nicht in Verbrauch und Runway [G]. Name in `core/apps/app_views.gd` (CATEGORIES).
- Der Kauf läuft über `fun_sync` zum Host, `app_commands.gd` bleibt unberührt. Ob der Host dort direkt an die Simulation kommt, ist [A].
- Die Kasse gehört allen, Geldeinsätze unter Freunden wären sinnlos. Einsatz ist deshalb: Der Verlierer holt die Runde und trägt für eine Weile einen Praktikanten-Hut.
- Kein Moralbonus: In `core/sim/staff.gd` gibt es keine Moral [G], sie neu einzuführen würde das Balancing verschieben. Belohnung sind Rekordtafel und Hüte.
- Absicherung: eigener Zufallsgenerator und ein Test, dass Bar-Buchungen Verbrauch und Runway nicht ändern. `test_campaign_balance.gd` muss unverändert grün bleiben.

## 5. Etappen

**0 – Vorarbeit ohne Berührung bestehender Dateien:** alle Logikklassen aus Abschnitt 2–4 mit Tests (`test_tipsy`, `test_match_state`, `test_dart_board`, `test_pool_table`, `test_archery_round`, `test_jump_meter`, `test_pitch_round`, `sim/test_bar_tab`) und Blender-Skripte mit eigenen GLBs.
- Prüfen: `tools/check.sh --quick`.

**1 – Bier und Rausch im Casino** ✅
- Neu: `drink_data.gd`, `data/items/beer.tres`, `data/grips/beer.tres`, Overlay und Shader, `fun_sync.gd`, Bedienfläche am Tresen (Muster `world/slot_machine.gd`).
- Geändert: `blob.gd`, `van.gd`, `world_sync.gd`, `world.gd`, `casino.gd`, `ledger.gd`, `game_sim.gd`, `app_views.gd`, `fx_settings.gd`, `settings_panel.gd`.
- Modelle: Bierglas, Kaffeebecher, Wasserglas.
- Start: `--drunk <0–3>`, kombinierbar mit `--seat 0`, `--gas`, `--dummy`.
- Fertig, wenn jede Stufe allein und beim Mitspieler sichtbar ist und der Regler wirkt.

**2 – Park & Fly Open** ✅
- Neu: `world/fun/jump_course.gd` (Lichtschranke, Tafel). Geändert: `world_saver.gd` für Rekorde (107–108 und 142–165, je eine Zeile).
- Modell: Anzeigetafel. Start: `--jump` (Van vor der Rampe).

**3 – Bar mit Dart** ✅
- Neu: `world/bar.gd`, `tools/blender/build_bar.py` → `assets/models/bar.glb`, `test_bar_place.gd` und `test_bar_models.gd` (Vorlage `test_casino_place.gd`).
- Geändert: Kartendateien aus Abschnitt 1, `world.gd`, `core/key_help.gd` (RMB), `core/music_facts.gd` (Barmusik).
- Start: `--bar [beer|darts|pool]`. Zusätzlich `check_fun` mit `--bartest` in `tools/check.sh` (Host und Gast wie `check_board` bei Zeile 87, Port +3).

**4 – Pitch & Guess** ✅
- Neu: `world/fun/pitch_table.gd`, Wortliste als Daten. Geändert: eine Zeile in `board_sync.gd`. Start: `--pitch`.

**5 – Billard** ✅
- Neu: `world/fun/pool_view.gd`, Tisch, Queue und Kugeln in eigener `pool.glb`. Start: `--pool`.

**6 – Bogenplatz** ✅
- Neu: `world/archery/`, `minigames/archery/`, `tools/blender/build_archery.py` → `archery.glb`, `data/grips/Bow.tres` und `Arrow.tres`, `test_archery_place.gd`. Start: `--archery`.

**7 – Bürostuhl-Curling „Rolling Release“** ✅
- Ort: Verein der Entlassenen auf dem freien Streifen zwischen den Lagerhallen (`TownPlan.CURLING_LOT`). Gegeneinander zwei Sprints, im Koop acht Stühle gegen den Rekord.
- Neu: `minigames/curling/`, `world/curling/`, `ui/curling_panel.gd`, `tools/blender/build_curling.py` → `curling.glb`, Bilder `assets/decals/curl_*.svg`, `test_chair_sheet.gd`, `test_curl_match.gd`, `test_curling_place.gd`. Start: `--curling`.
- Netz: anders als beim Billard ändert sich der Lauf unterwegs durch das Wischen. Der Host meldet deshalb Schritt und Wischen, Gäste rechnen nach.

**8 – Pfannkuchenturm „Full Stack“** ✅
- Ort: vor dem Mesa Diner (`TownPlan.STACK_LOT`). Koop mit gemeinsamen Herzen und Rekordtafel, im Duell verliert, wer den Turm umwirft.
- Neu: `minigames/stack/`, `data/stack/`, `world/stack/`, `ui/stack_panel.gd`, `tools/blender/build_stack.py` → `stack.glb`, Bilder `assets/decals/stack_*.svg`, `test_stack.gd`, `test_stack_place.gd`. Start: `--stack`.
- Netz: Der Werfer schickt nur die Uhrzeit seines Zugs, das Pendel folgt allein daraus.

Bausteine für den nächsten Platz mit eigenem Spiel: `world/fun/game_place.gd`, `game_seat.gd`, `game_mate.gd`, `game_fan.gd`, `ui/game_panel.gd`, `minigames/town_board.gd`.

Neue Startargumente gehören nach `core/args.gd`, `world/start_options.gd` und `tests/unit/test_args.gd`, dazu eine Zeile in `CLAUDE.md`. Entscheidung 1 ändert `docs/GDD.md:13` und `:653`.

## Spätere Ideen
- **Layoff Bowling:** Hafen oder Business Park. Der Geworfene simuliert sich selbst, die Kegel gehören dem Host. Bausteine: `flop()`, Lachgas, `match_state`; `world/decor/tip_toy.gd` nur als Vorbild, weil es rein lokal läuft. Ob eine fremde Ragdoll beim Host Kegel umwirft, ist [A] und zuerst zu testen.
- **Unicorn Rodeo:** in der Bar. Der Reiter spielt, der Host bestätigt die Zeit, das Bocken folgt aus einem gemeinsamen Startwert. Bausteine: Zeitring aus `minigame_logic.gd`, Ragdoll beim Abwurf, Rekordtafel.
- **Phishing:** an den Stellen `fishing` und `dock`, die `world/decor/outdoor_plan.gd:493–507` schon berechnet, also keine festen Koordinaten. Der Angler spielt, der Host zieht den Fang. Bausteine: Zeitring, `ItemInstance`, Tragen.
- **DDoS Defense:** Automat an der Tankstelle oder in der Bar. Der Host führt die Welle, alle schicken nur Tastendrücke. Bausteine: Automatenmuster aus `slot_machine.gd` und `casino_play.gd`.
- **Hot Swap Relay:** Hafen, Grundstück `logistics`. Getragenes gehört dem ersten Träger, Loses dem Host, die Zeit stoppt der Host. Bausteine: Tragesystem, Kisten, Van.
- **Runway Golf:** `terrace_lot` (30 × 13 m). Netz und Rechnung wie beim Billard, erweitert um Hindernisse.
- **Kicker:** Das Modell steht nach der Series A schon in der Halle (`world/decor/hall_plan.gd:145`). Der Ball läuft beim Host, die Stangen beim jeweiligen Spieler. Wegen der Verzögerung im Netz schwieriger, als es aussieht.
- **Sternegucken:** an den Fernrohren aus `world/landmarks.gd` (TELESCOPES). Jeder für sich, Funde meldet der Host an alle.
- **Bewusst weggelassen:** Tretbootrennen. Wasser hat keine Spielwirkung, Blobs und Vans laufen über den Seegrund [G]; Boote bräuchten neue Technik.

## Risiken
- **Übelkeit:** Regler und `--calm` gehören schon in Etappe 1, nicht danach.
- **Umfang:** `docs/GDD.md:641` warnt davor. Nach jeder Etappe spielen, dann erst weiterbauen.
- **Leistung:** Der Bar-Innenraum braucht dieselbe Entfernungsschaltung wie das Casino.
- **Netz:** Billard steht und fällt mit den Endpositionen vom Host; der Zwei-Prozess-Test muss genau das prüfen.
- **Schwer ohne Mitspieler zu testen:** deshalb je Spiel ein Bot, so wie bei den vorhandenen Minispielen.
