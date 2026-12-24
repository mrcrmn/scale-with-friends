class_name FishBook
extends RefCounted
## Fischmarkt und Fangbuch der Gruppe (ohne Nodes, liegt in GameSim und kommt damit in Spielstand und Spiegel
## der Gäste): was heute schon verkauft ist, wer was gefangen hat und wie lange jemand schon Pech hat.
##
## Jeder verkaufte Fisch drückt den Preis bis zum nächsten Arbeitstag. Epic und Legendary bestellt ein
## Restaurant vor, ihr Preis fällt langsamer. Sind die Kisten voll, zahlt die Genossenschaft nur noch einen Rest.

const DIR := "res://data/fish"
const DROP := 0.92               ## je verkauftem Fisch
const FLOOR := 0.4
const DROP_EPIC := 0.85          ## je verkauftem Epic oder Legendary
const FULL := 30                 ## so viele nimmt die Genossenschaft am Tag zum Marktpreis
const REST := 0.08

var _day := -1
var _sold := 0                   ## heute verkaufte
var _fancy := 0                  ## davon Epic und Legendary
var _legend_day := -1            ## an diesem Tag biss schon ein Legendary
var _log := {}                   ## Fisch → {"n", "kg" (schwerster), "who" (von wem)}
var _dry := {}                   ## Name → Fänge seit dem letzten Rare oder besser

static var _fish: Array[FishData] = []


## Alle Fische, nach Seltenheit und Wert
static func fish() -> Array[FishData]:
	if _fish.is_empty():
		for data: ItemData in ItemDB.all():
			if data is FishData:
				_fish.append(data)
		_fish.sort_custom(func(a: FishData, b: FishData) -> bool: return a.rarity * 1000 + a.value < b.rarity * 1000 + b.value)
	return _fish


static func find(id: StringName) -> FishData:
	return ItemDB.get_item(id) as FishData


# --- Markt ------------------------------------------------------------------------------------

func _turn(day: int, hours: float) -> void:
	var d := GigBoard.day_of(day, hours)
	if d != _day:
		_day = d
		_sold = 0
		_fancy = 0


func sold_today(day: int, hours: float) -> int:
	return _sold if GigBoard.day_of(day, hours) == _day else 0


## Marktlage für den nächsten Fisch: 1 = voller Preis
func market(day: int, hours: float, fancy := false) -> float:
	var n := sold_today(day, hours)
	return _share(n, _fancy if n > 0 else 0, fancy)


static func _share(n: int, fancy_n: int, fancy: bool) -> float:
	if fancy:
		return maxf(pow(DROP_EPIC, fancy_n), FLOOR)
	return REST if n >= FULL else maxf(pow(DROP, n), FLOOR)


static func is_fancy(f: FishData) -> bool:
	return f.rarity >= FishRarity.Tier.EPIC


## Was dieser Fang jetzt bringt: [{id, kg}] → {"sum", "rows": [[id, kg, Euro]]}. Das Wertvollste zuerst,
## damit ein Stiefel nicht den Preis des Schwertfischs drückt.
func quote(catch_list: Array, day: int, hours: float) -> Dictionary:
	var n := sold_today(day, hours)
	var fancy_n := _fancy if n > 0 else 0
	var list := catch_list.filter(func(e: Dictionary) -> bool: return find(e.id) != null)
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return find(a.id).worth(a.kg) > find(b.id).worth(b.kg))
	var out := {"sum": 0.0, "rows": []}
	for e: Dictionary in list:
		var f := find(e.id)
		var fancy := is_fancy(f)
		var pay := maxf(roundf(f.worth(e.kg) * _share(n, fancy_n, fancy)), 1.0)
		n += 1
		fancy_n += int(fancy)
		out.sum += pay
		out.rows.append([f.id, e.kg, pay])
	return out


## Verkaufen: wie quote(), zählt aber.
func sell(catch_list: Array, day: int, hours: float) -> Dictionary:
	_turn(day, hours)
	var out := quote(catch_list, day, hours)
	for row: Array in out.rows:
		_sold += 1
		_fancy += int(is_fancy(find(row[0])))
	return out


# --- Fangbuch ---------------------------------------------------------------------------------

## Beißt heute noch ein Legendary?
func legends_left(day: int, hours: float) -> bool:
	return _legend_day != GigBoard.day_of(day, hours)


## Ein Legendary hängt am Haken: heute kommt kein zweiter, auch wenn dieser entwischt.
func hooked(f: FishData, day: int, hours: float) -> void:
	if f.rarity == FishRarity.Tier.LEGENDARY:
		_legend_day = GigBoard.day_of(day, hours)


## Gefangen. Zurück kommt, was daran neu ist: &"first" (noch nie), &"record" (schwerster) oder &"".
func caught(f: FishData, kg: float, who: String) -> StringName:
	_dry[who] = 0 if f.rarity >= FishRarity.Tier.RARE else dry(who) + 1
	var e: Dictionary = _log.get(f.id, {"n": 0, "kg": 0.0, "who": ""})
	var news := &"first" if int(e.n) == 0 else &"record" if kg > float(e.kg) else &""
	if kg > float(e.kg):
		e.kg = kg
		e.who = who
	e.n = int(e.n) + 1
	_log[f.id] = e
	return news


func dry(who: String) -> int:
	return int(_dry.get(who, 0))


## {"n", "kg", "who"} oder {} (noch nie gefangen)
func entry(id: StringName) -> Dictionary:
	return _log.get(id, {})


func species() -> int:
	return _log.size()


func total() -> int:
	var n := 0
	for id: StringName in _log:
		n += int(_log[id].n)
	return n


func to_dict() -> Dictionary:
	return {"day": _day, "sold": _sold, "fancy": _fancy, "legend": _legend_day, "log": _log.duplicate(true), "dry": _dry.duplicate()}


func load_dict(d: Dictionary) -> void:
	_day = int(d.get("day", -1))
	_sold = int(d.get("sold", 0))
	_fancy = int(d.get("fancy", 0))
	_legend_day = int(d.get("legend", -1))
	_dry = (d.get("dry", {}) as Dictionary).duplicate()
	_log.clear()
	var list: Dictionary = d.get("log", {})
	for id: Variant in list:
		_log[StringName(id)] = (list[id] as Dictionary).duplicate()
