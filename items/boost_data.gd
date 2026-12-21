class_name BoostData
extends ItemData
## Power-up zum Inhalieren (Lachgas): macht den Blob für kurze Zeit schneller und stärker.
## Eine Flasche reicht für mehrere Züge; der Rest steht am Exemplar (ItemInstance.extra.puffs).

@export var puffs := 3
@export var duration_s := 30.0
## Tempo zu Fuß, 2 = doppelt so schnell
@export var speed_factor := 2.0
## Kraft beim Tragen, Schieben, Werfen und Einschieben, 3 = wie drei Blobs
@export var strength_factor := 3.0


func puffs_left(item: ItemInstance) -> int:
	return clampi(int(item.extra.get("puffs", puffs)), 0, puffs)


## Füllstand 0..1 (Zeiger am Manometer, Anzeige in der Hotbar).
func fill(item: ItemInstance) -> float:
	return float(puffs_left(item)) / maxi(puffs, 1)


## Ein Zug weniger. Gibt zurück, wie viele noch in der Flasche sind.
func use_puff(item: ItemInstance) -> int:
	var left := maxi(puffs_left(item) - 1, 0)
	item.extra["puffs"] = left
	return left
