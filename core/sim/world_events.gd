class_name WorldEvents
extends RefCounted
## Zufalls- und Story-Ereignisse (Hitzewelle, Netzausfall, GPU-Knappheit …).
##
## Lost in unregelmäßigen Abständen ein passendes Ereignis aus und führt Buch über die
## laufenden. Die Wirkungen selbst setzt GameSim um: sie fragt factor(), offset() und has()
## ab und reagiert auf die Meldungen event_started und event_ended.

## Ruhige Anfangszeit: vorher passiert nichts (erste Schritte, Seed-Runde)
const GRACE_H := 72.0
## Nach der Seed-Runde (Flag seed) bleibt es noch so lange ruhig; davor gibt es keine Zufallsereignisse
const AFTER_SEED_H := 18.0
## Abstand zwischen zwei Auslosungen in Spielstunden
const GAP_MIN_H := 24.0
const GAP_MAX_H := 48.0
## Wirkungen, die multipliziert werden (alle anderen Zahlen werden addiert)
const FACTORS: Array[StringName] = [&"power_price", &"delivery", &"gpu_price", &"gpu_stock", &"demand"]

## id → Dictionary aus SimConfig.event_dict
var defs := {}
## Laufende Ereignisse: {id, start_h, end_h}
var active: Array[Dictionary] = []
## Nächste Auslosung
var next_h := GRACE_H
## id → Startzeit des letzten Mals
var last := {}
## Sandbox und Tests: false = keine Zufallsereignisse (force geht weiter)
var enabled := true
var rng := RandomNumberGenerator.new()
var _now := 0.0


func _init(configs: Array = [], seed := 1) -> void:
	rng.seed = hash(seed * 4099 + 23)
	for c: Dictionary in configs:
		var d := c.duplicate(true)
		d.id = StringName(d.get("id", &""))
		if d.id != &"":
			defs[d.id] = d


## Rückt bis now vor; flags sagt, was gerade gilt (released, seed, team, outage, recruit).
## Gibt event_ended- und event_started-Meldungen zurück.
func step(now: float, flags: Dictionary) -> Array[Dictionary]:
	_now = now
	var out: Array[Dictionary] = []
	for i in range(active.size() - 1, -1, -1):
		if now >= float(active[i].end_h):
			out.append(stop(active[i].id))
	if not bool(flags.get(&"seed", false)):
		next_h = maxf(next_h, now + AFTER_SEED_H)
	elif now >= next_h:
		next_h = now + rng.randf_range(GAP_MIN_H, GAP_MAX_H)
		if enabled:
			var id := pick(now, flags)
			if id != &"":
				out.append(start(id, now))
	return out


## Zieht ein Ereignis, gewichtet nach weight, aus allen, die gerade möglich sind.
func pick(now: float, flags: Dictionary) -> StringName:
	var pool: Array[StringName] = []
	var total := 0.0
	for id: StringName in defs:
		if eligible(id, now, flags):
			pool.append(id)
			total += maxf(float(defs[id].get("weight", 1.0)), 0.0)
	if total <= 0.0:
		return &""
	var r := rng.randf() * total
	for id in pool:
		r -= maxf(float(defs[id].get("weight", 1.0)), 0.0)
		if r <= 0.0:
			return id
	return pool[-1]


func eligible(id: StringName, now: float, flags: Dictionary) -> bool:
	var d: Dictionary = defs.get(id, {})
	if d.is_empty() or is_active(id):
		return false
	if last.has(id):
		if bool(d.get("once", false)):
			return false
		if now - float(last[id]) < float(d.get("cooldown_h", 72.0)):
			return false
	for f in d.get("requires", []):
		if not bool(flags.get(StringName(f), false)):
			return false
	return true


