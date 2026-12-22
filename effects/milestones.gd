class_name Milestones
extends RefCounted
## Welches Ereignis der Simulation wie groß gefeiert wird. Vier Stufen:
## klein (Ton am Rand), mittel (Stempel, kurze Meldung), groß (Fanfare, Banner), riesig (alles).

enum Tier { SMALL, MEDIUM, BIG, HUGE }

## Farben des Banners je Stufe stehen im Ereignis; bad = Rückschlag, da regnet kein Konfetti.
const EVENTS := {
	&"order_placed": {"tier": Tier.MEDIUM, "sound": "stamp", "stamp": "ORDERED"},
	&"order_arrived": {"tier": Tier.SMALL, "sound": ""},   # die Klingel kommt vom Kurier
	&"training_started": {"tier": Tier.MEDIUM, "sound": "spin_up", "stamp": "TRAINING"},
	&"checkpoint": {"tier": Tier.SMALL, "sound": "sparkle"},
	&"evaluation_started": {"tier": Tier.SMALL, "sound": "ui_open"},
	&"evaluation_done": {"tier": Tier.MEDIUM, "sound": "sparkle", "stamp": "TESTED"},
	&"lead_new": {"tier": Tier.SMALL, "sound": "ui_notify"},
	&"hired": {"tier": Tier.MEDIUM, "sound": "fanfare", "stamp": "HIRED"},
	&"poach_failed": {"tier": Tier.SMALL, "sound": "sparkle"},
	&"rebrand": {"tier": Tier.MEDIUM, "sound": "stamp", "stamp": "REBRANDED"},
	&"cooled_down": {"tier": Tier.SMALL, "sound": "sparkle"},
	&"research_done": {"tier": Tier.BIG, "sound": "fanfare", "kicker": "RESEARCH DONE", "color": &"LILAC"},
	&"training_done": {"tier": Tier.BIG, "sound": "fanfare_big", "kicker": "TRAINING COMPLETE", "color": &"SKY"},
	&"contract_signed": {"tier": Tier.BIG, "sound": "fanfare", "kicker": "CONTRACT SIGNED", "color": &"MINT"},
	&"site_rented": {"tier": Tier.BIG, "sound": "fanfare_big", "kicker": "NEW LOCATION", "color": &"BUTTER"},
	&"site_building": {"tier": Tier.MEDIUM, "sound": "stamp", "stamp": "APPROVED"},
	&"hookup_ordered": {"tier": Tier.MEDIUM, "sound": "stamp", "stamp": "ORDERED"},
	&"hookup_ready": {"tier": Tier.MEDIUM, "sound": "spin_up", "stamp": "MORE POWER"},
	&"turbine_ordered": {"tier": Tier.MEDIUM, "sound": "stamp", "stamp": "TEMPORARY"},
	&"turbine_plugged": {"tier": Tier.MEDIUM, "sound": "spin_up", "stamp": "+500 KW"},
	&"turbine_dry": {"tier": Tier.MEDIUM, "sound": "power_down", "bad": true},
	&"green_field_bought": {"tier": Tier.BIG, "sound": "fanfare", "kicker": "PRAISE THE SUN", "color": &"BUTTER"},
	&"green_rows_ordered": {"tier": Tier.MEDIUM, "sound": "stamp", "stamp": "ORDERED"},
	&"green_row_done": {"tier": Tier.MEDIUM, "sound": "spin_up", "stamp": "MORE SUN"},
	&"green_leased": {"tier": Tier.MEDIUM, "sound": "stamp", "stamp": "LEASED"},
	&"green_started": {"tier": Tier.MEDIUM, "sound": "spin_up", "stamp": "FREE WIND"},
	&"green_battery_ordered": {"tier": Tier.MEDIUM, "sound": "stamp", "stamp": "ORDERED"},
	&"green_battery_ready": {"tier": Tier.MEDIUM, "sound": "power_up", "stamp": "CHARGED UP"},
	&"street_party": {"tier": Tier.BIG, "sound": "fanfare", "kicker": "STREET PARTY", "color": &"CORAL"},
	&"investor_result": {"tier": Tier.BIG, "sound": "fanfare", "kicker": "INVESTORS ARE IN", "color": &"MINT"},
	&"model_released": {"tier": Tier.HUGE, "sound": "fanfare_huge", "kicker": "MODEL RELEASED", "color": &"CORAL"},
	&"seed_closed": {"tier": Tier.HUGE, "sound": "fanfare_huge", "kicker": "SEED ROUND CLOSED", "color": &"MINT"},
	&"series_a_closed": {"tier": Tier.HUGE, "sound": "fanfare_huge", "kicker": "SERIES A CLOSED", "color": &"BUTTER"},
	&"town_line_ordered": {"tier": Tier.MEDIUM, "sound": "stamp", "stamp": "ORDERED"},
	&"town_line_ready": {"tier": Tier.MEDIUM, "sound": "spin_up", "stamp": "MORE POWER"},
	&"town_contract": {"tier": Tier.MEDIUM, "sound": "stamp", "stamp": "SIGNED"},
	&"town_plea": {"tier": Tier.SMALL, "sound": "ui_notify"},
	&"town_powered": {"tier": Tier.HUGE, "sound": "fanfare_huge", "kicker": "THE WHOLE VALLEY RUNS ON", "color": &"BUTTER"},
	&"town_switch": {"tier": Tier.HUGE, "sound": "fanfare_huge", "kicker": "LET THERE BE LIGHT", "color": &"BUTTER"},
	&"plant_online": {"tier": Tier.HUGE, "sound": "fanfare_huge", "kicker": "REACTOR ONLINE", "color": &"MINT"},
	&"plant_ready": {"tier": Tier.BIG, "sound": "fanfare_big", "kicker": "READY TO START", "color": &"BUTTER"},
	&"plant_bought": {"tier": Tier.BIG, "sound": "fanfare", "kicker": "SOLD", "color": &"SKY"},
	&"plant_building": {"tier": Tier.MEDIUM, "sound": "stamp", "stamp": "APPROVED"},
	&"plant_offer": {"tier": Tier.MEDIUM, "sound": "sparkle"},
	&"plant_cooled": {"tier": Tier.SMALL, "sound": "sparkle"},
	&"seed_offer": {"tier": Tier.MEDIUM, "sound": "sparkle"},
	&"series_a_offer": {"tier": Tier.MEDIUM, "sound": "sparkle"},
	&"bridge_offer": {"tier": Tier.MEDIUM, "sound": "sparkle"},
	# Rückschläge: Ton und Farbe, aber kein Fest
	&"training_rollback": {"tier": Tier.MEDIUM, "sound": "power_down", "bad": true},
	&"gpu_failed": {"tier": Tier.MEDIUM, "sound": "fizzle", "bad": true},
	&"overheat": {"tier": Tier.MEDIUM, "sound": "alarm", "bad": true},
	&"blackout": {"tier": Tier.MEDIUM, "sound": "power_down", "bad": true},
	&"contract_lost": {"tier": Tier.SMALL, "sound": "fail", "bad": true},
	&"release_scandal": {"tier": Tier.SMALL, "sound": "fail", "bad": true},
	&"town_penalty": {"tier": Tier.SMALL, "sound": "fail", "bad": true},
	&"town_contract_lost": {"tier": Tier.MEDIUM, "sound": "power_down", "bad": true},
	&"overdrawn": {"tier": Tier.MEDIUM, "sound": "alarm", "bad": true},
	&"staff_poached": {"tier": Tier.SMALL, "sound": "fail", "bad": true},
	&"plant_scram": {"tier": Tier.MEDIUM, "sound": "power_down", "bad": true},
}

