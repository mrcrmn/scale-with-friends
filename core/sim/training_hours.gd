class_name TrainingHours
extends RefCounted
## Wann ein Modell trainieren darf: immer, außer am teuren Abend oder nur mit billigem Strom. Billig ist
## der Nachttarif oder eigener Strom aus Sonne und Wind, der den ganzen Verbrauch deckt. In der Pause
## stehen die Karten für Nutzer bereit und ziehen sonst kaum Strom.

const ANY := &"any"
const OFFPEAK := &"offpeak"
const CHEAP := &"cheap"
const MODES: Array[StringName] = [ANY, OFFPEAK, CHEAP]

const PEAK_AT := 0.34            ## €/kWh Haustarif: ab hier ist Abendspitze (etwa 17 bis 21:30 Uhr)
const CHEAP_AT := 0.28           ## … und bis hier gilt der Strom als billig (etwa 23 bis 7 Uhr)
const COVERED := 0.9             ## so viel vom Verbrauch müssen Sonne und Wind decken
const DWELL_H := 0.5             ## so lange bleibt es mindestens bei einer Entscheidung

var mode := ANY
var open := true                 ## darf gerade trainiert werden?
var load_kw := 0.0               ## Verbrauch der Firma, wenn das Training läuft
var _until := 0.0


## need_kw: Verbrauch jetzt, free_kw: was Sonne und Wind gerade liefern, busy: Es wird gerade trainiert.
func step(t: float, hour: float, need_kw: float, free_kw: float, busy: bool) -> void:
	if mode == ANY:
		open = true
		_until = 0.0
	if open and busy or load_kw <= 0.0:
		load_kw = need_kw
	if mode == ANY or t < _until and _until - t <= DWELL_H:
		return
	var want := allows(mode, hour) or free_kw >= COVERED * maxf(load_kw, need_kw) and free_kw > 0.0
	if want != open:
		open = want
		_until = t + DWELL_H


## Erlaubt allein der Tarif das Training um diese Uhrzeit?
static func allows(what: StringName, hour: float) -> bool:
	var tariff := PowerGrid.price_at(hour)
	match what:
		OFFPEAK:
			return tariff < PEAK_AT
		CHEAP:
			return tariff <= CHEAP_AT
	return true


## Anteil des Tages, an dem der Tarif das Training erlaubt
static func share(what: StringName) -> float:
	var n := 0
	for i in 96:
		n += 1 if allows(what, i * 0.25) else 0
	return n / 96.0


## Mittlerer Haustarif in den erlaubten Stunden (€/kWh)
static func mean_price(what: StringName) -> float:
	var sum := 0.0
	var n := 0
	for i in 96:
		if allows(what, i * 0.25):
			sum += PowerGrid.price_at(i * 0.25)
			n += 1
	return sum / maxi(n, 1)


func to_dict() -> Dictionary:
	return {"mode": mode, "open": open, "load_kw": load_kw, "until": _until}


func load_dict(d: Dictionary) -> void:
	mode = StringName(d.get("mode", ANY))
	if not MODES.has(mode):
		mode = ANY
	open = bool(d.get("open", true)) or mode == ANY
	load_kw = float(d.get("load_kw", 0.0))
	_until = float(d.get("until", 0.0))
