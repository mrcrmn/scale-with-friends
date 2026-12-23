class_name FindLog
extends RefCounted
## Stand der Schatzsuche in einem Spielstand, ohne Nodes: welche Stellen gelten, wie weit gegraben oder
## geschraubt ist, was schon geholt wurde und wie viele Schaufeln im Ständer stehen. Der Host führt ihn und
## entscheidet, Gäste spiegeln ihn. Jeder Fund zählt genau einmal.

const STABS := 8               ## Stiche bis zur Kiste, egal von wem
const SCREWS := 4              ## Schrauben an der Blende des Racks
const PULLS := 10              ## Züge am Seil, bis das Fass am Ufer liegt
const PARCELS := 5             ## Päckchen im verlassenen Lieferwagen
const DIGITS := 3              ## Zahlen am Tresor, je eine von einem Bewohner
const BRANCHES := 4            ## Äste vor dem Baumstumpf
const SHOVELS := 4             ## so viele passen in den Ständer
## So schnell nimmt der Host Stiche desselben Spielers an (etwas unter DigSwing.TIME, das Netz ruckelt)
const MIN_GAP := 0.4
const SEEDS := 1000000

var seed_value := 0
## [{id, pos (Vector2), yaw, stage, taken}]
var sites: Array[Dictionary] = []
var shovels := SHOVELS
## Welche Zahlen des Tresors schon jemand verraten hat (ein Bit je Bewohner)
var known := 0

var _last := {}                ## Spieler → Zeitpunkt seines letzten gezählten Stichs


static func steps(id: StringName) -> int:
	return [STABS, SCREWS, PULLS, PARCELS, DIGITS, BRANCHES][maxi(FindPlan.kind(id), 0)]


## Womit man hier arbeitet (ToolData.tool_kind); leer = mit bloßen Händen.
static func tool_for(id: StringName) -> StringName:
	match FindPlan.kind(id):
		FindPlan.Kind.DIG:
			return &"shovel"
		FindPlan.Kind.RACK:
			return &"screwdriver"
		FindPlan.Kind.VAN:
			return &"cutter"
	return &""


## Neuer oder geladener Spielstand (Host). saved: aus to_save(); alte Stände ohne Funde bekommen neue.
func begin(plan: FindPlan, fresh_seed: int, saved: Variant = null) -> void:
	var old: Dictionary = saved if saved is Dictionary else {}
	seed_value = int(old.get("seed", posmod(fresh_seed, SEEDS)))
	shovels = clampi(int(old.get("shovels", SHOVELS)), 0, SHOVELS)
	known = clampi(int(old.get("known", 0)), 0, (1 << DIGITS) - 1)
	var done: Dictionary = old.get("sites", {})
	sites.clear()
	for s in plan.pick(seed_value):
		var was: Variant = done.get(String(s.id))
		var state: Array = was if was is Array and (was as Array).size() == 2 else [0, false]
		sites.append({"id": s.id, "pos": s.pos, "yaw": s.yaw, "stage": clampi(int(state[0]), 0, steps(s.id)), "taken": bool(state[1])})


func site(id: StringName) -> Dictionary:
	for s in sites:
		if s.id == id:
			return s
	return {}


## Ein Stich, eine gelöste Schraube, ein Zug am Seil … false = zählt nicht (fertig, unbekannt oder zu schnell).
func work(id: StringName, peer: int, now: float) -> bool:
	var s := site(id)
	if s.is_empty() or s.taken or int(s.stage) >= steps(id) or now - float(_last.get(peer, -INF)) < MIN_GAP:
		return false
	if FindPlan.kind(id) == FindPlan.Kind.SAFE and int(s.stage) >= known_count():
		return false
	_last[peer] = now
	s.stage += 1
	return true


func ready_to_open(id: StringName) -> bool:
	var s := site(id)
	return not s.is_empty() and not s.taken and int(s.stage) >= steps(id)


## Fund herausnehmen. Nur der Erste bekommt ihn.
func take(id: StringName) -> bool:
	if not ready_to_open(id):
		return false
	site(id).taken = true
	return true


# --- Zahlen des Tresors ---------------------------------------------------------------------------

## Die Zahl, die Bewohner i sich gemerkt hat (1–9), aus dem Seed: gleich auf allen Rechnern.
func digit(i: int) -> int:
	return 1 + posmod(hash([seed_value, "safe", i]), 9)


func knows(i: int) -> bool:
	return known & (1 << i) != 0


func known_count() -> int:
	return range(DIGITS).filter(knows).size()


## Bewohner i hat seine Zahl verraten. true = das ist neu.
func learn(i: int) -> bool:
	if i < 0 or i >= DIGITS or knows(i):
		return false
	known |= 1 << i
	return true


## Stellen, an denen noch etwas liegt.
func open_sites() -> Array[Dictionary]:
	return sites.filter(func(s: Dictionary) -> bool: return not s.taken)


func take_shovel() -> bool:
	if shovels <= 0:
		return false
	shovels -= 1
	return true


func return_shovel() -> bool:
	if shovels >= SHOVELS:
		return false
	shovels += 1
	return true


## Jeden Morgen steht wieder eine da, falls alle verschwunden sind. true = es hat sich etwas geändert.
func new_day() -> bool:
	if shovels > 0 or open_sites().is_empty():
		return false
	shovels = 1
	return true


# --- Spielstand und Netz --------------------------------------------------------------------------

## Für den Spielstand: Die Stellen selbst ergeben sich aus dem Seed.
func to_save() -> Dictionary:
	var done := {}
	for s in sites:
		done[String(s.id)] = [s.stage, s.taken]
	return {"seed": seed_value, "shovels": shovels, "sites": done, "known": known}


## Für Gäste: samt Lage, damit sie nicht selbst suchen müssen.
func snapshot() -> Dictionary:
	return {"seed": seed_value, "shovels": shovels, "sites": sites.duplicate(true), "known": known}


func apply_snapshot(d: Variant) -> void:
	if not (d is Dictionary):
		return
	seed_value = int(d.get("seed", 0))
	shovels = int(d.get("shovels", 0))
	known = int(d.get("known", 0))
	sites.assign((d.get("sites", []) as Array).duplicate(true))
