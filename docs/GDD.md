# Scale with Friends – Game Design Document

Dec 18, 2026 · @Marco Reimann

## Überblick

**Scale with Friends** ist ein Koop-Tycoon für 1–4 Spieler, in dem eine Gruppe Blob-Charaktere aus einer Garage heraus ein KI-Lab mit eigenem Rechenzentrum aufbaut. Alles passiert in einer befahrbaren 3D-Welt: Hardware wird bestellt, abgeholt, getragen und per Minigame eingebaut, Compute wird zwischen Training und Inferenz verteilt, und am Ende konkurriert man mit anderen Labs um Kunden und die beste Modellgeneration.

| Eckdaten |  |
| --- | --- |
| Genre | Koop-Tycoon / Aufbausimulation mit Physik-Chaos |
| Engine | Godot 4.x |
| Spieler | 1–4, Koop (in Minispielen auch gegeneinander, nur um die Ehre), online über Peer-to-Peer (Host + Gäste) |
| Plattform | PC, ausschließlich über Steam |
| Perspektive | First-Person; kurz Third-Person bei Ragdoll-Momenten und im Customizing; Management über In-Game-Laptop |
| Ton | Bissige Satire mit Sticheleien gegen die echten KI-Labs (über Parodienamen) |
| Referenzen | Game Dev Tycoon (Management), Overcooked und PEAK (Koop-Chaos), Gang Beasts (Ragdolls), Satisfactory (Bauen in 3D) |

### Spielsäulen

1. **Alles ist physisch.** Kein Klick-Bau: Server kommen als Kisten, müssen transportiert, ausgepackt und eingebaut werden.
2. **Compute ist die Währung.** Jede Entscheidung dreht sich darum, wofür die knappe Rechenleistung gerade eingesetzt wird.
3. **Zusammen ist es lustiger.** Schwere Teile trägt man zu zweit, Aufgaben laufen parallel, und Ragdoll-Unfälle sorgen für Momente zum Weitererzählen.
4. **Wachstum spürbar machen.** Von 15 kW in der Garage bis zum Campus mit eigenem Kraftwerk soll jeder Sprung sichtbar und hörbar sein.

## Kernspielschleife

Das Spiel dreht sich um einen Kreislauf: Geld wird zu Hardware, Hardware wird über Strom und Kühlung zu Compute, und Compute wird über Inferenz wieder zu Geld. Die wichtigste Entscheidung fällt am Compute-Pool, der zwischen sofortigem Umsatz und dem nächsten, besseren Modell aufgeteilt wird.

*Diagram: Geld wird zu Hardware, Hardware zu Compute, Compute zu Geld (Kernspielschleife · 10 Schritte, Compute-Pool als Weiche)*

Eine typische Runde von 20–30 Minuten: Ein Spieler holt eine Lieferung ab, zwei bauen Racks ein, einer passt am Laptop Preise und Compute-Verteilung an. Parallel erzeugen die KI-Forscher Punkte, bis ein Gate im Tech Tree den nächsten großen Trainingslauf freigibt.

## Spielwelt und Fortbewegung

Die Welt ist eine zusammenhängende, stilisierte Region von etwa 2 × 2 km („Valley County“), die man zu Fuß und mit Fahrzeugen erkundet. Man startet in der Garage eines Einfamilienhauses und erschließt nach und nach größere Grundstücke am Stadtrand.

### Zonen der Karte

- **Wohngebiet:** Start-Garage, Nachbarn als NPC-Blobs, die sich über Lüfterlärm beschweren. Jedes Haus hat erkennbare Bewohner: Familien, Gartenfreunde, Grillfans, Bastler, Technikfans und Ruhesuchende („No humming“). Mähroboter drehen tagsüber ihre Runden, abends leuchten Lichterketten, Gartenzwerge und Flamingos lassen sich umrennen. Vor Nr. 42 steht das Planschbecken der Kühlungsforschung. In Nr. 42 neben der Garage wohnt das Team in einer WG: Doris hat das Erdgeschoss möbliert vermietet und lebt oben. Flur, Wohnzimmer, Küche, Bad und zwei Schlafzimmer mit zusammen vier Betten, eins davon ein Rennwagenbett.
- **Gewerbegebiet:** leerstehende Hallen zum Mieten, Elektronikhändler, Café als Treffpunkt.
- **Industriegebiet und Umspannwerk:** große Parzellen mit Netzanschluss bis in den Megawatt-Bereich.
- **Logistikzentrum und Hafen:** hier kommen Großlieferungen an und müssen abgeholt werden.
- **See und Fluss:** Wasserentnahme für Kühltürme, später Standort für wassergekühlte Hallen.
- **Wüste und Freiflächen:** günstiges Land für Solarparks und den End-Game-Campus.

### Land erschließen

Ein Grundstück wird erst nutzbar, wenn es in mehreren Schritten erschlossen ist. Jeder Schritt kostet Geld und Zeit und ist ein kleines Ziel für die Gruppe.

1. Grundstück kaufen oder pachten (Makler-Blob im Rathaus oder per Laptop).
2. Baugenehmigung beantragen; Wartezeit lässt sich mit Lobby-Arbeit oder Geld verkürzen.
3. Netzanschluss beim Energieversorger bestellen; die Anschlussleistung begrenzt später die Rack-Zahl.
4. Wasser und Glasfaser anschließen; ohne Glasfaser keine Inferenz-Kunden an diesem Standort.
5. Gebäude errichten: Fertighalle bestellen oder Module (Wände, Doppelboden, Rolltore) selbst platzieren.

### Standortstufen

| Stufe | Ort | Max. Anschlussleistung | Platz | Freischaltung |
| --- | --- | --- | --- | --- |
| Garage | Wohngebiet | 15 kW | 2 Racks | Spielstart |
| Gewerbehalle | Gewerbegebiet | 250 kW | 20 Racks | Seed-Finanzierung |
| Rechenzentrum | Industriegebiet | 5 MW | 200 Racks | Series A, Tech „Flüssigkühlung“ |
| Campus | Stadtrand / Wüste | 50 MW | mehrere Hallen | Series C |
| Hyperscale | Wüste + eigenes Kraftwerk | 500 MW+ | frei ausbaubar | End-Game |

Die Werte sind Startwerte fürs Balancing. Das Rechenzentrum wächst sichtbar auf seinem Bauplatz neben dem Umspannwerk (Baugrube, Stahl, Wände, Dach, Außenanlagen), am Tor steht das Firmenlogo in den Firmenfarben.

### Fahrzeuge

| Fahrzeug | Zweck | Ladekapazität | Freischaltung |
| --- | --- | --- | --- |
| Alter Van | Start, Einkauf beim Elektronikhändler | 1 Server oder 4 GPUs | Start |
| Pickup | Racks und Kühlteile | 1 Rack, ungesichert | früh |
| Transporter | Sammelabholung im Logistikzentrum | 4 Racks | Gewerbehalle |
| Gabelstapler | Paletten auf dem Gelände bewegen | 1 Palette | Gewerbehalle |
| Lkw mit Auflieger | Trafos, Chiller, Großlieferungen | 20 Racks oder 1 Großteil | Rechenzentrum |
| Golfcart | schnell über den Campus | 2 Blobs | Campus |
| Schlauchboot „Bubble“ | schnell über See, Fluss und Hafen | 4 Blobs, 160 kg | Start |
| Arbeitsboot „Load Balancer“ | Ladung und die ganze Gruppe übers Wasser | 4 Blobs, 900 kg | Start |
| Tretboot „Pre-Revenue“ | Einhorn zum Treten, zu zweit schneller | 4 Blobs | Start |

Ladung ist physikalisch simuliert: Wer zu schnell fährt oder nicht festzurrt, verliert Kisten, und beschädigte Hardware hat eine höhere Ausfallrate. Fahrzeuge haben Platz für mehrere Blobs, damit die Gruppe gemeinsam zur Abholung fährt.

**Fahren:** Der Van ist gutmütig, aber spürbar schwer: Er nickt, wankt und wird mit voller Ladung träge. Die Lenkung ist im Ort flink und auf der Landstraße ruhig. Mit der Handbremse driftet er, und wer ihn sauber abfängt, macht dem Wackelblob am Armaturenbrett eine Freude. Stille Hilfen (Gegenlenken, Berganfahren, ABS) helfen Einsteigern. Schotter, Gras und Sand rutschen und bremsen schlechter.

**Boote:** Drei fahrbare Arten liegen an drei Stegen und kosten nichts. Das Schlauchboot ist leicht und nervös: Es hebt den Bug über einen spürbaren Buckel, gleitet ab rund 26 km/h, legt sich in die Kurve und springt bei Wellengang. Das Arbeitsboot schiebt sich satt durchs Wasser, dreht träge und läuft lange nach. Das Tretboot fährt mit Beinen. Alle haben keine Bremse, das Ruder wirkt vor allem mit Schub, Strömung und Wind versetzen, Mitfahrer und Ladung ändern Tiefgang und Neigung. Wellen folgen dem Wetter und sind bei allen gleich, Kielwasser schaukelt die anderen. Wer kentert, richtet das Boot auf; wer ins Wasser fällt, schwimmt und klettert an Steg, Leiter, Ufer oder Bord wieder hinaus. Gegenstände gehen nicht unter: Ruhige Ladung bleibt an Bord liegen, was über Bord geht, treibt und wird nach einer Weile zur Fundkiste „Cloud Backup“ gebracht.

**Unfälle:** Schilder, Zäune, Mülltonnen, Briefkästen und Aufsteller brechen, wenn der Van schnell genug ist, Laternen und Ampeln biegen sich, Bäume, Häuser und Leitplanken halten. Das kostet etwas Tempo; wer es übertreibt, bekommt eine spitze Nachricht vom Rathaus. Nach einem Spieltag steht alles wieder, sobald niemand hinsieht. Am Van und an allen Autos bleiben Beulen, Kratzer und Glasrisse; Stoßstangen, Spiegel und Kennzeichen hängen erst lose und fallen dann ab. Das Fahren ändert sich dadurch nicht. Ausgebeult wird am Werkzeugwagen an der Garage oder an der Tankstelle, gegen Bargeld (Kratzer etwa 30 €, rundum Schrott 200 bis 600 €).
### Lebendige Welt

