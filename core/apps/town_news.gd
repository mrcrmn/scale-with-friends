class_name TownNews
extends EventNews
## Meldungen zum Stromverkauf (Ereignisse town_* aus PowerSales): Schlagzeilen im Lokalblatt, Dank und Sorgen
## der Nachbarn, Post vom Bürgermeister, dazu Leitung und Liefervertrag.

const MAYOR := "Mayor Butterworth"
## In welcher App die geschäftlichen Meldungen stehen
const APP := PhoneFeed.POWER

## Je Stufe beim Anstieg: [Schlagzeile, Text, Doris, Bürgermeister]; %s = Firma
const STAGE_UP := [
	[],
	["\"Is that AI in my toaster?\"",
		"A few streets now run on power from %s. The toast tastes the same, say most.",
		"Is it true that my kettle runs on your computers now? It whistles differently. I like it. Doris",
		"Good day! Mayor Butterworth, town hall, second door behind the ficus. You are selling us electricity, I hear. Splendid! I may call now and then with a small request. They are always small."],
	["Every fourth light bulb hums the same tune",
		"A quarter of the town depends on %s. There is a logo on the substation now. It is bigger than ours.",
		"The cat sleeps on the socket these days. She says the current is warmer. Thank you, I suppose. Doris",
		"We hung a few banners on the lanterns. Your colors, our lanterns. The council voted seven to two, and one of the two was asleep."],
	["Half the valley plugged into one startup, experts \"clear throats\"",
		"What happens if somebody at %s trips over the cable? The town hall has formed a working group. It meets by candlelight, to practice.",
		"The knitting club discussed what we do if you ever move away. We agreed that you may not. Doris",
		"Half the town! I practiced saying your company name in front of the mirror. Is it pronounced like it is spelled?"],
	["The whole valley is back on one plug",
		"%s supplies practically everybody again. The candles go back in the drawer, but not at the very back.",
		"Kettle, cat and television are all well. Welcome back. Doris",
		"All of it again! I slept through the night. In the light, by the way. I like it on."],
]
## Je Stufe, auf die es zurückgeht: [Schlagzeile, Text]
const STAGE_DOWN := [
	["The town learns to live without %s", "The old power company answered on the first ring. They had been waiting by the phone."],
	["Less power from %s, more board games", "Sales of batteries and dice are up. One of the two is causing arguments."],
	["\"It flickered, I swear\"", "%s sends less power than last week. The town hall counts candles, just in case."],
	["Nearly everybody still runs on %s", "The outer farms are back on the old supplier. The cows noticed first."],
]


func write() -> Dictionary:
	match e.type:
		&"town_first_power":
			return _good(APP, _t("The town is buying your power"),
				_t("%s flow into the valley and money flows back. Open the Power app to see the price.") % _kw("kw"))
		&"town_stage":
			return _stage()
		&"town_powered":
			feed.message(MAYOR, _t("Mayor"), t,
				_t("It is official: every single lamp in this valley is yours. Come to the town hall! There is a stage, a band of three and a very large switch. Nobody is allowed to touch it before you. I tried."))
			feed.message(PhoneFeed.NEIGHBOR, _t("Neighbor"), t, _t("I baked for the party. Forty muffins, all in your electric oven, so to speak. Doris"))
			return _note(PhoneFeed.NEWS, _paper() + _t("The whole valley runs on %s") % _str("company"),
				_t("From a garage to every socket in town. The party is on the town hall square."), PhoneFeed.GOOD, true, MAYOR)
		&"town_switch":
			feed.message(MAYOR, _t("Mayor"), t, _t("What a night. The switch stays where it is, forever. Please, please never flip it back."))
			return _good(PhoneFeed.NEWS, _paper() + _t("Valley celebrates, switch \"surprisingly heavy\""),
				_t("%s turned on the lights. They were already on, but nobody minded.") % _str("company"), false)
		&"town_plea":
			feed.message(MAYOR, _t("Mayor"), t, _t(_str("text")))
			var title := _t("The mayor is calling: %s") % _t(_str("title"))
			var body := _t("You have %s to answer in the Power app.") % _duration("answer_h")
			return _note(APP, title, body, PhoneFeed.WARN if _flag("urgent") else PhoneFeed.INFO, true, MAYOR)
		&"town_answer":
			if _str("reply") != "":
				feed.reply(MAYOR, _t(_str("reply")), t)
			feed.message(MAYOR, _t("Mayor"), t, _t(_str("text")))
			if StringName(e.get("answer", &"")) == PowerMarket.SILENT:
				return _info(APP, _t("The mayor gave up calling"), _t("The town will remember it for a little while."), false, MAYOR)
			return {}
		&"town_contract":
			return _good(APP, _t("Power contract signed"),
				_t("%s around the clock for %s. If you deliver less, it costs you.") % [_kw("kw"), _price("price")], false)
		&"town_contract_end":
			return _info(APP, _t("Power contract cancelled"), _t("You sell at the daily price again. The town is a little hurt."), false)
		&"town_short":
			return _warn(APP, _t("The town is short of power"), _t("%s are missing from your contract. Send more, or it gets expensive.") % _kw("gap_kw"))
		&"town_penalty":
			return _alert(PhoneFeed.BANK, _t("Contract penalty: %s") % _money("penalty"),
				_t("The town got only %s of the promised power. Strike %d of %d.") % [_percent("served"), _int("strikes"), _int("max")])
		&"town_contract_lost":
			feed.message(MAYOR, _t("Mayor"), t, _t("I had to cancel the contract. The council was very loud, and it was very dark."))
			return _alert(APP, _t("The town cancelled your power contract"),
				_t("Ask again in %s. You can still sell at the daily price.") % _duration("hours"))
		&"town_line_ordered":
			return _info(APP, _t("Thicker cable ordered"), _t("%s to the town, ready in %s.") % [_kw("kw"), _duration("hours")], false)
		&"town_line_ready":
			return _good(APP, _t("New line to the town is live"), _t("You can sell up to %s now.") % _kw("kw"))
	return {}


func _stage() -> Dictionary:
	var stage := _int("stage")
	var firm := _str("company")
	if not _flag("up"):
		var down: Array = STAGE_DOWN[clampi(stage, 0, STAGE_DOWN.size() - 1)]
		return _info(PhoneFeed.NEWS, _paper() + _fill(_t(down[0]), firm), _fill(_t(down[1]), firm), false)
	if _flag("first") and stage >= PowerMarket.ALL_OF_IT:
		return {}   # das erzählt town_powered
	var up: Array = STAGE_UP[clampi(stage, 1, STAGE_UP.size() - 1)]
	# Wer zum zweiten Mal auf dieselbe Stufe kommt, bekommt nur die Schlagzeile
	if _flag("first") or stage >= PowerMarket.ALL_OF_IT:
		feed.message(PhoneFeed.NEIGHBOR, _t("Neighbor"), t, _t(up[2]))
		feed.message(MAYOR, _t("Mayor"), t, _t(up[3]))
	return _good(PhoneFeed.NEWS, _paper() + _t(up[0]), _fill(_t(up[1]), firm))


func _kw(key: String) -> String:
	return Fmt.kw(float(e.get(key, 0.0)))


func _price(key: String) -> String:
	return _t("%s/kWh") % Fmt.price(float(e.get(key, 0.0)))
