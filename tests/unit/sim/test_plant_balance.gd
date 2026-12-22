extends GutTest
## Wächter für Preis und Bauzeit des Kernkraftwerks: Der Kampagnen-Bot spielt bis hinter das Rechenzentrum,
## einmal mit und einmal ohne Kraftwerk. Es soll ein Ziel für die Zeit danach sein: nicht sofort bezahlbar,
## aber auch keine Durststrecke, und es darf niemanden in die Pleite treiben.

const Bot := preload("res://tests/unit/sim/plant_bot.gd")
const HOURS := 600.0


func test_ziel_nach_dem_rechenzentrum() -> void:
	var bot := _play(true)
	var r := bot.report()
	assert_true(r.at.has(&"datacenter") and r.at.has(&"plant_online"), "gebaut und am Netz: %s" % [r.at])
	if not r.at.has(&"plant_online"):
		return
	var after := float(r.at.plant_online) - float(r.at.datacenter)
	gut.p("Rechenzentrum %.0f h, Kauf %.0f h, Baustelle %.0f h, bereit %.0f h, am Netz %.0f h, Kasse mindestens %.0f €" % [
		r.at.datacenter, r.at.plant, r.at.plant_building, r.at.plant_ready, r.at.plant_online, r.min_cash])
	assert_between(after, 24.0 * 4.0, 24.0 * 9.0, "4 bis 9 Spieltage nach dem Rechenzentrum")
	assert_eq(float(r.broke_h), 0.0, "nie zahlungsunfähig")
	assert_eq(int(r.counts.get(&"plant_scram", 0)), 1, "die Notabschaltung kostet nur Zeit")
	assert_gt(bot.sim.sources.own_kw, 9999.0)
	# Zweiter Lauf ohne Kraftwerk: Der Kauf wirft die Firma nicht zurück
	var plain := _play(false).report()
	assert_gt(float(r.last.mrr), float(plain.last.mrr) * 0.75, "das Geschäft läuft weiter")


func _play(with_plant: bool) -> Bot:
	seed(1)
	var bot := Bot.new(SimConfig.from_site(SimConfig.load_site(), 1), &"normal", 1)
	bot.plant_on = with_plant
	bot.run(HOURS)
	return bot