- **Nachbarschaft mit Geschichten:** Jedes Haus gehört jemandem, und man erkennt in fünf Sekunden, wem: am Vorgarten, an der Fassade, am Türschild und an dem, was die Bewohner gerade tun. Lichter, Fernseher und Wege folgen der Spieluhr. Wer in Hörweite der Garage wohnt, zeigt seinen Ärger ab der passenden Nachbarschaftsstufe am eigenen Haus. Mit allen Leuten kann man sprechen. Jeder hat ein paar Sätze, passend zu Haushalt, Tageszeit und Ärger über die Garage. Fünf Nachbarn bitten um einen Gefallen und bedanken sich mit Geld, Dingen für den Anfang oder einer sehr guten Bewerbung. Mindestens zwei Bitten sind zu Fuß während des ersten Trainings zu schaffen.
- **Verkehr:** Auf den Straßen fahren Blobs in 14 Fahrzeugtypen. Sie bremsen und hupen für Spieler; wer angefahren wird, plumpst um, mehr passiert nicht. Der Verkehr erzählt die Tageszeit: Morgens hält die Müllabfuhr „Heap & Sons“ am Straßenrand, nachmittags fahren Familienkombis, abends Heckflossen-Coupés, nachts die Robotaxis von „Pardon“, die sich für alles entschuldigen. Gepäck, Beulen, Schmutz und Aufkleber sorgen dafür, dass kaum zwei Autos gleich aussehen.
- **Auf dem Wasser:** Auf See, Fluss und im Hafen sind den ganzen Tag Boote unterwegs: Die „Latency Tours“ zeigen Gästen den Data Lake, drei Segelboote kreuzen („Merge Conflict“ mit zwei Steuerleuten), der Schlepper „Pull Request“ zieht die Schute „Batch Job“ mit Containern, im Ruderboot der Berater rudert einer und fünf leiten an, das tägliche Stand-up steht auf Brettern, dazu Angler, ein Mahagoni-Flitzer und ein Schwan. Sie bremsen, hupen und fahren um Spieler herum, bei Sturm und nachts bleiben sie im Hafen.
- **Drei Anlegestellen:** Die „Moor's Law Marina“ im Hafen („berths double every 18 months“, mit Skipper Moore im Büro), der „Peer-to-Pier“ am Westufer und die „Upstream Landing“ an der Altstadt. An allen dreien nimmt man sich ein Boot, ohne zu fragen; herrenlose Boote sind am nächsten Morgen zurück.
- **Orte zum Anhalten:** Vor Blitzbyte campen Blobs für den nächsten Kartenverkauf, daneben tanzt ein Schlauchmann. Im Café Bean There wechseln die Startup-Witze auf der Kreidetafel, das Mesa Diner lockt mit Leuchtreklame. Foodtruck, Bauernmarkt, Flohmarkt und Zeitungskästen mit den aktuellen Schlagzeilen stehen entlang der Straßen. Im Café kauft man im Gespräch Kuchen, der Rest ist Kulisse; Automaten und Foodtruck eignen sich später für kleine Käufe.
- **Satire am Rand:** Brunnen „The Cloud“, Denkmal „The Founder“ (Moved fast. Broke this plaza.), Glasfaser-Baustelle seit 2019, Wahlplakate mit KI-Kandidat.
- **Entdecken:** Entlang der Landstraßen gibt es etwa alle 120–240 m etwas zu sehen, dazu fünf versteckte Fundstücke, je einmal pro Welt. Am Seesteg steht eine Pegellatte: Später soll der See durch Kühlwasser sinken und die Tretboote auf Grund setzen.
- **Carls Grafikkarten:** „Crypto Carl“ hat im Tal Verstecke angelegt: drei Grabstellen (unter einem Baum, am See, auf einer Anhöhe) und ein Mining-Rack in der Wüste. Wo genau, wechselt je Spielstand zwischen bis zu fünf Plätzen; Zettel an den Stellen führen von einer zur nächsten, und die Nachbarn erzählen Gerüchte. Vier Schaufeln stehen am Schaufelständer neben der Einfahrt, für das Rack reicht der Akkuschrauber. Alte Grafikkarten liegen unter dem Baum, im Rack und im Fass am See (nächster Punkt), die anderen beiden Kisten enthalten Bier und Bargeld bzw. Lachgas. Jede Karte gibt es einmal je Spielstand, gebraucht und aus der Einsteigerklasse. Das spart am Anfang Geld, ersetzt aber keinen Einkauf, und einen Server muss man immer kaufen.
- **Vier weitere Funde, jeder anders zu finden:** Eine Boje im See verrät Carls „Liquid Cooling“, ein Fass, das man mit der Handwinde an Land kurbelt. Reifenspuren führen von der Straße zu einem Postvan, der seit 2019 im Wald steht; ganz hinten liegt das eigene Paket. Carls „Cold Wallet“, ein Tresor in der Wiese beim Wohngebiet, geht nur mit drei Zahlen auf, die drei Nachbarn kennen. Und tief im Wald piept etwas, das man nach Gehör sucht (und das zu Hause weiterpiept). Alle acht Funde zusammen bleiben unter 24 CE und 4.000 €.
- **Geschichten am Weg:** Abseits der Stadt stehen kleine Szenen, die vom Scheitern und Weitermachen erzählen: ein Friedhof für Start-ups („Exit Strategy“), eine Krypto-Mine, die keine sein will, ein Gründerbus an Tag 412 ohne Umsatz, ein Glasfasergraben, der zu früh aufhört. Dazwischen Weiden, Hofladen und Weinberg. Jede Szene steht auf der heutigen Karte einmal; Tiere und Roboter leben nach der Weltuhr, also bei allen gleich.
- **Verkehrsregeln:** Autos halten an Rot und Stoppschildern, ordnen sich zum Abbiegen ein und richten sich nach den Tempolimits. Für Spieler hat eine rote Ampel keine Folgen außer dem Verkehr, der gerade Grün hat. In einem dunklen Viertel sind die Ampeln aus: Dort hält jeder an, und wer zuerst da war, fährt zuerst.
- **Straßen mit Geschichte:** Geflickter Asphalt, verwaschene Linien, Risse mit Gras und ab und zu ein Schlagloch, das den Van durchrüttelt, aber nie umwirft. Schotter und Sand fahren sich spürbar anders als frischer Asphalt.
- **Nichts wirkt gestempelt:** Bäume, Steine, Zäune, Laternen und Gartendeko gibt es in mehreren Formen, Zuständen und Farben, passend zum Ort.
- **The Lucky Token:** kleines Casino mit Bar und drei Spielautomaten (GPU Fever, Unicorn Rush, Burn Rate) neben dem Rathaus. Gespielt wird nur mit dem Geld der Firma, der Erwartungswert ist 0,99 je Einsatz: Auf Dauer verliert man langsam, mit Glück rettet ein Dreh die Runway. Am Tresen gibt es Bier, Kaffee und Wasser auf Firmenkosten. Bier bringt der Firma nichts: Die Sicht schwankt, der Blob torkelt, der Van zieht zur Seite, und wer es übertreibt, kippt um. Kaffee und Wasser machen wieder nüchtern.
- **Park & Fly Open:** Van-Weitsprung an der Sprungrampe auf der zweiten Terrasse. Es gibt nichts zu bedienen: Wer mit Anlauf durch die Lichtschranke fährt, springt mit. Pfeile auf der Rampe geben Schwung, eine Fallblatt-Tafel zeigt letzten Sprung, Tagesrekord und Rekord mit Namen, ein Fähnchen steckt an der Bestweite. Überschläge und unterwegs verlorene Kollegen geben Zusatzmeter. Kein Geld, kein Bonus, nur Ehre; die Rekorde stehen im Spielstand.
- **Moving Targets:** Bogenplatz am Westufer des Sees für 1 bis 4 Freunde. Drei Runden mit je drei Saugnapfpfeilen, Punkte nach Ring mal Entfernung (12, 20, 30 m und die Boje „North Star Metric“ auf 60 m). Die Ziele laufen weg, weil sich ihre KPIs ständig ändern, und werden jede Runde schneller. Wind liest man an der Fahne, Bier macht die Hand erst ruhiger, dann schlimmer. Pfeile kleben an allem, auch an Freunden. Kein Geld, nur Ehre; Bestwerte stehen auf der Tafel und im Spielstand.
- **Rolling Release:** Bürostuhl-Curling auf der Bahn des Vereins der Entlassenen, zwischen den Lagerhallen am Business Park. Man schiebt einen Bürostuhl mit dem Karton des letzten Arbeitstags über glattes Laminat auf die Ringe „Shipped“, „Beta“ und „Demo“ (5, 3 und 1 Punkte). Mitspieler wischen vor dem Stuhl: Er rollt dann weiter und gerader. Vor der „Code Review Line“ liegen gebliebene Stühle zählen nicht, zu weit gerollte landen im Container „Outplacement“. **Move Fast vs. Break Things:** eins gegen eins oder zwei gegen zwei, zwei Sprints mit je drei Stühlen pro Seite, der letzte ist der schwere Chefsessel; fehlt jemand, rückt ein Stammgast nach. **Co-op release:** alle zusammen mit acht Stühlen gegen den Rekord der Stadt. In den Ringen stehen vier Altstühle, jeder hinausgeworfene bringt einen Punkt. Wer verliert, wird Praktikant. Kein Geld, nur Ehre.
- **Full Stack:** Pfannkuchenturm auf dem Drehteller vor dem Mesa Diner, für 1 bis 4 Freunde. Ein Kran schwingt die nächste Lage über den Turm, wer dran ist, lässt sie fallen: „Backend“, „Database“ (eine Waffel), „Legacy code“ (verbrannt, aber alles steht darauf), „Cache“ (Butter), „Glue code“ (Sirup, beruhigt). Genau getroffen beruhigt den Turm, schief gebaut schwankt er, bis er umfällt. **Co-op tower:** gemeinsam so hoch wie möglich, drei Herzen für alle, wer nicht dran ist, hält den Teller ruhig, bis ihm die Puste ausgeht. An der Messlatte stehen MVP, Seed, Series A, Series B, Unicorn und IPO, die besten Türme auf der Tafel und im Spielstand, dazu die Tage seit dem letzten Einsturz. **Duel:** Wer den Turm umwirft, verliert und wird Praktikant; einmal je Partie darf man am Tisch rütteln („Scope creep“), fällt er dabei, hat der Rüttler verloren. Allein spielt ein Stammgast mit. Kein Geld, nur Ehre.
- **Bar „The Stand-up“:** Kneipe an der Birch Road, früher das Büro eines Startups, das sich so oft gedreht hat, bis nur noch die Theke übrig war. Getränke gehen auf die Firma. Dart 301 für 1 bis 4 Spieler: genau auf 0, überworfen zählt nicht, nach zehn Runden gewinnt der niedrigste Stand. Wer in der Bahn steht, bekommt den Pfeil ab, gezählt wird trotzdem. Leicht angetrunken schwankt die Hand weniger, betrunken mehr. Wer eine Partie Dart oder Billard verliert, ist für fünf Minuten der Praktikant: Kappe mit Namensschild und vier Bechern Kaffee für die anderen. Eine gewonnene Revanche erlöst ihn.
- **Billard** in der Bar, bis zu vier Spieler, drei Spielarten (F am Tisch wechselt vor dem Anstoß). **Quick Pool:** Jede Seite hat drei eigene Kugeln (gelb mit Punkt oder blau gestreift, steht mit dem Anstoß fest), danach ist die schwarze dran. **8-Ball:** 15 Kugeln, die erste nach dem Anstoß sauber versenkte entscheidet über Volle und Halbe, danach die 8. **9-Ball:** Zuerst muss die kleinste Kugel getroffen werden, fallen darf jede; wer die 9 sauber versenkt, gewinnt. Überall gilt: Eigene Kugel versenkt heißt noch einmal. Foul (Weiße versenkt, falsche Kugel zuerst, nichts getroffen): Weiße auf den Startpunkt, die andere Seite ist dran. Schwarze zu früh oder mit Foul verliert. 25 Sekunden je Stoß; wer zweimal hintereinander die Zeit verstreichen lässt, ist raus. Allein spielt ein Stammgast (Rusty oder Lou) mit, zu dritt füllt er zum Zwei gegen Zwei auf.
- **Pitch & Guess** am Whiteboard, zwei bis vier Spieler: Einer malt 75 Sekunden einen Begriff aus der Startup-Welt, die anderen wählen aus sechs. Schnelles Raten bringt 100 bis 40 Punkte, der zweite und letzte Versuch die Hälfte, der Zeichner bekommt den Schnitt der Ratenden. Zu dritt und zu viert malt jeder zweimal, zu zweit dreimal. Zu zweit haben dadurch beide immer gleich viele Punkte und spielen gemeinsam um das Urteil der Investoren: „Back to the garage“, „Seed money“, „Series A“ oder „Unicorn“. Kein Geld, kein Bonus.

