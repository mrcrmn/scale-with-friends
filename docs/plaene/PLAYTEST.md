# Ideen aus dem Playtest

Aufgenommen am 22.12.2026, inzwischen sind alle sechs Punkte umgesetzt (✅). Was offen bleibt, steht in `docs/TODO.md`.

**Anlass:** Während das erste Modell trainiert, entsteht Leerlauf, und man weiß nicht, was man tun soll. Schlafen überspringt die Wartezeit, Erkunden und Gespräche füllen sie. Dazu kommen drei Wünsche rund ums Fahren.

Je Punkt steht zuerst der Wunsch, dann was es heute schon gibt, dann Vorschläge und offene Fragen. Vorschläge sind noch nicht entschieden.

## 1. Schlafen und Zeit überspringen ✅

Umgesetzt. Entschieden: Tagsüber schlafen geht nicht, morgens ist man nüchtern.

**Wunsch**
- Ab einer gewissen Uhrzeit kann man ins Bett gehen oder sich in der Garage aufs Sofa legen und bis zum Morgen schlafen.
- Mit mehreren Leuten in der Lobby müssen alle liegen, erst dann springt die Zeit. Wer schon liegt, wartet auf die anderen.
- Das Wohnhaus wird innen ausgebaut, mit Schlafzimmern und mehreren Betten.

**Heute**
- Ein Spieltag dauert 20 Minuten. Die Nacht von 22 bis 7 Uhr sind also 7,5 Minuten Wartezeit.
- `world/day_clock.gd` kann mit `advance_hours()` schon springen. Die Simulation muss dieselben Stunden mitrechnen, sonst fehlen Training, Umsatz und Stromkosten.
- Das Sofa steht als Deko in der Garage (`garage_decor.glb`). Das Wohnhaus Nr. 42 daneben ist nur Fassade und nicht begehbar, es braucht also Tür, Innenräume, Kollision und Licht.

**Vorschlag**
- Schlafen geht ab 20 Uhr, aufgewacht wird um 7 Uhr. Kurze Abblende, Zeitraffer am Fenster, danach eine Karte „Good morning“: Trainingsfortschritt, Einnahmen, Kosten, neue Nachrichten.
- Anzeige für alle: „2 of 3 in bed“. Aufstehen geht jederzeit. Wer die Verbindung verliert, zählt nicht mit, wer neu beitritt, zählt mit.
- Das Sofa hat einen Platz, die Betten im Haus reichen für die ganze Lobby. Zuerst nur das Sofa und ein paar Feldbetten in der Garage, das Haus danach. So hilft Schlafen früher.
- Bei Überhitzung oder Stromausfall klingelt der Wecker, und alle wachen auf.

**Offen**
- Darf man auch tagsüber schlafen, wenn nur noch das Training läuft?
- Hat Schlafen einen Vorteil außer der Zeit, zum Beispiel ausgenüchtert aufwachen?

## 2. Erkunden lohnt sich ✅

Erste Runde umgesetzt (drei Grabstellen, ein Rack in der Wüste). Entschieden: alle Funde zusammen höchstens 24 CE und 4.000 € Neuwert, ein Bot-Lauf prüft das.

**Wunsch**
- Die Welt ist detailliert und lebendig, soll aber mehr Funktion bekommen: Wer erkundet, wird belohnt.
- Alte Grafikkarten finden: mit einer Schaufel ausgraben, wo ein Hinweis steht („Dig here“), oder in der Wüste aus einem alten Server-Rack mit dem Schraubenzieher ausbauen.
- Man findet eine Anfänger-GPU und spart Geld, das am Anfang knapp ist.

**Heute**
- `world/decor/outdoor_plan.gd` verteilt schon versteckte Fundstücke (`FINDS`) und Schauplätze an den Landstraßen, bisher nur zum Ansehen. Die Wüste gibt es als Zone auf der Karte.
- Den Akkuschrauber hat man aus dem Tutorial. Eine Schaufel gibt es noch nicht, sie braucht `data/tools/*.tres` und ein Modell.
- Teile haben schon einen Zustand (`condition`), eine gefundene Karte kann also gebraucht sein.

