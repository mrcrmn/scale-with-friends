class_name SourceRoster
extends RefCounted
## Alle eigenen Stromquellen der Firma. Sie decken zuerst den Verbrauch aller Standorte, der Rest wird aus
## dem Netz gekauft. Was übrig bleibt, steht in surplus_kw (verkaufen: Etappe 6).

const DIR := "res://core/sim/sources/"

var sources: Array[PowerSource] = []
var demand_kw := 0.0
var own_kw := 0.0        ## geliefert, abzüglich dessen, was Speicher gerade laden
var bought_kw := 0.0     ## Rest aus dem Netz der Stadt
var surplus_kw := 0.0    ## zu viel erzeugt
var cost_h := 0.0        ## laufende Kosten aller Quellen, € je Spielstunde (ohne ECON_SCALE)


func add(source: PowerSource) -> bool:
	if source == null or source.id == &"" or by_id(source.id) != null:
		return false
	sources.append(source)
	sources.sort_custom(func(a: PowerSource, b: PowerSource) -> bool:
		return a.priority < b.priority or (a.priority == b.priority and String(a.id) < String(b.id)))
	return true


func remove(id: StringName) -> void:
	sources = sources.filter(func(s: PowerSource) -> bool: return s.id != id)


func by_id(id: StringName) -> PowerSource:
	for s in sources:
		if s.id == id:
			return s
	return null


func of_kind(kind: StringName) -> Array[PowerSource]:
	return sources.filter(func(s: PowerSource) -> bool: return s.kind == kind)


## Ein Schritt: need ist der Verbrauch aller Standorte (kW), env siehe PowerSource.step().
func step(dt_h: float, need: float, env: Dictionary) -> void:
	demand_kw = need
	own_kw = 0.0
	cost_h = 0.0
	var e := env.duplicate()
	for s in sources:
		e["need_kw"] = need - own_kw
		s.step(dt_h, e)
		own_kw += s.output_kw
		cost_h += s.cost_h
	bought_kw = maxf(need - own_kw, 0.0)
	surplus_kw = maxf(own_kw - need, 0.0)


func public() -> Array:
	return sources.map(func(s: PowerSource) -> Dictionary: return s.public())


func to_dict() -> Dictionary:
	return {"sources": sources.map(func(s: PowerSource) -> Dictionary: return s.to_dict()),
		"demand_kw": demand_kw, "own_kw": own_kw, "bought_kw": bought_kw, "surplus_kw": surplus_kw, "cost_h": cost_h}


func load_dict(d: Dictionary) -> void:
	sources.clear()
	# Gäste rechnen nicht selbst, sie zeigen den zuletzt gespiegelten Stand
	for key: String in ["demand_kw", "own_kw", "bought_kw", "surplus_kw", "cost_h"]:
		set(key, float(d.get(key, 0.0)))
	for raw: Dictionary in d.get("sources", []):
		var s := make(StringName(raw.get("kind", &"")))
		if s != null:
			s.load_dict(raw)
			add(s)


## Neue Quelle dieser Art; null, wenn es sie nicht (mehr) gibt.
static func make(kind: StringName) -> PowerSource:
	var path := DIR + String(kind) + ".gd"
	if not String(kind).is_valid_ascii_identifier() or not ResourceLoader.exists(path):
		return null
	var s := (load(path) as GDScript).new() as PowerSource
	if s != null:
		s.kind = kind
	return s
