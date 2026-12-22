extends "res://tests/unit/sim/campaign_bot.gd"
## Kampagnen-Bot, der nach dem Rechenzentrum auch das Kernkraftwerk kauft, restauriert und hochfährt.
## Er kauft erst, wenn das Geld auch noch für ein paar Tage Betrieb reicht. Unerfahrene lösen beim
## ersten Hochfahren eine Notabschaltung aus.

## So viele Tageskosten bleiben nach Kauf bzw. Restaurierung in der Kasse
const CUSHION_DAYS := 0.5
const STARTUP_H := 3.0           ## Hinfahren und hochfahren (gut zwei Minuten)

var plant_on := true
var trips_left := 1


func _init(config: Dictionary, style := &"normal", seed_value := 1) -> void:
	super(config, style, seed_value)
	trips_left = 0 if style == &"skilled" else 1


func _think() -> void:
	super()
	if plant_on:
		_think_plant()


func _think_plant() -> void:
	var d := PlantDeal.data()
	var cushion := float(sim.stats().opex_day) * CUSHION_DAYS
	var p := PlantDeal.plant(sim)
	if p == null:
		if PlantDeal.unlocked(sim) and sim.ledger.cash > d.price + cushion:
			decide("Kraftwerk kaufen", func() -> void:
				if PlantDeal.act(sim, PlantDeal.BUY).ok:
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
