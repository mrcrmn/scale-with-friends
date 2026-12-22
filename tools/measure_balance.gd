extends SceneTree
## Misst die Wirtschaft mit dem Kampagnen-Bot, ohne Fenster:
## Godot --headless --path . -s tools/measure_balance.gd -- --style normal --seeds 1-4 --hours 400
## Weitere Schalter: --log (Ablauf des ersten Laufs), --curve <h> (Stand alle h Stunden), --miner, --no-racks,
## --waste <€> (früh verpulvertes Geld), --drag <faktor> (alles dauert länger), --minors-from <h>,
## --green (Solarfeld, Windräder und Batterien nach der Series A),
## --json <pfad> (Kennzahlen als JSON-Zeilen), --sell <h>:<kW>,… (ab dann so viel Überschuss an die Stadt, z. B. 110:200,350:2500).

const Bot := preload("res://tests/unit/sim/campaign_bot.gd")


func _init() -> void:
	var a := _args()
	var span := String(a.get("seeds", "1-3")).split("-")
	var hours := float(a.get("hours", "400"))
	for style: String in String(a.get("style", "normal")).split(","):
		for s in range(int(span[0]), int(span[span.size() - 1]) + 1):
			var t0 := Time.get_ticks_msec()
			var bot := run_one(StringName(style), s, hours, a)
			_print(style, s, bot, Time.get_ticks_msec() - t0)
			if a.has("json"):
				_append(String(a.json), style, s, bot)
			if a.has("log"):
				print("\n".join(bot.log))
				a.erase("log")
			if a.has("debug"):
				print("unterwegs ", bot._coming, " frei ", bot._free_slots(), " HE ", bot._units_free(&"hall"), " offen ", bot._queue.size(),
					" will ", bot._wanted_ce(bot.sim.stats()), " Bestellungen ", bot.sim.orders.open_orders().size(), " Rückstand ", bot.backlog(),
					" Server ", bot._servers.values().map(func(x: Dictionary) -> String: return "%s %d/%d" % [x.site, x.used, x.slots]))
			if a.has("curve"):
				_curve(bot, float(a.curve))
	quit()


func run_one(style: StringName, s: int, hours: float, a: Dictionary) -> Bot:
	seed(s)
	var config := SimConfig.from_site(SimConfig.load_site(), s)
	var bot := Bot.new(config, style, s)
	bot.verbose = a.has("log")
	bot.miner = a.has("miner")
	bot.use_racks = not a.has("no-racks")
	bot.green = a.has("green")
	bot.waste = float(a.get("waste", "0"))
	bot.waste_after = StringName(a.get("waste-after", ""))
	bot.drag = float(a.get("drag", "1"))
	bot.minors_from = float(a.get("minors-from", "0"))
	for part: String in String(a.get("sell", "")).split(",", false):
		var kw := float(part.get_slice(":", 1))
		bot.later(float(part.get_slice(":", 0)), "%.0f kW für die Stadt" % kw, func() -> void:
			PowerSales.force_surplus(bot.sim, kw)
			var m := bot.sim.power_market          # dazu der größte Vertrag, der sicher zu halten ist
			var safe := m.contract_sizes.filter(func(size: float) -> bool: return size <= kw * 0.8)
			if not safe.is_empty():
				m.cancel_contract()
				m.sign_contract(safe.back(), bot.sim.time_h))
	bot.run(hours)
	if a.has("sell"):
		var m := bot.sim.power_market
		print("        Strom: %.0f kW für %.0f €/Tag, Anteil der Stadt %.0f %%, Stufe %d, Vertrauen %.2f, zusammen %.0f MWh" % [
			m.sold_kw, m.income_h * 24.0 * GameSim.ECON_SCALE, m.share * 100.0, m.stage, m.trust, m.sold_kwh / 1000.0])
	return bot


func _print(style: String, s: int, bot: Bot, ms: int) -> void:
	var r := bot.report()
	var ms_text := " ".join(Bot.MILESTONES.map(func(id: StringName) -> String:
		return "%s %s" % [id, "%.0f" % r.at[id] if r.at.has(id) else "–"]))
	var ratio := " ".join(r.ratio.keys().map(func(p: StringName) -> String:
		return "%s %.0f/%.0f%%" % [p, r.ratio[p].ref * 100.0, r.ratio[p].front * 100.0]))
	print("%-7s %2d | %s | min q/ref,q/Spitze: %s | min € %.0f Schulden %.0f h pleite %.0f h | Lücke %.0f h ab %.0f, groß %.0f h ab %.0f | Ende: %.0f € %.0f CE Q%.0f MRR %.0f %d Firmen | %d ms" % [
		style, s, ms_text, ratio, r.min_cash, r.debt_h, r.longest_broke_h, r.gap.h, r.gap.from, r.big_gap.h, r.big_gap.from,
		r.last.cash, r.last.ce, r.last.q, r.last.mrr, r.last.clients, ms])
	for id: StringName in [&"grid_tight", &"grid_overload"]:
		print("        %s: %s" % [id, "%d× ab %.0f h" % [r.counts[id], r.at[id]] if r.at.has(id) else "nie"])


func _curve(bot: Bot, every: float) -> void:
	var next := 0.0
	for s: Dictionary in bot.samples:
		if s.t < next:
			continue
		next += every
		print("   %4.0f h %9.0f € +%7.0f −%7.0f | %5.0f CE (Tr %4.0f, frei %4.0f, Bed. %4.0f) %4.0f kW %2.0f° | Q %5.1f Ref %5.1f (%3.0f%%) Spitze %5.1f (%3.0f%%) | %5.0f Nutzer Svc %3.0f%% | %2d Firmen MRR %7.0f | RP/h %.1f" % [
			s.t, s.cash, s.rev, s.cost, s.ce, s.train, s.idle, s.demand, s.kw, s.temp, s.q, s.ref, 100.0 * s.q / s.ref, s.front, 100.0 * s.q / s.front,
			s.users, s.service * 100.0, s.clients, s.mrr, s.rp])


func _append(path: String, style: String, s: int, bot: Bot) -> void:
	var f := FileAccess.open(path, FileAccess.READ_WRITE if FileAccess.file_exists(path) else FileAccess.WRITE)
	f.seek_end()
	var r := bot.report()
	r.style = style
	r.seed = s
	f.store_line(JSON.stringify(r))


func _args() -> Dictionary:
	var out := {}
	var key := ""
	for x in OS.get_cmdline_user_args():
		if x.begins_with("--"):
			key = x.trim_prefix("--")
			out[key] = ""
		elif key != "":
			out[key] = x
	return out
