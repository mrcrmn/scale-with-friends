class_name PhoneFeed
extends RefCounted
## Benachrichtigungen und Nachrichten fürs Telefon (und die Nachrichten-App des Laptops).
## Wandelt Simulations-Ereignisse in englische Push-Meldungen und Chat-Nachrichten um.
## Jeder Spieler hat seinen eigenen Gelesen-Stand; die Meldungen selbst sind für alle gleich.
##
## Meldung: {"id", "t", "app", "title", "body", "level", "buzz", "read", "thread"}
## Nachricht: {"id", "t", "from", "text", "mine"} in threads[contact]

const MAX_ITEMS := 60
const MAX_MESSAGES := 40

## Apps, zu denen eine Meldung führt
const BANK := &"bank"
const DELIVERIES := &"deliveries"
const COMPUTE := &"compute"
const PRICING := &"pricing"
const TEAM := &"team"
const RESEARCH := &"research"
const MESSAGES := &"messages"
const STATUS := &"status"
const NEWS := &"news"
const SITES := &"sites"
const CLIENTS := &"clients"

const INFO := &"info"
const GOOD := &"good"
const WARN := &"warn"
const ALERT := &"alert"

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

## Feste Absender für Nachrichten
const SUPPLIER := "Compuzon Support"
const REPORTER := "Byte Gazette"
const REALTOR := "Brick & Mortgage Lettings"
## Nachbarin aus dem Haus nebenan und die Lokalzeitung (Fußabdruck)
const NEIGHBOR := "Doris (No. 42)"
const LOCAL_PAPER := "Cul-de-Sac Courier"

## Je Fußabdruck-Stufe beim Anstieg: [Schlagzeile, Text mit %s = Standort, Nachricht der Nachbarin]
const NEIGHBOR_UP := [
	[],
	["Startup in a garage, neighbors \"curious\"",
		"A friendly note is taped next to the door of %s. It mentions \"the humming\" three times.",
		"Hello! Just wondering what the humming is. My cat hasn't slept since Tuesday. Warm regards, Doris"],
	["\"My kid dreams in 50 Hz\"",
		"Neighbors put up signs near %s. Acceptance is dropping.",
		"Doris again. The street has a group chat now. You are the only topic."],
	["Residents protest outside %s",
		"A small crowd with homemade signs. They brought a thermos. They plan to stay.",
		"We're outside. Bring earplugs or come talk. We have tea. Doris"],
]

var items: Array = []
## contact → {"name", "role", "messages": [...], "unread": int}
var threads := {}
var _next_id := 1


static func _t(key: String) -> String:
	return Fmt.t(key)


## Verarbeitet Ereignisse aus GameSim.take_events(). Gibt die neuen Meldungen zurück
## (für Vibration und Einblendung).
func push_events(events: Array) -> Array:
	var fresh: Array = []
	for e: Dictionary in events:
		var n := from_event(e)
		if n.is_empty():
			continue
		fresh.append(_add(n))
	return fresh