### Wetter

- Neun Lagen: klar, wolkig, windig, bedeckt, Niesel, Regen, Gewitter, Nebel, Hitze. Jeder Tag folgt einem von acht Abläufen (z. B. „Gewitter am Abend“), das Telefon zeigt die Vorhersage.
- Alle Spieler sehen dasselbe Wetter: Es folgt aus Startwert und Uhrzeit des Hosts.
- Wirkung: Außentemperatur (Kühlung), Haftung des Vans auf nasser Straße (Asphalt 15 % weniger), Sonnen- und Windanteil für eigene Kraftwerke. Unter Dach und im Tunnel bleibt es trocken.
- Blitze lassen in Garage und Halle kurz das Licht zucken. Ein Blitz ist ein einziger Puls ohne Flackern, die Stärke lässt sich im Menü einstellen.

### Schlafen

- Ab 20 Uhr kann man sich hinlegen: auf das Sofa oder ein Feldbett in der Garage oder in ein Bett in Nr. 42. Liegen alle, springt die Zeit bis 7 Uhr; Training, Umsatz, Strom, Lieferungen und Ereignisse laufen dabei wirklich weiter.
- Wer aufsteht oder dazukommt, hält den Zeitraffer an. Überhitzung und Stromausfall wecken alle. Morgens ist man nüchtern. Tagsüber schlafen geht nicht.
## Infrastruktur: Räume, Racks, Kühlung, Strom

Jedes Rack braucht drei Dinge, damit es Compute liefert: einen Stellplatz, genug Strom und genug Kühlung. Fehlt eines davon, drosselt die Hardware, fällt aus oder fängt im schlimmsten Fall Feuer.

### Räume und Platzierung

- Innenräume nutzen ein Raster aus Doppelboden-Kacheln (60 × 60 cm), auf das Racks, Kühlgeräte und Kabeltrassen einrasten.
- Racks sind 42 HE hoch und werden in Reihen gestellt; Warmgang/Kaltgang-Ausrichtung gibt einen Kühlbonus.
- Räume haben Typen: Serverraum, Technikraum (USV, Verteilung), Lager (Kisten), Büro (Forschung, Kundenservice), Aufenthaltsraum (Kaffee = Tempo-Buff), Besprechungsraum (Whiteboard, Planung).
- **Die Halle wächst mit der Firma.** Vor der Miete steht dort nur Kram des Vormieters. Nach dem Einzug kommen Schreibtische und Umzugskartons, mit den ersten Angestellten Küche, Besprechungsecke und Monitorwand, nach der Series A Pokalvitrine, Kicker und Firmenlogo. Reine Dekoration ohne Spielwerte; neue Möbel erscheinen, während niemand hinsieht.
- Kabel werden sichtbar über Trassen gezogen. Lose Kabel auf dem Boden sind Stolperfallen für Ragdolls.
- **Das Stromkabel zieht man selbst.** Ein frisch aufgebautes Rack hat keinen Strom; sein Kabel (6,8 m) liegt aufgerollt daneben. Stecker nehmen, zur Steckdosenleiste ziehen, einstecken: Die Leiste legt den Stromkreis fest. Das Kabel schleift über den Boden, läuft um Kisten, Beine und Ecken herum, zieht Leichtes mit und bleibt an Schwerem hängen; eine Kiste darauf klemmt es ein. Ist es straff, bremst es, und wer weiterzieht, verliert den Stecker. Zerrt etwas am eingesteckten Kabel, reißt es aus der Dose, und das Rack ist aus. Über ein flach liegendes Kabel läuft man einfach hinweg; wer in ein gespanntes hineinrennt, purzelt und reißt den Stecker heraus. Fertige KI-Racks hängen an der Stromschiene und brauchen kein Kabel.

### Stromversorgung

Strom fließt als Kette: Netzanschluss → Trafo → Hauptverteilung → USV → PDU → Rack. Jede Stufe hat eine Kapazität; der Engpass bestimmt, wie viele Racks laufen.

| Komponente | Funktion | Freischaltung |
| --- | --- | --- |
| Mehrfachsteckdose | Garage, bis 3 kW pro Kreis, Sicherung fliegt bei Überlast | Start |
| Sicherungskasten | mehr Stromkreise in der Garage | Start |
| Trafo | Mittelspannung auf Rack-Spannung | Gewerbehalle |
| USV und Batterien | überbrückt Netzausfälle, schützt laufende Trainings | Gewerbehalle |
| Dieselgenerator | Notstrom, muss betankt werden | Rechenzentrum |
| Solarfeld, Windräder und Batterien | günstiger Strom, wenn die Sonne scheint oder der Wind weht; Speicher für den Abend | Series A |
| Gasturbinen auf Anhängern | teure und laute Übergangslösung, bis der Netzausbau fertig ist | Rechenzentrum |
| Eigenes Kraftwerk | Endstufe, 10 MW rund um die Uhr, unabhängig vom Strompreis | Rechenzentrum |

Strompreise schwanken im Tagesverlauf und bei Events. Ein Teil der Strategie ist, Trainingsläufe in günstige Stunden zu legen.

### Strom im Tal

- **Begrenztes Netz:** Das Tal hat 4 MW. Die Stadt braucht nachts 1,4, tags 2,1 und abends um 19:30 Uhr 3,4 MW, den Rest bekommt die Firma. Ab 92 % Auslastung flackern die Lichter, über 100 % wird ein Viertel dunkel und wandert alle 4 Stunden weiter. Folge ist Ärger der Nachbarn, der in 48 Stunden verfliegt und nur die Wartezeit auf mehr Anschluss verlängert (0,7- bis 1,75-fach). Großkunden zahlen Tagespreise mit Aufschlag bei Knappheit. In der App „Power“ wählt man, wer bei Knappheit Vorrang hat.
- **Strom verkaufen:** Was ihr übrig habt, geht zum Tagespreis an die Stadt (abends teurer, mit wachsendem Anteil billiger). Eine Leitung begrenzt die Menge, ein Liefervertrag bringt einen festen, höheren Preis gegen das Versprechen, 95 % davon zu liefern. Je größer der Anteil der Stadt, desto mehr Firmenfarbe im Tal; der Bürgermeister meldet sich mit Bitten (Training drosseln gegen Vertrauen und Preis). Hängt das ganze Tal an euch, legt jemand aus der Gruppe vor dem Rathaus den großen Schalter um.
- **Gasturbinen:** Reicht der Netzanschluss des Rechenzentrums nicht und dauert der Ausbau, mietet man bei „Megawatt Mike“ bis zu vier Gasturbinen auf Anhängern (500 kW je Stück, 90.000 € Miete am Tag oder 900.000 € Kauf, Sprit gut doppelt so teuer wie Netzstrom, ein Tank hält bei Volllast einen Tag). Man holt sie mit dem Van, stellt sie auf den Generator Yard, steckt das Kabel ein und tankt nach. Sie springen nur für das ein, was das Netz nicht schafft, und ihr Lärm ärgert die Nachbarn.
- **Sonne und Wind:** Nach der Series A kauft ihr das verlassene Solarfeld „Sunk Cost Solar“ (180.000 €, zwei von zwölf Reihen stehen) und pachtet Windräder auf „Hot Air Ridge“ (25.000 € und 9.000 € je Spieltag, bis 600 kW je Rad). Sand auf den Paneelen kostet bis zu 35 % der Leistung: selbst wischen oder auf Regen warten. Gepachtete Räder stehen, bis jemand unten die Bremse löst; nach einem Sturm klemmt manchmal eine. Batterie-Container (90.000 €, 2 MWh) laden aus Überschuss oder billigem Nachtstrom und liefern am Abend. Steht das Rechenzentrum, gibt es davor vier weitere Stellplätze; diese Container laden nachts nur mit dem, was das Umspannwerk übrig hat. Mit dem Kauf des Felds steht auch die Freileitung zum Umspannwerk. Am Laptop wählt ihr, ob immer, nicht am Abend oder nur mit billigem Strom trainiert wird.
- **Kraftwerk „Valley Atomic“:** Das stillgelegte Werk hinter dem Umspannwerk ist die Landmarke des Tals. Die Dampfwolken der Kühltürme sieht man bis ins Wohngebiet; reißen sie ab, weiß jeder, dass die Notabschaltung kam. Satire: abgebrannte Token im Zwischenlager, Druckbehälter HYPE, Notknopf TOUCH GRASS.
- **Kraftwerk hochfahren:** Nach dem Rechenzentrum verkauft die Stadt das 1987 stillgelegte Werk (0,9 Mio. €). Restauriert (3,6 Mio. €, drei Spieltage) liefert es 10 MW für etwa 29.000 € am Tag. Hochgefahren wird es gemeinsam: Eine Person am Pult hält Leistung und Druck im grünen Bereich und sagt die Ventile an, die anderen drehen sie, bevor die Zeit abläuft, und schlagen klemmende Räder los. Nach fünf Stufen legt das Pult drei Schalter um, wenn der Zeiger oben steht. Steigt das Risiko auf 100 %, kommt die Notabschaltung: Das Tal ist kurz dunkel, nach knapp einer Minute darf man es wieder versuchen, und mit jedem Fehlversuch wird es etwas leichter. Allein geht es auch, nur langsamer.

### Kühlung

Jedes Rack erzeugt Wärme in kW, die abgeführt werden muss. Die Kühlleistung pro Raum wird als einfache Bilanz simuliert: Wärmeeintrag minus Kühlleistung ergibt die Raumtemperatur.

