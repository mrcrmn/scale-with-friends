extends GutTest
## Balancing: Eine vernünftig spielende Gruppe erreicht die Seed-Runde nach 45–75 Minuten.
## Läuft mit den echten Spieldaten der Garage (data/sites/garage.tres).

const Bot := preload("res://tests/unit/sim/balance_bot.gd")

## 54–90 Spielstunden = 45–75 Minuten
const SEED_MIN_H := 54.0
const SEED_MAX_H := 90.0


func test_seed_runde_im_zielfenster() -> void:
	seed(4)
	var bot := Bot.new(_garage(4))
	bot.run()
	for line in bot.log:
		gut.p(line)
	assert_between(bot.seed_at, SEED_MIN_H, SEED_MAX_H, "Seed nach %.1f h" % bot.seed_at)
	assert_between(bot.release_at, 24.0, 50.0, "Release nach %.1f h (Minute 20–40)" % bot.release_at)


func test_mehrere_seeds_und_spielstaerken() -> void:
	var results: Array[String] = []
	var times: Array[float] = []
	for s in 8:
		seed(s)
		var skill := 35.0 + s * 8.0
		var bot := Bot.new(_garage(s), skill)
		bot.run()
		times.append(bot.seed_at)
		results.append("Seed %d, Können %.0f: Release %.1f h, Seed-Runde %.1f h, Sicherungen %d" % [s, skill, bot.release_at, bot.seed_at, bot.trips])
	for r in results:
		gut.p(r)
	for t in times:
		assert_lt(t, 110.0, "auch schwächere Gruppen schaffen es")
	assert_gt(times.min(), 45.0, "auch gute Gruppen brauchen eine Weile")


## Hitzewelle: Eine Gruppe kauft eine Klima und steckt sie neben den Server (2,3-kW-Kreis).
## Die Klima darf den Weg zur Seed-Runde nicht verbauen. Ob die Sicherung fliegt, hängt davon ab,
## wie viele GPUs dann schon rechnen (ab etwa drei unter Last); die Mechanik prüft test_sim_config.
func test_klima_neben_dem_server_wirft_die_sicherung() -> void:
	for s in [2, 5]:
		seed(s)
		var bot := Bot.new(_garage(s), 60.0, &"ac")
		# Hitzewelle: jeder Tag am oberen Wetterrand, damit die Klima wirklich voll läuft
		bot.watch = func() -> void: bot.sim.weather_offset = 3.0
		bot.run()
		for line in bot.log:
			if "Klima" in line or "Sicherung" in line or "Umstecken" in line or "Angebot" in line:
				gut.p(line)
		gut.p("Seed %d mit Klima: Release %.1f h, Seed-Runde %.1f h, Sicherungen %d" % [s, bot.release_at, bot.seed_at, bot.trips])
		assert_lt(bot.ac_at, bot.seed_at, "Klima kommt vor der Seed-Runde")
		assert_between(bot.seed_at, SEED_MIN_H, SEED_MAX_H)


func _garage(s: int) -> Dictionary:
	return SimConfig.from_site(SimConfig.load_site(), s)