## Eine Meldung aus einem Ereignis; leer, wenn das Ereignis keine Meldung wert ist.
## Nachrichten-Ereignisse legen zusätzlich eine Chat-Nachricht an.
func from_event(e: Dictionary) -> Dictionary:
	var t := float(e.get("t", 0.0))
	match e.get("type", &""):
		&"breaker_tripped":
			if bool(e.get("blackout", false)):
				return {}  # die Meldung blackout fasst alle Standorte zusammen
			var c := int(e.get("circuit", -1))
			var what := _t("Main breaker") if c < 0 else _t("Circuit %d") % (c + 1)
			if _away(e):
				return _n(t, STATUS, _t("Breaker tripped: %s") % _t(String(e.get("site_name", ""))),
					_t("%s is out. Reset it at the fuse box there.") % what, ALERT)
			return _n(t, STATUS, _t("Breaker tripped"), _t("%s is out. Reset it at the fuse box.") % what, ALERT)
		&"overheat":
			var temp := Fmt.temp(float(e.get("temp", 0.0)))
			if _away(e):
				return _n(t, STATUS, _t("Overheating: %s") % _t(String(e.get("site_name", ""))),
					_t("%s inside. GPUs are throttling. Open the door there or add cooling.") % temp, ALERT)
			return _n(t, STATUS, _t("Server room overheating"),
				_t("%s inside. GPUs are throttling. Open the door or add cooling.") % temp, ALERT)
		&"site_available":
			var name := _t(String(e.get("name", "")))
			_message(REALTOR, _t("Realtor"), t,
				_t("Congrats on the funding! %s just opened up: %s a month, %s deposit. More power, more racks, still no windows. Keys are waiting.")
				% [name, Fmt.money(float(e.get("rent_month", 0.0))), Fmt.money(float(e.get("deposit", 0.0)))])
			return _n(t, SITES, _t("%s for rent") % name, _t("Open Property on the laptop to sign."), INFO, true, REALTOR)
		&"site_rented":
			return _n(t, SITES, _t("%s is yours") % _t(String(e.get("name", ""))),
				_t("The door is unlocked. Drive your servers over or buy new ones for it."), GOOD)
		&"cooled_down":
			return _n(t, STATUS, _t("Temperature back to normal"), _t("GPUs run at full speed again."), GOOD, false)
		&"gpu_failed":
			return _n(t, STATUS, _t("GPU failure"), _t("A GPU stopped working. Swap it out in the rack."), ALERT)
		&"overdrawn":
			return _n(t, BANK, _t("Account overdrawn"), _t("You are running on credit now. Interest applies."), WARN)
		&"order_placed":
			var o: Dictionary = e.get("order", {})
			if float(o.get("total", 1.0)) <= 0.0:
				return _n(t, DELIVERIES, _t("Replacement on its way"), _order_title(o), INFO, false)
			return _n(t, DELIVERIES, _t("Order placed"), _order_title(o), INFO, false)
		&"order_delayed":
			var o: Dictionary = e.get("order", {})
			_message(SUPPLIER, _t("Delivery"), t, _t("Sorry! Your order \"%s\" is delayed by about %s. We apologise for any inconvenience.")
				% [_order_title(o), Fmt.duration(float(o.get("delay_h", 0.0)))])
			return _n(t, DELIVERIES, _t("Delivery delayed"), _t("%s is running late.") % _order_title(o), WARN)
		&"order_arrived":
			var o: Dictionary = e.get("order", {})
			if o.get("kind", &"paket") == &"abholung":
				return _n(t, DELIVERIES, _t("Ready for pickup"),
					_t("%s is waiting at %s. Take the car.") % [_order_title(o), o.get("shop", "")], GOOD)
			return _n(t, DELIVERIES, _t("Package at the door"), _t("%s just arrived.") % _order_title(o), GOOD)
		&"training_started":
			var tname := String(e.get("name", ""))
			return _n(t, COMPUTE, _t("Training started: %s") % tname if tname != "" else _t("Training started"),
				_t("Give it training compute to make progress."), INFO, false)
		&"checkpoint":
			var p := int(e.get("percent", 0))
			var body := _t("Checkpoint quality %d.") % roundi(float(e.get("quality", 0.0)))
			if p >= 50:
				body += " " + _t("Ready to release.")
			return _n(t, COMPUTE, _t("Training at %d%%") % p, body, GOOD if p >= 50 else INFO, p >= 50)
		&"training_done":
			return _n(t, COMPUTE, _t("Training finished"),
				_t("Final quality %d. Release it from the Compute app.") % roundi(float(e.get("quality", 0.0))), GOOD)
		&"model_released":
			var first := bool(e.get("first", false))
			var mname := String(e.get("name", ""))
			var title := _t("Your model is live!")
			if not first:
				title = (_t("%s is live: new generation!") if bool(e.get("major", false)) else _t("%s is live")) % mname
			var company := String(e.get("company", ""))
			if first and company != "" and mname != "":
				# Die erste Veröffentlichung schafft es sogar in die Lokalzeitung
				_add(_n(t, NEWS, _t(LOCAL_PAPER) + ": " + _t("%s releases %s from a garage") % [company, mname],
					_t("\"We are basically a frontier lab now,\" says the founder, standing next to a lawnmower."), INFO, false))
			return _n(t, PRICING, title,
				_t("Quality %d. Watch users and set your prices.") % roundi(float(e.get("quality", 0.0))), GOOD)
		&"rebrand":
			return _n(t, NEWS, _t(LOCAL_PAPER) + ": " + _t("%s is now %s") % [e.get("old", ""), e.get("name", "")],
				_t("New name, new colors, same garage. Signs and car are already repainted."), INFO, false)
		&"training_rollback":
			var why := _t("A GPU failed") if e.get("reason", &"") == &"gpu" else _t("The power went out")
			var body := _t("%s. Training rolled back to the last save at %s.") % [why, Fmt.percent(float(e.get("saved", 0.0)))]
			if bool(e.get("evaluation", false)):
				body = _t("%s. The evaluation has to start over.") % why
			return _n(t, COMPUTE, _t("Progress lost: %s") % Fmt.percent(float(e.get("lost", 0.0))), body, WARN)
		&"evaluation_started":
			return _n(t, COMPUTE, _t("Evaluation started"), _t("Training pauses while the checkpoint is tested."), INFO, false)
		&"evaluation_done":
			if bool(e.get("found", false)):
				return _n(t, COMPUTE, _t("Evaluation found a flaw"), _t("Patched before release. Small quality cost."), WARN)
			return _n(t, COMPUTE, _t("Evaluation passed"), _t("No flaws found. Safe to release."), GOOD)
		&"release_scandal":
			var sname := String(e.get("name", ""))
			_message(REPORTER, _t("Press"), t, _t("Hi, we're running a story on %s confidently calling the moon a cheese wheel. Any comment before we publish?") % sname)
			return _n(t, PRICING, _t("Scandal: %s misbehaves") % sname,
				_t("An untested flaw went live. Users are leaving and trust is down for a while."), ALERT)
		&"research_done":
			return _n(t, RESEARCH, _t("Research done: %s") % String(e.get("name", "")),
				_t("Pick the next topic in the Research app."), GOOD)
		&"candidate_available":
			var c: Dictionary = e.get("candidate", {})
			var name := String(c.get("name", "?"))
			if bool(e.get("conference", false)):
				_message(name, _t("Candidate"), t, _t("Hi! We met at the Neural Nonsense Summit, the one with the tote bags. I'd love to join. Salary: %s a month.")
					% Fmt.money(float(c.get("salary", 0.0))))
			else:
				_message(name, _t("Candidate"), t, _t("Hey! Heard you're building an AI startup in a garage. I'd love to join. Salary: %s a month.")
					% Fmt.money(float(c.get("salary", 0.0))))
			return _n(t, TEAM, _t("%s wants to join") % name, _t("Check the Team app."), INFO, true, name)
		&"hired":
			return _n(t, TEAM, _t("%s joined the team") % String(e.get("name", "")), _t("Research gets faster."), GOOD, false)
		&"seed_offer":
			var o: Dictionary = e.get("offer", {})
			var who := String(o.get("investor", "Investor"))
			var lines := PackedStringArray()
			for c in o.get("conditions", []):
				lines.append("• " + _t(String(c)))
			_message(who, String(o.get("fund", "")), t,
				_t("Love the traction! %s offers %s for %s of the company. Conditions:") % [o.get("fund", ""),
					Fmt.money_short(float(o.get("amount", 0.0))), Fmt.percent(float(o.get("equity", 0.0)))]
				+ "\n" + "\n".join(lines))
			return _n(t, MESSAGES, _t("Message from %s") % who, _t("Seed round offer: %s") % Fmt.money_short(float(o.get("amount", 0.0))),
				ALERT, true, who)
		&"rival_announced":
			return _n(t, NEWS, _t("%s announces %s") % [e.get("name", ""), e.get("model", "")],
				_t("Promises a score of %d \"and a new era for humanity\". No date given.") % roundi(float(e.get("promised", 0.0))),
				INFO, false)
		&"rival_hype":
			var v := clampi(int(e.get("variant", 0)), 0, TEASERS.size() - 1)
			return _n(t, NEWS, _t(TEASERS[v]) % [e.get("name", ""), e.get("model", "")],
				_t("Still no release date."), INFO, false)
		&"rival_drama":
			var v := clampi(int(e.get("variant", 0)), 0, DRAMAS.size() - 1)
			return _n(t, NEWS, _t(DRAMAS[v]) % e.get("name", ""),
				_t("%s slips by about %s.") % [e.get("model", ""), Fmt.duration(float(e.get("delay_h", 0.0)))], INFO)
		&"rival_released":
			var rname := String(e.get("name", ""))
			var model := String(e.get("model", ""))
			var q := roundi(float(e.get("quality", 0.0)))
			if StringName(e.get("strategy", &"")) == RivalMarket.SAFETY:
				return _n(t, NEWS, _t("%s quietly ships %s") % [rname, model],
					_t("Score %d. Comes with a %d-page system card nobody will read.") % [q, int(e.get("pages", 0))], WARN)
			if StringName(e.get("strategy", &"")) == RivalMarket.EDGY:
				return _n(t, NEWS, _t("%s ships %s, sort of") % [rname, model],
					_t("Score %d. Promised %d. The owner calls it \"the best AI on Earth\" anyway.") % [q, roundi(float(e.get("promised", 0.0)))], WARN)
			if bool(e.get("shock", false)):
				_message(REPORTER, _t("Press"), t, _t("Quick one: %s just dropped %s, reportedly trained for the price of a used hatchback. Is your lab worried?")
					% [rname, model])
				return _n(t, NEWS, _t("Market shock: %s drops %s") % [rname, model],
					_t("Score %d at bargain prices, out of nowhere. Customers are trying it right away.") % q, ALERT)
			return _n(t, NEWS, _t("%s ships %s") % [rname, model],
				_t("Score %d. Promised %d. \"Close enough,\" says the keynote.") % [q, roundi(float(e.get("promised", 0.0)))], WARN)
		&"rival_price_cut":
			return _n(t, NEWS, _t("%s cuts prices") % e.get("name", ""),
				_t("Subscriptions now %s a month. The price war is on.") % Fmt.price(float(e.get("sub", 0.0))), WARN)
		&"rival_refusal":
			var v := clampi(int(e.get("variant", 0)), 0, REFUSALS.size() - 1)
			return _n(t, NEWS, _t(REFUSALS[v][0]) % e.get("model", ""), _t(REFUSALS[v][1]), INFO, false)
		&"rival_safety_pause":
			var v := clampi(int(e.get("variant", 0)), 0, PAUSES.size() - 1)
			return _n(t, NEWS, _t(PAUSES[v]) % [e.get("name", ""), e.get("model", "")],
				_t("Now expected in about %s. The team is drafting a policy about policies.") % Fmt.duration(float(e.get("delay_h", 0.0))), INFO, false)
		&"rival_post":
			if bool(e.get("fresh", false)):
				return _n(t, NEWS, _t("%s owner announces %s in a 3 a.m. post") % [e.get("name", ""), e.get("model", "")],
					_t("Promises a score of %d, \"way better than everyone else\". \"Soon\" has meant anything from a day to a year.")
					% roundi(float(e.get("promised", 0.0))), INFO, false)
			var v := clampi(int(e.get("variant", 0)), 0, POSTS.size() - 1)
			return _n(t, NEWS, _t(POSTS[v][0]) % [e.get("name", ""), e.get("model", "")], _t(POSTS[v][1]), INFO, false)
		&"rival_scandal":
			var v := clampi(int(e.get("variant", 0)), 0, SCANDALS.size() - 1)
			return _n(t, NEWS, _t(SCANDALS[v]) % e.get("model", ""),
				_t("%s apologizes, sort of. Some customers drift to safer labs.") % e.get("name", ""), INFO)
		&"rival_gpu_buyout":
			if bool(e.get("all", false)):
				return _n(t, DELIVERIES, _t("%s buys every GPU in town") % e.get("name", ""),
					_t("%d GPUs gone. The owner wanted the biggest cluster on Earth. Stock refills tomorrow.") % int(e.get("count", 0)), WARN, false)
			return _n(t, DELIVERIES, _t("%s buys up GPUs") % e.get("name", ""),
				_t("%d GPUs vanished from the shops. Stock refills tomorrow.") % int(e.get("count", 0)), WARN, false)
		&"series_a_offer":
			var oa: Dictionary = e.get("offer", {})
			var vc := String(oa.get("investor", "Investor"))
			var terms := PackedStringArray()
			for c in oa.get("conditions", []):
				terms.append("• " + _t(String(c)))
			_message(vc, String(oa.get("fund", "")), t,
				_t("Ten paying companies in a garage-born startup? We're in. %s offers %s for %s of the company. Terms:") % [oa.get("fund", ""),
					Fmt.money_short(float(oa.get("amount", 0.0))), Fmt.percent(float(oa.get("equity", 0.0)))]
				+ "\n" + "\n".join(terms))
			return _n(t, MESSAGES, _t("Message from %s") % vc, _t("Series A offer: %s") % Fmt.money_short(float(oa.get("amount", 0.0))),
				ALERT, true, vc)
		&"series_a_closed":
			return _n(t, BANK, _t("Series A closed"),
				_t("%s landed in your account. Time to think about a real data centre.") % Fmt.money(float(e.get("amount", 0.0))), GOOD)
		&"lead_new":
			var l: Dictionary = e.get("lead", {})
			return _n(t, CLIENTS, _t("%s wants a contract") % String(l.get("company", "")),
				_t("%d CE for %s a month. Answer in the Clients app.") % [int(l.get("ce", 0)), Fmt.money(float(l.get("price", 0.0)))]
				+ ("" if bool(e.get("fits", true)) else " " + _t("They want a better model, though.")), INFO, true)
		&"lead_expired":
			return _n(t, CLIENTS, _t("%s went elsewhere") % String(e.get("company", "")),
				_t("Nobody answered their request."), INFO, false)
		&"contract_signed":
			return _n(t, CLIENTS, _t("Contract with %s") % String(e.get("company", "")),
				_t("%s a month. %d CE are now reserved for them.") % [Fmt.money(float(e.get("price", 0.0))), int(e.get("ce", 0))], GOOD, false)
		&"sla_breach":
			return _n(t, CLIENTS, _t("SLA missed: %s") % String(e.get("company", "")),
				_t("Uptime %s instead of %s. Credit: %s. Strike %d of %d.") % [Fmt.percent(float(e.get("uptime", 0.0))),
					Fmt.percent(float(e.get("sla", 0.0))), Fmt.money(float(e.get("credit", 0.0))), int(e.get("strikes", 1)), int(e.get("max", 3))], WARN, true)
		&"contract_lost":
			return _n(t, CLIENTS, _t("%s cancelled") % String(e.get("company", "")),
				_t("Three missed SLAs were enough. %s a month less.") % Fmt.money(float(e.get("mrr", 0.0))), ALERT, true)
		&"seed_closed":
			return _n(t, BANK, _t("Seed round closed"),
				_t("%s landed in your account.") % Fmt.money(float(e.get("amount", 0.0))), GOOD)
		&"event_started":
			return _event_started(e, t)
		&"event_ended":
			if String(e.get("end_text", "")) == "":
				return {}
			return _n(t, StringName(e.get("app", NEWS)), _t("Over: %s") % _t(String(e.get("name", ""))),
				_t(String(e.end_text)), GOOD, false)
		&"neighbors":
			var stage := clampi(int(e.get("stage", 0)), 0, NEIGHBOR_UP.size() - 1)
			var site_name := _t(String(e.get("site_name", "")))
			if bool(e.get("up", true)) and stage > 0:
				var up: Array = NEIGHBOR_UP[stage]
				if bool(e.get("main", true)):
					_message(NEIGHBOR, _t("Neighbor"), t, _t(up[2]))
				return _n(t, NEWS, _t(LOCAL_PAPER) + ": " + _fill(_t(up[0]), site_name),
					_fill(_t(up[1]), site_name), [INFO, INFO, WARN, ALERT][stage])
			if stage == 0:
				return _n(t, NEWS, _t(LOCAL_PAPER) + ": " + _t("Quiet returns"),
					_t("The signs near %s are gone. Someone even waved.") % site_name, GOOD, false)
			return _n(t, NEWS, _t(LOCAL_PAPER) + ": " + _t("Neighbors \"cautiously calmer\""),
				_t("Things settle down a little around %s. The signs stay, for now.") % site_name, GOOD, false)
		&"street_party":
			if bool(e.get("main", true)):
				_message(NEIGHBOR, _t("Neighbor"), t, _t("Lovely party! The bouncy castle was a nice touch. The humming is still there, though."))
			return _n(t, NEWS, _t(LOCAL_PAPER) + ": " + _t("Local tech firm sponsors street party"),
				_t("Free sausages, a bouncy castle and a speech about \"community\". Cost: %s. The goodwill lasts a few days.")
				% Fmt.money(float(e.get("cost", 0.0))), GOOD)
		&"blackout":
			var hit: Array = e.get("sites", [])
			if hit.is_empty():
				return _n(t, STATUS, _t("Grid outage, no harm done"),
					_t("The town lost power for a moment, but your backup power kept everything running."), GOOD)
			var names := ", ".join(hit.map(func(x: Variant) -> String: return _t(String(x))))
			var body := _t("A digger found a power cable the hard way. Main breaker out at: %s. Reset it at the breaker box.") % names
			if int(e.get("saved", 0)) > 0:
				body += " " + _t("Sites with backup power kept running.")
			return _n(t, STATUS, _t("Grid outage"), body, ALERT)
		&"press_fallout":
			_message(REPORTER, _t("Press"), t, _t("Hi, we're running a story on your service falling over again. Any comment? No? Great, that's the headline."))
			return _n(t, BANK, _t("Outage in the press"),
				_t("Customer credits: %s. About %d users left after the article.") % [Fmt.money(float(e.get("credits", 0.0))),
				roundi(float(e.get("users", 0.0)))], ALERT)
		&"staff_poached":
			var rival := String(e.get("rival", ""))
			return _n(t, TEAM, _t("%s left the team") % String(e.get("name", "")),
				(_t("%s offered more money and a nap pod. Motivated people stay.") % rival) if rival != ""
				else _t("A rival offered more money and a nap pod. Motivated people stay."), ALERT)
		&"poach_failed":
			return _n(t, TEAM, _t("%s stays") % String(e.get("name", "")),
				_t("Turned down a recruiter with a very large signing bonus. Motivation is up a little."), GOOD, false)
		&"investor_result":
			if bool(e.get("ok", false)):
				return _n(t, BANK, _t("The investor is impressed"),
					_t("%s grant landed in your account.") % Fmt.money(float(e.get("amount", 0.0))), GOOD)
			var why := StringName(e.get("why", &""))
			var reason := _t("No compute was running during the visit.")
			match why:
				&"hot":
					reason = _t("The racks were overheating during the visit.")
				&"dark":
					reason = _t("A main breaker was out during the visit.")
				&"slow":
					reason = _t("The service was too slow during the visit.")
			return _n(t, STATUS, _t("The investor left without a cheque"), reason, WARN)
	return {}