| Kühlstufe | Kühlleistung pro Rack | Besonderheit | Freischaltung |
| --- | --- | --- | --- |
| Standventilator und offenes Garagentor | bis 3 kW | wetterabhängig, im Sommer kritisch | Start |
| Klimagerät (Split) | bis 10 kW | braucht Außeneinheit | früh |
| Umluftkühler mit Gangeinhausung | bis 25 kW | Bonus bei korrekter Reihenausrichtung | Gewerbehalle |
| Direkte Flüssigkühlung | bis 100 kW | Schläuche verlegen, Leckgefahr | Tech-Tree |
| Immersionskühlung | bis 200 kW | Racks liegen im Tank, eigene Einbau-Minigames | Tech-Tree |
| Chiller und Kühltürme | Wärme nach außen | braucht Wasseranschluss | Rechenzentrum |

Als Effizienz-Kennzahl wird PUE angezeigt (Gesamtstrom geteilt durch IT-Strom). Gute Kühlung senkt die Stromrechnung und ist ein eigenes Optimierungsziel.

### Folgen von Engpässen

1. **Thermal Throttling:** Compute sinkt stufenweise, Lüfter werden hörbar lauter.
2. **Ausfall:** einzelne Server schalten ab und müssen manuell neu gestartet oder repariert werden.
3. **Brand:** selten, aber spektakulär; Blobs löschen mit Feuerlöschern, der Raum ist für eine Weile gesperrt.

Die Lautstärke der Lüfter ist bewusst ein Feedback-Kanal: Man soll ein überhitztes Rechenzentrum hören, bevor man es im Menü sieht.

## Kamera, Inventar und Werkzeuge

Gespielt wird in der First-Person-Perspektive, und fast jede Handlung braucht das passende Werkzeug in der Hand. Das Inventar ist damit ein zentrales System: Wer das falsche Werkzeug dabei hat, muss zurück zum Lager oder einen Mitspieler fragen.

### Kamera

- Standard ist First-Person mit sichtbaren Blob-Ärmchen, die Werkzeuge und Kisten halten.
- Wird der eigene Blob zum Ragdoll (angefahren, Stromschlag, Stolpern), wechselt die Kamera für einige Sekunden in Third-Person, damit man den Sturz sieht.
- Im Fahrzeug: First-Person-Cockpit, optional Außenkamera, die man frei schwenkt und die erst nach einer Weile Fahrt wieder nach vorn gleitet. Die gewählte Ansicht bleibt gemerkt, auch nach einem Neustart.
- Einbau-Minigames zoomen in eine feste Nahansicht des Bauteils.
- Customizing und Emotes zeigen den eigenen Blob in Third-Person oder im Spiegel der Garage.

### Steuerung

- Spielbar mit Maus und Tastatur oder ganz mit dem Controller (DualSense, andere Pads genauso); gewechselt wird jederzeit, es zählt das zuletzt benutzte Gerät.
- Hinweise zeigen immer die Tasten des Geräts in der Hand, beim DualSense als eigene Icons.
- In Menüs, Laptop und Telefon wählt das Steuerkreuz den Knopf, der rechte Stick rollt; einen Zeiger gibt es nicht.
- Alle Tasten lassen sich für Tastatur und Controller umlegen.
- Vibration ist dezent und abschaltbar.

### Inventar

| Bereich | Inhalt | Regel |
| --- | --- | --- |
| Hotbar | 6 Plätze für Werkzeuge und Kleinteile | per Mausrad oder Zifferntaste wechseln |
| Rucksack | Kleinteile: GPUs, RAM, Kabel, SSDs, Schrauben | begrenzt nach Gewicht; Upgrade über Werkzeuggürtel und größeren Rucksack |
| Hände | große Objekte: Server, Kisten, Flüssigkeitskanister | belegt beide Hände, verlangsamt; Server ab 2 HE besser zu zweit tragen |
| Lager und Regale | Lagerbestand pro Standort | im Laptop einsehbar, physisch abholen |
| Fahrzeug-Ladefläche | Kisten und Paletten | muss festgezurrt werden |

Gegenstände kann man Mitspielern zuwerfen. Daneben werfen, fallen lassen oder ins Wasser werfen beschädigt Hardware.

### Werkzeuge

| Werkzeug | Einsatz | Freischaltung |
| --- | --- | --- |
| Akkuschrauber | Server in Rack-Schienen verschrauben, Gehäuse öffnen | Start |
| Cuttermesser | Lieferkisten und Verpackungen öffnen | Start |
| Antistatik-Armband | GPU- und RAM-Einbau ohne Schadensrisiko | Start |
| Lachgasflasche „GiggleGas“ | Einatmen bläst den Blob auf: kurz doppeltes Tempo und dreifache Kraft, danach entweicht die Luft | Start, Verbrauchsmaterial |
| Kabelbinder-Pistole | Kabelmanagement, gibt Luftstrom-Bonus | früh |
| Crimpzange und Netzwerktester | Netzwerkkabel konfektionieren und prüfen | früh |
| Wärmeleitpaste | Prozessor- und GPU-Einbau | Start, Verbrauchsmaterial |
| Multimeter | Stromkreise und PDUs prüfen, Fehlersuche | früh |
| Diagnose-Tablet | defekte Komponenten im Rack anzeigen | Gewerbehalle |
| Hubwagen | Paletten und schwere Kisten zu Fuß bewegen | Gewerbehalle |
| Kabelzug und Kabeltrommel | Starkstromkabel zwischen Trafo und Verteilung ziehen | Gewerbehalle |
| Schlauchschneider und Dichtungsset | Flüssigkühlung anschließen, Lecks abdichten | Tech „Flüssigkühlung“ |
| Feuerlöscher | Brände löschen; schubst Ragdolls weg | Start |
| Wischmop | ausgelaufene Kühlflüssigkeit aufwischen (Rutschgefahr) | Tech „Flüssigkühlung“ |

Werkzeuge haben Qualitätsstufen (Baumarkt, Profi, Industrie): bessere Werkzeuge machen Minigames schneller und verzeihender. Akkus müssen geladen werden; Verbrauchsmaterial wird nachbestellt wie Hardware.

## Besprechungsbereich und Smartphone

Zwei Werkzeuge helfen der Gruppe beim Planen und Überblicken: ein Besprechungsbereich mit Whiteboard, auf das alle frei zeichnen können, und ein Smartphone, das jeder Blob immer dabei hat. Das Smartphone ist für schnelle Blicke unterwegs, der Laptop bleibt der Ort für große Entscheidungen.

### Besprechungsbereich mit Whiteboard

- In der Garage steht anfangs ein altes Whiteboard an der Wand; später gibt es einen eigenen Besprechungsraum mit Tisch, Stühlen und großer Tafel.
- Spieler nehmen einen Marker in die Hand (Farben: Schwarz, Blau, Rot, Grün) und zeichnen frei in First-Person auf die Fläche. Schwamm zum Wischen, Magnete für Ausdrucke.
- Typische Nutzung: Raumpläne skizzieren, Aufgaben verteilen, Pfeile zur nächsten Major-Version malen – oder einfach Unsinn.
- Ein Knopf am Rand projiziert Kennzahlen, Karte oder den Tech Tree als Hintergrund auf das Whiteboard, sodass man direkt darauf planen kann.
- Zeichnungen bleiben im Spielstand erhalten und sind für alle Mitspieler sichtbar; ein Foto davon landet auf Wunsch im Smartphone.
- Mitarbeiter-Blobs halten dort Meetings ab. Ein Meeting zu Beginn eines Spieltags gibt einen kleinen Motivations-Bonus, zu viele Meetings kosten Produktivität.

Striche werden als gepackte Punktlisten übertragen, der Host legt die Reihenfolge fest, und jeder Rechner zeichnet nur das Neue in eine Textur (SubViewport, die nie geleert wird). Wischen ist ebenfalls ein Strich, deshalb sieht das Board bei allen gleich aus. Vier Stifte und ein Schwamm gehören zu jedem Board und finden von selbst zur Ablage zurück. Noch offen: Magnete, projizierter Hintergrund, Foto aufs Smartphone und Meetings.

### Smartphone

Das Smartphone liegt auf einer eigenen Taste, belegt keinen Platz in der Hotbar und wird in First-Person in der Hand gehalten. Während man aufs Handy schaut, kann man langsam weitergehen, aber nichts tragen – wer beim Laufen aufs Handy starrt, läuft gegen Türen und wird zum Ragdoll.

| App | Funktion |
| --- | --- |
| Bank | Kontostand, Einnahmen und Ausgaben des Tages, Runway |
| Karte | Weltkarte mit Standorten, Mitspielern, Fahrzeugen und abholbereiten Lieferungen; Wegpunkte setzen |
| Lieferungen | Status aller Bestellungen, Ankunftszeit, Abholort |
| Status | Compute-Auslastung, Temperatur und Stromlast pro Standort, Warnungen bei Ausfällen |
| Nachrichten | Gruppenchat, Nachrichten von Mitarbeitern, Investoren und Lieferanten |
| News | Releases der Konkurrenz, Benchmark-Rangliste, Ereignisse |
| Kamera | Fotos und Selfies, z. B. vom Whiteboard oder für Erinnerungen |
| Shop-Express | kleine Nachbestellungen (Kabel, Wärmeleitpaste), große Bestellungen nur am Laptop |

Push-Benachrichtigungen vibrieren sichtbar in der Hand des Blobs. Das Smartphone lässt sich später aufrüsten (größerer Bildschirm, mehr Apps, Fernsteuerung von Kühlung) und mit Hüllen individualisieren.

## Hardware: Bestellung, Lieferung und Einbau

Hardware wird nie automatisch platziert: Sie wird bestellt, geliefert oder abgeholt, ausgepackt und in Minigames Teil für Teil eingebaut. Daraus entsteht der Koop-Kern des Spiels.

### Bestellen

