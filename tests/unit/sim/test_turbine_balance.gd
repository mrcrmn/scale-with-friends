extends GutTest
## Wächter fürs Balancing der Gasturbinen: Als Brücke bis zum Netzausbau sollen sie sich lohnen, auf
## Dauer sollen sie viel teurer sein als der Anschluss. Den Vergleich über den ganzen Bogen (ohne, als
## Brücke, faul) misst tools/measure_turbines.gd; er dauert für jede Prüfung zu lang.

const Bot := preload("res://tests/unit/sim/turbine_bot.gd")


## Der Anschluss wird im normalen Ablauf rund sechs Spieltage nach dem Bau zum ersten Mal knapp.
func test_die_lage_kommt_vor_und_geht_von_selbst_vorbei() -> void:
	seed(1)
	var bot := Bot.new(SimConfig.from_site(SimConfig.load_site(), 1), &"normal", 1)
	bot.run(520.0)
	assert_gt(bot.hired, 0, "beim Netzausbau überbrückt eine Turbine die Wartezeit")
	assert_gt(bot.turbine_h, 6.0, "und läuft dann auch")
	assert_true(TurbineFleet.all(bot.sim.sources).is_empty(), "mit dem Ausbau geht sie zurück: nur vorübergehend")
	assert_eq(bot.broke_with_turbine_h, 0.0, "Miete und Sprit treiben niemanden in die Pleite")


## Reine Rechnung: dieselbe Kilowattstunde aus dem Netz, der Ausbau über 30 Spieltage verteilt
func test_auf_dauer_ist_der_anschluss_viel_billiger() -> void:
	var kwh := TurbineSource.KW * 30.0 * 24.0 * GameSim.ECON_SCALE
	var turbine := (TurbineFleet.RENT_DAY * 30.0 + kwh * TurbineFleet.FUEL_KWH) / kwh
	var step: Vector3 = (load("res://data/sites/datacenter.tres") as SiteData).hookup[1]   # erster Ausbau, +500 kW
	var grid := (step.y + kwh * 0.30) / kwh
	assert_gt(turbine / grid, 2.0, "auf Dauer mindestens doppelt so teuer")
	assert_lt(turbine / grid, 6.0, "aber bezahlbar, solange man wartet")


## Kaufen lohnt erst, wer sie länger behält als bis zum nächsten Ausbau (24 bis 60 Spielstunden)
func test_mieten_ist_der_normale_weg() -> void:
	var days := TurbineFleet.BUY * (1.0 - TurbineFleet.SELL_SHARE) / TurbineFleet.RENT_DAY
	assert_between(days, 4.0, 10.0, "nach so vielen Spieltagen hat sich der Kauf bezahlt")
