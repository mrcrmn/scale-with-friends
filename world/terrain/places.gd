class_name Places
extends RefCounted
## Benannte Orte von Valley County für Karte, Wegweiser und Ziele.
## Eintrag: {id, name, pos (Vector2), kind (PIN = Punkt mit Icon, AREA = Gebietsname),
## icon, sign (steht auf Wegweisern)}. Namen sind englisch wie die übrige Oberfläche.

const PIN := &"pin"
const AREA := &"area"

## Vor dem Garagentor (die Garage steht am Ursprung, das Tor zeigt nach +Z zur Main Street)
const GARAGE := Vector2(1.0, 8.0)

var list: Array[Dictionary] = []
## Zustand eines Ortes für Karte und Navi: id → {name, note, tone}. Setzt, wer den Ort betreibt.
var look := {}
## Orte, die es nur gerade gibt (ein wartendes Robotaxi): id → Eintrag wie in list. Karte und Navi finden sie.
var moving := {}


func _init(layout: ValleyLayout, town: TownPlan) -> void:
	_add(&"garage", "Garage", GARAGE, PIN, "server", true)
	_add(&"shop", "Blitzbyte", Vector2(TownPlan.SHOP.x, TownPlan.SHOP.z), PIN, "app-shop", false)
	for s: Array in [[&"racklord", "server"], [&"bliss", "drill"], [&"frostbyte", "air-conditioner"]]:
		var lot := town.store_lot(s[0])
		if not lot.is_empty():      # vor der Schiebetür
			_add(s[0], StoreShelf.NAMES[s[0]], lot.pos + TownPlan.front(lot) * (float(lot.size.y) * 0.5 + 3.0), PIN, s[1], false)
	_add(&"hall", "Unit 7", Vector2(TownPlan.HALL.x, TownPlan.HALL.z), PIN, "app-realestate", false)
	_add(&"casino", "The Lucky Token", Vector2(TownPlan.CASINO.x, TownPlan.CASINO.z), PIN, "money", false)
	_add(&"datacenter", "Data Center", Vector2(DatacenterPlan.ORIGIN.x, DatacenterPlan.ORIGIN.z), PIN, "server", false)
	_add(&"bar", "The Stand-up", Vector2(TownPlan.BAR.x, TownPlan.BAR.z), PIN, "beer", false)
	_add(&"archery", "Moving Targets", Vector2(TownPlan.ARCHERY.x, TownPlan.ARCHERY.z), PIN, "archery", true)
	_add(&"curling", "Rolling Release", Vector2(TownPlan.CURLING.x, TownPlan.CURLING.z - 6.0), PIN, "curling", true)
	_add(&"stack", "Full Stack", Vector2(TownPlan.STACK.x, TownPlan.STACK.z), PIN, "pancakes", false)
	for lot in town.of_kind(&"cafe"):
		_add(&"cafe", "Bean There", lot.pos, PIN, "waypoint", false)
	for lot in town.of_kind(&"diner"):
		_add(&"diner", "Mesa Diner", lot.pos, PIN, "waypoint", true)
	_add(&"turbines", "Megawatt Mike", TurbinePlan.YARD.get_center(), PIN, "fan", false)
	_add(&"old_town", "Old Town", town.of_kind(&"fountain")[0].pos, PIN, "waypoint", true)
	_add(&"lighthouse", "Lighthouse", town.of_kind(&"lighthouse")[0].pos, PIN, "waypoint", false)
	_add(&"power_station", "Valley Atomic", Vector2(TownPlan.POWER_STATION.x + 30.0, TownPlan.POWER_STATION.z + 22.0), PIN, "power", false)
	_add(&"dam", "Memory Leak Dam", ((ValleyLayout.DAM.from as Vector2) + ValleyLayout.DAM.to) * 0.5, PIN, "waypoint", true)
	for dock in HarborPlan.docks(layout.height):
		_add(dock.id, dock.name, dock.pin, PIN, "boat", false)
	if RenewablesPlan.fits(town):
		var power := RenewablesPlan.new(town)
		_add(&"solar", "Sunk Cost Solar", Vector2(power.gate().x, power.gate().z), PIN, "weather-sun", false)
		_add(&"wind", "Hot Air Ridge", power.sign_at, PIN, "weather-wind", false)
	var areas := {
		&"wohngebiet": "Residential", &"gewerbegebiet": "Business Park", &"industrie": "Industrial Park",
		&"hafen": "Harbor", &"wueste": "Desert",
	}
	for zone: StringName in areas:
		var f := layout.flat(zone)
		if not f.is_empty():
			_add(zone, areas[zone], f.center, AREA, "", zone in [&"gewerbegebiet", &"industrie", &"hafen"])
	_add(&"lake", "Lake", ValleyLayout.LAKE.center, AREA, "", false)


func _add(id: StringName, label: String, pos: Vector2, kind: StringName, icon: String, sign: bool) -> void:
	list.append({"id": id, "name": label, "pos": pos, "kind": kind, "icon": icon, "sign": sign})


func get_place(id: StringName) -> Dictionary:
	for p in list:
		if p.id == id:
			return p
	return moving.get(id, {})


## Orte, die auf Wegweisern stehen.
func signed() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for p in list:
		if p.sign:
			out.append(p)
	return out
