extends GutTest
## Wächter fürs Balancing der Gasturbinen: Als Brücke bis zum Netzausbau sollen sie sich lohnen, auf
## Dauer sollen sie teurer sein als der Anschluss. Der Bot spielt denselben Seed mit und ohne.

const Bot := preload("res://tests/unit/sim/turbine_bot.gd")
const HOURS := 440.0


func _play(setup: Callable) -> Bot:
	seed(1)
	var bot := Bot.new(SimConfig.from_site(SimConfig.load_site(), 1), &"normal", 1)
	setup.call(bot)
	bot.run(HOURS)
	gut.p("Turbinen %d gemietet, %.0f h gelaufen, Sprit %.0f €, Mittel %.0f CE, Überschuss %.0f €, am Ende %.0f € %.0f CE %.0f MRR" % [
		bot.hired, bot.turbine_h, bot.fuel_cost, bot.mean_ce(), bot.earned_since_datacenter(), bot.samples.back().cash, bot.samples.back().ce, bot.samples.back().mrr])
	return bot


func test_als_bruecke_bringen_sie_leistung_ohne_die_kasse_zu_leeren() -> void:
	var without := _play(func(b: Bot) -> void: b.use_turbines = false)
	var with := _play(func(_b: Bot) -> void: pass)
	assert_gt(with.hired, 0, "die Lage, für die es sie gibt, kommt im normalen Ablauf vor")
	assert_gt(with.mean_ce(), without.mean_ce() * 1.02, "mehr Leistung in der Wartezeit")
	assert_eq(float(with.report().broke_h), 0.0, "nie zahlungsunfähig")
	assert_lt(with.turbine_h, (HOURS - float(with.at.get(&"datacenter", 0.0))) * 0.9, "nur vorübergehend")


## Reine Rechnung: dieselbe Kilowattstunde aus dem Netz, inklusive Ausbau über 30 Spieltage verteilt
func test_auf_dauer_ist_der_anschluss_viel_billiger() -> void:
	var hours := 30.0 * 24.0
	var kwh := TurbineSource.KW * hours * GameSim.ECON_SCALE
	var turbine := (TurbineFleet.RENT_DAY * 30.0 + kwh * TurbineFleet.FUEL_KWH) / kwh
	var step: Vector3 = (load("res://data/sites/datacenter.tres") as SiteData).hookup[1]   # erster Ausbau, +500 kW
	var grid := (step.y + kwh * 0.30) / kwh
	assert_gt(turbine / grid, 2.0, "auf Dauer mindestens doppelt so teuer")
	assert_lt(turbine / grid, 6.0, "aber bezahlbar, solange man wartet")