- Bestellt wird am Laptop. Einer steht in der Garage, einer am Schreibtisch der gemieteten Halle, einer im Leitstand des Rechenzentrums; an jedem steuert man die ganze Firma.
- Selbst einkaufen lohnt sich vor allem am Anfang: In den Läden kostet alles 15 % weniger, man hat es sofort und nie etwas Falsches oder Kaputtes. Dafür gibt es nicht alles an einem Ort: Grafikkarten bei Blitzbyte, Server in der Trattoria RackLord, Werkzeug und Rack-Bausätze im Baumarkt DIY Bliss, Ventilatoren und Klimageräte bei Frostbyte.
- Man geht durch die automatische Schiebetür hinein, nimmt die Ware aus dem Regal und bezahlt an der Kasse, einer für alle. Wer Unbezahltes hinausträgt, löst die Schranke aus, und die Ware steht wieder im Regal. Der Laptop nennt je Ware den Laden und die Ersparnis und stellt auf Wunsch das Navi.
- Wer mehrere Dinge in einer Fahrt holt, gewinnt am meisten; wer für jedes Teil einzeln fährt, verliert Zeit. Es gibt nur, was im Regal liegt. Großhandel, Enterprise-Karten und KI-Racks bringt weiter die Spedition.
- Karten, Server und Kühlgeräte kommen an den Standort, an dem man bestellt, oder an einen anderen eigenen. Karten und Server nur dorthin, wo einzelne Racks stehen.
- Nebenbei Geld verdienen: Solange das erste Modell trainiert, ist wenig zu tun und die Kasse leer. Die Trattoria RackLord sucht dann Fahrer („Slice as a Service“): drei Pizzen, drei Haustüren, 90 € je Tür und bis zu 60 € Trinkgeld, viermal am Tag. Heiß und ordentlich bringt mehr; harte Bremsungen verschieben den Belag, auf dem Schoß eines Mitfahrers liegt er ruhiger. Der Lohn geht in die Firmenkasse und zählt nicht als Umsatz.
- Angeln („Gone Phishing“): An jeder Anlegestelle gibt es Leihruten. Kreisende Möwen zeigen gute Stellen, die alle sechs Spielstunden wechseln; manche schimmern golden. 15 Fische in fünf Stufen, von Common bis Legendary: Je seltener, desto stärker wehrt er sich und desto größer wird der Fang gefeiert. Epic gibt es nur vom Boot aus, Legendary höchstens einmal am Tag, und wer lange Pech hatte, bekommt bessere Chancen. Große Fische ziehen das Boot und müssen in den Kescher, am besten hält ihn ein Mitspieler. Jeder verkaufte Fisch drückt den Preis bis zum nächsten Morgen, ein Ausflug bringt rund 1.000 €. Das Fangbuch in der App „Gigs“ zeigt, was noch fehlt.
- Robotaxis helfen („Human in the Loop“): Ab und zu bleibt in der Nähe ein Robotaxi von „Pardon“ mit Warnblinker stehen und entschuldigt sich. Es hat einen Pylon auf der Scheibe, steht in einem Kreis aus Pylonen und Kreide, den es nicht zu verlassen wagt, oder soll beweisen, dass es kein Roboter ist, und bittet um Hilfe beim CAPTCHA („Select all squares with a profitable startup“). Das geht zu Fuß, allein und in gut einer Minute; beim Ring tragen alle, beim CAPTCHA klicken alle auf dieselben Kacheln. 150 € und bis zu 50 € Trinkgeld, fünfmal am Tag. Wer fünf Taxis befreit hat, darf den Pylon als Hut tragen.
- Händler sind fiktive Parodie-Marken, keine echten Hersteller (z. B. „Verdia“ für GPUs, „RackLord“ für Gehäuse, „Frostbyte“ für Kühlung).
- Jedes Produkt hat Preis, Lieferzeit, Verfügbarkeit und Leistungsdaten (Compute, Stromaufnahme, Wärme, Ausfallrate).
- Neue GPU-Generationen sind knapp: Zuteilungen, Wartelisten und Gebrauchtmarkt mit höherem Ausfallrisiko.
- Großaufträge sind günstiger pro Stück, binden aber viel Kapital.
- Grafikkarten: Der Shop trennt Consumer (Lüfter, Plastik, Licht) und Enterprise (geschlossenes Metall, „not for gaming“). Nach dem ersten Release gibt es Gebrauchtware (Gankmaster, Hodler: billig je CE, stromhungrig, fallen oft aus), die sparsame T25 Lite und den Obelisk B14 aus einer Rechenzentrums-Auflösung (viel Leistung je Platz, viel Strom). Quantization schaltet den Intern N12 frei (beste Leistung je Watt, teuer), Fast Network den Ziggurat Z36 (sparsam, fällt fast nie aus, lange Lieferzeit). Nach der Seed-Runde kommt die T90 Tricera, mit der Halle der Monolith M24, ab Series A der Leviathan L48 (vorbereitet für Flüssigkühlung) und mit Halle das Golden Calf G96 (ein Stück am Tag, sprengt jeden Garagenkreis). Enterprise kostet mehr je CE und spart Strom und Ausfälle. Am vollen Server ersetzt eine neue Karte die ausgefallene oder schwächste.
- Fertige KI-Racks: Mit der Halle verkauft der Shop komplette Schränke, die ein Vielfaches einer einzelnen Karte leisten: Beehive Pod 32, Verdia Cathedral 36, Cerebrum Big Pizza und Verdia Colossus 72. Die Spedition stellt sie in Holzkisten auf acht Stellplätze entlang der Gasse, dort packt man sie aus und schaltet sie ein. Sie hängen an der Stromschiene statt an Steckdosen und kühlen sich größtenteils selbst. Einzelne Einschübe fallen aus und werden vor Ort gegen Bezahlung getauscht; wer Platz für Größeres braucht, gibt ein Rack in Zahlung.
- Servergehäuse sind eine Abwägung: 1 HE (2 GPUs, leicht, teuer je Platz), 2 HE (4), 4 HE (8, ab Gewerbehalle), 8 HE (16, ab Series A, nur zu zweit tragbar), dazu ein billiger Bürorechner-Umbau (3), in dem GPUs deutlich öfter ausfallen.

### Lieferung

| Bestellgröße | Lieferweg | Was die Spieler tun |
| --- | --- | --- |
| Kleinteile | Paketbote an die Haustür | Paket annehmen, ins Lager tragen |
| Einzelne Server, Karten, Werkzeug, Rack | Bote oder selbst beim Elektronikhändler holen | wählen: warten oder mit dem Van fahren und 15 % sparen |
| Racks und Paletten | Spedition zum Logistikzentrum | mit Transporter oder Lkw abholen |
| Trafos, Chiller, Generatoren | Schwertransport, Termin vereinbart | Gelände freimachen, Kran-Minigame beim Absetzen |

Lieferungen können sich verspäten, beschädigt ankommen oder falsch sein. Eine falsche Lieferung muss zurückgebracht werden.

### Einbau-Minigames

Jedes Minigame dauert 10–60 Sekunden, nutzt ein bestimmtes Werkzeug und hat eine Qualitätsbewertung. Gute Qualität senkt die Ausfallrate, schlechte führt später zu Störungen.

| Minigame | Ablauf | Werkzeug | Koop-Element |
| --- | --- | --- | --- |
| Rack-Schienen montieren | Schienen auf Höheneinheit ausrichten und einhaken | Akkuschrauber | einer hält, einer schraubt |
| Server einschieben | schweren Server gerade in die Schienen führen | Hände | ab 2 HE zu zweit |
| GPU einsetzen | Slot treffen, Halteklammer einrasten, Stromstecker anschließen | Antistatik-Armband | – |
| Wärmeleitpaste | richtige Menge dosieren: zu wenig = heiß, zu viel = Sauerei | Wärmeleitpaste | – |
| RAM stecken | Kerbe ausrichten, im richtigen Moment drücken | Hände | – |
| Verkabelung | Ports farblich zuordnen, Kabel bündeln; Ordnung gibt Luftstrom-Bonus | Kabelbinder-Pistole | einer reicht Kabel an |
| Netzwerk crimpen | Adernfolge richtig sortieren | Crimpzange | – |
| Firmware flashen | Fortschrittsbalken, Strom darf nicht unterbrochen werden | Laptop | einer bewacht die Stromleitung |
| Flüssigkühlung anschließen | Schläuche zuschneiden, verbinden, Drucktest | Schlauchschneider | einer pumpt, einer prüft auf Lecks |
| Fehlersuche | Diagnose-LEDs lesen, defektes Teil finden und tauschen | Diagnose-Tablet, Multimeter | einer liest, einer tauscht |

### Automatisierung im späteren Spiel

Bei hunderten Racks würde Handarbeit ermüden. Deshalb kann man ab der Gewerbehalle NPC-Techniker einstellen und vorkonfigurierte Racks („Rack-in-a-Box“) kaufen. Die Spieler kümmern sich dann um besondere Hardware, Notfälle und Prototypen, während Routinearbeit läuft. NPC-Techniker arbeiten langsamer und mit schwankender Qualität, sodass Handarbeit wertvoll bleibt.

## Rechenleistung: Training und Inferenz

Alle Racks zusammen liefern einen Compute-Pool, gemessen in Compute-Einheiten (CE), den die Spieler auf Aufgaben verteilen. Die Grundspannung des Spiels: Inferenz bringt heute Geld und zufriedene Kunden, Training bringt morgen ein besseres Modell.

### Woraus sich der Compute-Pool ergibt

- Jede GPU liefert eine Basisleistung in CE.
- Abzüge durch Hitze (Throttling), Stromengpässe und schlechte Einbauqualität.
- Ein Bonus für schnelle Vernetzung: Trainingsläufe brauchen einen zusammenhängenden Cluster mit Hochgeschwindigkeits-Netzwerk, sonst sinkt die Effizienz deutlich.
- Mehrere Standorte bilden getrennte Pools. Inferenz lässt sich verteilen, ein Trainingslauf läuft immer an einem Standort.

### Verteilung

Am Laptop (später im Kontrollraum) gibt es eine Allokationsansicht mit Schiebereglern. Jeder Regler weist einen Anteil des Pools zu.

| Ziel | Was es bringt | Was passiert bei zu wenig Compute |
| --- | --- | --- |
| Inferenz pro Modell | Umsatz pro Token, Kundenzufriedenheit | Wartezeiten, Fehler, Kündigungen, schlechte Presse |
| Trainingslauf (nächstes Modell) | Fortschritt zur nächsten Minor- oder Major-Version | Lauf dauert länger, Konkurrenz zieht vorbei |
| Forschungsexperimente | Punkte für den Tech Tree | Tech Tree stockt |
| Interne Tools | Boni, z. B. schnellere Kundenservice-Antworten | entfällt |

### Inferenz

- Jedes veröffentlichte Modell hat eine Nachfrage in Tokens pro Sekunde, die von Qualität, Preis und Marketing abhängt.
- Größere Modelle sind teurer im Betrieb (mehr CE pro Token), aber man kann mehr verlangen.
- Lastspitzen zu Tageszeiten und bei Events (ein Modell geht viral) erzwingen schnelles Umverteilen.
- Alte Modelle kann man abschalten, um Compute frei zu machen; Bestandskunden sind dann verärgert.

### Training

- Ein Trainingslauf hat ein Compute-Budget (z. B. 50.000 CE-Stunden für eine Minor-Version) und läuft so lange, bis das Budget verbraucht ist.
- Während des Laufs fallen Server aus; ohne regelmäßige Checkpoints geht Fortschritt verloren. Die Spieler entscheiden über die Checkpoint-Häufigkeit (kostet etwas Compute).
- Ein Stromausfall ohne USV wirft den Lauf auf den letzten Checkpoint zurück.
- Trainingsdaten sind eine zweite Ressource: Lizenzen kaufen, eigene Daten sammeln oder synthetische Daten erzeugen (kostet Compute).
- Am Ende steht eine Evaluation mit Benchmark-Werten. Erst danach entscheidet man, ob und zu welchem Preis das Modell veröffentlicht wird.

## Mitarbeiter

Mitarbeiter sind NPC-Blobs, die man einstellt, damit die Firma über das hinaus wächst, was die Spielergruppe selbst schafft. Am wichtigsten sind die KI-Forscher: Sie erzeugen Forschungspunkte für den Tech Tree und entscheiden mit, wie gut ein Trainingslauf wird.

