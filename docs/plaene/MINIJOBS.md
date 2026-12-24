# Minijobs im frühen Spiel

Stand 24.12.2026: Grundlage und alle drei Jobs sind gebaut: Pizza, Angeln, Robotaxis.

**Ziel:** In der ersten Stunde nebenbei Geld verdienen, vor allem während das erste Modell trainiert. Drei Jobs für 1 bis 4 Freunde, jeder in ein bis drei Minuten erledigt, jeder für sich spielbar.

Kennzeichnung: **[G]** im Code gelesen oder gemessen, **[R]** gerechnet, **[A]** Annahme, alles andere ist Entwurf.

## Warum genau dort

- Beim ersten Training hat eine normale Gruppe 9 von 14 Spielstunden nichts zu tun, eine langsame 14,5 von 24. Am Stück sind das bis zu 5 bis 7 echte Minuten [G, `tools/balance_check.gd`].
- In derselben Zeit rutscht die Kasse in den Kredit: tiefster Stand etwa −1.700 € (normal) und −1.900 € (langsam) [G].
- Ein Job soll also kurz sein, sich jederzeit unterbrechen lassen und die Kasse über null halten.

## Die drei Jobs

### 1. „Slice as a Service“: Pizza ausliefern für RackLord

Raidolfo erzählt heute schon, dass Marios Roller seit März kaputt ist [G]. Jetzt springt ihr mit dem Van ein.

- **Ablauf:** E an der Theke nimmt eine Tour mit bis zu drei Pizzen an. Kartons in den Van, das Navi zeigt das nächste Haus, dort zur Tür laufen und klingeln. Der Bewohner öffnet, nimmt die Pizza und sagt einen Satz dazu.
- **Kniff:** Jede Pizza hat eine Temperatur und einen Belag. Kalt wird sie mit der Zeit, der Belag verrutscht bei harten Bremsungen, Remplern und Sprüngen. Beides kostet nur Trinkgeld, der Grundlohn bleibt.
- **Zu mehreren:** Wer mitfährt und den Karton auf dem Schoß hält, schützt den Belag. Einer fährt, einer sucht Hausnummern und rennt zur Tür.
- **Wege:** 63 Häuser kommen infrage, 190 bis 550 m Fahrweg ab Trattoria [G]. Eine Dreier-Tour dauert rund drei Minuten [R].
- **Lohn:** 90 € je Pizza, dazu bis zu 60 € Trinkgeld.

### 2. „Gone Phishing“: Angeln vom Boot (gebaut)

Dazugekommen sind fünf Seltenheitsstufen, siehe „Seltenheit“ weiter unten.

- **Ablauf:** An jeder der drei Anlegestellen steht ein Ständer mit Leihruten, kostenlos wie die Schaufeln. Mit dem Boot hinaus, Möwen und Ringe auf dem Wasser zeigen gute Stellen. Auswerfen, auf den Biss warten, anschlagen, einholen. Verkauft wird an den Fischkisten, die auf allen drei Stegen schon stehen [G].
- **Kniff:** Beim Einholen zählt die Spannung der Schnur. Zu fest, und sie reißt; zu locker, und der Fisch ist weg. Am DualSense wird R2 mit der Spannung schwerer, bei anderen Pads rattert es.
- **Bedienung:** LMB oder R2 halten holt aus, loslassen wirft. Beim Drill holt dieselbe Taste ein, A/D, linker Stick oder die Maus lehnt die Rute gegen den Fisch. Wer im Boot in der Hotbar etwas anderes wählt, legt die Rute weg, erst dann gibt R2 wieder Gas.
- **Zu mehreren:** Einer steuert, bis zu drei angeln. Große Fische ziehen das Boot, und jemand anderes muss sie rechtzeitig mit dem Kescher holen.
- **Fische:** 15 Stück von Cache Cod bis The Unicorn, dazu Müll wie der Deprecated Boot (ein Stiefel). Gefangene Fische sind Gegenstände: tragen, werfen, Freunden vor die Füße klatschen.
- **Vom Steg** geht es auch, dort beißen nur kleine. So steht niemand ohne Boot dumm da.
- **Lohn:** 20 bis 150 € je Fisch, Epic bis 280 €, Legendary bis 600 €. Jeder verkaufte Fisch drückt den Preis bis zum nächsten Tag um 8 %, höchstens auf 40 %.

