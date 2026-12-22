class_name PlantView
extends RefCounted
## Texte und Zahlen zur Karte „Kernkraftwerk“ (App „Power“ und Aushang am Tor). Rechnet nur aus
## PlantDeal.public(); die Karte selbst baut ui/garagos/apps/plant_card.gd.

const SALE := &"sale"
const LOCKED := &"locked"


## p: AppSnapshot.plant
static func card(p: Dictionary) -> Dictionary:
	if p.is_empty():
		return {}
	var owned := bool(p.owned)
	var state: StringName = p.state if owned else (SALE if p.unlocked else LOCKED)
	var cash := float(p.cash)
	var d := {"name": Fmt.t(String(p.name)), "state": state, "status_text": "", "tone": &"cream", "text": "",
		"power_text": Fmt.kw(float(p.capacity_kw)), "cost_text": Fmt.t("%s per day") % Fmt.money(float(p.cost_day)),
		"price_text": "", "price_name": "", "progress": -1.0, "progress_name": "", "progress_text": "",
		"action": &"", "action_text": "", "affordable": true, "record_text": ""}
	match state:
		LOCKED:
			d.status_text = Fmt.t("Not for sale yet")
			d.text = Fmt.t("The town only sells to someone with a data center.")
			_price(d, "Price", float(p.price))
		SALE:
			d.status_text = Fmt.t("For sale")
			d.tone = &"info"
			d.text = Fmt.t("Shut down in 1987. A tree grows in the turbine hall. Comes with everything, including the moss.")
			_price(d, "Price", float(p.price))
			_action(d, PlantDeal.BUY, Fmt.t("Buy it for %s") % Fmt.money_short(float(p.price)), cash >= float(p.price))
		PlantSource.RUIN:
			d.status_text = Fmt.t("Ruin")
			d.tone = &"warn"
			d.text = Fmt.t("Yours now. Nothing works yet, but the coffee machine is in good shape.")
			_price(d, "Restoration", float(p.restore_cost))
			d.build_text = Fmt.duration(float(p.build_h))
			_action(d, PlantDeal.RESTORE, Fmt.t("Restore it for %s") % Fmt.money_short(float(p.restore_cost)), cash >= float(p.restore_cost))
		PlantSource.BUILDING:
			d.status_text = Fmt.t("Under construction")
			d.tone = &"info"
			d.text = Fmt.t(PlantSource.phase_text(float(p.progress)))
			_progress(d, "Progress", float(p.progress), Fmt.t("%s left") % Fmt.duration(maxf(float(p.ready_h) - float(p.time_h), 0.0)))
		PlantSource.IDLE:
			d.status_text = Fmt.t("Ready to start")
			d.tone = &"warn"
			d.text = Fmt.t("Start it together in the control room: one at the desk, the others at the valves. Alone works too, just slower.")
		PlantSource.RUNNING:
			d.status_text = Fmt.t("Running")
			d.tone = &"ok"
			d.text = Fmt.t("Covers all your sites. After a shutdown you have to start the reactor by hand again.")
			_action(d, PlantDeal.STOP, Fmt.t("Shut it down"), true)
		PlantSource.FAULT:
			d.status_text = Fmt.t("Cooling down")
			d.tone = &"alarm"
			d.text = Fmt.t("Emergency shutdown. Nothing is broken, the reactor just needs a moment.")
			_progress(d, "Cooling", float(p.progress), Fmt.t("%s left") % Fmt.duration(maxf(float(p.ready_h) - float(p.time_h), 0.0)))
	if int(p.get("starts", 0)) > 0:
		d.record_text = "%s · %s" % [PlantNews.clock(float(p.best_s)), "★".repeat(int(p.stars)) + "☆".repeat(3 - int(p.stars))]
	return d


static func _price(d: Dictionary, caption: String, value: float) -> void:
	d.price_name = Fmt.t(caption)
	d.price_text = Fmt.money(value)


static func _action(d: Dictionary, what: StringName, text: String, affordable: bool) -> void:
	d.action = what
	d.action_text = text
	d.affordable = affordable


static func _progress(d: Dictionary, caption: String, value: float, text: String) -> void:
	d.progress_name = Fmt.t(caption)
	d.progress = snappedf(clampf(value, 0.0, 1.0), 0.01)      # sonst baut die App die Karte ständig neu
	d.progress_text = text
