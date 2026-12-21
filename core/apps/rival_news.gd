class_name RivalNews
extends EventNews
## Schlagzeilen über die anderen Labs (Ereignisse rival_* aus RivalMarket).

## Schlagzeilen der Konkurrenz (Varianten je RivalMarket.TEASERS bzw. DRAMAS); %s = Firma, Modell
const TEASERS := [
	"%s teases %s: \"We have seen things.\"",
	"%s posts a single cryptic emoji. Analysts say %s is close.",
	"Leaked memo: %s calls %s \"basically sentient on Tuesdays\"",
	"%s raises another round to make %s \"even more inevitable\"",
]
const DRAMAS := [
	"%s board fires its CEO, rehires them by lunch",
	"%s board meeting ends in a group chat walkout",
	"%s safety team quits to found a safety team",
]
## Sicherheits-Lab: verweigerte Anfragen (%s = Modell) mit Erklärung
const REFUSALS := [
	["%s declines to summarize a lasagna recipe", "Cites \"knife-adjacent risk\" in a 3,000-word essay on kitchen responsibility."],
	["%s refuses to kill a stuck Python process", "Offers a gentle reflection on the value of all processes instead."],
	["%s won't write a birthday poem", "Attaches a 12-page paper on the ethics of surprise parties."],
	["%s asks for consent before autocompleting", "Enterprise customers report 40% fewer typos and 900% more dialog boxes."],
]
## Sicherheits-Lab: Release-Pause (%s = Firma, Modell)
const PAUSES := [
	"%s pauses %s for one more safety review",
	"%s delays %s: \"Not until we fully understand it.\"",
]
## Milliardärs-Lab: Kurznachrichten des Besitzers zum laufenden Release (%s = Firma, Modell)
const POSTS := [
	["%s owner: \"%s is going to be insane, trust me\"", "Posted between two memes. Still no date."],
	["%s owner polls followers on when %s should ship", "The option \"yesterday\" is winning."],
	["%s owner promises %s will be \"maximally based\"", "Investors nod. Nobody knows what it means."],
]
## Milliardärs-Lab: Skandale des frechen Modells (%s = Modell)
const SCANDALS := [
	"%s roasts a senator's haircut on live TV",
	"%s in \"fun mode\" tells customers to try a competitor",
	"%s rates its owner's posts 3 out of 10",
	"%s leaks its system prompt. It just says \"be edgy\".",
]


func write() -> Dictionary:
	match e.type:
		&"rival_announced":
			return _info(PhoneFeed.NEWS, _t("%s announces %s") % [_str("name"), _str("model")],
				_t("Promises a score of %d \"and a new era for humanity\". No date given.") % _int("promised"), false)
		&"rival_hype":
			return _info(PhoneFeed.NEWS, _t(_variant(TEASERS)) % [_str("name"), _str("model")],
				_t("Still no release date."), false)
		&"rival_drama":
			return _info(PhoneFeed.NEWS, _t(_variant(DRAMAS)) % _str("name"),
				_t("%s slips by about %s.") % [_str("model"), _duration("delay_h")])
		&"rival_released":
			var rname := _str("name")
			var model := _str("model")
			var q := _int("quality")
			if StringName(e.get("strategy", &"")) == RivalMarket.SAFETY:
				return _warn(PhoneFeed.NEWS, _t("%s quietly ships %s") % [rname, model],
					_t("Score %d. Comes with a %d-page system card nobody will read.") % [q, _int("pages")])
			if StringName(e.get("strategy", &"")) == RivalMarket.EDGY:
				return _warn(PhoneFeed.NEWS, _t("%s ships %s, sort of") % [rname, model],
					_t("Score %d. Promised %d. The owner calls it \"the best AI on Earth\" anyway.") % [q, _int("promised")])
			if _flag("shock"):
				feed.message(PhoneFeed.REPORTER, _t("Press"), t, _t("Quick one: %s just dropped %s, reportedly trained for the price of a used hatchback. Is your lab worried?")
					% [rname, model])
				return _alert(PhoneFeed.NEWS, _t("Market shock: %s drops %s") % [rname, model],
					_t("Score %d at bargain prices, out of nowhere. Customers are trying it right away.") % q)
			return _warn(PhoneFeed.NEWS, _t("%s ships %s") % [rname, model],
				_t("Score %d. Promised %d. \"Close enough,\" says the keynote.") % [q, _int("promised")])
		&"rival_price_cut":
			return _warn(PhoneFeed.NEWS, _t("%s cuts prices") % _str("name"),
				_t("Subscriptions now %s a month. The price war is on.") % Fmt.price(float(e.get("sub", 0.0))))
		&"rival_refusal":
			var pick: Array = _variant(REFUSALS)
			return _info(PhoneFeed.NEWS, _t(pick[0]) % _str("model"), _t(pick[1]), false)
		&"rival_safety_pause":
			return _info(PhoneFeed.NEWS, _t(_variant(PAUSES)) % [_str("name"), _str("model")],
				_t("Now expected in about %s. The team is drafting a policy about policies.") % _duration("delay_h"), false)
		&"rival_post":
			if _flag("fresh"):
				return _info(PhoneFeed.NEWS, _t("%s owner announces %s in a 3 a.m. post") % [_str("name"), _str("model")],
					_t("Promises a score of %d, \"way better than everyone else\". \"Soon\" has meant anything from a day to a year.")
					% _int("promised"), false)
			var pick: Array = _variant(POSTS)
			return _info(PhoneFeed.NEWS, _t(pick[0]) % [_str("name"), _str("model")], _t(pick[1]), false)
		&"rival_scandal":
			return _info(PhoneFeed.NEWS, _t(_variant(SCANDALS)) % _str("model"),
				_t("%s apologizes, sort of. Some customers drift to safer labs.") % _str("name"))
		&"rival_gpu_buyout":
			if _flag("all"):
				return _warn(PhoneFeed.DELIVERIES, _t("%s buys every GPU in town") % _str("name"),
					_t("%d GPUs gone. The owner wanted the biggest cluster on Earth. Stock refills tomorrow.") % _int("count"), false)
			return _warn(PhoneFeed.DELIVERIES, _t("%s buys up GPUs") % _str("name"),
				_t("%d GPUs vanished from the shops. Stock refills tomorrow.") % _int("count"), false)
	return {}
