extends GutTest
## Tabelle des Balancing-Prüfers (tools/balance_check.gd): Mittelwerte, Vergleich, Leerlauf des Bots.

const Report := preload("res://tools/balance_report.gd")


func _row(s: int, release: float, seed_h := INF) -> Dictionary:
	var at := {"release": release}
	if not is_inf(seed_h):
		at["seed"] = seed_h
	return {"style": "normal", "seed": s, "at": at, "min_cash": -100.0 * s, "min_cash_h": 30.0, "broke_h": 0.0,
		"gap_h": 5.0, "gap_from": 1.0, "train_h": 14.0, "idle_h": 9.0, "idle_longest_h": 6.0, "idle_from": 8.0}


func test_mittlerer_wert() -> void:
	assert_eq(Report.median([3.0, 1.0, 2.0]), 2.0)
	assert_eq(Report.median([1.0, 2.0, 4.0, 3.0]), 2.5)
	assert_eq(Report.median([1.0, INF, INF]), INF, "meistens nicht erreicht")
	assert_eq(Report.median([]), INF)


func test_unterschied_zum_vergleichsstand() -> void:
	assert_eq(Report._change(20.0, 22.5), "+2.5")
	assert_eq(Report._change(20.0, 18.0), "-2")
	assert_eq(Report._change(20.0, 20.0), "=")
	assert_eq(Report._change(INF, 20.0), "neu")
	assert_eq(Report._change(20.0, INF), "fehlt")


func test_tabelle_zeigt_laeufe_mitte_und_aenderung() -> void:
	var lines := Report.table("normal", [_row(1, 20.0, 40.0), _row(2, 24.0)], [_row(1, 30.0, 40.0)])
	assert_eq(lines.size(), 8, "Titel, Kopf, zwei Läufe, Mitte, vorher, Änderung, Zusammenfassung")
	assert_string_contains(lines[3], "–", "nicht erreichte Meilensteine")
	assert_string_starts_with(lines[6], "Änderung")
	assert_string_contains(lines[6], "-8")
	assert_string_contains(lines[7], "-200 € (Seed 2")
	# Alle Spalten stehen untereinander
	for i in range(2, 7):
		assert_eq(lines[i].length(), lines[1].length(), lines[i])


## Der Bot selbst: Beim ersten Training entsteht Leerlauf, danach zählt nichts mehr dazu.
func test_leerlauf_im_ersten_training() -> void:
	seed(1)
	var bot := Report.IdleBot.new(SimConfig.from_site(SimConfig.load_site(), 1), &"normal", 1)
	bot.run(30.0)
	var r := Report.row_of("normal", 1, bot)
	assert_gt(r.train_h, 0.0)
	assert_between(r.idle_h, 0.0, r.train_h)
	assert_between(r.idle_longest_h, 0.0, r.idle_h)
	assert_true(r.at.has("release"))
	assert_lt(r.train_h, float(r.at.release), "zählt nur bis zum Release")
	assert_not_null(JSON.parse_string(JSON.stringify(r)), "geht als JSON vom Prozess zum Prüfer")
