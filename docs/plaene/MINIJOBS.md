# Minijobs im frühen Spiel

Stand 24.12.2026: Schritt 1 (Grundlage und Pizza) ist gebaut, Robotaxis und Angeln sind noch Plan.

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

### 2. „Gone Phishing“: Angeln vom Boot

- **Ablauf:** An jeder der drei Anlegestellen steht ein Ständer mit Leihruten, kostenlos wie die Schaufeln. Mit dem Boot hinaus, Möwen und Ringe auf dem Wasser zeigen gute Stellen. Auswerfen, auf den Biss warten, anschlagen, einholen. Verkauft wird an den Fischkisten, die auf allen drei Stegen schon stehen [G].
- **Kniff:** Beim Einholen zählt die Spannung der Schnur. Zu fest, und sie reißt; zu locker, und der Fisch ist weg. Am DualSense wird R2 mit der Spannung schwerer, bei anderen Pads rattert es.
- **Bedienung:** LMB oder R2 halten holt aus, loslassen wirft. Beim Drill holt dieselbe Taste ein, Maus oder rechter Stick hält die Rute gegen den Fisch. F oder ○ legt die Rute weg, erst dann gibt R2 wieder Gas.
- **Zu mehreren:** Einer steuert, bis zu drei angeln. Große Fische ziehen das Boot, und jemand anderes muss sie rechtzeitig mit dem Kescher holen.
- **Fische:** Cache Cod, Carp Diem, Stack Flounder, Zero-Day Eel, Long-Tail Trout, dazu Deprecated Boot (ein Stiefel) und einmal am Tag The Whale. Gefangene Fische sind Gegenstände: tragen, werfen, Freunden vor die Füße klatschen.
- **Vom Steg** geht es auch, dort beißen nur kleine. So steht niemand ohne Boot dumm da.
- **Lohn:** 25 bis 120 € je Fisch, The Whale 400 €. Jeder verkaufte Fisch drückt den Preis bis zum nächsten Tag um 8 %, höchstens auf 40 %.

### 3. „Human in the Loop“: Robotaxis helfen (mein Vorschlag)

Die Pardon-Robotaxis fahren schon durchs Tal, manche mit einem Pylon auf der Nase [G]. Jetzt bleibt ab und zu eins mit Warnblinker am Rand stehen und entschuldigt sich höflich. Eine KI-Firma verdient ihr erstes Geld damit, einer fremden KI zu helfen.

- **Ablauf:** Das Telefon meldet ein Taxi in der Nähe der Garage. Hingehen, Ursache finden, beheben, das Taxi bedankt sich und fährt weiter.
- **Drei Ursachen zum Start:**
  - Pylon auf der Nase: E halten und abziehen.
  - Jemand hat einen Ring aus Pylonen aufgestellt: wegtragen. Umfahren geht auch, bringt aber weniger.
  - Das Taxi zweifelt an euch und zeigt ein CAPTCHA: „Select all squares with a profitable startup“.
- **Zu mehreren:** Beim Ring tragen alle, beim CAPTCHA rufen alle durcheinander. Später: ein Taxi mit leerem Akku gemeinsam anschieben.
- **Warum dieser Job:** Er geht zu Fuß, allein und in gut einer Minute. Pizza belegt den Van, Angeln das Boot, so hat auch der Vierte etwas zu tun.
- **Lohn:** 150 bis 200 € je Einsatz.

Andere Ideen für den dritten Platz: ausgebüxte Mähroboter einfangen, Postvan-Aushilfe (der Pizza zu ähnlich), Autowäsche an der Tankstelle.

## Lohn und Grenzen

| Job | je Einsatz | Dauer | Grenze je Spieltag (20 min) | höchstens je Spieltag |
|---|---|---|---|---|
| Pizza | 270–450 € | 3 min | 4 Touren, 10 bis 2 Uhr | 1.800 € |
| Angeln | 25–120 € | 40 s je Fisch | Preis fällt mit jedem Verkauf | etwa 1.000 € |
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

**Angeln**
- `minigames/fishing/fish_fight.gd` (Spannung, Drill) und `fish_plan.gd` (Stellen nach Tiefe, Tageszeit und Wetter, abseits der Strecken in `FleetPlan.ROUTES`), beide ohne Nodes.
- Größter Brocken: Im Boot nimmt der Sitz alle Tasten, Werkzeug geht dort heute nicht [G, `actors/blob/blob.gd:225`]. Die Rute braucht einen eigenen Weg durch `BlobAboard`.
- Schwerer werdendes R2 über `TriggerFeel`, Biss über `Rumble`. Rute, Kescher, Ständer und Fische kommen neu aus Blender.
- Fische, die ins Wasser fallen, schwimmen weg. `WaterFloat` muss sie dafür in Ruhe lassen.

**Robotaxi**
- Anfahren, am Rand halten und weiterfahren kann der Verkehr schon für den Postvan (`ErrandRoute`, `TrafficCar.Errand`) [G]. Zu klären: Postvan und Taxi gleichzeitig unterwegs.
- Der Pylon ist im Modell schon ein eigenes Teil (`Cone`) [G]. Das CAPTCHA erbt von `ui/card_overlay.gd`.
- Ohne Straßenverkehr gibt es keine Einsätze.

## Reihenfolge

1. **Grundlage und Pizza (fertig).** Nutzt am meisten Vorhandenes: Laden, Häuser, Navi, Van. Umfang mittel.
2. **Robotaxi.** Kleinster Job, danach hat jeder in der Gruppe etwas zu tun. Umfang klein bis mittel.
3. **Angeln.** Am meisten Neues: Bedienung im Boot, Drill, Modelle, Klänge. Umfang groß.

Jeder Schritt mit eigenen Tests, Probe mit Host und Gast, Balancing-Vergleich vorher und nachher und eigenem Commit.

`docs/TODO.md` empfiehlt, vor neuen Funktionen mit Menschen zu spielen. Die Jobs zielen auf eine Frage, die dort noch offen ist: den Leerlauf beim ersten Training.

## Zu entscheiden

- Dritter Job: Robotaxis? Vorschlag: ja.
- Bleiben die Boote kostenlos? Vorschlag: ja, sonst frisst die Miete den ersten Fang.
- Lohn in die Firmenkasse statt an einzelne Spieler? Vorschlag: ja, Spieler haben kein eigenes Geld.
