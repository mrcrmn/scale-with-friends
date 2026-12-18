class_name EventData
extends Resource
## Ein Zufalls- oder Story-Ereignis (Hitzewelle, Netzausfall, GPU-Knappheit …). Die
## Simulation (WorldEvents) liest nur das daraus gebaute Dictionary (SimConfig.event_dict).
##
## Wirkungen (effects), solange das Ereignis läuft:
## - power_price: Faktor auf den Strompreis
## - outside_temp: Grad, die zur Außentemperatur dazukommen
## - delivery: Faktor auf die Lieferzeit neuer Bestellungen
## - gpu_price, gpu_stock: Faktoren auf Preis und Bestand von GPUs im Shop
## - demand: Faktor auf das Nutzerpotenzial (viraler Moment)
## - regulation: 1 = neue Modellgenerationen brauchen eine Evaluierung oder einen Sicherheits-Knoten
## Einmalige Wirkungen beim Start:
## - blackout: 1 = Hauptsicherung fällt an jedem Standort ohne USV
## - credits_days: Gutschriften in Tagesumsätzen, churn: Anteil der Nutzer, die gehen
## - recruit: 1 = eine Person von der Konferenz meldet sich (Kandidat mit unlock „conference“)
## - poach: 1 = ein Konkurrent versucht, jemanden aus dem Team abzuwerben
## Beim Ende:
## - grant: Scheck in Euro, wenn der Betrieb beim Besuch rund lief (Investoren-Besuch)

@export var id: StringName
@export var display_name := ""
## Text der Push-Meldung beim Start
@export_multiline var description := ""
## Text beim Ende (leer = keine Meldung)
@export_multiline var end_text := ""
## App, zu der die Meldung führt (status, news, deliveries, pricing, team, bank)
@export var app: StringName = &"news"
## Icon aus assets/ui/icons (ohne .svg) für Hinweise in GaragOS und Telefon
@export var icon := "status-info"
## Relatives Gewicht bei der Auslosung
@export var weight := 1.0
## Dauer in Spielstunden (min, max); 0 = einmalig
@export var duration_h := Vector2(0.0, 0.0)
## Frühestens so viele Stunden nach dem letzten Mal wieder
@export var cooldown_h := 72.0
## Nur einmal im Spiel
@export var once := false
## Voraussetzungen (alle müssen gelten): released, seed, team, outage, recruit
@export var requires: PackedStringArray = []
@export var effects := {}