**Seltenheit**

| Stufe | Grundchance | Preis | Beim Fang |
|---|---|---|---|
| Common | 62 % | 20–42 € | Platschen, zwei Holztöne |
| Uncommon | 24 % | 39–81 € | grüne Sterne, kurzer Lauf |
| Rare | 10 % | 74–153 € | blauer Ring, Blitz, Glockenakkord; Schnur leuchtet schon im Drill |
| Epic | 3,2 % | 143–280 € | Lichtkegel, der Fisch schwebt, Schriftzug, Chor |
| Legendary | 0,8 % | 315–598 € | Wassersäule, goldener Kegel, Konfetti und Münzen für alle in der Nähe, Fanfare |

- Glück heben: Schwärme unter Möwen, goldener Schimmer, Dämmerung, Regen, dazu ein Trost nach einer Pechsträhne.
- Epic und Legendary beißen nur vom Boot aus, Legendary höchstens einmal am Tag.
- Jeder Fang zeigt eine Karte mit Gewicht, Preis und einem Spruch. Das Fangbuch steht in der App „Gigs“, was fehlt, als Schatten mit Hinweis.

### 3. „Human in the Loop“: Robotaxis helfen (gebaut)

Die Pardon-Robotaxis fahren schon durchs Tal, manche mit einem Pylon auf der Nase [G]. Jetzt bleibt ab und zu eins mit Warnblinker am Rand stehen und entschuldigt sich höflich. Eine KI-Firma verdient ihr erstes Geld damit, einer fremden KI zu helfen.

- **Ablauf:** Das Telefon meldet ein Taxi in der Nähe der Garage. Hingehen, Ursache finden, beheben, das Taxi bedankt sich und fährt weiter.
- **Drei Ursachen zum Start:**
  - Pylon auf der Nase: E halten und abziehen.
  - Jemand hat einen Ring aus Pylonen aufgestellt: wegtragen. Umfahren geht auch, bringt aber weniger.
  - Das Taxi zweifelt an euch und zeigt ein CAPTCHA: „Select all squares with a profitable startup“.
- **Zu mehreren:** Beim Ring tragen alle, beim CAPTCHA klicken alle auf dieselben Kacheln. Später: ein Taxi mit leerem Akku gemeinsam anschieben.
- **Warum dieser Job:** Er geht zu Fuß, allein und in gut einer Minute. Pizza belegt den Van, Angeln das Boot, so hat auch der Vierte etwas zu tun.
- **Lohn:** 150 bis 200 € je Einsatz. Abzug vom Trinkgeld: langes Warten, falsche Antworten, umgefahrene Pylone, Rempler.
- **Dazu gebaut:** ein Schalter „On call“ in der App, Kreidekreis und Tränenpfütze am Boden, das Taxi redet über seine Lage, Pylone darf man behalten, nach fünf Einsätzen gibt es den Pylonen-Hut.

Andere Ideen für den dritten Platz: ausgebüxte Mähroboter einfangen, Postvan-Aushilfe (der Pizza zu ähnlich), Autowäsche an der Tankstelle.

## Lohn und Grenzen

| Job | je Einsatz | Dauer | Grenze je Spieltag (20 min) | höchstens je Spieltag |
|---|---|---|---|---|
| Pizza | 270–450 € | 3 min | 4 Touren, 10 bis 2 Uhr | 1.800 € |
| Angeln | 20–598 € | 25 s je Fisch | Preis fällt mit jedem Verkauf | etwa 1.000 € |
| Robotaxi | 150–200 € | 1–2 min | 5 Einsätze, immer nur einer offen | 1.000 € |

- Zusammen höchstens etwa 3.800 € je Spieltag, für die ganze Gruppe und nur, wenn alle durcharbeiten. Die Grenzen gelten je Gruppe, nicht je Kopf, sonst wäre zu viert alles viermal so viel wert.
- **Zum Vergleich** [G]: gebrauchte Blitzbyte 890 €, T25 Lite 2.100 €, Deskjockey 1.900 €, RackLord R2 4.200 €. Alle Funde zusammen sind bei 4.000 € gedeckelt.
- Der Lohn geht in die Firmenkasse und zählt weder für MRR noch für Runway, die Kriterien der Seed-Runde bleiben unberührt. Das Telefon zeigt, wer wie viel beigetragen hat.
- Die Löhne wachsen nicht mit. Mit der Seed-Runde werden sie zur Nebensache, die Jobs bleiben zum Spaß offen.

