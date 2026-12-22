class_name PowerSource
extends RefCounted
## Ein eigener Stromerzeuger oder Speicher der Firma (Turbine, Solarfeld, Windrad, Batterie, Kraftwerk).
## Basisklasse: Jede Art liegt als core/sim/sources/<kind>.gd und überschreibt _run(). SourceRoster ruft sie
## je Schritt in der Reihenfolge von priority auf. Kennt weder Geld noch Szene; das Aussehen in der Welt
## liest nur public().

## Reihenfolge beim Einspeisen: Sonne und Wind kosten nichts, die Turbine springt zuletzt ein
const FREE := 0
const PLANT := 1
const BATTERY := 2
const TURBINE := 3

var id: StringName = &""          ## eindeutig, z. B. &"turbine_2"
var kind: StringName = &""        ## Dateiname unter core/sim/sources/
var title := ""                   ## englischer Name für tr()
var priority := PLANT
var enabled := true               ## vom Spieler ein- oder ausgeschaltet
## Zustand fürs Aussehen: &"ruin", &"building", &"idle", &"running", &"fault" (weitere je Art erlaubt)
var state: StringName = &"idle"
var output_kw := 0.0              ## zuletzt geliefert; negativ = Speicher lädt
var cost_h := 0.0                 ## laufende Kosten in € je Spielstunde (Brennstoff, Pacht), ohne ECON_SCALE


## Was höchstens geht (kW), fürs Anzeigen
func capacity_kw() -> float:
	return 0.0


## env: {"time_h", "hour", "sun" 0–1, "wind" 0–1, "price_kwh" €, "need_kw"}.
## need_kw ist, was nach allen Quellen davor noch fehlt; negativ = Überschuss, den Speicher laden können.
func step(dt_h: float, env: Dictionary) -> void:
	output_kw = 0.0
	cost_h = 0.0
	if enabled:
		_run(dt_h, env)


## Setzt output_kw, cost_h und state.
func _run(_dt_h: float, _env: Dictionary) -> void:
	pass


## Stand für Mitspieler, App und Welt. Eigene Werte in public_extra().
func public() -> Dictionary:
	var d := {"id": id, "kind": kind, "title": title, "state": state, "enabled": enabled,
		"output_kw": output_kw, "capacity_kw": capacity_kw(), "cost_h": cost_h}
	d.merge(public_extra())
	return d


func public_extra() -> Dictionary:
	return {}


func to_dict() -> Dictionary:
	var d := {"id": id, "kind": kind, "enabled": enabled, "state": state, "output_kw": output_kw, "cost_h": cost_h}
	d.merge(save_extra())
	return d


func load_dict(d: Dictionary) -> void:
	id = StringName(d.get("id", id))
	enabled = bool(d.get("enabled", true))
	state = StringName(d.get("state", state))
	output_kw = float(d.get("output_kw", 0.0))
	cost_h = float(d.get("cost_h", 0.0))
	load_extra(d)


func save_extra() -> Dictionary:
	return {}


func load_extra(_d: Dictionary) -> void:
	pass
