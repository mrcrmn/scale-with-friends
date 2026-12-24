class_name GigBoard
extends RefCounted
## Minijobs der Gruppe (ohne Nodes, liegt in GameSim und kommt damit in Spielstand und Spiegel der Gäste):
## was es gibt, was heute noch geht, wer wie viel beigetragen hat und die Tour, die gerade läuft.
## Der Lohn landet in der Firmenkasse, zählt aber nicht als Umsatz (Ledger.MERGED).

const CATEGORY := &"job"
const PIZZA := &"pizza"
const FISHING := &"fishing"      ## ohne Touren: Preise und Fangbuch führt FishBook
const TAXI := &"robotaxi"        ## Einsätze führt TaxiDesk, hier stehen nur Zahl und Lohn
## Feste Liste, damit es auch im Export ohne Verzeichnis-Scan geht (Reihenfolge = Anzeige im Telefon)
const FILES := ["res://data/gigs/pizza.tres", "res://data/gigs/robotaxi.tres", "res://data/gigs/fishing.tres"]
const NIGHT := 4.0               ## bis dahin zählt die Nacht zum Tag davor

var jobs: Array[GigData] = []
var run: PizzaRun                ## laufende Tour der Gruppe, null = keine
var _today := {}                 ## Job → {"day", "tours", "earned"}
var _by := {}                    ## Name des Spielers → Euro, seit Spielbeginn
var tipped := false              ## der Hinweis nach dem ersten Training kam schon


func _init() -> void:
	for path: String in FILES:
		jobs.append(load(path) as GigData)


func find(id: StringName) -> GigData:
	for j in jobs:
		if j.id == id:
			return j
	return null


static func day_of(day: int, hours: float) -> int:
	return day if hours >= NIGHT else day - 1


func today(id: StringName, day: int, hours: float) -> Dictionary:
	var e: Dictionary = _today.get(id, {})
	return e if int(e.get("day", -1)) == day_of(day, hours) else {"day": day_of(day, hours), "tours": 0, "earned": 0.0}


func tours_left(id: StringName, day: int, hours: float) -> int:
	return maxi(find(id).tours_per_day - int(today(id, day, hours).tours), 0)


## Warum gerade keine Tour zu haben ist („“ = es geht)
func refusal(id: StringName, day: int, hours: float) -> String:
	var j := find(id)
	if run != null:
		return "One tour at a time, please"
	if not j.is_open(hours):
		return "The kitchen is closed"
	if tours_left(id, day, hours) == 0:
		return "No more orders today. Back tomorrow"
	return ""


## Tour annehmen. homes: Adressen aus PizzaRun.pick()
func begin(id: StringName, homes: Array, day: int, hours: float, now: float, by: String) -> bool:
	if refusal(id, day, hours) != "" or homes.is_empty():
		return false
	var j := find(id)
	var e := today(id, day, hours)
	run = PizzaRun.new(id, now, by)
	var shift := int(e.tours) * j.pieces + day
	for i in homes.size():
		run.add(homes[i], j.goods[(shift + i) % j.goods.size()] if not j.goods.is_empty() else "")
	e.tours = int(e.tours) + 1
	_today[id] = e
	return true


## Ein Einsatz mehr für heute (Robotaxi: erst, wenn geholfen wurde)
func count(id: StringName, day: int, hours: float) -> void:
	var e := today(id, day, hours)
	e.tours = int(e.tours) + 1
	_today[id] = e


## Gutschrift für diesen Spieler; gebucht wird im Ledger.
func earn(id: StringName, amount: float, by: String, day: int, hours: float) -> void:
	var e := today(id, day, hours)
	e.earned = float(e.earned) + amount
	_today[id] = e
	_by[by] = float(_by.get(by, 0.0)) + amount


func stop() -> void:
	run = null


## Zu lange unterwegs: Die Kunden haben sich etwas anderes gemacht.
func expired(now: float) -> bool:
	return run != null and now - run.started > find(run.gig).gives_up_h


## [[Name, Euro]], das meiste zuerst
func earners() -> Array:
	var out := []
	for who: String in _by:
		out.append([who, _by[who]])
	out.sort_custom(func(a: Array, b: Array) -> bool: return a[1] > b[1])
	return out


func total() -> float:
	var sum := 0.0
	for who: String in _by:
		sum += float(_by[who])
	return sum


func to_dict() -> Dictionary:
	return {"today": _today.duplicate(true), "by": _by.duplicate(), "run": run.to_dict() if run else {}, "tipped": tipped}


func load_dict(d: Dictionary) -> void:
	_today.clear()
	var list: Dictionary = d.get("today", {})
	for id: Variant in list:
		_today[StringName(id)] = (list[id] as Dictionary).duplicate()
	_by = (d.get("by", {}) as Dictionary).duplicate()
	var r: Dictionary = d.get("run", {})
	run = PizzaRun.from_dict(r) if not r.is_empty() and find(StringName(r.get("gig", &""))) != null else null
	tipped = bool(d.get("tipped", false))