## Ereignis beginnt: Schlagzeile in der passenden App. Sofortige Ereignisse mit eigener
## Folgemeldung (Netzausfall, Presse, Abwerben) melden sich erst mit ihrem Ergebnis.
func _event_started(e: Dictionary, t: float) -> Dictionary:
	var fx: Dictionary = e.get("effects", {})
	if fx.has(&"blackout") or fx.has(&"credits_days") or fx.has(&"churn") or fx.has(&"poach"):
		return {}
	var level := WARN
	if fx.has(&"demand"):
		level = GOOD
	elif fx.has(&"recruit") or fx.has(&"grant"):
		level = INFO
	return _n(t, StringName(e.get("app", NEWS)), _t(String(e.get("name", ""))), _t(String(e.get("desc", ""))), level)


## Ereignis aus einem anderen Standort als der Garage?
static func _away(e: Dictionary) -> bool:
	return StringName(e.get("site", &"garage")) != &"garage" and String(e.get("site_name", "")) != ""


static func _order_title(o: Dictionary) -> String:
	var qty := int(o.get("qty", 1))
	return "%d× %s" % [qty, o.get("name", "")] if qty > 1 else String(o.get("name", ""))


static func _n(t: float, app: StringName, title: String, body: String, level: StringName, buzz := true, thread := "") -> Dictionary:
	return {"t": t, "app": app, "title": title, "body": body, "level": level, "buzz": buzz, "read": false, "thread": thread}