**Vorschlag**
- Erste Runde: drei Grabstellen und ein Rack in der Wüste, danach mehr. Hinweise sind Schilder, Kreuze am Boden, Zettel und Sätze von Bewohnern (Punkt 3).
- Zum Ausbau im Wüsten-Rack reicht der Akkuschrauber, damit niemand für einen Fund erst Werkzeug kaufen muss.
- Jeder Fund zählt einmal je Spielstand. Der Host entscheidet und speichert, damit ihn nicht zwei Leute gleichzeitig bekommen.
- Die Plätze wechseln je Spielstand zwischen mehreren möglichen Stellen, sonst kennt man sie beim zweiten Mal.
- Während des ersten Trainings zeigt die Zielführung darauf hin: „Look around the valley“.

**Offen**
- Wie viel darf man höchstens finden, ohne dass der Einkauf am Anfang überflüssig wird? Mit einem Bot-Lauf prüfen.

## 3. Gespräche und Gefallen ✅

Umgesetzt mit fünf Gefallen. Entschieden: Kuchen gibt es im Café.

**Wunsch**
- Man kann mit allen Leuten sprechen, jeder hat etwas zu sagen. Der Text steht als Untertitel am unteren Bildschirmrand.
- Man tut ihnen einen Gefallen: Einem bringt man ein Bier, dem anderen einen Kuchen, der nächste braucht ein Werkzeug.
- Dafür gibt es Geld oder nützliche Dinge für den Anfang. Oder sie bieten an, für uns zu arbeiten: sehr gute Leute, relativ günstig. Das ist der Anreiz, sich mit ihnen zu beschäftigen.

**Heute**
- Bewohner (`world/life/`) haben Haushalt, Geschichte und Tagesablauf, schauen Spielern nach und winken. Sie sind reine Kulisse und werden aus der Spieluhr gerechnet, ohne dass etwas übertragen wird.
- Bier, Kaffee und Wasser gibt es als Gegenstände, Kuchen nicht.
- Bewerber liegen in `data/candidates/*.tres`, die Regeln in `core/sim/staff.gd`. Das GDD sieht Vorstellungsgespräche als kurzen Dialog vor, das passt zusammen.

**Vorschlag**
- Dialoge als Daten (`data/dialogs/*.tres`), Ablauf ohne Nodes und testbar, Anzeige in einer Datei unter `ui/`. E spricht an, E blättert weiter, Zahlen wählen Antworten. Texte englisch und übersetzbar.
- Alle Bewohner bekommen ein bis drei Sätze, passend zu Haushalt, Tageszeit und Ärger über die Garage. Etwa fünf haben eine richtige Bitte.
- Offene Bitten stehen im Telefon, mit Markierung auf der Karte.
- Wer für uns arbeiten will, erscheint danach als Bewerber am Laptop, mit hohem Können und niedrigem Gehalt.
- Host entscheidet über Bitten und Belohnungen und speichert sie. Alle in der Nähe sehen die Untertitel.

**Offen**
- Kuchen: im Café „Bean There“ kaufen oder selbst backen, sobald das Haus eine Küche hat?

**Beim Umsetzen anpassen:** `docs/GDD.md` sagt heute „Bewohner sind Kulisse und beeinflussen den Spielablauf nicht“.

## 4. Van bleibt nach dem Aussteigen stehen ✅

**Wunsch**
- Wer aus einem noch leicht rollenden Auto aussteigt, sieht es unkontrolliert weiterrollen. Dann soll die Motorbremse wirken, damit es zügig zum Stillstand kommt.

**Heute**
- Ohne Fahrer sind in `vehicles/van/van.gd` (`_read_input`) Gas, Bremse und Handbremse 0. Die Motorbremse in `gearbox.gd` (`_torque`) wirkt nur oberhalb der Leerlaufdrehzahl, bei langsamem Rollen bremst also fast nichts. Das ist aus dem Code gelesen, noch nicht nachgemessen.

