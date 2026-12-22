class_name PowerPleaData
extends Resource
## Eine Bitte des Bürgermeisters an den Stromlieferanten des Tals: ein Anruf, zwei Antworten, kleine Folgen.
## Regeln: PowerMarket. {company} im Text wird durch den Firmennamen ersetzt.

@export var id: StringName
## Überschrift in App und Meldung
@export var title := ""
@export var icon := "power"
## Nachricht des Bürgermeisters, die beiden Knöpfe und seine Reaktion (silent = keine Antwort)
@export_multiline var text := ""
@export var yes_label := ""
@export var no_label := ""
@export_multiline var yes_text := ""
@export_multiline var no_text := ""
@export_multiline var silent_text := ""

@export_group("Wann")
## Ab dieser Stufe des Stadtanteils (PowerMarket.stage)
@export var min_stage := 1
## Nur in diesen Stunden (von, bis); gleiche Werte = immer
@export var hours := Vector2.ZERO
## Nur, solange ein Training läuft (sonst gäbe es nichts zu entscheiden)
@export var needs_training := false
## Kommt bei knappem Netz sofort, auch wenn die letzte Bitte noch nicht lange her ist
@export var urgent := false
@export var once := false
@export var weight := 1.0
## Bedenkzeit in Spielstunden
@export var answer_h := 6.0

@export_group("Folgen")
## Bei Ja: so lange (Spielstunden) gelten Trainingstempo und Preisfaktor
@export var lasts_h := 0.0
@export var training := 1.0
@export var price := 1.0
## Einmalig bei Ja (€)
@export var cash := 0.0
## Vertrauen der Stadt bei Ja, bei Nein und wenn niemand antwortet
@export var trust_yes := 0.0
@export var trust_no := 0.0
@export var trust_silent := -0.05
## Stimmung der Nachbarn bei Ja und bei Nein (Wohlwollen, 0,35 wäre ein ganzes Straßenfest)
@export var mood_yes := 0.0
@export var mood_no := 0.0