## Selbst gebaut statt gemietet: das Rechenzentrum ist fertig
const BUILT := {"tier": Tier.HUGE, "sound": "fanfare_huge", "kicker": "DATA CENTER ONLINE", "color": &"SKY"}

## Zum ersten Mal hängt ein größeres Stück der Stadt an eurem Strom
const TOWN_STAGE := {"tier": Tier.BIG, "sound": "fanfare", "kicker": "POWERING THE TOWN", "color": &"MINT"}


## Eintrag zum Ereignis oder {} (nichts Besonderes). Abgelehnte Runden zählen als Rückschlag.
static func of(event: Dictionary) -> Dictionary:
	var type := StringName(event.get("type", &""))
	if type == &"investor_result" and not bool(event.get("ok", false)):
		return {"tier": Tier.SMALL, "sound": "fail", "bad": true}
	if type == &"site_rented" and bool(event.get("built", false)):
		return BUILT
	if type == &"town_stage" and bool(event.get("first", false)) and int(event.get("stage", 0)) < PowerMarket.ALL_OF_IT:
		return TOWN_STAGE   # das ganze Tal feiert town_powered
	return EVENTS.get(type, {})


## Große Zeile des Banners: worum es geht.
static func headline(event: Dictionary) -> String:
	match StringName(event.get("type", &"")):
		&"seed_closed", &"series_a_closed", &"investor_result":
			return "+" + Fmt.money_short(float(event.get("amount", 0.0)))
		&"plant_online":
			return "+" + Fmt.kw(float(event.get("kw", 0.0)))
		&"contract_signed":
			return String(event.get("company", ""))
		&"town_powered", &"town_switch":
			return String(event.get("company", ""))
		&"town_stage":
			return Fmt.t("%s of the valley") % Fmt.percent(float(event.get("share", 0.0)))
		&"street_party", &"site_rented":
			return String(event.get("site_name", event.get("name", "")))
	return String(event.get("name", ""))


## Konfetti je Stufe (Anzahl Teilchen).
static func confetti(tier: int) -> int:
	return [0, 0, 120, 230][clampi(tier, 0, 3)]


## Wackeln je Stufe (Trauma 0..1).
static func trauma(tier: int) -> float:
	return [0.0, 0.12, 0.3, 0.55][clampi(tier, 0, 3)]