**Probe mit dem Bot** (je 4 Seeds; 200 €/min, solange das erste Modell trainiert und nichts einzubauen ist) [G]:

| Gruppe | verdient | tiefste Kasse vorher | nachher | erster Release |
|---|---|---|---|---|
| langsam | 2.800 € | −1.911 € | +762 € | unverändert |
| normal | 2.300 € | −1.688 € | +652 € | unverändert |
| geübt | 1.500 € | −6.589 € | −6.877 € | unverändert |

- Der Bot arbeitet dabei 8 bis 14 echte Minuten durch. Echte Gruppen werden weniger verdienen.
- Die Jobs machen den Anfang also sicherer, nicht schneller. Der geübten Gruppe helfen sie kaum, sie kauft bewusst auf Kredit. Selbst mit 800 €/min kam der Release nicht früher, weil in den Servern kein Steckplatz für weitere Karten frei war.

**Nachgerechnet mit dem gebauten Pizza-Job** (`test_gigs_balance.gd`, je 3 Seeds, 70 Spielstunden) [G]. „Gierig“ kauft vom Lohn früh weiter ein und hat alle Funde:

| Gruppe | Release | Seed-Runde | verdient | tiefste Kasse |
|---|---|---|---|---|
| normal, ohne Pizza | 21,4 h | 46,8 h | 0 € | −1.688 € |
| normal, mit Pizza | 21,4 h | 46,8 h | 3.240 € | +247 € |
| normal, gierig | 21,7 h | 53,1 h | 3.780 € | +724 € |
| langsam, ohne Pizza | 36,3 h | 66,9 h | 0 € | −1.815 € |
| langsam, mit Pizza | 43,4 h | 69,6 h | 4.050 € | +546 € |
| langsam, gierig | 36,3 h | 64,6 h | 3.510 € | −5.555 € |


**Nachgerechnet mit dem gebauten Angeln** (`test_fishing_day.gd`, je 60 Ausflüge) [G]. Ein Ausflug sind 8,5 Minuten am Wasser, ein ganzer Tag 15:

| Wer und wo | Fische | verdient |
|---|---|---|
| Anfänger vom Steg | 18 | 457 € |
| geübt, irgendwo auf dem See | 18 | 646 € |
| geübt, unter den Möwen | 22 | 959 € |
| geübt, den ganzen Tag | 40 | 1.471 € |
| zu viert, den ganzen Tag | 159 | 2.704 € |

- Angelt einer jeden Tag für 1.000 €, während ein anderer alle Pizzatouren fährt, kommt der erste Release zur selben Zeit wie nur mit Pizza (normal 21,4 h, langsam 43,4 h). Die tiefste Kasse steigt auf +1.247 € bzw. +2.546 €.
- Zu viert den ganzen Tag angeln und dazu alle Pizzatouren wären bis zu 4.500 €, mehr als die geplanten 3.800 €. Das schafft nur, wer dafür die Garage stehen lässt.

**Nachgerechnet mit den gebauten Robotaxis** (`test_gigs_balance.gd`, 3 Seeds, 70 Spielstunden; je Einsatz 1,3 Spielstunden) [G]. „Alle drei“ heißt: ein Freund angelt jeden Tag für 1.000 €, der andere fährt alle Pizzatouren und hilft jedem Taxi:

| Gruppe | Release | Seed-Runde | verdient | tiefste Kasse |
|---|---|---|---|---|
| normal, nur Robotaxis | 21,4 h | 46,9 h | 2.133 € | −190 € |
| normal, alle drei | 21,4 h | 46,9 h | 6.107 € | +1.647 € |
| langsam, nur Robotaxis | 40,4 h | 69,4 h | 2.933 € | +65 € |
| langsam, alle drei | 43,4 h | 70,0 h | 8.050 € | +3.307 € |

- Der Release kommt in keinem Fall früher als ohne Jobs, die Kasse steht am tiefsten Punkt besser da.

