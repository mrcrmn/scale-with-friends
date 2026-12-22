extends "res://tests/unit/sim/campaign_bot.gd"
## Kampagnen-Bot, der nach dem Rechenzentrum auch das Kernkraftwerk kauft, restauriert und hochfährt.
## Sobald das Rechenzentrum steht, legt er die Hälfte des Überschusses dafür zurück und kauft weiter Racks
## vom Rest. Unerfahrene lösen beim ersten Hochfahren eine Notabschaltung aus.

## So viele Tageskosten bleiben nach Kauf bzw. Restaurierung in der Kasse
const CUSHION_DAYS := 0.5
const STARTUP_H := 3.0           ## Hinfahren und hochfahren (gut zwei Minuten)
const SHARE := 0.5               ## Anteil des Überschusses, der fürs Kraftwerk zurückgelegt wird

var plant_on := true
var trips_left := 1
var _saved := 0.0
var _saved_at := -1.0


func _init(config: Dictionary, style := &"normal", seed_value := 1) -> void:
	super(config, style, seed_value)
	trips_left = 0 if style == &"skilled" else 1


func _think() -> void:
	if plant_on:
		_save_up()
	super()
	if plant_on:
		_think_plant()


## Was noch fehlt, bis das Werk gekauft und restauriert ist
func _goal() -> float:
	if not PlantDeal.unlocked(sim):
		return 0.0
	var p := PlantDeal.plant(sim)
	var d := PlantDeal.data()
	if p == null:
		return d.price + d.restore_cost
	return d.restore_cost if p.state == PlantSource.RUIN else 0.0


func _save_up() -> void:
	var goal := _goal()
	if goal > 0.0 and _saved_at >= 0.0:
		var st := sim.stats()
		_saved += maxf(float(st.revenue_day) - float(st.opex_day), 0.0) * SHARE * (sim.time_h - _saved_at) / 24.0
	_saved = minf(_saved, goal)
	_saved_at = sim.time_h if goal > 0.0 else -1.0


## Hardware nur von dem, was nicht zurückgelegt ist
func _think_hardware(st: Dictionary, want: float) -> void:
	var rest := st.duplicate()
	rest.available = float(st.available) - _saved
	super(rest, want)


func _think_plant() -> void:
	var d := PlantDeal.data()
	var cushion := float(sim.stats().opex_day) * CUSHION_DAYS
	var p := PlantDeal.plant(sim)
	if p == null:
		if PlantDeal.unlocked(sim) and sim.ledger.cash > d.price + cushion:
			decide("Kraftwerk kaufen", func() -> void:
				if PlantDeal.act(sim, PlantDeal.BUY).ok:
					_saved = maxf(_saved - d.price, 0.0)
					reach(&"plant"))
		return
	match p.state:
		PlantSource.RUIN:
			if sim.ledger.cash > d.restore_cost + cushion:
				decide("Kraftwerk restaurieren", func() -> void:
					if PlantDeal.act(sim, PlantDeal.RESTORE).ok:
						reach(&"plant_building"))
		PlantSource.IDLE:
			reach(&"plant_ready")
			if not _queue.any(func(q: Dictionary) -> bool: return q.what == "Reaktor hochfahren"):
				work(STARTUP_H, "Reaktor hochfahren", _start_up)


func _start_up() -> void:
	if trips_left > 0:
		trips_left -= 1
		PlantDeal.scram(sim, "Too hot")
	elif PlantDeal.online(sim, 150.0, 2, 2):
		reach(&"plant_online")