**Vorschlag**
- Ohne Fahrer bremst der Van sanft bis zum Stand und hält dort auch am Hang fest.
- Ziel zum Nachmessen: aus 15 km/h in etwa zwei Sekunden stehen. Wer bei hohem Tempo abspringt, sieht den Van noch ein Stück weiterfahren.
- Ausnahme ist der Sprung über „Park & Fly“: In der Luft und in der Wertung ändert sich nichts.

## 5. Zerbrechliches umfahren ✅

Umgesetzt. Entschieden: keine Rechnung, nur eine spitze Nachricht vom Rathaus.

**Wunsch**
- Ein Agent sieht alle Modelle durch, die leicht zerbrechlich aussehen, vor allem Kleines am Straßenrand. Klassiker sind Schilder. Sie werden zerstörbar, und man kann sie mit dem Auto umfahren.

**Heute**
- Straßenmöbel werden gebündelt gezeichnet (`world/instances.gd`) und haben feste Kollisionskästen (`solids` aus `street_plan.gd`). Einzelne Stücke lassen sich deshalb noch nicht herausnehmen.
- `world/decor/tip_toy.gd` lässt Gartenfiguren schon umkippen, aber nur auf dem eigenen Bildschirm.

**Vorschlag**
- Drei Klassen: *bricht* (Schilder, Leitpfosten, Mülltonnen, Briefkästen, Zäune, Aufsteller), *biegt sich* (Laternen, Ampeln), *hält* (Bäume, Häuser, Leitplanken, Brücken). Die Zuordnung ist eine Tabelle, ein Test prüft, dass jedes Stück darin steht.
- Ab einem Mindesttempo verschwindet das Stück aus dem Bündel, dafür fliegen ein bis drei Bruchstücke als Physikkörper davon. Der Van verliert etwas Tempo.
- Der Host meldet, was kaputt ist, alle sehen dasselbe. Bruchstücke rechnet jeder Rechner für sich.
- Nach etwa einem Spieltag steht das Stück wieder da, sobald niemand hinsieht.

**Offen**
- Hat es Folgen, etwa eine Rechnung der Stadt oder Ärger mit den Nachbarn?

## 6. Schäden an Autos ✅

Umgesetzt. Entschieden: nur Optik. Repariert wird am Werkzeugwagen an Garage oder Tankstelle, 25 € plus 45 € je Punkt Schaden, auf 5 € gerundet, nur mit Bargeld.

**Wunsch**
- Unfälle hinterlassen Spuren, am eigenen Van und an allen anderen Autos: Das Blech ist wirklich eingedellt, dazu kommen Schrammen und Beulen als aufgetragene Decals.

**Heute**
- Verkehrsautos können von Geburt an Beulen und Schmutz haben, das rechnet der Lack-Shader aus einem Zufallswert (`vehicles/cars/car_look.gd`, `car_paint.gd`). Aufprälle ändern daran nichts.
- Der Van besteht aus 55 Einzelteilen und hat noch keine Schäden.

**Vorschlag**
- Jedes Auto merkt sich seine letzten Treffer: Stelle, Richtung und Stärke. Der Shader drückt dort das Blech ein und zeichnet Kratzer. Übertragen und gespeichert werden nur die Treffer, das hält Netzwerk und Spielstand klein.
- Dafür braucht das Blech genug Punkte im Netz. Vorher an einem Auto ausprobieren und die Bildzeit messen.
- Beim Van können Stoßstange, Spiegel und Kennzeichen erst lose hängen, dann abfallen.
- Verkehrsautos behalten ihre Schäden, bis sie außer Sicht verschwinden, der Van behält sie bis zur Reparatur.

**Offen**
- Nur Optik oder auch schlechteres Fahren? Vorschlag: nur Optik.
- Wo repariert man den Van, und was kostet es?
