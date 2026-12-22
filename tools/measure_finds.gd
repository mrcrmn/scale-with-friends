extends SceneTree
## Vergleicht die Kampagne mit und ohne Funde (Agent funde).

const Bot := preload("res://tests/unit/sim/finds_bot.gd")
const SETS := {
	"ohne": [],
	"1 Gank": ["gpu_blitzbyte"],
	"2 Gank": ["gpu_blitzbyte", "gpu_blitzbyte"],
	"4 Gank": ["gpu_blitzbyte", "gpu_blitzbyte", "gpu_blitzbyte", "gpu_blitzbyte"],
	"3 Gank + Hodler": ["gpu_blitzbyte", "gpu_blitzbyte", "gpu_blitzbyte", "gpu_hodler"],
	"4 T40": ["gpu_verdia", "gpu_verdia", "gpu_verdia", "gpu_verdia"],
}


func _init() -> void:
	for style: StringName in [&"slow", &"normal", &"skilled"]:
		for run: String in SETS.keys() + ["nur 3 Gank + Hodler", "nur 4 Gank"]:
			var name := run.trim_prefix("nur ")
			var sums := {}
			for s in range(1, 5):
				seed(s)
				var bot := Bot.new(SimConfig.from_site(SimConfig.load_site(), s), style, s)
				for id: String in SETS[name]:
					bot.finds.append({"item": StringName(id), "condition": 0.35})
				bot.stingy = run != name
				bot.run(70.0)
				var r := bot.report()
				for id: StringName in [&"release", &"seed", &"hall"]:
					sums[id] = float(sums.get(id, 0.0)) + float(r.at.get(id, 99.0)) / 4.0
				sums[&"gpu €"] = float(sums.get(&"gpu €", 0.0)) + float(bot.spent.get("gpu", 0.0)) / 4.0
				sums[&"server €"] = float(sums.get(&"server €", 0.0)) + float(bot.spent.get("server", 0.0)) / 4.0
				sums[&"min €"] = float(sums.get(&"min €", 0.0)) + float(r.min_cash) / 4.0
			print("%-8s %-16s %s" % [style, run, "  ".join(sums.keys().map(func(k: StringName) -> String: return "%s %.1f" % [k, sums[k]]))])
	quit()
