extends GutTest
## Wächter fürs Balancing: Der Kampagnen-Bot spielt den ganzen Bogen von der Garage bis v2 mit den echten
## Spieldaten. Hier fällt auf, wenn eine Zahl jemanden abhängt, in die Pleite treibt oder das Rennen
## gegen die Konkurrenz entscheidet, bevor es angefangen hat. Kurven und viele Seeds misst
## tools/measure_balance.gd; die Grenzen unten liegen mit Luft über den dort gemessenen schlechtesten Läufen.

const Bot := preload("res://tests/unit/sim/campaign_bot.gd")

## Späteste Stunde je Meilenstein (20 Spielstunden sind gut eine Viertelstunde, 24 ein Spieltag)
const LATEST := {
	&"slow": {&"release": 50.0, &"seed": 90.0, &"hall": 96.0, &"v1": 190.0, &"series_a": 225.0},
	&"normal": {&"release": 28.0, &"seed": 62.0, &"hall": 66.0, &"v1": 155.0, &"series_a": 160.0, &"v2": 220.0},
	&"skilled": {&"release": 20.0, &"seed": 48.0, &"hall": 50.0, &"v1": 125.0, &"series_a": 125.0, &"v2": 185.0},
}
## So weit darf das eigene Modell hinter der Konkurrenz liegen (Anteil an rivals.ref_quality)
const WORST_RATIO := {&"garage": 0.5, &"startup": 0.9, &"v1": 1.0, &"v2": 1.0}
## Längste Zeit ohne jeden spürbaren Fortschritt bis zur Series A
const LONGEST_GAP_H := 24.0


func test_langsame_gruppe_kommt_ueberall_an() -> void:
	_check(&"slow", 1, 240.0)


func test_normale_gruppe_waechst_stetig() -> void:
	_check(&"normal", 1, 225.0)


func test_geuebte_gruppe_wird_belohnt() -> void:
	var skilled := _check(&"skilled", 1, 190.0)
	var slow := _play(&"slow", 1, 80.0)
	assert_lt(float(skilled.at.seed), float(slow.at.get(&"seed", INF)) * 0.75, "Können bringt einen deutlichen Vorsprung")


## Wer früh sein Geld verpulvert, verliert Zeit, aber nicht das Spiel.
func test_frueher_fehlkauf_ist_kein_ende() -> void:
	var r := _play(&"slow", 1, 140.0, func(bot: Bot) -> void: bot.waste = 12000.0)
	assert_true(r.at.has(&"seed"), "nach 12 000 € Fehlkauf trotzdem zur Seed-Runde")
	assert_lt(float(r.longest_broke_h), 12.0, "nicht länger als einen halben Tag zahlungsunfähig")


## Leere Kasse direkt nach dem Umzug war einmal eine Sackgasse.
func test_leere_kasse_nach_dem_umzug_ist_kein_ende() -> void:
	var r := _play(&"slow", 1, 330.0, func(bot: Bot) -> void:
		bot.waste = 400000.0
		bot.waste_after = &"hall")
	assert_true(r.at.has(&"series_a"), "trotz leerer Kasse bis zur Series A")
	assert_lt(float(r.longest_broke_h), 24.0)


## Platz 1 ist erreichbar, aber kein Ruhekissen: Die Konkurrenz zieht nach.
func test_platz_eins_muss_verteidigt_werden() -> void:
	var r := _check(&"normal", 3, 320.0)
	assert_gt(float(r.ratio[&"v2"].lead_h), 0.0, "mit v2 kommt man an die Spitze")
	assert_lt(float(r.last.q) / float(r.last.front), 1.3, "niemand enteilt der Konkurrenz für immer")


## Das Rechenzentrum ist teuer, trägt sich aber: danach wächst der Umsatz weiter, statt die Kasse zu leeren.
func test_rechenzentrum_lohnt_sich() -> void:
	var r := _play(&"normal", 1, 480.0)
	assert_lt(float(r.at.get(&"datacenter", INF)), 400.0, "gebaut")
	assert_lt(float(r.at.get(&"v4", INF)), 480.0, "v4 trainiert")
	assert_eq(float(r.broke_h), 0.0, "nie zahlungsunfähig")


func _check(style: StringName, s: int, hours: float) -> Dictionary:
	var r := _play(style, s, hours)
	var who := "%s, Seed %d" % [style, s]
	for id: StringName in LATEST[style]:
		assert_lt(float(r.at.get(id, INF)), float(LATEST[style][id]), "%s: %s rechtzeitig" % [who, id])
	for phase: StringName in r.ratio:
		assert_gt(float(r.ratio[phase].ref), float(WORST_RATIO[phase]), "%s: nicht abgehängt (%s)" % [who, phase])
	assert_eq(float(r.broke_h), 0.0, "%s: nie zahlungsunfähig" % who)
	if float(r.gap.from) < float(r.at.get(&"series_a", 0.0)):
		assert_lt(float(r.gap.h), LONGEST_GAP_H, "%s: höchstens ein Spieltag ohne Fortschritt" % who)
	return r


func _play(style: StringName, s: int, hours: float, setup := Callable()) -> Dictionary:
	seed(s)
	var bot := Bot.new(SimConfig.from_site(SimConfig.load_site(), s), style, s)
	if setup.is_valid():
		setup.call(bot)
	bot.run(hours)
	var r := bot.report()
	gut.p("%s %d: %s | Lücke %.0f h ab %.0f h, min %.0f €, pleite %.0f h | Q %.0f gegen %.0f" % [style, s,
		", ".join(r.at.keys().map(func(id: StringName) -> String: return "%s %.0f" % [id, r.at[id]])),
		r.gap.h, r.gap.from, r.min_cash, r.longest_broke_h, r.last.q, r.last.front])
	return r
