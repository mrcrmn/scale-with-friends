# Läden zum Reingehen: Ware selbst aus dem Regal holen

Plan vom 24.12.2026. **Stand:** Etappen 1 und 2 sind gebaut, statt zwei Läden sind es vier, je Warenklasse einer:

| Laden | Warenklasse | Ort |
| --- | --- | --- |
| Blitzbyte | Grafikkarten | Main Street, wie bisher |
| Trattoria RackLord | Server | Main Street, x -268 (vorher ein Büro) |
| DIY Bliss | Werkzeug, Rack-Bausatz | Birch Road, x -386 (vorher eine leere Halle) |
| Frostbyte | Ventilatoren, Klimageräte | Main Street, gegenüber von Blitzbyte (vorher eine leere Halle) |

Offen: Einkaufswagen (Etappe 3) und kleine Verkäufer (Etappe 4). Wie es gebaut ist, steht in `CLAUDE.md` unter „Begehbare Läden“. Der Rest dieser Seite ist der ursprüngliche Plan.

**Ziel:** Nicht mehr alles an einem Ort. Wer früh sparen will, fährt mit dem Van los, geht durch echte Läden, nimmt die Ware aus dem Regal, bezahlt an der Kasse und lädt sie ein.

## Grundregeln
- **Im Laden 15 % billiger und sofort da** (`StoreShelf.SHARE`). Der Laptop bestellt weiter alles zum vollen Preis und mit Wartezeit.
- **Jeder Laden hat nur sein Sortiment.** Der Laptop zeigt je Ware „Cheaper in store: DIY Bliss, €76“ und setzt auf Wunsch das Navi-Ziel.
- **Den Knopf „Pick up −15%“ und das Terminal vor Blitzbyte gibt es nicht mehr.** Sonst wäre Vorbestellen bequemer als das Regal, und niemand ginge hinein.
- **Kein Diebstahl.** Wer mit unbezahlter Ware durch die Tür will, löst die Schranke aus, die Ware landet wieder im Regal.
- **Ein Bestand für alles.** Was im Regal liegt, ist der Bestand aus dem Shop. Leeres Fach heißt ausverkauft, morgen ist es wieder voll.

## Wer verkauft was

| Laden | Ort | Sortiment | Fahrweg ab Garage |
| --- | --- | --- | --- |
| **Blitzbyte** | steht schon, Main Street | Grafikkarten, Server, Antistatikband | 310 m |
| **DIY Bliss** (Baumarkt) | leere Halle an der Birch Road (`warehouse_73`, 36 × 18 m) | Cutter, Akkuschrauber, Rack-Bausatz, Ventilatoren, Klimageräte, später das Profiwerkzeug | 452 m |
| **Compuzon** | nur online | alles, zum vollen Preis | – |
| Kleine Verkäufer (Etappe 4) | Marktplatz, Parkplätze | Crypto Carl (gebrauchte Karten), Party Pete (Lachgas), Classified Kai (Server aus dem Kofferraum) | offen |

Großhandel, Enterprise-Karten, KI-Racks und das große Klimagerät kommen weiter nur per Spedition.

Für die Startausrüstung reicht damit eine Runde mit zwei Stopps: Werkzeug und Rack bei DIY Bliss, Server und Karten bei Blitzbyte.

## So kauft man ein
1. Durch die Tür gehen. Im Regal stehen die echten Modelle mit Preisschild.
2. E nimmt ein Stück: Kleines kommt ins Inventar, Kartons in die Hände. Am Stück hängt ein Schild „unpaid“.
3. An der Kasse zeigt das Display die Summe von allem, was die Gruppe aus dem Regal genommen hat. E bezahlt alles zusammen.
4. Zurücklegen: E am Regal. Reicht das Geld nicht, sagt es die Kasse, und nichts wird gebucht.

## Etappe 1: Blitzbyte begehbar
- **Raum:** `tools/blender/build_shop.py` hat hinter den Scheiben schon einen 2,5 m tiefen Verkaufsraum. Er wächst auf die ganze Tiefe des Hauses (12 × 9 m), dazu Regalreihen, Kasse und eine Tür, die aufgeht. In `world/shop.gd` ersetzt Kollision aus Wänden den heutigen massiven Block. Vorbild für Licht und Ausblenden aus der Ferne ist `world/bar.gd`.
- **Regeln ohne Nodes** (`core/sim/store_shelf.gd`): Sortiment je Laden, Fächer, was genommen, zurückgelegt und bezahlt ist. Das Sortiment steht als Feld am Angebot in `data/catalog/*.tres`, nicht im Code.
- **Netz:** Der Host entscheidet, wer das Stück bekommt, und bucht an der Kasse. Bezahlt wird über den Weg, den es seit dem Abholen gibt (`GameSim.order()` mit einem Laden als Ziel).
- **Spielstand:** Unbezahltes wird nicht gespeichert und liegt nach dem Laden wieder im Regal.
- **Prüfung:** Unit-Tests für die Regeln, Host und Gast greifen gleichzeitig zum letzten Stück, Bildzeit im Laden und davor.

## Etappe 2: Baumarkt DIY Bliss
- Neues Haus auf dem Platz der leeren Halle, mit Parkplatz und Rolltor zum Einladen, dazu Eintrag auf Karte, Navi und Wegweisern.
- Danach die vorberechnete Welt und das Kartenbild neu erzeugen.
- Der Laptop nennt je Ware den richtigen Laden, die Führung am Anfang schlägt die Runde mit zwei Stopps vor oder das Bestellen.

## Etappe 3: Einkaufswagen und Balancing
- Ein Wagen zum Schieben, in den mehrere Kartons passen. Ohne ihn läuft man für jeden Karton einzeln zur Kasse.
- Der Bot in `tools/balance_check.gd -- --pickup` fährt beide Läden an und rechnet die Wege mit. Gemessen am 24.12.2026, noch ohne getrennte Läden: Wer am Anfang alles abholt, hat in der normalen Gruppe die Halle 1,1 Spielstunden früher und am tiefsten Punkt rund 1.070 € mehr in der Kasse.

## Etappe 4: Kleine Verkäufer
- Stände und Kofferräume mit ein bis zwei Angeboten und einem kurzen Gespräch (`data/dialogs/`), ohne eigenes Haus.

## Was ich dabei beachte
- Ein Schaufenster mit echtem Raum dahinter kostet Bildzeit. Die Einrichtung wird aus der Ferne ausgeblendet und vorher und nachher gemessen.
- Alte Spielstände: bezahlte Ware in der gelben Zone bleibt liegen, offene Abholungen werden noch ausgegeben.
- Umkehren lässt sich jede Etappe für sich; nach Etappe 1 ist das Spiel vollständig spielbar, nur mit einem Laden statt zwei.
