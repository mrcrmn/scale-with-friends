class_name FishData
extends ItemData
## Ein Fisch (data/fish/*.tres): Seltenheit, Preis, wo und wann er beißt und wie er sich wehrt.
## Was ein Exemplar wiegt, steht in ItemInstance.extra.kg.

@export var rarity := FishRarity.Tier.COMMON
## Preis in Euro bei mittlerem Gewicht
@export var value := 30
## Leichtester und schwerster (kg)
@export var kg := Vector2(0.5, 2.0)
## Was auf der Fangkarte darunter steht
@export_multiline var line := ""
## Kein Fisch, sondern Müll aus dem See
@export var junk := false

@export_group("Wo und wann")
## Wassertiefe, in der er steht (m)
@export var depth := Vector2(1.0, 30.0)
## Lieblingszeit (Uhr, über Mitternacht erlaubt); gleich = immer
@export var hours := Vector2.ZERO
## Bei Regen beißt er so viel öfter
@export var rain := 1.0
## Im Fluss beißt er so viel öfter als im See
@export var river := 1.0
## Auch vom Steg zu fangen
@export var pier := true

@export_group("Drill")
## Kraft, 0 bis 1: So stark zieht er an der Schnur
@export_range(0.0, 1.2) var pull := 0.3
## Unruhe, 0 bis 1: So oft reißt er aus und wechselt die Seite
@export_range(0.0, 1.0) var fury := 0.2
## So lange hält er durch (s)
@export var stamina := 8.0
## s Zeit zum Anschlagen
@export var bite_s := 1.3
## Zu groß für die Schnur: Er muss am Ende in den Kescher
@export var needs_net := false


func kind() -> StringName:
	return &"fish"


## Zur Lieblingszeit unterwegs?
func is_up(hour: float) -> bool:
	return is_equal_approx(hours.x, hours.y) or fposmod(hour - hours.x, 24.0) < fposmod(hours.y - hours.x, 24.0)


## Preis dieses Exemplars ohne Marktlage: schwere bringen mehr.
func worth(weight: float) -> float:
	return value * lerpf(0.75, 1.3, share(weight))


## 0 = leichtester, 1 = schwerster
func share(weight: float) -> float:
	return clampf(inverse_lerp(kg.x, kg.y, weight), 0.0, 1.0) if kg.y > kg.x else 0.5
