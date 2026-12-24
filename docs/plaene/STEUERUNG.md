# Steuerung wie in GTA 6, fühlbare Trigger, Laptop an jedem Standort

Plan vom 24.12.2026, alle vier Etappen umgesetzt. Offen ist die Auswahl der Trigger-Modi fürs Spiel.

**Ziel:** Der Van fühlt sich mit dem PS5-Controller vertraut an, die Trigger geben Widerstand, und niemand muss für jede Kleinigkeit zurück in die Garage.

## Etappe 1: Kamera im Van merken ✅
- Heute setzt `Blob.set_vehicle()` (`actors/blob/blob.gd:1046`) die Ansicht bei jedem Einsteigen auf den Sitz zurück.
- Künftig gilt die zuletzt gewählte Ansicht, für Fahrer und Beifahrer gemeinsam, auch nach einem Neustart (`user://fx.cfg`).
- Intro und `--carcam` stellen die Ansicht selbst und ändern die gemerkte Wahl nicht. Der Blick zum Navi bleibt, wie er ist.
- Prüfung: umschalten, aussteigen, einsteigen; dasselbe nach Neustart; wechselnder Sitz.

## Etappe 2: Tasten wie in GTA 6 ✅
Belegung von GTA 6 (Default, PS5) aus fünf Fanseiten von November und Dezember 2026, keine offizielle Quelle. Bei Hupe, Handbremse, Aussteigen, Karte, Telefon und Rennen sind sich alle fünf einig.

| Aktion | GTA 6 | Bei uns heute | Vorschlag |
| --- | --- | --- | --- |
| Benutzen, einsteigen, aussteigen | △ | □ | **△** |
| Zweite Aktion (Einsatz wechseln, mitmachen, Explosionsansicht) | – | △ | **□** |
| Hupe | L3 | △ | **L3** |
| Karte | Touchpad | Touchpad öffnet das Handy | **Touchpad: Karte im Handy, im Van das Navi** |
| Nach hinten schauen | R3 halten | gibt es nicht | **R3 halten**, im Van |
| Ansicht im Van wechseln | keine einheitliche Angabe | R3 | R3 antippen |
| Handbremse, springen | ✕ | ✕ | bleibt |
| Gas, Bremse | R2, L2 | R2, L2 | bleibt |
| Telefon | Steuerkreuz oben | Steuerkreuz oben | bleibt |
| Rennen | L3 | L3 | bleibt |
| Licht, Ducken, Radio, Blinker, Deckung, Nitro | ○, Steuerkreuz, R1, L3 | gibt es nicht, Licht geht von selbst an | bleibt weg |

- Der Kern ist ein Tausch: `interact` und `inspect` wechseln in `PadMap.BUTTONS` die Plätze. Damit gilt △ überall, nicht nur am Van, und es braucht keine Sonderregel fürs Einsteigen.
- Tastatur und Maus bleiben unverändert. Wer selbst umgelegt hat, behält seine Tasten; entsteht dadurch eine Doppelbelegung, muss das Laden sie auflösen.
- Mitziehen: `PadMap.CONTEXTS` und `MENU_ACTIONS`, feste Tasten in Gesprächen, Billard, Kraftwerk und Bett, Hilfetabelle, Hinweistexte, `CLAUDE.md`, Tests in `tests/unit/pad/` und `tests/unit/ui/test_pad_rig.gd`.
- Prüfung: kein Knopf in einer Lage doppelt (Test gibt es), alle Hinweise zeigen das neue Zeichen, Smoke-Test.

