class_name CaptchaRound
extends RefCounted
## CAPTCHA für ein Robotaxi (ohne Nodes): Alle am Taxi klicken auf denselben neun Kacheln herum, eine Antwort
## gilt für alle. Der Host mischt und prüft; was er verschickt (view()), verrät die Lösung nicht.

const DIR := "res://data/captchas/%s.tres"
## Feste Liste, damit es auch im Export ohne Verzeichnis-Scan geht
const IDS: Array[StringName] = [&"startup", &"cone", &"cloud", &"robot", &"once", &"schedule", &"bug", &"email"]
const GRID := 9
const NEED := 2                  ## so viele muss man lösen
const RIGHT := Vector2i(2, 4)    ## so viele richtige Kacheln liegen aus (falls die Aufgabe welche hat)

var task := ""
var tiles: Array = []            ## je Kachel [Icon, Text]
var picked := {}                 ## Kachel → Nummer des Spielers, der sie zuletzt angeklickt hat
var solved := 0
var note := ""                   ## Kommentar zur letzten Antwort
var good := true                 ## … und ob sie stimmte
var _right := {}                 ## nur Host: Kachel → wahr
var _data: CaptchaData
var _used: Array[StringName] = []
var _rng: RandomNumberGenerator


## profit: Macht die Firma gerade Gewinn?
func deal(rng: RandomNumberGenerator, profit: bool, want := &"") -> void:
	_rng = rng
	var open := IDS.filter(func(i: StringName) -> bool: return not i in _used)
	var next: StringName = want if want != &"" else open[rng.randi() % open.size()]
	_used.append(next)
	if _used.size() >= IDS.size():
		_used = [next]
	_data = load(DIR % next)
	task = _data.task
	picked.clear()
	_right.clear()
	var hits := Array(_data.right)
	var misses := Array(_data.wrong)
	if _data.if_profit != "":
		(hits if profit else misses).append(_data.if_profit)
	_shuffle(hits)
	_shuffle(misses)
	if _data.if_profit != "":        # die eigene Garage soll man oft genug zu sehen bekommen
		var pool := hits if profit else misses
		pool.erase(_data.if_profit)
		pool.push_front(_data.if_profit)
	var n := mini(rng.randi_range(RIGHT.x, RIGHT.y), hits.size())
	n = maxi(n, GRID - misses.size())
	var list := []
	for i in GRID:
		list.append([hits[i] if i < n else misses[i - n], i < n])
	_shuffle(list)
	tiles.clear()
	for i in GRID:
		tiles.append(Array((list[i][0] as String).split("|")))
		if list[i][1]:
			_right[i] = true


func is_running() -> bool:
	return not tiles.is_empty()


func is_done() -> bool:
	return solved >= NEED


func toggle(i: int, who: int) -> void:
	if i < 0 or i >= tiles.size():
		return
	if picked.has(i):
		picked.erase(i)
	else:
		picked[i] = who
	note = ""


## Antwort abgeben. Danach liegt die nächste Aufgabe aus, außer es ist geschafft.
func submit(profit: bool) -> bool:
	good = picked.size() == _right.size() and _right.keys().all(func(i: int) -> bool: return picked.has(i))
	var said := _data.yes if good else _data.no
	if good:
		solved += 1
	if not is_done():
		deal(_rng, profit)
	note = said
	return good


func is_right(i: int) -> bool:
	return _right.has(i)


## Was alle sehen dürfen
func view() -> Dictionary:
	return {"task": task, "tiles": tiles.duplicate(true), "picked": picked.duplicate(), "solved": solved, "note": note, "good": good}


func show(v: Dictionary) -> void:
	task = String(v.get("task", ""))
	tiles = v.get("tiles", [])
	picked = v.get("picked", {})
	solved = int(v.get("solved", 0))
	note = String(v.get("note", ""))
	good = bool(v.get("good", true))


func _shuffle(list: Array) -> void:
	for i in range(list.size() - 1, 0, -1):
		var k := _rng.randi() % (i + 1)
		var e: Variant = list[i]
		list[i] = list[k]
		list[k] = e
