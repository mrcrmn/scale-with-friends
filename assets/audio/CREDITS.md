# Sounds

Die `.ogg`-Dateien in der ersten Tabelle stammen von Kenney (https://kenney.nl), die übrigen sind echte Aufnahmen
(siehe „Echte Aufnahmen“ und „Billard“). Beides steht unter **CC0 1.0** (Public Domain): frei nutzbar, auch kommerziell, ohne Namensnennung.
Nennung trotzdem gern: „Sounds: Kenney (kenney.nl)“.

Der Dateiname ist der Name in `core/sfx.gd`; `name_2.ogg` usw. sind Varianten, die zufällig
abgewechselt werden. Gibt es einen Namen als `.ogg` und als `.wav`, spielt das Spiel nur die `.ogg`.

Die `.wav`-Dateien direkt in diesem Ordner sind selbst gerechnet (`tools/build_sfx.py`, keine fremden
Aufnahmen); neu erzeugen mit `blender -b --factory-startup -P tools/build_sfx.py`. Ausnahmen: `skid`, `gravel` und
`car` sind Schleifen aus echten Aufnahmen.
`pool_*.wav` kommt aus `tools/build_pool_sfx.py` und klingt nur, wenn die Aufnahme `pool_*.ogg` fehlt. Nur Lachgas
(gas_hiss, giggle, deflate), Spielautomat (slot_…), Dart, Bar und Whiteboard erzeugt `core/sfx.gd` beim Start.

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

## Echte Aufnahmen (`tools/cut_sfx.py`)

Schritte, Türen, Akkuschrauber, Kartons, Bruch, Wasser, Reifen, Verkehr, Möwen, Regen und Donner. Die Aufnahmen
stammen von [Freesound](https://freesound.org), geladen aus dem Forschungsdatensatz
[FSD50K](https://huggingface.co/datasets/Fhrozen/FSD50k) (Fonseca u. a., Universitat Pompeu Fabra). Genommen sind nur
Clips unter **CC0 1.0** (geprüft am 24.12.2026 an den Metadaten des Datensatzes): frei nutzbar, auch kommerziell, ohne
Namensnennung. `cut_sfx.py` schneidet, filtert, mischt und gleicht die Lautheit an; dort steht je Klang die genaue
Stelle. Die Originale liegen nicht im Projekt.

| Nummer | Titel | Von | Verwendet in |
|---|---|---|---|
| [91040](https://freesound.org/people/zinzan_101/sounds/91040/) | bin 1.aif | zinzan_101 | break_plastic |
| [97605](https://freesound.org/people/cognito%20perceptu/sounds/97605/) | gravel drive.wav | cognito perceptu | gravel |
| [125520](https://freesound.org/people/krissyeliot/sounds/125520/) | car-horn.wav | krissyeliot | honk |
| [144890](https://freesound.org/people/Adam_N/sounds/144890/) | Crack_of_branch.wav | Adam_N | break_wood |
| [164585](https://freesound.org/people/Adam_N/sounds/164585/) | Thump 1.wav | Adam_N | set_light, set_heavy |
| [174892](https://freesound.org/people/toiletrolltube/sounds/174892/) | 110717_02 (3) seagull.wav | toiletrolltube | gull |
| [174899](https://freesound.org/people/toiletrolltube/sounds/174899/) | 110717_02 (4) seagull.wav | toiletrolltube | gull |
| [174902](https://freesound.org/people/toiletrolltube/sounds/174902/) | 110728_01 (3) seagull.wav | toiletrolltube | gull |
| [178889](https://freesound.org/people/martian/sounds/178889/) | car park skiding corner.wav | martian | skid |
| [183453](https://freesound.org/people/corkscr3w/sounds/183453/) | Wood Crack 1 | corkscr3w | break_wood |
| [208696](https://freesound.org/people/peridactyloptrix/sounds/208696/) | Glass smash under boot (+ footsteps) | peridactyloptrix | break_glass |
| [212143](https://freesound.org/people/qubodup/sounds/212143/) | SPLASH (by blaukreuz) | qubodup | splash |
| [217390](https://freesound.org/people/18hiltc/sounds/217390/) | Tapping Plastic1.wav | 18hiltc | break_plastic |
| [237337](https://freesound.org/people/Donmann/sounds/237337/) | Car by slow DonFX.wav | Donmann | car |
| [237338](https://freesound.org/people/Donmann/sounds/237338/) | Car by slow Civic and Volvo DonFX.wav | Donmann | car |
| [237339](https://freesound.org/people/Donmann/sounds/237339/) | Car by slow Acura DonFX.wav | Donmann | car |
| [241721](https://freesound.org/people/addiofbaddi/sounds/241721/) | MERCEDES passing medium speed.wav | addiofbaddi | car |
| [253953](https://freesound.org/people/Yoyodaman234/sounds/253953/) | Thunder 1 | Yoyodaman234 | thunder_near_2 |
| [272540](https://freesound.org/people/sturmankin/sounds/272540/) | lino_01c_barefeet_run.wav | sturmankin | step_hard |
| [316579](https://freesound.org/people/EpicWizard/sounds/316579/) | Water_Paddle_med_017.wav | EpicWizard | slosh |
| [316580](https://freesound.org/people/EpicWizard/sounds/316580/) | Water_Paddle_med_018.wav | EpicWizard | slosh |
| [316586](https://freesound.org/people/EpicWizard/sounds/316586/) | Water_Paddle_medsoft_008.wav | EpicWizard | slosh |
| [319224](https://freesound.org/people/worthahep88/sounds/319224/) | Running in place Dirt Tennis Shoes.wav | worthahep88 | step_sand |
| [319225](https://freesound.org/people/worthahep88/sounds/319225/) | Running Dirt Tennis Shoes.wav | worthahep88 | step_sand |
| [323427](https://freesound.org/people/Sevin7/sounds/323427/) | rainfall | Sevin7 | rain |
| [331685](https://freesound.org/people/LouisDirector/sounds/331685/) | GullsChatter.wav | LouisDirector | gull |
| [334683](https://freesound.org/people/Yoyodaman234/sounds/334683/) | Metal Shed Door Close 1 | Yoyodaman234 | door_stop |
| [336487](https://freesound.org/people/Faulkin/sounds/336487/) | Boom_01.wav | Faulkin | crate_open, set_heavy |
| [340494](https://freesound.org/people/mickyman5000/sounds/340494/) | Steel_Sheet_Hitting.wav | mickyman5000 | crash, break_metal |
| [345073](https://freesound.org/people/metrostock99/sounds/345073/) | DRILL GUN 2X.wav | metrostock99 | drill |
| [346692](https://freesound.org/people/Adam_N/sounds/346692/) | Body fall_04.wav | Adam_N | flop |
| [349267](https://freesound.org/people/Adam_N/sounds/349267/) | Clatter wood_08.wav | Adam_N | break_wood |
| [349268](https://freesound.org/people/Adam_N/sounds/349268/) | Clatter wood_07.wav | Adam_N | break_wood |
| [354095](https://freesound.org/people/Bini_trns/sounds/354095/) | Seven branches are breaking (short), close up, H6.wav | Bini_trns | break_leaves |
| [354097](https://freesound.org/people/Bini_trns/sounds/354097/) | rip of a rotten bough, close up, H6.wav | Bini_trns | break_leaves |
| [361772](https://freesound.org/people/kingsrow/sounds/361772/) | 2016-10-06 Thunder Crack.wav | kingsrow | thunder_near |
| [369073](https://freesound.org/people/newagesoup/sounds/369073/) | VSH-04-fist-thump-concrete wall-short.wav | newagesoup | break_stone |
| [369106](https://freesound.org/people/newagesoup/sounds/369106/) | VSH-49-plastic-crack-bright-slam-med.wav | newagesoup | break_plastic |
| [369109](https://freesound.org/people/newagesoup/sounds/369109/) | VSH-14-fist-slam-concrete wall-short.wav | newagesoup | break_stone |
| [378292](https://freesound.org/people/13GPanska_Langerova_Lucie/sounds/378292/) | destruction of tree branch.wav | 13GPanska_Langerova_Lucie | break_wood |
| [386222](https://freesound.org/people/ldezem/sounds/386222/) | Wood - Chopping 4 | ldezem | break_wood |
| [387983](https://freesound.org/people/DCPoke/sounds/387983/) | Car Door Open and Close 01.wav | DCPoke | car_door, car_open |
| [389665](https://freesound.org/people/TylerAM/sounds/389665/) | Thump; close.wav | TylerAM | set_light, set_heavy |
| [389793](https://freesound.org/people/krnash/sounds/389793/) | Breaking Glass Window.wav | krnash | crash, break_glass |
| [389804](https://freesound.org/people/krnash/sounds/389804/) | Shattering Glass.wav | krnash | break_glass |
| [394071](https://freesound.org/people/sophoclesarvanitis/sounds/394071/) | thunder1.aif | sophoclesarvanitis | thunder_far |
| [398032](https://freesound.org/people/swordofkings128/sounds/398032/) | Splash | swordofkings128 | splash |
| [398460](https://freesound.org/people/bigwinky/sounds/398460/) | sliding_door_opening.wav | bigwinky | van_slide |
| [398894](https://freesound.org/people/Anthousai/sounds/398894/) | sweetarts 02.wav | Anthousai | set_light |
| [399326](https://freesound.org/people/Anthousai/sounds/399326/) | thunder - thunder roll 02.wav | Anthousai | thunder_far_2 |
| [401198](https://freesound.org/people/eardeer/sounds/401198/) | GettingCloserThumps.wav | eardeer | set_heavy, crash, bump, break_metal |
| [403546](https://freesound.org/people/LamaMakesMusic/sounds/403546/) | Shutter_Open_Close.wav | LamaMakesMusic | door_roll |
| [404300](https://freesound.org/people/NicoTech/sounds/404300/) | car door outside.wav | NicoTech | car_door, car_open |
| [404829](https://freesound.org/people/nilbul/sounds/404829/) | Water splash | nilbul | splash |
| [405386](https://freesound.org/people/jaguarrrr/sounds/405386/) | masking_tape_2.wav | jaguarrrr | cut, crate_open |
| [405647](https://freesound.org/people/apinasaundi/sounds/405647/) | found can crush 2.wav | apinasaundi | break_metal |
| [405664](https://freesound.org/people/apinasaundi/sounds/405664/) | found teippi 1.wav | apinasaundi | cut |
| [405705](https://freesound.org/people/apinasaundi/sounds/405705/) | found matress hit.wav | apinasaundi | flop |
| [411070](https://freesound.org/people/Hjkloom11/sounds/411070/) | Crumpling Leaves | Hjkloom11 | break_leaves |
| [414848](https://freesound.org/people/Link-Boy/sounds/414848/) | metal bang.mp3 | Link-Boy | break_metal |
| [415236](https://freesound.org/people/Cheeseness/sounds/415236/) | rain_tin_roof.flac | Cheeseness | roof |
| [422727](https://freesound.org/people/Grubzyy/sounds/422727/) | S_Tear_Tape.wav | Grubzyy | cut, crate_open |
| [422737](https://freesound.org/people/Grubzyy/sounds/422737/) | S_Tear_Cardboard.wav | Grubzyy | crate_open, set_light |
| [426021](https://freesound.org/people/HoBoTrails/sounds/426021/) | Car Accident with Squeal and Crash | HoBoTrails | crash |
| [427390](https://freesound.org/people/zembacraftworks/sounds/427390/) | Plastic Trash Can | zembacraftworks | break_plastic |
| [429802](https://freesound.org/people/Camilo_Vargas13/sounds/429802/) | Pasos Tierra.wav | Camilo_Vargas13 | step_grass |
| [430702](https://freesound.org/people/juanj105/sounds/430702/) | 47. Jarrón rompiendose.wav | juanj105 | break_stone |

## Motor des Vans (`engine/`)

Echte Aufnahmen, gleiche Quelle und Lizenz: ein Mercedes 190 E 16V auf dem Prüfstand, je ein Mikrofon am Auspuff und
im Motorraum (Chippy569), dazu Gangwechsel und Nachzünder von anderen. `tools/cut_engine_sound.py` liest sie nach
Kurbelwinkel ab, damit jedes Arbeitsspiel gleich lang ist und alle Schichten im Takt laufen:
`blender -b --factory-startup -P tools/cut_engine_sound.py -- <ordner mit den aufnahmen>`. Die Dateien müssen
unkomprimiert importiert bleiben (`compress/mode=0`), weil die Schichten auf den Abtastwert genau
gleichzeitig laufen. Gespielt werden sie von `vehicles/van/engine_sound.gd`, nicht von `core/sfx.gd`.

| Datei | Inhalt |
|---|---|
| idle | Leerlauf bei 850 U/min |
| load_1300 … load_6200 | unter Last bei dieser Drehzahl |
| coast_1300 … coast_6200 | Schubbetrieb (Gas weg) bei dieser Drehzahl |
| start, stop | Anlasser, Abstellen |
| shift | Gangwechsel |
| overrun | Nachzünder im Auspuff nach dem Gaswegnehmen |

| Nummer | Titel | Von | Verwendet in |
|---|---|---|---|
| [162499](https://freesound.org/people/Chippy569/sounds/162499/) | Acceleration Sweep - 4062.wav | Chippy569 | load_1900, _3700, _4900 (Motorraum) |
| [162500](https://freesound.org/people/Chippy569/sounds/162500/) | 17_ShortSweep_Distant.wav | Chippy569 | nur als Vorbild für die Klangfarbe |
| [162501](https://freesound.org/people/Chippy569/sounds/162501/) | 17_ShortSweep_D6.wav | Chippy569 | load_1900 … load_6200 (Auspuff) |
| [162502](https://freesound.org/people/Chippy569/sounds/162502/) | 18_MedSweep_4062.wav | Chippy569 | idle, alle coast_… (Motorraum) |
| [162507](https://freesound.org/people/Chippy569/sounds/162507/) | 19_500_4062.wav | Chippy569 | load_1300 |
| [162510](https://freesound.org/people/Chippy569/sounds/162510/) | 19_2500_4062.wav | Chippy569 | load_2700 |
| [162513](https://freesound.org/people/Chippy569/sounds/162513/) | 20_6500_4062.wav | Chippy569 | load_6200 |
| [162515](https://freesound.org/people/Chippy569/sounds/162515/) | 21_500_D6.wav | Chippy569 | idle |
| [162517](https://freesound.org/people/Chippy569/sounds/162517/) | 21_2500_Distant.wav | Chippy569 | nur als Vorbild für die Klangfarbe |
| [162518](https://freesound.org/people/Chippy569/sounds/162518/) | 21_2500_D6.wav | Chippy569 | coast_2700 |
| [162521](https://freesound.org/people/Chippy569/sounds/162521/) | 21_6500_D6.wav | Chippy569 | coast_4900, _6200 |
| [162523](https://freesound.org/people/Chippy569/sounds/162523/) | 23_StartISmall_4062.wav | Chippy569 | start |
| [162525](https://freesound.org/people/Chippy569/sounds/162525/) | 23_StartBig_D6.wav | Chippy569 | load_1300, coast_1300, _1900, _3700 (Auspuff) |
| [162526](https://freesound.org/people/Chippy569/sounds/162526/) | 23_StartBig_4062.wav | Chippy569 | stop |
| [332386](https://freesound.org/people/gladkiy/sounds/332386/) | drive_away_FORD_TRANSIT_AMBULANCE.wav | gladkiy | nur als Vorbild für die Klangfarbe |
| [344574](https://freesound.org/people/kmyers1316/sounds/344574/) | Car_Starting_GearShift.wav | kmyers1316 | shift |
| [385935](https://freesound.org/people/P%C3%B3l/sounds/385935/) | S012_Engine_Backfire_Mono.wav | Pól | overrun |

## Kneipenmusik (`music/pub_*.ogg`)

Selbst gerechnet mit `tools/build_pub_music.py`: eigene Themen (Noten im Skript), Soli, Begleitung und
Bassläufe mit festem Startwert gewürfelt, Klavier, Kontrabass und Besen aus Teiltönen und Rauschen. Keine
fremden Aufnahmen, keine Klangbibliothek, keine bekannte Melodie. Neu erzeugen mit
`blender -b --factory-startup -P tools/build_pub_music.py`, nur messen mit `-- --check` dahinter.

| Datei | Titel | Inhalt |
|---|---|---|
| pub_fifteen_minute_standup | Fifteen Minute Stand-up | Swing in F, 122 Schläge je Minute, 100 Takte |
| pub_round_on_the_intern | This Round's on the Intern | langsamer Blues in B, 88 Schläge je Minute, 72 Takte |

## Boote (`boats/*.wav`, `splash*`, `slosh*`, `boat_horn`, `rope`)

Selbst gerechnet mit `tools/build_boat_sound.py` (Rauschen, Teiltöne, fester Startwert), keine fremden Aufnahmen;
`splash` und `slosh` klingen nur, wenn die echte Aufnahme (`.ogg`) fehlt.
Neu erzeugen mit `blender -b --factory-startup -P tools/build_boat_sound.py`. Die fünf Schleifen in `boats/` werden
unkomprimiert importiert (`compress/mode=0`), sonst stimmt das Ende der Schleife nicht.

| Datei | Inhalt |
|---|---|
| boats/outboard_low, _high | Zweitakt-Außenborder bei 1500 und 4600 U/min |
| boats/diesel_low, _high | Bootsdiesel bei 700 und 2300 U/min |
| boats/water | Wasser am Rumpf |
| splash, splash_2, _3 | Klatschen ins Wasser |
| slosh, slosh_2, _3 | Schwappen, Schwimmzüge |
| boat_horn | Signalhorn |
| rope | knarrende Leine |

## Angeln (`tools/build_fishing_sound.py`)

Selbst gerechnet, keine fremden Aufnahmen.

| Datei | Klang |
|---|---|
| rod_cast | Wurf: Rute peitscht, Schnur läuft ab |
| reel_tick, _2, reel_in, reel_run | Rolle: ein Klicken, Einholen, Bremse beim Ausreißen |
| line_creak, _2, line_snap | Schnur knarrt, Schnur reißt |
| fish_plop, fish_nibble, fish_bite, fish_hook | Pose im Wasser, Knabbern, Biss, Anschlag |
| fish_calm | Zeichen zum Keschern |
| fish_flap, _2, _3 | Fisch zappelt auf dem Boden |
| gull, _2, _3 | Möwen über den guten Stellen (nur, wenn die Aufnahme `gull.ogg` fehlt) |
| catch_common … catch_legendary | Fang, je Seltenheitsstufe einer |

## Billard (`pool_*.ogg`)

Echte Aufnahmen von [Freesound](https://freesound.org), alle **CC0 1.0** (geprüft am 23.12.2026): frei nutzbar,
auch kommerziell, ohne Namensnennung. Geschnitten, gefiltert und in der Lautheit angeglichen von
`tools/cut_pool_sfx.py`; dort steht je Klang die genaue Stelle. Die Originale liegen nicht im Projekt.

| Nummer | Titel | Von | Verwendet in |
|---|---|---|---|
| [539854](https://freesound.org/people/Za-Games/sounds/539854/) | billiard ball clack | Za-Games | pool_click |
| [350918](https://freesound.org/people/csaszi/sounds/350918/) | BILLIARD pool shots- CsG.wav | csaszi | pool_click_2, _3, pool_crack, _3, pool_rail, _2 |
| [204187](https://freesound.org/people/reg7783/sounds/204187/) | pool_break.wav | reg7783 | pool_click_4, pool_crack_2 |
| [886454](https://freesound.org/people/harrisonlace/sounds/886454/) | SPRTIndor_Billiards Cue Strike x 3 | harrisonlace | pool_cue, _2, _3 |
| [42364](https://freesound.org/people/mccarthy@bedmas.com/sounds/42364/) | pool-ball-bounce-off-rail.wav | mccarthy@bedmas.com | pool_rail_3 |
| [441857](https://freesound.org/people/Yarmonics/sounds/441857/) | B_1 pool ball falling.wav | Yarmonics | pool_drop |
| [732675](https://freesound.org/people/LewisEmmott5/sounds/732675/) | Pool Table Ball Release | LewisEmmott5 | pool_drop, _2 |
| [365477](https://freesound.org/people/Caitlin_100/sounds/365477/) | Adding chalk to a snooker cue | Caitlin_100 | pool_chalk |

## Weitere Klänge

Die vollständigen Pakete (Interface Sounds, UI Audio, Impact Sounds, Digital Audio,
Sci-fi Sounds, Music Jingles) liegen nicht im Projekt; bei Bedarf neu von kenney.nl laden.
