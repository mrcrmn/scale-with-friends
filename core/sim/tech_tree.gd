class_name TechTree
extends RefCounted
## Forschungsstand: welche Knoten erforscht sind, wie weit die anderen sind und woran
## gerade geforscht wird. Ohne Nodes, damit die GameSim und Tests ihn direkt nutzen.
##
## Knoten als Dictionaries: {"id", "name", "desc", "branch", "tier", "cost", "effects"}.
## Eine Stufe braucht die Stufe davor im selben Ast.

const BRANCHES: Array[StringName] = [&"architecture", &"data", &"efficiency", &"safety", &"infrastructure"]
## Bekannte Wirkungen (Summen aller erforschten Knoten):
##   quality    +Qualitätspunkte beim Veröffentlichen
##   budget     Anteil am Trainingsbudget (−0,1 = 10 % billiger)
##   tokens     Anteil mehr Tokens pro CE bei der Inferenz
##   conversion Anteil mehr Abschlüsse (Vertrauen)
##   ce         Anteil mehr Rechenleistung
##   heat       Anteil Abwärme (−0,2 = 20 % weniger)
##   rp         Anteil schnellere Forschung
##   safety     Sicherheitsstufe (für spätere Events)
const EFFECTS: Array[StringName] = [&"quality", &"budget", &"tokens", &"conversion", &"ce", &"heat", &"rp", &"safety"]

## id → Knoten-Dictionary
var nodes := {}
## Reihenfolge wie in den Daten (für Anzeigen)
var order: Array[StringName] = []
## Erforschte Knoten: id → true
var done := {}
## Bisher investierte Punkte je Knoten
var progress := {}
## Aktuelles Forschungsziel (leer = Punkte sammeln sich an)
var active: StringName = &""


func _init(node_list: Array = []) -> void:
	for n: Dictionary in node_list:
		var id := StringName(n.get("id", &""))
		if id == &"" or nodes.has(id):
			continue
		var effects := {}
		var raw: Dictionary = n.get("effects", {})
		for k in raw:
			effects[StringName(k)] = float(raw[k])
		nodes[id] = {
			"id": id, "name": String(n.get("name", id)), "desc": String(n.get("desc", "")),
			"branch": StringName(n.get("branch", &"architecture")), "tier": clampi(int(n.get("tier", 1)), 1, 3),
			"cost": maxf(float(n.get("cost", 60.0)), 1.0), "effects": effects,
		}
		order.append(id)


## Knoten, der vor id erforscht sein muss (leer bei Stufe 1 oder fehlendem Vorgänger).
func prerequisite(id: StringName) -> StringName:
	var n: Dictionary = nodes.get(id, {})
	if n.is_empty() or int(n.tier) <= 1:
		return &""
	for other: StringName in order:
		var o: Dictionary = nodes[other]
		if o.branch == n.branch and int(o.tier) == int(n.tier) - 1:
			return other
	return &""


func is_done(id: StringName) -> bool:
	return done.has(id)


func has_all(ids: Array) -> bool:
	for id in ids:
		if not done.has(StringName(id)):
			return false
	return true


func can_research(id: StringName) -> bool:
	if not nodes.has(id) or done.has(id):
		return false
	var pre := prerequisite(id)
	return pre == &"" or done.has(pre)


## &"done", &"active", &"available" oder &"locked".
func state(id: StringName) -> StringName:
	if done.has(id):
		return &"done"
	if id == active:
		return &"active"
	return &"available" if can_research(id) else &"locked"


## Wählt das Forschungsziel; leer hebt es auf. Bisheriger Fortschritt bleibt erhalten.
func set_active(id: StringName) -> bool:
	if id == &"":
		active = &""
		return true
	if not can_research(id):
		return false
	active = id
	return true


func active_branch() -> StringName:
	return StringName(nodes[active].branch) if nodes.has(active) else &""


func cost(id: StringName) -> float:
	return float(nodes.get(id, {}).get("cost", 0.0))


func fraction(id: StringName) -> float:
	if done.has(id):
		return 1.0
	var c := cost(id)
	return clampf(float(progress.get(id, 0.0)) / c, 0.0, 1.0) if c > 0.0 else 0.0


## Steckt rp Punkte in das aktive Ziel. Gibt {"left": übrige Punkte, "done": fertiger Knoten oder &""} zurück.
func invest(rp: float) -> Dictionary:
	if active == &"" or rp <= 0.0:
		return {"left": maxf(rp, 0.0), "done": &""}
	var id := active
	var need := cost(id) - float(progress.get(id, 0.0))
	if rp < need:
		progress[id] = float(progress.get(id, 0.0)) + rp
		return {"left": 0.0, "done": &""}
	progress.erase(id)
	done[id] = true
	active = &""
	return {"left": rp - need, "done": id}


## Summe einer Wirkung über alle erforschten Knoten.
func modifier(key: StringName) -> float:
	var sum := 0.0
	for id: StringName in done:
		var n: Dictionary = nodes.get(id, {})
		sum += float((n.get("effects", {}) as Dictionary).get(key, 0.0))
	return sum


func to_dict() -> Dictionary:
	return {"done": done.keys(), "progress": progress.duplicate(), "active": active}


func load_dict(d: Dictionary) -> void:
	done.clear()
	progress.clear()
	for id in d.get("done", []):
		if nodes.has(StringName(id)):
			done[StringName(id)] = true
	var p: Dictionary = d.get("progress", {})
	for id in p:
		if nodes.has(StringName(id)):
			progress[StringName(id)] = float(p[id])
	active = StringName(d.get("active", &""))
	if not can_research(active):
		active = &""