### Rollen

| Rolle | Wirkung | Arbeitsplatz | Ab Stufe |
| --- | --- | --- | --- |
| KI-Forscher | erzeugen Forschungspunkte, schalten Tech-Tree-Knoten frei, erhöhen die Qualität von Trainingsläufen | Büro mit Workstation | Garage (der erste ist ein Studienfreund) |
| ML-Ingenieur | senkt den Compute-Bedarf pro Token, beschleunigt Fine-Tuning und Minor-Versionen | Büro | Gewerbehalle |
| Data Engineer | erzeugt und bereinigt Trainingsdaten | Büro | Gewerbehalle |
| Rechenzentrums-Techniker | erledigt Einbau und Reparaturen automatisch, langsamer als Spieler | Serverraum, Lager | Gewerbehalle |
| Elektriker und Kältetechniker | warten Strom- und Kühlanlagen, senken Ausfallrisiko | Technikraum | Rechenzentrum |
| Fahrer und Logistiker | holen Lieferungen selbstständig ab | Logistikzentrum | Gewerbehalle |
| Vertrieb | gewinnt Enterprise-Kunden, verhandelt Verträge | Büro | Gewerbehalle |
| Support | hält Kundenzufriedenheit hoch, dämpft Folgen von Ausfällen | Büro | Gewerbehalle |
| Sicherheitsforscher | senkt das Risiko von Skandalen, nötig für manche Major-Versionen | Büro | Rechenzentrum |

### Eigenschaften

- Jeder Mitarbeiter hat ein Skill-Level (1–5), Gehalt, Motivation und ein bis zwei Eigenschaften (z. B. „Nachteule“: nachts produktiver, „Perfektionist“: langsam, aber hohe Qualität).
- KI-Forscher haben zusätzlich ein Fachgebiet passend zu den Tech-Tree-Ästen (Architektur, Daten, Effizienz, Sicherheit). Im eigenen Fachgebiet forschen sie doppelt so schnell.
- Star-Forscher sind selten, teuer und schalten besondere Knoten frei.

### Einstellen und Halten

1. Bewerber kommen über ein Jobportal am Laptop, über Konferenzen (Event in der Stadt) oder über Abwerben bei der Konkurrenz.
2. Vorstellungsgespräch als kurzer Dialog mit dem Blob; ein guter Eindruck senkt die Gehaltsforderung.
3. Mitarbeiter brauchen einen Arbeitsplatz (Schreibtisch, Workstation), Kaffee und Ruhe. Ein Büro direkt neben lauten Racks senkt die Motivation.
4. Motivation sinkt bei Überstunden, schlechter Ausstattung und wenn die Firma Ziele verfehlt. Unmotivierte Mitarbeiter arbeiten langsamer oder kündigen.
5. Konkurrenz-Labs werben gute Leute ab. Gegenmittel: Gehaltserhöhung, Firmenanteile, schönere Büros.

Gehälter sind neben Strom und Hardware der dritte große Kostenblock und machen das Einstellen zu einer echten Abwägung gegen den Kauf neuer GPUs.

## Modelle, Versionen und Tech Tree

Modelle verbessern sich auf zwei Wegen: Minor-Versionen (v1.1, v1.2) kosten nur Compute und bringen kleine Sprünge, Major-Versionen (v2, v3) brauchen zusätzlich ein freigeschaltetes Gate im Tech Tree und einen großen Trainingslauf. So lohnt es sich, in Forscher zu investieren, statt nur GPUs zu kaufen.

### Eigenschaften eines Modells

| Eigenschaft | Bedeutung im Spiel |
| --- | --- |
| Qualität (Benchmark-Wert) | wichtigster Nachfragetreiber, erscheint auf der öffentlichen Rangliste |
| Größe (Mini, Standard, Pro) | größer = besser, aber mehr Compute pro Token |
| Geschwindigkeit | wichtig für Entwickler und Unternehmen mit Latenz-SLA |
| Kontextlänge | schaltet bestimmte Unternehmenskunden frei |
| Sicherheit | senkt Skandalrisiko, Pflicht bei Regulierungs-Events |

### Minor- und Major-Versionen

|  | Minor-Version | Major-Version |
| --- | --- | --- |
| Beispiel | v1 → v1.1 | v1 → v2 |
| Voraussetzung | nur Compute (Fine-Tuning oder kleiner Lauf) | Gate im Tech Tree + Standortstufe |
| Compute-Budget | ca. 1× (z. B. 50.000 CE-Stunden) | ca. 10× |
| Qualitätsgewinn | +3 bis +8 %, sinkt mit jeder weiteren Minor-Version | +30 bis +50 % |
| Wirkung am Markt | hält ein Modell konkurrenzfähig | sorgt für Presse, Nachfrage-Schub, neue Kunden |

Nach drei Minor-Versionen bringt eine weitere kaum noch etwas. Das zwingt die Gruppe, irgendwann den Sprung zur nächsten Major-Version zu wagen. Pro Generation lassen sich mehrere Größen trainieren; mit dem Knoten „Destillation“ entsteht ein Mini-Modell günstig aus einem Pro-Modell.

### Tech Tree

Forschungspunkte entstehen durch KI-Forscher und den Forschungs-Anteil am Compute-Pool. Der Baum hat fünf Äste mit je drei Stufen; dazwischen liegen die Gates für die Major-Versionen. v0 und v1 sind ohne Gate erreichbar, damit die Garagen-Phase schnell ein erstes Modell liefert.

*Diagram: Major-Versionen brauchen Forschung aus mehreren Ästen (Tech Tree · 5 Äste, 3 Stufen, 3 Major-Gates)*

Einige Knoten wirken zusätzlich außerhalb der Modelle: „Schnelles Netz“ verbessert die Cluster-Effizienz, „Flüssigkühlung“ schaltet neue Bauteile und Werkzeuge frei, „Quantisierung“ senkt die Inferenzkosten aller Modelle.

## Wirtschaft: Kunden, Pricing, Konkurrenz

Geld kommt aus drei Kundengruppen, die unterschiedlich auf Preis, Qualität und Zuverlässigkeit reagieren. Ausgegeben wird es für Hardware, Strom, Gehälter und Land; Investoren überbrücken die Phasen, in denen Training mehr kostet, als Inferenz einbringt.

### Kundengruppen

| Gruppe | Bezahlmodell | Achtet auf | Reaktion auf Probleme |
| --- | --- | --- | --- |
| Endnutzer | Abo pro Monat, Gratis-Stufe als Trichter | Preis, „Wow“-Faktor neuer Versionen | kündigen schnell, laut in sozialen Medien |
| Entwickler | API, Preis pro 1 Mio. Tokens | Preis-Leistung, Geschwindigkeit | wechseln zum günstigsten Anbieter |
| Unternehmen | Jahresvertrag mit SLA (Verfügbarkeit, Latenz) | Zuverlässigkeit, Sicherheit | Vertragsstrafen bei SLA-Bruch, aber träge beim Wechseln |

### Pricing

- Pro Modell legt man Preise fest: Input- und Output-Tokens für die API, Abo-Stufen für Endnutzer, Rabatte für Unternehmen.
- Die Nachfrage reagiert auf den Preis im Verhältnis zur Konkurrenz und zur Modellqualität.
- Ein Preis unter den Betriebskosten gewinnt Marktanteil, verbrennt aber Geld. Das Spiel zeigt die Marge pro Modell live an.
- Preisänderungen wirken mit Verzögerung; häufiges Hin und Her kostet Vertrauen.

### Konkurrenz

Sechs Konkurrenz-Labs als KI-Gegner, jedes eine bissige Parodie auf ein echtes Lab mit eigener Strategie:

- **ClosedAI:** Name und Wirklichkeit passen nicht zusammen. Kündigt jede Woche etwas Revolutionäres an, liefert später, und das Vorstandsdrama hat eigene News-Events.
- **Goggle DeepThink:** der Gigant mit unbegrenztem Geld. Benennt seine Modelle ständig um und stellt Produkte ein, sobald Kunden sie lieben.
- **Meta-Lama:** verschenkt Modelle als Open Source und drückt so die Preise im Entwicklermarkt; investiert nebenbei Milliarden in ein Metaverse, das niemand betritt.
- **Misanthropic:** das Sicherheits-Lab. Bei Unternehmen beliebt, aber seine Modelle schreiben zu jeder Ablehnung einen Aufsatz über Verantwortung.
- **CheapSeek:** taucht aus dem Nichts auf, trainiert mit einem Bruchteil des Budgets ein konkurrenzfähiges Modell und löst einen Markt-Schock aus.
- **Grokk Industries:** gehört einem Milliardär, der Releases per Kurznachricht ankündigt; das Modell ist absichtlich frech und sorgt für Skandal-Events.

Leitlinie für die Satire: Parodienamen und eigene Logos statt echter Marken, keine echten Personen beim Namen, Sticheleien gegen öffentlich bekannte Eigenheiten statt erfundener Vorwürfe. Vor dem Release sollte das jemand rechtlich prüfen.

Konkurrenten veröffentlichen nach eigenem Zeitplan, erscheinen auf einer öffentlichen Benchmark-Rangliste, kaufen knappe GPUs weg und werben Mitarbeiter ab. Ein neues Konkurrenzmodell verschiebt sofort die Nachfrage.

### Finanzierung

1. Start mit Erspartem und einem Kreditrahmen.
2. Finanzierungsrunden (Seed, Series A bis C) gegen Firmenanteile; Investoren-Blobs stellen Bedingungen wie Umsatzziele oder ein Release bis zu einem Datum.
3. Kennzahlen im Dashboard: Umsatz, Kosten, Burn Rate, Runway (Monate bis zum Geldende), Marktanteil, Kundenzufriedenheit.

### Ereignisse

| Ereignis | Wirkung |
| --- | --- |
| GPU-Knappheit | Lieferzeiten verdoppelt, Gebrauchtpreise steigen |
| Hitzewelle | Kühlleistung sinkt, Strompreis steigt |
| Netzausfall | ohne USV und Generator stoppen alle Racks |
| Viraler Moment | Nachfrage nach einem Modell verdreifacht sich für einige Tage |
| Neue Regulierung | Sicherheitsprüfung vor Major-Releases wird Pflicht |
| Ausfall in der Presse | Zufriedenheit sinkt, Unternehmen fordern Gutschriften |
| Konferenz in der Stadt | Gelegenheit, Forscher zu rekrutieren und Modelle vorzustellen |

### Fußabdruck: Die Welt zahlt mit

Das Wachstum hinterlässt sichtbare Spuren in der Umgebung. Das ist der zweite Satire-Strang neben den Konkurrenten: Die Spieler sollen merken, dass ihr „Scale“ auf Kosten anderer geht, und dabei trotzdem lachen. Moralische Zeigefinger gibt es nicht; die Welt reagiert nur immer absurder.

