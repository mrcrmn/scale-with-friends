class_name DrinkData
extends ItemData
## Getränk aus der Bar: ein Glas mit ein paar Schlucken. Was noch drin ist, steht am Exemplar
## (ItemInstance.extra.sips). Die Wirkung rechnet Tipsy, bezahlt wird über BarTab.

@export var sips := 4
## Pegel durch das ganze Glas (ein Bier = 0,25)
@export var alcohol := 0.0
## So viel nüchterner macht das ganze Glas (Kaffee)
@export var sobers := 0.0
## So viele Sekunden sinkt der Pegel danach doppelt so schnell (Wasser)
@export var water_s := 0.0


func sips_left(item: ItemInstance) -> int:
	return clampi(int(item.extra.get("sips", sips)), 0, sips)


## Füllstand 0..1 (Flüssigkeit im Glas, Anzeige in der Hotbar).
func fill(item: ItemInstance) -> float:
	return float(sips_left(item)) / maxi(sips, 1)


## Ein Schluck weniger, seine Wirkung geht an den Rausch. Gibt zurück, wie viele noch im Glas sind.
func take_sip(item: ItemInstance, tipsy: Tipsy) -> int:
	var left := sips_left(item)
	if left <= 0:
		return 0
	left -= 1
	item.extra["sips"] = left
	var part := 1.0 / maxi(sips, 1)
	tipsy.drink(alcohol * part)
	tipsy.sober_up(sobers * part)
	if water_s > 0.0 and left == 0:
		tipsy.water(water_s)
	return left
