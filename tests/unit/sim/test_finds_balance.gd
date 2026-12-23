extends GutTest
## Obergrenze der Schatzsuche: Alle Funde zusammen dürfen den Einkauf am Anfang nicht ersetzen. Der Bot
## spielt bis zum ersten Release, einmal ohne Funde, einmal mit, einmal kauft er vorher keine Grafikkarte.
## Wird hier etwas rot, sind die Funde zu gut geworden (FindPlan.FINDS, MAX_CE, MAX_VALUE).

const Bot := preload("res://tests/unit/sim/finds_bot.gd")
const SEEDS := [1, 2, 3]
const HOURS := 45.0


## Mittlere Stunde des ersten Releases und Ausgaben {release, gpu, server}.
func _play(style: StringName, with_finds: bool, stingy := false) -> Dictionary:
	var out := {"release": 0.0, "gpu": 0.0, "server": 0.0}
	for s: int in SEEDS:
		seed(s)
		var bot := Bot.new(SimConfig.from_site(SimConfig.load_site(), s), style, s)
		if with_finds:
			for id: StringName in FindPlan.FINDS:
				bot.finds.append({"item": FindPlan.FINDS[id].get("item", &""), "condition": FindPlan.FINDS[id].get("condition", 1.0), "cash": FindPlan.cash(id)})
		bot.stingy = stingy
		bot.run(HOURS)
		out.release += float(bot.at.get(&"release", HOURS)) / SEEDS.size()
		out.gpu += float(bot.spent.get("gpu", 0.0)) / SEEDS.size()
		out.server += float(bot.spent.get("server", 0.0)) / SEEDS.size()
	return out


func test_funde_ersetzen_den_einkauf_nicht() -> void:
	for style: StringName in [&"normal", &"skilled"]:
		var shop := _play(style, false)
		var both := _play(style, true)
		var only := _play(style, true, true)
		gut.p("%s: erster Release nach %.1f h gekauft, %.1f h gekauft und gefunden, %.1f h nur gefunden" % [style, shop.release, both.release, only.release])
		assert_lt(float(shop.release), HOURS, "%s: ohne Funde klappt der Start" % style)
		assert_gt(only.release, shop.release * 1.1, "%s: nur mit Funden dauert es deutlich länger als mit einer gekauften Karte" % style)
		assert_gt(both.release, shop.release * 0.85, "%s: Funde sind ein Zubrot, keine Abkürzung" % style)
		assert_gt(only.server, 0.0, "%s: einen Server braucht man immer" % style)