Ein verdeckter Wert „Fußabdruck“ wächst mit Stromverbrauch, Wasserentnahme, Lärm und Flächenverbrauch. Er schaltet Stufen von Reaktionen frei:

| Bereich | Was passiert (steigernd) |
| --- | --- |
| Wasser | Kühltürme ziehen den See leer: Pegelmarken am Steg, gestrandete Tretboote, Duschverbot per Aushang in der Stadt, am Ende ein Wassertanker-Konvoi, der nur für den Campus fährt. |
| Natur | Neue Bauflächen liegen im Naturschutzgebiet. Rodung per Bagger-Minigame, ein umgesiedelter Frosch bekommt eine Gedenktafel, Ausgleichsfläche ist ein einzelner Topfbaum auf dem Parkplatz. |
| Strom | Laternen in der Nachbarschaft flackern bei jedem Trainingslauf, später ein eigenes Kraftwerk mit Werbeschild „100 % grün*“ (Sternchen führt ins Kleingedruckte). |
| Lärm | Lüfterbrummen ist in der ganzen Siedlung hörbar. Erst Zettel am Gartenzaun, dann Anwohner-Blobs mit Schildern („Mein Kind träumt in 50 Hz“), später eine Dauer-Demo mit Zelten und Gulaschkanone. |
| Politik | Bürgermeister-Blob eröffnet erst stolz das „KI-Innovationszentrum“, verlangt dann Abgaben und lässt sich am Ende mit einem Rechenzentrum im Rathauskeller bestechen. |
| Medien | Lokalzeitung auf dem Smartphone: Schlagzeilen wandern von „Start-up aus der Garage“ zu „Wo ist unser See?“. |

Spielmechanisch:

- **Akzeptanz** der Anwohner sinkt mit dem Fußabdruck. Bei niedriger Akzeptanz dauern Genehmigungen länger, Demos blockieren die Zufahrt (Van muss außen herum), Sabotage-Events wie gezogene Stecker oder Kartoffeln im Auspuff werden möglich.
- **Gegenmittel** sind bewusst zynisch: Sponsoring des Sommerfests, Schallschutzwand mit aufgemalter Landschaft, „Community-Beirat“ aus einem einzigen Praktikanten-Blob, Gratis-Chatbot fürs Rathaus.
- Echte Verbesserungen (Abwärme ins Freibad, Lüfter mit weniger Drehzahl, Wasser im Kreislauf) kosten mehr, senken den Fußabdruck aber dauerhaft und bringen eigene, positive Schlagzeilen.
- Die Reaktionen sind zuerst Hintergrund-Deko (Schilder, Geräusche, Zeitung) und werden erst ab der Gewerbehalle spielwirksam, damit die Garagen-Phase leicht bleibt.

Leitlinie wie oben: keine echten Orte, Behörden oder Personen; die Pointe liegt beim Größenwahn der Spieler-Firma, nicht bei den Anwohnern.

## Multiplayer über Peer-to-Peer

Ein Spieler hostet die Firma, bis zu drei Freunde treten bei; es gibt keine eigenen Server. Technisch ist das ein Host-Client-Modell innerhalb eines P2P-Netzes: Der Host ist für Simulation und Spielstand maßgeblich, die Gäste schicken Eingaben und Aktionen.

### Verbindung

- **Empfohlen: Steam-Networking über GodotSteam.** Lobby, Freundeseinladungen und NAT-Traversal über Steam-Relays, ohne Portfreigabe.
- **Nicht geplant: WebRTC** und eigene Server, da das Spiel nur über Steam erscheint.
- **Für Entwicklung und LAN: ENet** (in Godot eingebaut), direkte IP-Verbindung.
- Drop-in und Drop-out jederzeit; der Spielstand gehört dem Host. Gäste-Blobs bleiben mit ihren Freischaltungen gespeichert.

### Was wie synchronisiert wird

| System | Autorität | Synchronisation |
| --- | --- | --- |
| Wirtschaft, Compute, Tech Tree, Mitarbeiter | Host | Tick-basiert (z. B. 4× pro Sekunde), nur geänderte Werte |
| Eigene Bewegung und Kamera | jeder Client für sich | Position und Blickrichtung, Interpolation bei den anderen |
| Getragene Gegenstände und Werkzeuge | Träger | Besitz wechselt beim Aufheben und Zuwerfen |
| Fahrzeuge | Fahrer | Fahrer simuliert, andere interpolieren |
| Lose Physikobjekte (Kisten, Server am Boden) | Host | Snapshot mit Interpolation; ruhende Objekte schlafen und senden nichts |
| Ragdolls | betroffener Spieler | grobe Pose synchronisiert, Feinbewegung lokal (rein kosmetisch) |
| Minigames | ausführender Spieler | nur Start, Ergebnis und Qualität; Koop-Minigames mit geteiltem Zustand |
| Platzierung von Racks und Geräten | Host prüft und bestätigt | Anfrage, Bestätigung, Spawn bei allen |
| Schlafen (wer liegt, Zeitsprung, Wecken) | Host | Betten als Liste bei jeder Änderung und beim Beitritt; Beginn und Ende der Nacht als RPC, den Zeitraffer zeigt jeder Rechner selbst |

### Zusammenarbeit

- Keine festen Klassen: Jeder kann alles. Die Aufteilung entsteht durch Werkzeuge im Inventar und Absprache.
- Optionale Rechte pro Spieler, die der Host vergibt: Geld ausgeben, Preise ändern, Mitarbeiter einstellen. Das verhindert, dass ein Gast das Budget verpulvert.
- Ping-System und Markierungen in der Welt („Hier fehlt Kühlung“), Sprachchat über Steam oder Discord.
- Aufgabenliste am Whiteboard in der Garage, die alle sehen und abhaken können.
- Solo spielbar: Dann übernehmen früher eingestellte NPC-Helfer die Koop-Teile der Minigames.

## Charaktere: Blobs, Customizing, Ragdolls

Alle Figuren im Spiel, Spieler wie NPCs, sind weiche, runde Blobs mit kurzen Ärmchen und großen Augen. Sie wackeln beim Laufen, quetschen sich beim Aufprall und fallen bei jeder Gelegenheit als Ragdoll um.

### Customizing

| Kategorie | Beispiele | Freischaltung |
| --- | --- | --- |
| Körper | Farbe, Farbverlauf, Muster (Punkte, Streifen, Platinen-Muster), Größe, Glanz oder matt | Start |
| Gesicht | Augenform, Augenfarbe, Brillen, Schnurrbart, Gesichtsausdruck im Ruhezustand | Start |
| Kopf | Basecap, Mütze, Kopfhörer, Bauhelm, Doktorhut | Meilensteine |
| Kleidung | Firmen-Hoodie, Weste, Laborkittel, Anzug fürs Investorengespräch | Meilensteine und Shop |
| Accessoires | Lanyard mit Firmenausweis, Kaffeebecher, Rucksack-Skins, Werkzeug-Skins | Meilensteine |
| Emotes | Jubeln, Facepalm, „Es kompiliert“-Tanz, auf den Boden legen | Meilensteine |

Freischaltungen sind an Firmenerfolge geknüpft, etwa „Erste Major-Version“ oder „100 Racks in Betrieb“. In-Game-Käufe gibt es nicht; alle Kosmetik wird im Spiel freigeschaltet.

Das Firmenlogo und die Firmenfarben lassen sich festlegen und erscheinen automatisch auf Hoodies, Fahrzeugen und Gebäuden.

### Ragdoll-Physik

Die Blobs nutzen ein aktives Ragdoll: Im Normalfall steuert die Animation, bei einem starken Stoß übernimmt die Physik, danach rappelt sich der Blob wieder auf.

Auslöser für Ragdoll-Momente:

- Von einem Fahrzeug angefahren werden (keine Verletzungen, nur komisches Wegfliegen und kurzes Benommensein).
- Über lose Kabel oder Kisten stolpern.
- Auf ausgelaufener Kühlflüssigkeit ausrutschen.
- Stromschlag beim Hantieren an einer PDU ohne Abschalten.
- Vom Feuerlöscher eines Mitspielers getroffen werden.
- Zu schwere Last allein tragen: Der Blob kippt nach vorn.

Ragdolls haben spielerische Folgen, ohne zu frustrieren: Was man trug, fällt herunter und kann beschädigt werden; nach zwei bis drei Sekunden steht man wieder.

### NPC-Blobs

- **Mitarbeiter** mit Rollen-Outfits (siehe Mitarbeiter).
- **Paketboten und Spediteure**, die Lieferungen bringen und auf eine Unterschrift warten.
- **Investoren** in Anzügen, die zu Besuch kommen und das Rechenzentrum inspizieren.
- **Konkurrenz-CEOs**, die auf Konferenzen auftreten und Sprüche klopfen.
- **Nachbarn und Beamte**, die sich über Lärm beschweren oder Genehmigungen prüfen.
- **Kunden** als Blob-Menge, die bei einem Ausfall vor dem Gebäude protestiert.

## Art-Style

Empfehlung: **„Soft Toy Tech“ draußen, „Neon Server Glow“ drinnen.** Die Welt wirkt hell, rund und spielzeughaft, während Serverräume dunkel sind und von LEDs leuchten. Dieser Kontrast macht jeden Gang ins Rechenzentrum zu einem kleinen Moment und passt zu den Blobs.

### Drei Richtungen im Vergleich

| Richtung | Look | Vorteile | Nachteile | Aufwand in Godot |
| --- | --- | --- | --- | --- |
| **A: Soft Toy Tech** (empfohlen als Basis) | Abgerundete Low-Poly-Formen, Pastellfarben, Toon-Shading mit weichen Konturen, übertriebene Proportionen | passt perfekt zu Blobs und Ragdoll-Humor, lesbar, altert gut | wirkt allein auf Dauer etwas brav | gering: einfache Materialien, wenig Texturen |
| **B: Neon Server Glow** (für Innenräume) | Dunkle Räume, blaue und grüne Status-LEDs, Bloom, volumetrischer Dunst vor den Kühlern | macht Wachstum sichtbar: mehr Racks = mehr Licht | als einziger Stil zu düster für eine Koop-Komödie | mittel: viele Lichtquellen, Bloom und Fog kosten Leistung |
| **C: Miniatur-Diorama** | Tilt-Shift-Unschärfe, Modellbau-Optik, Holz- und Pappe-Materialien | sehr eigenständig, toll für Screenshots | passt kaum zur First-Person-Kamera | mittel: Tiefenunschärfe, handgemachte Texturen |

### Leitlinien