func _add(n: Dictionary) -> Dictionary:
	n.id = _next_id
	_next_id += 1
	items.append(n)
	while items.size() > MAX_ITEMS:
		items.pop_front()
	return n


## Neue Chat-Nachricht; legt den Verlauf bei Bedarf an.
## Setzt den Standort ein, wenn der Text einen Platzhalter hat.
static func _fill(text: String, site_name: String) -> String:
	return text % site_name if text.contains("%s") else text


func _message(contact: String, role: String, t: float, text: String, mine := false) -> void:
	if not threads.has(contact):
		threads[contact] = {"name": contact, "role": role, "messages": [], "unread": 0}
	var th: Dictionary = threads[contact]
	th.messages.append({"id": _next_id, "t": t, "from": contact if not mine else "", "text": text, "mine": mine})
	_next_id += 1
	while th.messages.size() > MAX_MESSAGES:
		th.messages.pop_front()
	if not mine:
		th.unread = int(th.unread) + 1


## Eigene Antwort im Verlauf (z. B. „Deal!“ nach Annahme des Angebots).
func reply(contact: String, text: String, t: float) -> void:
	_message(contact, "", t, text, true)


func unread(app := &"") -> int:
	var n := 0
	for it: Dictionary in items:
		if not it.read and (app == &"" or it.app == app):
			n += 1
	return n


