class_name BatterySource
extends PowerSource
## Batterie-Container am Solarfeld (am Rechenzentrum: BatteryDcSource). Sie laden, was Sonne und Wind übrig lassen, auf Wunsch auch billigen
## Nachtstrom aus dem Netz, und liefern in den teuren Stunden am Abend. Beim Laden ist output_kw negativ.
## Billig und teuer richtet sich nach dem Haustarif (PowerGrid.price_at), nicht nach dem Preis des Tages.

const CHEAP := 0.24              ## €/kWh: darunter laden sie aus dem Netz (etwa 1 bis 5 Uhr) …
const DEAR := 0.35               ## … und ab hier geben sie ab (etwa 17 bis 21 Uhr)

var data := RenewablesData.current()
var units := 0                   ## angeschlossene Container
var queue := 0                   ## bestellt, noch unterwegs
var progress := 0.0              ## Lieferung des nächsten Containers 0–1
var charge := 0.0                ## gespeicherte kWh
var grid_charge := true          ## nachts aus dem Netz laden


func _init() -> void:
	id = &"battery"
	title = "Batteries"
	priority = BATTERY


func capacity_kw() -> float:
	return units * data.unit_kw


func size_kwh() -> float:
	return units * data.unit_kwh


## So viele Container haben an diesem Ort Platz
func slots() -> int:
	return data.units


## Leistung, mit der nachts aus dem Netz geladen wird
func _night_kw(_env: Dictionary) -> float:
	return capacity_kw()


## Ladestand 0–1
func level() -> float:
	return charge / size_kwh() if units > 0 else 0.0


func _run(dt: float, env: Dictionary) -> void:
	state = &"building" if queue > 0 and units == 0 else &"idle"
	if units == 0 or dt <= 0.0:
		return
	var need := float(env.need_kw)
	var tariff := PowerGrid.price_at(float(env.hour))
	var room := (size_kwh() - charge) / data.efficiency / dt
	var take := maxf(-need, 0.0)
	if grid_charge and tariff <= CHEAP:
		take = maxf(take, _night_kw(env))
	take = minf(minf(take, capacity_kw()), room)
	if take > 0.0:
		output_kw = -take
		charge = minf(charge + take * dt * data.efficiency, size_kwh())
		state = &"charging"
	elif need > 0.0 and tariff >= DEAR:
		output_kw = minf(minf(need, capacity_kw()), charge / dt)
		charge = maxf(charge - output_kw * dt, 0.0)
		if output_kw > 0.0:
			state = &"running"


## Nächster Container kommt an; gibt zurück, wie viele dabei ans Netz gingen.
func deliver(dt: float) -> int:
	var done := 0
	var left := dt
	while queue > 0 and left > 0.0:
		var need := (1.0 - progress) * data.unit_hours
		if left < need:
			progress += left / data.unit_hours
			break
		left -= need
		progress = 0.0
		queue -= 1
		units += 1
		done += 1
	return done


func public_extra() -> Dictionary:
	return {"units": units, "units_max": slots(), "queue": queue, "progress": progress, "charge_kwh": charge,
		"size_kwh": size_kwh(), "level": level(), "grid_charge": grid_charge}


func save_extra() -> Dictionary:
	return {"units": units, "queue": queue, "progress": progress, "charge": charge, "grid_charge": grid_charge, "out": output_kw}


func load_extra(d: Dictionary) -> void:
	units = clampi(int(d.get("units", 0)), 0, slots())
	queue = clampi(int(d.get("queue", 0)), 0, slots() - units)
	progress = clampf(float(d.get("progress", 0.0)), 0.0, 1.0)
	charge = clampf(float(d.get("charge", 0.0)), 0.0, size_kwh())
	grid_charge = bool(d.get("grid_charge", true))
	output_kw = float(d.get("out", 0.0))
