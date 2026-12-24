class_name GigData
extends Resource
## Ein Minijob (data/gigs/*.tres): wer zahlt, wie viel, wann und wie oft am Tag. Grenzen gelten je Gruppe.

@export var id: StringName
@export var title := ""
## Ein Satz im Telefon: worum es geht
@export_multiline var pitch := ""
## Wer den Job vergibt, und wo (Ort auf Karte und Navi, Places)
@export var boss := ""
@export var place: StringName
## Name des UI-Icons aus assets/ui/icons
@export var icon := ""

@export_group("Lohn")
## Fest je Stück in Euro
@export var pay := 90
## Höchstes Trinkgeld je Stück in Euro
@export var tip := 60
## So viele Stücke hat eine Tour höchstens
@export var pieces := 3
@export var tours_per_day := 4

@export_group("Zeiten")
## Von wann bis wann es Touren gibt (Uhrzeit, über Mitternacht erlaubt; gleich = rund um die Uhr)
@export var opens := 10.0
@export var closes := 2.0
## Spielstunden, nach denen eine angefangene Tour von selbst endet
@export var gives_up_h := 10.0

@export_group("Texte")
## Was auf dem Bestellzettel steht (reihum)
@export var goods: PackedStringArray
## Sätze an der Haustür je nach Zustand: perfect, good, cold, messy, calzone, missing
@export var lines := {}
## Eigener Satz je Haushalt (Stories), gilt bei perfect und good
@export var homes := {}


## Mehr kann die Gruppe an einem Tag nicht verdienen.
func most_per_day() -> int:
	return (pay + tip) * pieces * tours_per_day


func is_open(hours: float) -> bool:
	return is_equal_approx(opens, closes) or fposmod(hours - opens, 24.0) < fposmod(closes - opens, 24.0)


func hours_text() -> String:
	if is_equal_approx(opens, closes):
		return "around the clock"
	return "%02d:%02d–%02d:%02d" % [int(opens), roundi(fposmod(opens, 1.0) * 60.0), int(closes), roundi(fposmod(closes, 1.0) * 60.0)]