## Startet ein Ereignis sofort (Auslosung, Tests, Startargument --event).
func start(id: StringName, now: float) -> Dictionary:
	var d: Dictionary = defs.get(id, {})
	if d.is_empty():
		return {}
	_now = now
	last[id] = now
	var dur := rng.randf_range(float(d.get("duration_min_h", 0.0)), float(d.get("duration_max_h", 0.0)))
	if dur > 0.0:
		var i := _find(id)
		if i >= 0:
			active[i].end_h = maxf(float(active[i].end_h), now + dur)
		else:
			active.append({"id": id, "start_h": now, "end_h": now + dur})
	var e := _message(&"event_started", d, now)
	e.duration_h = dur
	return e


## Beendet ein laufendes Ereignis vorzeitig.
func stop(id: StringName) -> Dictionary:
	var i := _find(id)
	if i < 0:
		return {}
	active.remove_at(i)
	return _message(&"event_ended", defs.get(id, {}), _now)


func is_active(id: StringName) -> bool:
	return _find(id) >= 0


func _find(id: StringName) -> int:
	return active.find_custom(func(a: Dictionary) -> bool: return a.id == id)


## Werte einer Wirkung aus allen laufenden Ereignissen
func _values(key: StringName) -> PackedFloat64Array:
	var out := PackedFloat64Array()
	for a: Dictionary in active:
		var fx: Dictionary = defs.get(a.id, {}).get("effects", {})
		if fx.has(key):
			out.append(float(fx[key]))
	return out


## Produkt der laufenden Wirkungen (1 = keine).
func factor(key: StringName) -> float:
	var f := 1.0
	for v in _values(key):
		f *= v
	return f


## Summe der laufenden Wirkungen (0 = keine).
func offset(key: StringName) -> float:
	var s := 0.0
	for v in _values(key):
		s += v
	return s


## Beginn und Ende des ersten laufenden Ereignisses mit dieser Wirkung (Vector2.ZERO = keines).
func window(key: StringName) -> Vector2:
	for e in active:
		if (defs.get(e.id, {}).get("effects", {}) as Dictionary).has(key):
			return Vector2(e.start_h, e.end_h)
	return Vector2.ZERO


func has(key: StringName) -> bool:
	return offset(key) > 0.0 if key not in FACTORS else not is_equal_approx(factor(key), 1.0)


## Laufende Ereignisse für die Apps: {id, name, desc, app, left_h}
func active_public() -> Array:
	var out: Array = []
	for a: Dictionary in active:
		var d: Dictionary = defs.get(a.id, {})
		out.append({"id": a.id, "name": String(d.get("name", a.id)), "desc": String(d.get("desc", "")),
			"app": StringName(d.get("app", &"news")), "icon": String(d.get("icon", "status-info")),
			"left_h": maxf(0.0, float(a.end_h) - _now),
			"effects": (d.get("effects", {}) as Dictionary).duplicate()})
	return out


func _message(type: StringName, d: Dictionary, now: float) -> Dictionary:
	return {"type": type, "id": StringName(d.get("id", &"")), "name": String(d.get("name", "")),
		"desc": String(d.get("desc", "")), "end_text": String(d.get("end_text", "")),
		"app": StringName(d.get("app", &"news")), "effects": (d.get("effects", {}) as Dictionary).duplicate(),
		"t": now}


func to_dict() -> Dictionary:
	var act: Array = []
	for a: Dictionary in active:
		act.append({"id": String(a.id), "start_h": a.start_h, "end_h": a.end_h})
	var l := {}
	for id: StringName in last:
		l[String(id)] = last[id]
	return {"active": act, "next_h": next_h, "last": l, "enabled": enabled, "rng_state": str(rng.state)}


func load_dict(d: Dictionary) -> void:
	active.clear()
	for a: Dictionary in d.get("active", []):
		var id := StringName(a.get("id", ""))
		if defs.has(id):
			active.append({"id": id, "start_h": float(a.get("start_h", 0.0)), "end_h": float(a.get("end_h", 0.0))})
	next_h = float(d.get("next_h", next_h))
	last.clear()
	var l: Dictionary = d.get("last", {})
	for k: String in l:
		last[StringName(k)] = float(l[k])
	enabled = bool(d.get("enabled", true))
	if d.has("rng_state"):
		rng.state = int(String(d.rng_state))