- Abkürzen lässt sich damit nichts. Wer langsam spielt und trotzdem jede Tour fährt, kommt sogar 7 Spielstunden (knapp 6 echte Minuten) später zum ersten Release, weil die Zeit beim Einbauen fehlt.

## So erfährt man davon

- Neue Telefon-App „Gigs“: offene Einsätze, Lohn, was heute noch geht, und ein Knopf fürs Navi.
- Startet das erste Training, sagt der Zielhinweis: „While it trains: earn a little on the side.“
- Wird in der Garage etwas fertig, meldet sich das Telefon. Eine angefangene Tour darf man ohne Strafe abbrechen.

## Technik

**Gemeinsam**
- `core/sim/gig_board.gd` ohne Nodes: Angebot, Grenzen, Löhne, Spielstand. Werte in `data/gigs/*.tres`.
- `world/gigs/gig_sync.gd` (`world.gigs`): Der Host vergibt, prüft und zahlt aus, nach dem Vorbild von `world/talk/talk_sync.gd`.
- Neue Buchungsart `job` in `Ledger.MERGED`, nicht in `INCOME`, dazu eine Zeile in `AppViews.CATEGORIES`.
- `test_gigs_balance.gd` nach dem Vorbild von `test_finds_balance.gd`.

**Pizza** (gebaut, Einzelheiten in `docs/ARCHITEKTUR.md`, Abschnitt „Minijobs“)
- `core/sim/pizza_run.gd` ohne Nodes: Temperatur, Belag, Trinkgeld. Stöße liefert der Van, Treffer meldet schon `van.damage`.
- Adressen aus `StoryPlan.homes` mit Hausnummer und Bewohnern, Türen und Figuren aus `TownLife`. Neu ist das Klingeln.
- Neuer Gegenstand `pizza` mit eigenem Modell in `pizza.glb` (`tools/blender/build_pizza.py`), dazu Ausgabetisch, Aufsteller und Dachschild.

**Angeln** (gebaut, Einzelheiten in `docs/ARCHITEKTUR.md`, Abschnitt „Minijobs“)
- Regeln ohne Nodes in `minigames/fishing/`, Markt und Fangbuch in `core/sim/fish_book.gd`, Welt und Netz in `world/fishing/`.
- Im Boot geht jetzt auch die Hotbar (`BlobAboard`), mit Rute sieht man die eigenen Hände.
- Klänge selbst gerechnet (`tools/build_fishing_sound.py`), Modelle aus `build_fish.py` und `build_fishing.py`.

**Robotaxi** (gebaut, Einzelheiten in `docs/ARCHITEKTUR.md`, Abschnitt „Minijobs“)
- Anfahren, am Rand halten und weiterfahren wie der Postvan (`ErrandRoute`, `TrafficCar.Errand`). Beide gehen gleichzeitig: Das Taxi hält mindestens 45 m Abstand zu Paketplätzen und zum Halt des Postvans, der Verkehr kommt auch am Ring vorbei (`test_breakdown_spot.gd`) [G].
- Regeln in `core/sim/taxi_desk.gd` und `taxi_call.gd`, Welt und Netz in `world/gigs/taxi_*.gd`, das Fenster ist `ui/captcha_overlay.gd`.
- Ohne Straßenverkehr gibt es keine Einsätze.

## Reihenfolge

1. **Grundlage und Pizza (fertig).** Nutzt am meisten Vorhandenes: Laden, Häuser, Navi, Van. Umfang mittel.
2. **Angeln (fertig).** Am meisten Neues: Bedienung im Boot, Drill, Modelle, Klänge.
3. **Robotaxi (fertig).** Kleinster Job, danach hat jeder in der Gruppe etwas zu tun.

Jeder Schritt mit eigenen Tests, Probe mit Host und Gast, Balancing-Vergleich vorher und nachher und eigenem Commit.

`docs/TODO.md` empfiehlt, vor neuen Funktionen mit Menschen zu spielen. Die Jobs zielen auf eine Frage, die dort noch offen ist: den Leerlauf beim ersten Training.

## Zu entscheiden

- Bleiben die Boote kostenlos? Vorschlag: ja, sonst frisst die Miete den ersten Fang.
- Lohn in die Firmenkasse statt an einzelne Spieler? Vorschlag: ja, Spieler haben kein eigenes Geld.
