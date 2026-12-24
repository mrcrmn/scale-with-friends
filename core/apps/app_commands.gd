class_name AppCommands
extends RefCounted
## Befehle, die Laptop und Telefon auslösen. Jeder Befehl ist ein kleines Dictionary
## {"cmd": StringName, …}. Lokal wendet der Host ihn direkt an; in Etappe 6 schicken Gäste
## ihn per RPC, der Host prüft ihn mit sanitize() und führt ihn mit apply() aus.
## Körperliche Handlungen (Ware annehmen, Sicherung, Tor, Einbau) laufen über die Welt, nicht hier.

const ORDER := &"order"
const RETURN_ORDER := &"return_order"
const START_TRAINING := &"start_training"
const RELEASE_MODEL := &"release_model"
const SET_PRICES := &"set_prices"
const SET_FREE_TIER := &"set_free_tier"
const SET_ALLOCATION := &"set_allocation"
const TURBINE := &"turbine"
const HIRE := &"hire"
const ACCEPT_OFFER := &"accept_offer"
const DECLINE_OFFER := &"decline_offer"
const SET_RESEARCH := &"set_research"
const SET_SAVE_MODE := &"set_save_mode"
const EVALUATE_MODEL := &"evaluate_model"
const RENT_SITE := &"rent_site"
const ORDER_HOOKUP := &"order_hookup"
const SPONSOR_PARTY := &"sponsor_party"
const SET_BRAND := &"set_brand"
const ACCEPT_LEAD := &"accept_lead"
const DECLINE_LEAD := &"decline_lead"
const PLAY_SLOTS := &"play_slots"
const TURNKEY := &"turnkey"
const RENEWABLES := &"renewables"
const SET_TRAINING_HOURS := &"set_training_hours"
const SET_GRID_POLICY := &"set_grid_policy"
const TOWN_POWER := &"town_power"
const PLANT := &"plant"

const ALL: Array[StringName] = [ORDER, RETURN_ORDER, START_TRAINING, RELEASE_MODEL, SET_PRICES,
	SET_FREE_TIER, SET_ALLOCATION, TURBINE, HIRE, ACCEPT_OFFER, DECLINE_OFFER, SET_RESEARCH,
	SET_SAVE_MODE, EVALUATE_MODEL, RENT_SITE, ORDER_HOOKUP, SPONSOR_PARTY, SET_BRAND, ACCEPT_LEAD, DECLINE_LEAD, PLAY_SLOTS,
	TURNKEY, SET_GRID_POLICY, TOWN_POWER, RENEWABLES, SET_TRAINING_HOURS, PLANT]

const MAX_QTY := 10


static func order(item_id: StringName, qty := 1, to := &"") -> Dictionary:
	return {"cmd": ORDER, "item": item_id, "qty": qty, "to": to}


## Handgriff an einem Komplett-Rack in der Halle (TurnkeyFloor.ACTIONS)
static func turnkey(spot: int, what: StringName) -> Dictionary:
	return {"cmd": TURNKEY, "spot": spot, "what": what}


## Gasturbine mieten, kaufen, zurückgeben, ein- und ausschalten (TurbineFleet.ACTIONS); id leer beim Bestellen
static func turbine(what: StringName, id: StringName = &"") -> Dictionary:
	return {"cmd": TURBINE, "what": what, "id": id}


## Sonne, Wind und Batterien (Renewables.ACTIONS); n = Anzahl, Nummer des Windrads oder Schalter
static func renewables(what: StringName, n := 0) -> Dictionary:
	return {"cmd": RENEWABLES, "what": what, "n": n}


## Wann trainiert wird (TrainingHours.MODES)
static func set_training_hours(mode: StringName) -> Dictionary:
	return {"cmd": SET_TRAINING_HOURS, "mode": mode}


static func return_order(order_id: int) -> Dictionary:
	return {"cmd": RETURN_ORDER, "order": order_id}


