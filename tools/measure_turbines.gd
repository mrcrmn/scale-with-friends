extends SceneTree
## Misst, was die Gasturbinen der Wirtschaft bringen: derselbe Lauf des Kampagnen-Bots ohne Turbinen, mit
## ihnen als Brücke bis zum Netzausbau und auf die faule Art (nie ausbauen, nie zurückgeben).
## Godot --headless --path . -s tools/measure_turbines.gd -- --style normal --seed 1 --hours 760

const Bot := preload("res://tests/unit/sim/turbine_bot.gd")
const WAYS: Array[String] = ["ohne", "Brücke", "faul"]


func _init() -> void:
	var a := {"style": "normal", "seed": "1", "hours": "760"}
	var args := OS.get_cmdline_user_args()
	for i in range(0, args.size() - 1, 2):
		a[args[i].trim_prefix("--")] = args[i + 1]
	for way in WAYS.size():
		var s := int(a.seed)
		seed(s)
		var bot := Bot.new(SimConfig.from_site(SimConfig.load_site(), s), StringName(a.style), s)
		bot.use_turbines = way > 0
		bot.keep_forever = way == 2
		bot.run(float(a.hours))
		var broke := bot.samples.filter(func(x: Dictionary) -> bool: return x.available <= 0.0).map(func(x: Dictionary) -> int: return int(x.t))
		print("%-7s %-7s | Rechenzentrum ab %.0f h | gemietet %d, gelaufen %.0f h, Sprit %.0f € | Mittel %.0f CE | Überschuss %.0f € | zahlungsunfähig %.1f h %s, davon mit Turbine %.1f h" % [
			a.style, WAYS[way], bot.at.get(&"datacenter", -1.0), bot.hired, bot.turbine_h, bot.fuel_cost, bot.mean_ce(), bot.earned_since_datacenter(),
			broke.size() * Bot.SAMPLE_H, "(%d–%d h)" % [broke.min(), broke.max()] if not broke.is_empty() else "", bot.broke_with_turbine_h])
	quit()