- **Formen:** Alles hat abgerundete Kanten, auch Racks und Fahrzeuge. Nichts ist ganz gerade, Gebäude stehen leicht schief.
- **Farben:** Außen natürliche, satte Farben bei weichem Tageslicht (nicht pastellig oder künstlich hell), innen Kälte und Leuchten. Statusfarben sind konsistent: Grün läuft, Gelb drosselt, Rot fällt aus.
- **Jedes Gebäude erzählt eine Geschichte:** Man sieht, wer dort wohnt oder arbeitet, an Garten, Fassade, Fenstern und Licht. Keine zwei gleichen Nachbarn.
- **Organischer Boden:** Auffahrten laufen nahtlos von der Straße bis ans Haus. Beläge wechseln, Linien verwaschen, Straßen haben Flicken und mal ein Schlagloch, Gras und Erde fransen an den Kanten aus.
- **Wachstum zeigen:** Garage voller Pizzakartons und Kabelsalat, später aufgeräumte Hallen; Kabelmanagement-Qualität ist sichtbar.
- **Diegetische UI:** Kennzahlen auf Whiteboards, Monitoren und Rack-Displays; Management am In-Game-Laptop, den man in der Hand hält. Das klassische HUD bleibt minimal (Hotbar, Fadenkreuz, Benachrichtigungen).
- **Spielgefühl:** Alles antwortet, in vier Stufen: klein (Schritt, Aufheben), mittel (Kiste, Schraube, Bestellung), groß (Server läuft, Training fertig), riesig (Veröffentlichung, Seed, Series A). Serien klingen mit jedem Treffer höher. Übertrieben, aber nie im Weg: Bildmitte und Hinweise bleiben lesbar, höchstens drei Blitze je Sekunde, alles regelbar.
- **Sound als Feedback:** Lüfterrauschen steigt mit der Temperatur, Racks summen bei Last, ein Ausfall hat einen eindeutigen Warnton.
- **Musik:** entspannter Lo-Fi in der Garage, elektronischer und größer mit jeder Standortstufe.

Als nächster Schritt lohnt sich ein Moodboard mit Referenzen (z. B. Fall Guys für Figuren, A Short Hike für die Außenwelt, beleuchtete Serverräume für innen) und ein kleiner Graybox-Test der Garage in beiden Lichtstimmungen.

## Technische Umsetzung in Godot

Geplant ist Godot 4 in der aktuellen stabilen Version mit GDScript für Gameplay und optional C# oder GDExtension für rechenintensive Simulation. Die wichtigste Architekturentscheidung: Die Wirtschafts- und Compute-Simulation ist von der 3D-Darstellung getrennt und läuft nur beim Host.

### Systeme und Godot-Bausteine

| System | Godot-Bausteine | Hinweis |
| --- | --- | --- |
| Spielfigur (First-Person) | CharacterBody3D, Camera3D, AnimationTree | Blob-Ärmchen als eigenes Viewmodel |
| Ragdoll | PhysicalBoneSimulator3D mit PhysicalBone3D | aktives Ragdoll: zwischen Animation und Physik überblenden |
| Physik allgemein | Jolt Physics (seit Godot 4.4 eingebaut) | stabiler bei vielen gestapelten Kisten |
| Fahrzeuge | VehicleBody3D, VehicleWheel3D | Ladung als RigidBody3D, Zurrgurte als Joints |
| Inventar und Werkzeuge | Resources (.tres) pro Gegenstand, Item-Szenen | Werkzeug = Szene mit eigenem Interaktions-Skript |
| Bauen und Platzieren | eigenes Grid-System, GridMap für Böden und Wände | Platzierung immer vom Host bestätigt |
| Strom-, Kühl- und Netzwerknetze | eigener Graph-Solver (Knoten und Kanten) | pro Tick neu berechnen, nur bei Änderungen |
| Wirtschaft, Compute, Mitarbeiter | Autoload-Singletons, fester Simulations-Tick | ein Spieltag = z. B. 20 Minuten Echtzeit |
| Tech Tree, Hardware-Katalog, Modelle | Resources als Datendateien | Balancing ohne Code-Änderung |
| Minigames | eigene Subszenen mit SubViewport oder Kamera-Zoom | gemeinsame Basisklasse für Qualitätsbewertung |
| UI | Control-Nodes, Laptop als SubViewport auf einem 3D-Mesh | diegetisch und trotzdem gut lesbar |
| Netzwerk | MultiplayerAPI, MultiplayerSpawner, MultiplayerSynchronizer, RPCs | Peer über GodotSteam, ENet nur für Entwicklung und LAN |
| Speichern | Serialisierung des Host-Zustands als JSON oder binäre Resource | Autosave pro Spieltag |

### Performance

- Racks werden in der Simulation als Einheit gerechnet, nicht pro GPU. Einzelteile gibt es nur während des Einbaus und der Reparatur.
- Viele gleiche Objekte (Racks, LEDs, Kabel) über MultiMeshInstance3D und LOD.
- LEDs als emissive Materialien statt echter Lichtquellen; nur wenige dynamische Lichter pro Raum.
- Ruhende Physikobjekte schlafen; Kisten, die lange liegen, werden zu statischen Objekten.
- Entfernte Standorte simulieren ohne 3D-Szene weiter.

### Projektstruktur (Vorschlag)

```
res://
  core/        Autoloads: GameState, Economy, ComputePool, Net
  data/        Resources: hardware/, models/, tech_tree/, staff/
  world/       Karte, Zonen, Gebäude
  actors/      Blob-Spieler, NPCs, Ragdoll
  vehicles/
  items/       Werkzeuge, Bauteile, Kisten
  building/    Grid, Platzierung, Netz-Solver
  minigames/
  ui/          Laptop, HUD, Menüs
```

## Progression und Spielphasen

Eine Kampagne führt in fünf Phasen von der Garage zum Hyperscaler; jede Phase endet mit einem Umzug oder Ausbau auf die nächste Standortstufe. Ein festes Ende gibt es nicht: Nach Phase 5 wird einfach weiter skaliert.

| Phase | Standort | Typische Hardware | Modelle | Kunden | Ziel zum Abschluss |
| --- | --- | --- | --- | --- | --- |
| 1. Garage | Wohngebiet | gebrauchte Gaming-GPUs, 1–2 Server | v0 (Mini) | Endnutzer, wenige Entwickler | erstes veröffentlichtes Modell, Seed-Runde |
| 2. Startup | Gewerbehalle | erste Datacenter-GPUs, Klimageräte | v1 und Minor-Versionen | Entwickler-API | 10 zahlende Unternehmen, Series A |
| 3. Scale-up | Rechenzentrum | ganze Racks, Flüssigkühlung, Generator | v2, mehrere Größen parallel | Unternehmen mit SLA | Platz 1 auf einer Benchmark-Rangliste |
| 4. Campus | mehrere Hallen | Immersion, Solarpark | v3 und Spezialmodelle | alle Gruppen | Marktführer in einem Segment |
| 5. Hyperscale | Wüste und eigenes Kraftwerk | Großcluster | v4 und „Frontier“ | weltweit | kein festes Ende, weiter skalieren |

### Spielmodi

- **Kampagne:** die fünf Phasen mit Zielen, Investoren-Bedingungen und Story-Ereignissen.
- **Sandbox:** freies Startkapital, Events einstellbar, alle Standorte offen.
- **Herausforderungen:** kurze Szenarien, z. B. „Hitzewelle überstehen“ oder „Mit 5 Racks einen Konkurrenten schlagen“.

### Scheitern

Geht das Geld aus und kein Investor springt ein, ist die Firma pleite. Die Gruppe kann einen Spielstand vom Anfang des Monats laden oder neu gründen und behält ihre kosmetischen Freischaltungen.

## MVP-Umfang und Roadmap

Der erste spielbare Meilenstein ist die komplette Garagen-Phase im Koop für zwei Spieler. Wenn das Bestellen, Abholen, Einbauen und Verteilen von Compute dort Spaß macht, trägt das Konzept auch die späteren Phasen.

1. **Prototyp:** Blob mit First-Person-Steuerung und Ragdoll, Van zum Fahren, Garage, ein Rack, Inventar mit drei Werkzeugen, zwei Einbau-Minigames, P2P-Verbindung für zwei Spieler über ENet.
   - Erfolgskriterium: Zwei Spieler holen einen Server ab, bauen ihn ein und lachen dabei mindestens einmal über einen Ragdoll-Unfall.
2. **Vertical Slice:** Garagen-Phase komplett mit Bestell-Laptop, Lieferungen, einfacher Strom- und Kühlbilanz, einem Modell, Inferenz-Kunden, Pricing, ersten Mitarbeitern und Steam-Networking.
   - Erfolgskriterium: 60 Minuten Spielzeit bis zur Seed-Runde, ohne dass Tester nach dem nächsten Schritt fragen müssen.
3. **Alpha:** Tech Tree mit Major- und Minor-Versionen, Trainingsläufe mit Checkpoints, zwei Konkurrenten, Gewerbehalle als zweiter Standort, Events, Customizing-Grundumfang, Fußabdruck mit ersten Anwohner-Reaktionen (Zettel, Schilder, Zeitung).
4. **Beta / Early Access:** alle fünf Phasen, NPC-Techniker zur Automatisierung, alle Fahrzeuge, Sandbox, Balancing anhand von Playtests.
5. **Release 1.0:** Herausforderungen, Feinschliff, Steam-Erfolge, Balancing für langes Weiterspielen.

### Größte Risiken

| Risiko | Gegenmaßnahme |
| --- | --- |
| Minigames werden im späten Spiel lästig | Automatisierung durch NPC-Techniker und vorkonfigurierte Racks; Spieler machen nur Sonderfälle |
| Physik-Synchronisation im Netzwerk ist instabil | Host-Autorität, ruhende Objekte schlafen lassen, Ragdolls nur kosmetisch synchronisieren |
| Management und Action stoßen sich (wer fährt, wer plant?) | Laptop und Smartphone sind mobil; die Zeit läuft im Koop ohne Pause weiter, also muss jede Aufgabe auch unterwegs gehen |
| Balancing der Wirtschaft ist aufwändig | alle Werte als Resources, Simulations-Testläufe ohne 3D |
| Umfang wächst zu schnell | jede Phase erst spielbar machen, dann die nächste beginnen |

## Entscheidungen

| Thema | Entscheidung |
| --- | --- |
| Spielerzahl | maximal 4 |
| Zeit | läuft im Koop durchgehend weiter, kein Pausieren oder Beschleunigen; einzige Ausnahme ist die Nacht, wenn alle schlafen |
| Ton | sehr satirisch, mit Sticheleien gegen die echten KI-Labs über Parodienamen |
| Geschäftsmodell | Kauf auf Steam, keine In-Game-Käufe |
| Plattform | nur PC über Steam |
| Spielende | offen, kein festes Kampagnenende |
| Modus | Koop; in Minispielen dürfen Freunde gegeneinander spielen, aber nur um die Ehre |
| Gewichtung | Fahren und Bauen nehmen die meiste Spielzeit ein; Management am Laptop und Smartphone bleibt kurz |

Folge der Gewichtung: Entscheidungen wie Preise, Compute-Verteilung oder Einstellungen sollen sich in wenigen Klicks erledigen lassen, damit die Gruppe schnell wieder unterwegs ist. Neue Inhalte gehen bevorzugt in Fahrzeuge, Bauteile, Werkzeuge und Minigames.