## Etappe 3: Demo für die adaptiven Trigger ✅
**Stand der Erkundung**
- macOS meldet am verbundenen DualSense beide Trigger als `GCDualSenseAdaptiveTrigger`, über Bluetooth. Gelesen mit einem kleinen Testprogramm, ein Effekt wurde noch nicht gesetzt.
- Godot 4.8 kann es nicht: `Input` hat dafür keine Funktion. Der Vorschlag für macOS (godot#88590) wurde ohne Übernahme geschlossen.
- Eine fertige Erweiterung (Godot-Dualsense) nennt nur Windows, macOS ist dort erst geplant.

**Weg**
- Kleines eigenes Modul `addons/dualsense_triggers/` in Objective-C über Apples GameController. Der nötige Godot-Header kommt aus Godot selbst (`--dump-gdextension-interface`), Compiler ist da: kein Download.
- Ohne DualSense, unter Windows und Linux tut es nichts, das Spiel läuft normal weiter.

**Erster Schritt, bevor die Demo entsteht:** ein Effekt aus dem laufenden Godot. Drei Fragen entscheiden, ob der Weg trägt:
1. Kommt der Effekt über Bluetooth an? Ein Eintrag in Apples Forum meldet, dass die Schnittstelle am Mac nicht greift; er ließ sich nicht öffnen.
2. Bleibt er bestehen, während Godot vibriert und die Lichtleiste setzt?
3. Lässt er sich beim Beenden, Pausieren und Abstecken sauber lösen?

**Antworten vom 24.12.2026** (echter DualSense über Bluetooth):
1. Ja, L2 und R2, alle fünf Effektarten. Der Controller meldet den Modus zurück.
2. Ja, auch bei Vibration und Lichtleiste zugleich.
3. Ja. macOS löst die Trigger, sobald das Fenster nicht vorn ist, und stellt sie danach wieder her; beim Beenden werden sie gelöst.

Scheitert es, ist der Ersatzweg, die Datenpakete selbst zu schicken (Aufbau ist bekannt: Bericht 0x31, 78 Byte, Prüfsumme). Das ist aufwendiger, würde aber auch für Windows taugen.

**Demo** (im Hauptmenü „Trigger lab“ oder `--trigger-lab`, eigener Bildschirm, kein Spielstand)
- Steuerkreuz ↑↓ wählt den Modus, ←→ die Stärke, L1/R1 verschiebt den Druckpunkt, △ schaltet zwischen L2, R2 und beiden um, ○ alles aus.
- Zu sehen: Name des Modus, Kurve des Widerstands und wie weit der Trigger gerade gedrückt ist.

| Modus | Gefühl | Wofür im Spiel |
| --- | --- | --- |
| Aus | leichtgängig | Vergleich |
| Widerstand | ab einem Punkt gleichmäßig schwer | Bremse, Kiste schieben |
| Abzug | Druckpunkt, dann bricht er durch | Dart, Billardstoß, Cuttermesser |
| Ansteigend | wird immer schwerer | Bogen spannen, Billard laden |
| Vibration | der Trigger selbst rattert | Akkuschrauber, Motor am Limit |
| Stufen | zehn Zonen mit eigener Stärke | Rasten, Ventil am Kraftwerk |
| Gas mit Druckpunkt | leicht, dann eine Kante | R2 im Van; laut einer Fanseite markiert GTA 6 so das Tempolimit |

- Danach entscheidet Marco, welche Modi ins Spiel kommen. Dazu gehört dann ein Schalter in den Einstellungen unter „Controls“.

## Etappe 4: Laptop in Halle und Rechenzentrum ✅
**Wie es heute ist**
- Der einzige Laptop steht in der Garage und steuert alle Standorte. Das Handy zeigt fast nur an.
- Bestellt wird für alle Standorte dort, geliefert wird nach Ware, die Adresse lässt sich nicht wählen:

| Ziel | Ware |
| --- | --- |
| Halle | Großhandel (RackLord 2U, Verdia-Karte), große Server, Monolith und Golden Calf, Hallenkühlung, fertige KI-Racks |
| Rechenzentrum | ganze Rack-Reihen |
| Garage oder Abholung beim Händler | alles andere, auch späte Karten wie Leviathan L48 und Ziggurat Z36 |

- Späte Karten muss man also mit dem Van zur Halle fahren. Der Shop sagt das Ziel vor dem Kauf nicht.

**Wie es gedacht war:** Das GDD sieht ein Einkaufsterminal im Büro und einen Kontrollraum vor, und jede Aufgabe soll auch unterwegs gehen. Der heutige Stand ist eine Lücke, keine Absicht.

**Vorschlag**
1. In der Halle wird der Laptop am Schreibtisch, der nach dem Mieten als Deko dort steht, bedienbar. Im Rechenzentrum kommt einer auf das Pult im Leitstand. Überall dasselbe GaragOS.
2. Der Shop zeigt je Ware das Lieferziel. Bei Karten, Servern und Kühlung wählt man es unter den eigenen Standorten, vorgegeben ist der, an dem man gerade sitzt.
3. KI-Racks und Rack-Reihen behalten ihr festes Ziel, Abholware bleibt Abholware. Fahren bleibt nötig für Abholungen, Umzug und Turbinen.
4. Wegmarke und Zielhinweise führen zum nächsten Laptop statt immer zur Werkbank.

- Betroffen: `world/laptop.gd`, `world/garage.gd`, `world/decor/hall_plan.gd`, `world/datacenter.gd`, `world/world.gd`, `world/goal_tracker.gd`, `core/goal_guide.gd`, `core/sim/order_book.gd`, `core/apps/app_views.gd`, `ui/garagos/apps/shop_app.gd`.
- Prüfung: Host und Gast sitzen gleichzeitig an verschiedenen Laptops; Bestellung an jeden Standort; alter Spielstand mit offener Bestellung; Bildzeit mit drei Laptops; Balancing-Vergleich.

**Anders als geplant**
- Karten und Server lassen sich nicht ins Rechenzentrum schicken: Dort gibt es keine einzelnen Racks. Wer am Pult bestellt, bekommt sie in die Halle, der Shop sagt es dazu.
- Der Bote hätte vor dem Rechenzentrum keinen Halteplatz gefunden, er suchte nur an der Main Street. Jetzt hält er an der Straße davor.
- Geprüft: Host und Gast gleichzeitig an zwei Laptops, Lieferung in Halle und Rechenzentrum, Bestellungen ohne Ziel aus alten Spielständen, Balancing unverändert, 0,2 ms je Bild direkt vor dem Laptop.

## Reihenfolge
1. Kamera merken
2. Tasten wie in GTA 6
3. Trigger: erst der eine Effekt, dann die Demo zum Fühlen
4. Laptops und Lieferziel

## Quellen
- GTA-6-Belegung: [Outsider Gaming](https://outsidergaming.com/gta-6-controls/), [GTA Scoop](https://gtascoop.com/guides/gta-6-controls/), [Stealthy Gaming](https://stealthygaming.com/gta-6-controls/), [ALLGTA World](https://allgtaworld.com/guides/gta-6-controls), [Beebom](https://beebom.com/gta-6-controls/)
- Trigger: [Apple](https://developer.apple.com/documentation/gamecontroller/gcdualsenseadaptivetrigger), [Effektliste von Nielk1](https://gist.github.com/Nielk1/6d54cc2c00d2201ccb8c2720ad7538db), [SDL-Testprogramm](https://github.com/libsdl-org/SDL/blob/main/test/testcontroller.c), [godot#88590](https://github.com/godotengine/godot/pull/88590), [Godot-Dualsense](https://github.com/katamaritaco/Godot-Dualsense), [Apple-Forum](https://developer.apple.com/forums/thread/771756)
