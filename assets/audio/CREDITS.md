# Sounds

Alle `.ogg`-Dateien direkt in diesem Ordner stammen von Kenney (https://kenney.nl) und stehen unter
**CC0 1.0** (Public Domain): frei nutzbar, auch kommerziell, ohne Namensnennung.
Nennung trotzdem gern: „Sounds: Kenney (kenney.nl)“.

Der Dateiname ist der Name in `core/sfx.gd`; `name_2.ogg` usw. sind Varianten, die zufällig
abgewechselt werden. Gibt es einen Namen als `.ogg` und als `.wav`, spielt das Spiel nur die `.ogg`.

Alle `.wav`-Dateien direkt in diesem Ordner sind selbst gerechnet (`tools/build_sfx.py`, keine fremden
Aufnahmen); neu erzeugen mit `blender -b --factory-startup -P tools/build_sfx.py`.
`pool_*.wav` kommt aus `tools/build_pool_sfx.py`. Nur Lachgas
(gas_hiss, giggle, deflate), Spielautomat (slot_…) und Verkehr (car) erzeugt `core/sfx.gd` beim Start.

| Datei | Paket | Original |
|---|---|---|
| ui_hover, ui_hover_2 | UI Audio | rollover2, rollover3 |
| ui_click | Interface Sounds | click_001 |
| ui_toggle, ui_toggle_2 | Interface Sounds | toggle_001, toggle_002 |
| ui_tab, ui_tab_2 | Interface Sounds | select_001, select_002 |
| ui_deny, ui_deny_2 | Interface Sounds | error_004, error_008 |
| ui_open | Interface Sounds | maximize_003 |
| ui_close | Interface Sounds | minimize_003 |
| ui_notify | Interface Sounds | bong_001 |
| ui_cash | Interface Sounds | confirmation_001 |
| fail | Interface Sounds | error_006 |
| pop, pop_2 | Interface Sounds | drop_001, drop_002 |
| click, click_2 | UI Audio | click1, click3 |
| success, success_2 | Music Jingles | Pizzicato/jingles_PIZZI04, jingles_PIZZI00 |
| thud … thud_5 | Impact Sounds | impactSoft_heavy_000–004 |
| land … land_5 | Impact Sounds | impactSoft_medium_000–004 |
| clack … clack_5 | Impact Sounds | impactPlate_light_000–004 |
| drop … drop_5 | Impact Sounds | impactGeneric_light_000–004 |
| breaker, breaker_2 | Impact Sounds | impactMetal_heavy_000, impactMetal_heavy_001 |

## Motor des Vans (`engine/`)

Selbst gerechnet mit `tools/build_engine_sound.py` (Zündungsmodell, keine fremden Aufnahmen); neu
erzeugen mit `blender -b --factory-startup -P tools/build_engine_sound.py`. Die Dateien müssen
unkomprimiert importiert bleiben (`compress/mode=0`), weil die Schichten auf den Abtastwert genau
gleichzeitig laufen. Gespielt werden sie von `vehicles/van/engine_sound.gd`, nicht von `core/sfx.gd`.

| Datei | Inhalt |
|---|---|
| idle | Leerlauf bei 850 U/min |
| load_1500 … load_4900 | unter Last bei dieser Drehzahl |
| coast_1500 … coast_4900 | Schubbetrieb (Gas weg) bei dieser Drehzahl |
| start, stop | Anlasser, Abstellen |
| shift | Gangwechsel: Schaltmuffe und Lastschlag |
| overrun | Nachzünder im Auspuff nach dem Gaswegnehmen |

## Kneipenmusik (`music/pub_*.ogg`)

Selbst gerechnet mit `tools/build_pub_music.py`: eigene Themen (Noten im Skript), Soli, Begleitung und
Bassläufe mit festem Startwert gewürfelt, Klavier, Kontrabass und Besen aus Teiltönen und Rauschen. Keine
fremden Aufnahmen, keine Klangbibliothek, keine bekannte Melodie. Neu erzeugen mit
`blender -b --factory-startup -P tools/build_pub_music.py`, nur messen mit `-- --check` dahinter.

| Datei | Titel | Inhalt |
|---|---|---|
| pub_fifteen_minute_standup | Fifteen Minute Stand-up | Swing in F, 122 Schläge je Minute, 100 Takte |
| pub_round_on_the_intern | This Round's on the Intern | langsamer Blues in B, 88 Schläge je Minute, 72 Takte |

## Weitere Klänge

Die vollständigen Pakete (Interface Sounds, UI Audio, Impact Sounds, Digital Audio,
Sci-fi Sounds, Music Jingles) liegen nicht im Projekt; bei Bedarf neu von kenney.nl laden.