func unread_messages() -> int:
	var n := 0
	for th: Dictionary in threads.values():
		n += int(th.unread)
	return n


func mark_read(id: int) -> void:
	for it: Dictionary in items:
		if it.id == id:
			it.read = true


## Alle Meldungen einer App (oder alle) als gelesen markieren, z. B. beim Öffnen der App.
func mark_app_read(app := &"") -> void:
	for it: Dictionary in items:
		if app == &"" or it.app == app:
			it.read = true


func open_thread(contact: String) -> void:
	if threads.has(contact):
		threads[contact].unread = 0
	for it: Dictionary in items:
		if it.thread == contact:
			it.read = true


## Anzeige-Daten: neueste Meldung zuerst, mit Uhrzeit.
func view(stats: Dictionary, app := &"") -> Array:
	var out: Array = []
	for i in range(items.size() - 1, -1, -1):
		var it: Dictionary = items[i]
		if app != &"" and it.app != app:
			continue
		var row := it.duplicate()
		row.time_text = Fmt.stamp(float(it.t), stats)
		out.append(row)
	return out


## Verläufe für die Nachrichten-App, zuletzt aktiver zuerst.
func thread_list(stats: Dictionary) -> Array:
	var out: Array = []
	for th: Dictionary in threads.values():
		var msgs: Array = th.messages
		var last: Dictionary = msgs.back() if not msgs.is_empty() else {}
		out.append({"name": th.name, "role": th.role, "unread": int(th.unread),
			"preview": String(last.get("text", "")).get_slice("\n", 0),
			"time_text": Fmt.stamp(float(last.get("t", 0.0)), stats), "t": float(last.get("t", 0.0))})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.t) > float(b.t))
	return out


func to_dict() -> Dictionary:
	return {"items": items.duplicate(true), "threads": threads.duplicate(true), "next_id": _next_id}


func load_dict(d: Dictionary) -> void:
	items = (d.get("items", []) as Array).duplicate(true)
	threads = (d.get("threads", {}) as Dictionary).duplicate(true)
	_next_id = int(d.get("next_id", 1))