static func start_training(model_id: StringName) -> Dictionary:
	return {"cmd": START_TRAINING, "model": model_id}


static func release_model() -> Dictionary:
	return {"cmd": RELEASE_MODEL}


static func set_prices(sub: float, api: float) -> Dictionary:
	return {"cmd": SET_PRICES, "sub": sub, "api": api}


static func set_free_tier(on: bool) -> Dictionary:
	return {"cmd": SET_FREE_TIER, "on": on}


static func set_allocation(inference: float, training: float, research: float, mining := 0.0) -> Dictionary:
	return {"cmd": SET_ALLOCATION, "inference": inference, "training": training, "research": research, "mining": mining}


static func hire(candidate_id: StringName) -> Dictionary:
	return {"cmd": HIRE, "id": candidate_id}


static func accept_offer() -> Dictionary:
	return {"cmd": ACCEPT_OFFER}


static func decline_offer() -> Dictionary:
	return {"cmd": DECLINE_OFFER}


## Forschungsziel setzen; leere id hebt es auf.
static func set_research(node: StringName) -> Dictionary:
	return {"cmd": SET_RESEARCH, "node": node}


## Wie oft der Trainingslauf sichert: &"often", &"normal" oder &"rare".
static func set_save_mode(mode: StringName) -> Dictionary:
	return {"cmd": SET_SAVE_MODE, "mode": mode}


## Besten Checkpoint vor dem Release auf Ausreißer prüfen.
static func evaluate_model() -> Dictionary:
	return {"cmd": EVALUATE_MODEL}


## Zweiten Standort mieten (Kaution und Miete laufen über den Host).
static func rent_site(site_id: StringName) -> Dictionary:
	return {"cmd": RENT_SITE, "site": site_id}


## Nächste Ausbaustufe des Netzanschlusses bestellen
static func order_hookup(site_id: StringName) -> Dictionary:
	return {"cmd": ORDER_HOOKUP, "site": site_id}


## Straßenfest für die Nachbarn eines Standorts sponsern.
static func sponsor_party(site_id: StringName) -> Dictionary:
	return {"cmd": SPONSOR_PARTY, "site": site_id}


## Firmenname, Modellfamilie und die beiden Logo-Farben (Indizes in Brand.COLORS).
static func set_brand(company: String, family: String, primary: int, secondary: int) -> Dictionary:
	return {"cmd": SET_BRAND, "company": company, "family": family, "primary": primary, "secondary": secondary}


## Firmenanfrage annehmen oder ablehnen (id aus der Clients-App).
static func accept_lead(lead_id: int) -> Dictionary:
	return {"cmd": ACCEPT_LEAD, "id": lead_id}


static func decline_lead(lead_id: int) -> Dictionary:
	return {"cmd": DECLINE_LEAD, "id": lead_id}


## Casino: Automat (0 bis 2) mit diesem Einsatz in Euro drehen.
static func play_slots(machine: int, bet: int) -> Dictionary:
	return {"cmd": PLAY_SLOTS, "machine": machine, "bet": bet}


## Haltung bei knappem Strom: alles ziehen oder der Stadt den Vortritt lassen (ValleyGrid.POLICIES).
static func set_grid_policy(policy: StringName) -> Dictionary:
	return {"cmd": SET_GRID_POLICY, "policy": policy}


## Strom an die Stadt (PowerSales.ACTIONS): Vertrag über value kW, Leitung, Antwort an den Bürgermeister (1 = Ja), Schalter
static func town_power(what: StringName, value := 0.0) -> Dictionary:
	return {"cmd": TOWN_POWER, "what": what, "value": value}


## Kernkraftwerk kaufen, restaurieren oder abschalten (PlantDeal.ACTIONS).
static func plant(what: StringName) -> Dictionary:
	return {"cmd": PLANT, "what": what}


