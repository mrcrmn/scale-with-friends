class_name Inventory
extends RefCounted
## Inventar eines Spielers: Hotbar (6 Plätze), Rucksack (nach Gewicht) und Hände.
## Reine Logik ohne Nodes, damit sie ohne Szene testbar ist.

signal changed

const HOTBAR_SIZE := 6

var hotbar: Array = []
var selected := 0
var backpack: Array[ItemInstance] = []
var backpack_max_kg := 6.0
## Großes Objekt in beiden Händen (Server, Kiste). Blockiert Werkzeuge.
var hands: ItemInstance


func _init() -> void:
	hotbar.resize(HOTBAR_SIZE)


## Legt einen kleinen Gegenstand ab: zuerst Hotbar, Kleinteile sonst in den Rucksack.
func add(item: ItemInstance) -> bool:
	if item == null or item.data == null or not item.data.is_small():
		return false
	if find_uid(item.uid) != null:
		return false
	var free := hotbar.find(null)
	if free >= 0:
		hotbar[free] = item
		changed.emit()
		return true
	if item.data.category == ItemData.Category.PART and backpack_weight() + item.data.weight_kg <= backpack_max_kg:
		backpack.append(item)
		changed.emit()
		return true
	return false


func can_add(item_data: ItemData) -> bool:
	if item_data == null or not item_data.is_small():
		return false
	if hotbar.has(null):
		return true
	return item_data.category == ItemData.Category.PART and backpack_weight() + item_data.weight_kg <= backpack_max_kg


func remove_uid(uid: int) -> ItemInstance:
	for i in HOTBAR_SIZE:
		var it: ItemInstance = hotbar[i]
		if it and it.uid == uid:
			hotbar[i] = null
			changed.emit()
			return it
	for i in backpack.size():
		if backpack[i].uid == uid:
			var it := backpack[i]
			backpack.remove_at(i)
			changed.emit()
			return it
	return null


func find_uid(uid: int) -> ItemInstance:
	for it: ItemInstance in hotbar:
		if it and it.uid == uid:
			return it
	for it in backpack:
		if it.uid == uid:
			return it
	return null


func selected_item() -> ItemInstance:
	return hotbar[selected]


func select(index: int) -> void:
	var i := clampi(index, 0, HOTBAR_SIZE - 1)
	if i != selected:
		selected = i
		changed.emit()


## Mausrad: mit Umlauf zum nächsten Platz
func select_next(direction: int) -> void:
	select(posmod(selected + direction, HOTBAR_SIZE))


func swap(a: int, b: int) -> void:
	var tmp = hotbar[a]
	hotbar[a] = hotbar[b]
	hotbar[b] = tmp
	changed.emit()


## Bestes Werkzeug einer Art. Aktive Werkzeuge müssen ausgewählt sein, wenn require_selected.
func best_tool(kind: StringName, require_selected := false) -> ToolData:
	if require_selected:
		var sel := selected_item()
		if sel and sel.data is ToolData and (sel.data as ToolData).tool_kind == kind:
			return sel.data
		return null
	var best: ToolData = null
	for it in all_items():
		if it.data is ToolData and (it.data as ToolData).tool_kind == kind:
			if best == null or (it.data as ToolData).tier > best.tier:
				best = it.data
	return best


func has_tool(kind: StringName) -> bool:
	return best_tool(kind) != null


func find_hardware(kind: StringName) -> ItemInstance:
	for it in all_items():
		if it.data is HardwareData and (it.data as HardwareData).hardware_kind == kind:
			return it
	return null


func all_items() -> Array[ItemInstance]:
	var out: Array[ItemInstance] = []
	for it: ItemInstance in hotbar:
		if it:
			out.append(it)
	out.append_array(backpack)
	return out


func count() -> int:
	return all_items().size()


func backpack_weight() -> float:
	var w := 0.0
	for it in backpack:
		w += it.data.weight_kg
	return w


func hold(item: ItemInstance) -> bool:
	if hands != null or item == null:
		return false
	hands = item
	changed.emit()
	return true


func release() -> ItemInstance:
	var it := hands
	hands = null
	if it:
		changed.emit()
	return it


func hands_full() -> bool:
	return hands != null


## Für Spielstand und Netz: Hotbar (mit Lücken) und Rucksack als Item-Dicts.
## Die Hände bleiben außen vor; Getragenes liegt im Spielstand als Gegenstand in der Welt.
func to_dict() -> Dictionary:
	var bar: Array = []
	for it: ItemInstance in hotbar:
		bar.append(it.to_dict() if it else {})
	var bag: Array = []
	for it in backpack:
		bag.append(it.to_dict())
	return {"hotbar": bar, "backpack": bag, "selected": selected}


## Ersetzt Hotbar und Rucksack. Unbekannte Gegenstände fallen weg.
func load_dict(d: Dictionary) -> void:
	hotbar.clear()
	hotbar.resize(HOTBAR_SIZE)
	backpack.clear()
	var bar: Array = d.get("hotbar", [])
	for i in mini(bar.size(), HOTBAR_SIZE):
		if bar[i] is Dictionary and not (bar[i] as Dictionary).is_empty():
			hotbar[i] = ItemInstance.from_dict(bar[i])
	for e: Variant in d.get("backpack", []):
		var it := ItemInstance.from_dict(e) if e is Dictionary else null
		if it:
			backpack.append(it)
	selected = clampi(int(d.get("selected", 0)), 0, HOTBAR_SIZE - 1)
	changed.emit()