## Prüft einen (womöglich fremden) Befehl und bringt ihn in Form.
## Gibt {} zurück, wenn er unbrauchbar ist. Wirft nie: Netzdaten können alles enthalten.
static func sanitize(raw: Variant) -> Dictionary:
	if typeof(raw) != TYPE_DICTIONARY:
		return {}
	var d: Dictionary = raw
	var cmd: Variant = d.get("cmd")
	if not (cmd is StringName or cmd is String) or not ALL.has(StringName(cmd)):
		return {}
	var c := StringName(cmd)
	match c:
		ORDER:
			var item: Variant = d.get("item")
			var qty: Variant = d.get("qty", 1)
			if not _is_id(item) or not _is_num(qty):
				return {}
			var to: Variant = d.get("to", &"")
			return order(StringName(item), clampi(int(qty), 1, MAX_QTY), StringName(to) if _is_id(to) else &"")
		RETURN_ORDER:
			return return_order(int(d.order)) if _is_num(d.get("order")) else {}
		START_TRAINING:
			return start_training(StringName(d.model)) if _is_id(d.get("model")) else {}
		SET_PRICES:
			if not _is_num(d.get("sub")) or not _is_num(d.get("api")):
				return {}
			return set_prices(_finite(d.sub), _finite(d.api))
		SET_FREE_TIER:
			return set_free_tier(bool(d.on)) if typeof(d.get("on")) == TYPE_BOOL else {}
		SET_ALLOCATION:
			for k: String in ["inference", "training", "research"]:
				if not _is_num(d.get(k)):
					return {}
			if not _is_num(d.get("mining", 0.0)):
				return {}
			return set_allocation(maxf(_finite(d.inference), 0.0), maxf(_finite(d.training), 0.0), maxf(_finite(d.research), 0.0),
				maxf(_finite(d.get("mining", 0.0)), 0.0))
		HIRE:
			return hire(StringName(d.id)) if _is_id(d.get("id")) else {}
		SET_RESEARCH:
			var node: Variant = d.get("node", &"")
			if (node is StringName or node is String) and String(node).is_empty():
				return set_research(&"")
			return set_research(StringName(node)) if _is_id(node) else {}
		SET_SAVE_MODE:
			var mode: Variant = d.get("mode")
			if not _is_id(mode) or not TrainingRun.SAVE_MODES.has(StringName(mode)):
				return {}
			return set_save_mode(StringName(mode))
		RENT_SITE:
			return rent_site(StringName(d.site)) if _is_id(d.get("site")) else {}
		ORDER_HOOKUP:
			return order_hookup(StringName(d.site)) if _is_id(d.get("site")) else {}
		SPONSOR_PARTY:
			return sponsor_party(StringName(d.site)) if _is_id(d.get("site")) else {}
		ACCEPT_LEAD:
			return accept_lead(int(d.id)) if _is_num(d.get("id")) else {}
		DECLINE_LEAD:
			return decline_lead(int(d.id)) if _is_num(d.get("id")) else {}
		PLAY_SLOTS:
			if not _is_num(d.get("machine")) or not _is_num(d.get("bet")):
				return {}
			return play_slots(int(_finite(d.machine)), int(_finite(d.bet)))
		TURBINE:
			if not _is_id(d.get("what")) or not TurbineFleet.ACTIONS.has(StringName(d.what)):
				return {}
			return turbine(StringName(d.what), StringName(d.id) if _is_id(d.get("id")) else &"")
		TURNKEY:
			if not _is_num(d.get("spot")) or not _is_id(d.get("what")) or not TurnkeyFloor.ACTIONS.has(StringName(d.what)):
				return {}
			return turnkey(int(_finite(d.spot)), StringName(d.what))
		RENEWABLES:
			if not _is_num(d.get("n")) or not _is_id(d.get("what")) or not Renewables.ACTIONS.has(StringName(d.what)):
				return {}
			return renewables(StringName(d.what), int(_finite(d.n)))
		SET_TRAINING_HOURS:
			if not _is_id(d.get("mode")) or not TrainingHours.MODES.has(StringName(d.mode)):
				return {}
			return set_training_hours(StringName(d.mode))
		SET_GRID_POLICY:
			if not _is_id(d.get("policy")) or not ValleyGrid.POLICIES.has(StringName(d.policy)):
				return {}
			return set_grid_policy(StringName(d.policy))
		TOWN_POWER:
			if not _is_num(d.get("value")) or not _is_id(d.get("what")) or not PowerSales.ACTIONS.has(StringName(d.what)):
				return {}
			return town_power(StringName(d.what), _finite(d.value))
		PLANT:
			if not _is_id(d.get("what")) or not PlantDeal.ACTIONS.has(StringName(d.what)):
				return {}
			return plant(StringName(d.what))
		SET_BRAND:
			if not _is_num(d.get("primary")) or not _is_num(d.get("secondary")):
				return {}
			# Texte nur grob kürzen; was erlaubt ist, entscheidet Brand.set_identity
			return set_brand(Brand.clean(d.get("company"), Brand.MAX_NAME), Brand.clean(d.get("family"), Brand.MAX_FAMILY),
				int(d.primary), int(d.secondary))
	return {"cmd": c}


static func _is_id(v: Variant) -> bool:
	return (v is StringName or v is String) and not String(v).is_empty() and String(v).length() < 64


static func _is_num(v: Variant) -> bool:
	return typeof(v) == TYPE_INT or typeof(v) == TYPE_FLOAT


static func _finite(v: Variant) -> float:
	var f := float(v)
	return 0.0 if is_nan(f) or is_inf(f) else f


## Führt einen Befehl auf dem Host aus. Ergebnis wie bei GameSim: {"ok", "reason", …}.
static func apply(sim: GameSim, raw: Variant) -> Dictionary:
	var c := sanitize(raw)
	if c.is_empty():
		return {"ok": false, "reason": "Unknown command"}
	match c.cmd:
		ORDER:
			return sim.order(c.item, c.qty, c.to)
		RETURN_ORDER:
			return sim.return_order(c.order)
		START_TRAINING:
			return sim.start_training(c.model)
		RELEASE_MODEL:
			return sim.release_model()
		SET_PRICES:
			return sim.set_prices(c.sub, c.api)
		SET_FREE_TIER:
			return sim.set_free_tier(c.on)
		SET_ALLOCATION:
			return sim.set_allocation(c.inference, c.training, c.research, c.mining)
		HIRE:
			return sim.hire(c.id)
		ACCEPT_OFFER:
			return sim.accept_offer()
		DECLINE_OFFER:
			return sim.decline_offer()
		SET_RESEARCH:
			return sim.set_research(c.node)
		SET_SAVE_MODE:
			return sim.set_save_mode(c.mode)
		EVALUATE_MODEL:
			return sim.evaluate_model()
		RENT_SITE:
			return sim.rent_site(c.site)
		ORDER_HOOKUP:
			return sim.order_hookup(c.site)
		SPONSOR_PARTY:
			return sim.sponsor_party(c.site)
		ACCEPT_LEAD:
			return sim.accept_lead(c.id)
		DECLINE_LEAD:
			return sim.decline_lead(c.id)
		PLAY_SLOTS:
			return sim.play_slots(c.machine, c.bet)
		TURBINE:
			return TurbineFleet.command(sim, c.what, c.id)
		TURNKEY:
			return sim.turnkey_action(c.spot, c.what)
		RENEWABLES:
			return Renewables.command(sim, c.what, c.n)
		SET_TRAINING_HOURS:
			sim.training_hours.mode = c.mode
			return {"ok": true}
		SET_GRID_POLICY:
			return ValleyLink.set_policy(sim, c.policy)
		TOWN_POWER:
			return PowerSales.command(sim, c.what, c.value)
		PLANT:
			return PlantDeal.act(sim, c.what)
		SET_BRAND:
			return sim.set_brand(c.company, c.family, c.primary, c.secondary)
	return {"ok": false, "reason": "Unknown command"}
