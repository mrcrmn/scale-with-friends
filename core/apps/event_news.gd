class_name EventNews
extends RefCounted
## Texte zu den Ereignissen der Simulation: macht aus einem Ereignis eine Push-Meldung fürs
## Telefon und, wo jemand schreibt, eine Chat-Nachricht. Schlagzeilen der Konkurrenz: RivalNews.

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
## Dasselbe, wenn wegen der Spieler ein Viertel dunkel wurde (springt gleich zum Protest)
const NEIGHBOR_OUTAGE := ["Candlelight protest outside %s",
	"\"Our freezer is melting so a computer can write poems,\" says one resident. They brought candles, because they had to.",
	"The whole street is dark, dear. Your place isn't. We can all see it. Doris"]
## Doris, wenn nicht ihre eigene Straße dunkel ist
const NEIGHBOR_OUTAGE_AWAY := "No light in %s tonight, dear. My sister lives there. She has your number now. Doris"

var feed: PhoneFeed
var e: Dictionary      ## das Ereignis
var t: float           ## wann es passiert ist (Spielstunden)


func _init(target: PhoneFeed, event: Dictionary) -> void:
	feed = target
	e = event
	t = float(e.get("t", 0.0))


## Welcher Kreis geflogen ist; die Fertig-Racks der Halle hängen an eigenen Abgängen der Stromschiene.
static func breaker_name(event: Dictionary) -> String:
	var outlet := int(event.get("outlet", -1))
	return Fmt.t("Busbar outlet %d") % (outlet + 1) if outlet >= 0 else Fmt.t("Circuit %d") % (int(event.get("circuit", 0)) + 1)


## Nachricht der Firma Pardon, je nachdem, woran es hängt
func _taxi_plea(where: String) -> String:
	if _flag("first"):
		return _t("Dear nearby human, this is Pardon Mobility. One of our fully autonomous cars on %s has something orange on its face and needs somebody with hands. We pay %s, tips are automatic. Sorry for the inconvenience. Sorry for this message.") % [where, _money("pay")]
	match e.get("cause", &""):
		&"ring":
			return _t("Hello again! Our car on %s is standing in a circle of cones. It could drive out. It feels that would be rude. Sorry!") % where
		&"captcha":
			return _t("Hello again! Our car on %s was asked whether it is a robot. It has been thinking for a while. Could you answer for it? Sorry!") % where
	return _t("Hello again! Our car on %s reports that the world is orange. We suspect a cone. Sorry!") % where


## Die Meldung; leer, wenn das Ereignis keine wert ist.
func write() -> Dictionary:
	match e.get("type", &""):
		&"breaker_tripped":
			if _flag("blackout"):
				return {}  # die Meldung blackout fasst alle Standorte zusammen
			var c := int(e.get("circuit", -1))
			var what := _t("Main breaker") if c < 0 else breaker_name(e)
			if _away():
				return _alert(PhoneFeed.STATUS, _t("Breaker tripped: %s") % _t(_str("site_name")),
					_t("%s is out. Reset it at the fuse box there.") % what)
			return _alert(PhoneFeed.STATUS, _t("Breaker tripped"), _t("%s is out. Reset it at the fuse box.") % what)
		&"overheat":
			var temp := Fmt.temp(float(e.get("temp", 0.0)))
			if _away():
				return _alert(PhoneFeed.STATUS, _t("Overheating: %s") % _t(_str("site_name")),
					_t("%s inside. GPUs are throttling. Open the door there or add cooling.") % temp)
			return _alert(PhoneFeed.STATUS, _t("Server room overheating"),
				_t("%s inside. GPUs are throttling. Open the door or add cooling.") % temp)
		&"site_available":
			var name := _t(_str("name"))
			if float(e.get("build_h", 0.0)) > 0.0:
				feed.message(PhoneFeed.REALTOR, _t("Realtor"), t,
					_t("There is a lot in the industrial zone with your name on it. %s to pour the concrete, %s a month after that. Finally, a building with even fewer windows.")
					% [_money("deposit"), _money("rent_month")])
				return _info(PhoneFeed.SITES, _t("%s: ready to build") % name, _t("Open Property on the laptop to start construction."), true, PhoneFeed.REALTOR)
			feed.message(PhoneFeed.REALTOR, _t("Realtor"), t,
				_t("Congrats on the funding! %s just opened up: %s a month, %s deposit. More power, more racks, still no windows. Keys are waiting.")
				% [name, _money("rent_month"), _money("deposit")])
			return _info(PhoneFeed.SITES, _t("%s for rent") % name, _t("Open Property on the laptop to sign."), true, PhoneFeed.REALTOR)
		&"site_building":
			return _info(PhoneFeed.SITES, _t("Construction started: %s") % _t(_str("name")),
				_t("The crew needs %s. Drive by the industrial zone and watch it grow.") % Fmt.duration(float(e.get("hours", 0.0))))
		&"hookup_ordered":
			return _info(PhoneFeed.SITES, _t("Bigger grid connection ordered"),
				_t("%s for the %s in %s.") % [Fmt.kw(float(e.get("kw", 0.0))), _t(_str("site_name")), Fmt.duration(float(e.get("hours", 0.0)))], false)
		&"hookup_ready":
			return _good(PhoneFeed.SITES, _t("New grid connection live"),
				_t("The %s can draw %s now.") % [_t(_str("site_name")), Fmt.kw(float(e.get("kw", 0.0)))])
		&"grid_tight":
			return _warn(PhoneFeed.POWER, _t("The lights are flickering"),
				_t("The valley is close to its limit tonight. Open Power on the laptop before somebody sits in the dark."))
		&"grid_overload":
			var district := _t(_str("name"))
			if _str("from") != "":
				return _info(PhoneFeed.NEWS, _paper() + _t("Blackout moves on to %s") % district,
					_t("Lights are back in %s. The substation calls it \"sharing\".") % _t(_str("from")), false)
			feed.message(PhoneFeed.GRID_OPERATOR, _t("Substation"), t,
				_t("Good evening. To keep your computers warm we had to switch off %s. Please use less, or bring your own power. Kind regards.") % district)
			return _alert(PhoneFeed.POWER, _t("%s is dark") % district,
				_t("Your racks and the town want more than the substation has. The neighbors know whose fault it is."))
		&"grid_restored":
			return _good(PhoneFeed.POWER, _t("Lights are back on in %s") % _t(_str("name")),
				_t("Freezers hum, clocks blink 00:00. They will remember this for a few days."))
		&"site_rented" when bool(e.get("built", false)):
			return _good(PhoneFeed.SITES, _t("%s is finished") % _t(_str("name")),
				_t("Cooling hums, lights are on, bays are empty. Order rack rows in the shop."))
		&"site_rented":
			return _good(PhoneFeed.SITES, _t("%s is yours") % _t(_str("name")),
				_t("The door is unlocked. Drive your servers over or buy new ones for it."))
		&"cooled_down":
			return _good(PhoneFeed.STATUS, _t("Temperature back to normal"), _t("GPUs run at full speed again."), false)
		&"gpu_failed":
			return _alert(PhoneFeed.STATUS, _t("GPU failure"), _t("A GPU stopped working. Swap it out in the rack."))
		&"tray_failed":
			return _alert(PhoneFeed.STATUS, _t("Tray failure"), _t("The %s on spot %d lost a tray. Swap it at the rack.") % [_str("name"), _spot_nr()])
		&"turnkey_placed":
			return _good(PhoneFeed.DELIVERIES, _t("Rack delivered"), _t("The %s stands on spot %d %s. Unpack it and power it up.") % [_str("name"), _spot_nr(), TurnkeyView.where(TurnkeyFloor.site_of(_int("spot")))])
		&"turnkey_blocked":
			return _warn(PhoneFeed.DELIVERIES, _t("Freight crew is waiting"), _t("They cannot unload the %s. Clear a floor spot %s.") % [_str("name"), TurnkeyView.where(StringName(e.get("site", TurnkeyFloor.HALL)))])
		&"overdrawn":
			return _warn(PhoneFeed.BANK, _t("Account overdrawn"), _t("You are running on credit now. Interest applies."))
		&"order_placed":
			var o: Dictionary = e.get("order", {})
			var free := float(o.get("total", 1.0)) <= 0.0
			return _info(PhoneFeed.DELIVERIES, _t("Replacement on its way") if free else _t("Order placed"), _order_title(o), false)
		&"store_paid":
			return _info(PhoneFeed.BANK, _t("Receipt from %s") % StoreShelf.title(StringName(e.get("store", &""))),
				(_t("1 item, %s. No returns, no refunds.") % Fmt.money(float(e.get("total", 0.0)))) if _int("count") == 1
				else _t("%d items, %s. No returns, no refunds.") % [_int("count"), Fmt.money(float(e.get("total", 0.0)))], false)
		&"order_delayed":
			var o: Dictionary = e.get("order", {})
			feed.message(PhoneFeed.SUPPLIER, _t("Delivery"), t, _t("Sorry! Your order \"%s\" is delayed by about %s. We apologise for any inconvenience.")
				% [_order_title(o), _duration("delay_h", o)])
			return _warn(PhoneFeed.DELIVERIES, _t("Delivery delayed"), _t("%s is running late.") % _order_title(o))
		&"order_arrived":
			var o: Dictionary = e.get("order", {})
			if o.get("kind", &"paket") == TurnkeyFloor.KIND:
				return {}   # meldet sich, sobald das Rack auf seinem Platz steht
			if o.get("kind", &"paket") == OrderBook.IN_STORE:   # aus einem Spielstand, als man noch am Tresen abholte
				return _good(PhoneFeed.DELIVERIES, _t("Ready for pickup"),
					_t("%s is waiting at %s. Bring the van.") % [_order_title(o), o.get("shop", "")])
			return _good(PhoneFeed.DELIVERIES, _t("Package at the door"), _t("%s is %s.") % [_order_title(o), ShipText.door(StringName(o.get("site", ShipTo.GARAGE)))])
		&"training_started":
			var tname := _str("name")
			return _info(PhoneFeed.COMPUTE, _t("Training started: %s") % tname if tname != "" else _t("Training started"),
				_t("Give it training compute to make progress."), false)
		&"checkpoint":
			var p := _int("percent")
			var body := _t("Checkpoint quality %d.") % _int("quality")
			if p >= 50:
				body += " " + _t("Ready to release.")
			return _note(PhoneFeed.COMPUTE, _t("Training at %d%%") % p, body, PhoneFeed.GOOD if p >= 50 else PhoneFeed.INFO, p >= 50)
		&"training_done":
			var body := _t("Final quality %d. Release it from the Compute app.") % _int("quality")
			var result: Dictionary = e.get("result", {})
			if not result.is_empty():
				body = "%s %s" % [BenchView.verdict(result).text, body]
			return _good(PhoneFeed.COMPUTE, _t("Training finished"), body)
		&"bench_won":
			var names := ", ".join(PackedStringArray(e.get("names", [])))
			return _good(PhoneFeed.PRICING, _t("#1 on %s") % names,
				_t("%s tops the leaderboard. %s more customers, and they accept %s higher prices.")
				% [_str("model"), _percent("demand"), _percent("premium")])
		&"bench_lost":
			var names := ", ".join(PackedStringArray(e.get("names", [])))
			var rest := _int("leads")
			return _warn(PhoneFeed.PRICING, _t("Lost #1 on %s") % names,
				_t("%s took it with %s.") % [_str("by"), _str("model")] + " " + (_t("You still lead %d.") % rest if rest > 0
				else _t("The bonus is gone until you lead a benchmark again.")))
		&"model_released":
			var first := _flag("first")
			var mname := _str("name")
			var title := _t("Your model is live!")
			if not first:
				title = (_t("%s is live: new generation!") if _flag("major") else _t("%s is live")) % mname
			var company := _str("company")
			if first and company != "" and mname != "":
				# Die erste Veröffentlichung schafft es sogar in die Lokalzeitung
				feed.add(_info(PhoneFeed.NEWS, _paper() + _t("%s releases %s from a garage") % [company, mname],
					_t("\"We are basically a frontier lab now,\" says the founder, standing next to a lawnmower."), false))
			return _good(PhoneFeed.PRICING, title,
				_t("Quality %d. Watch users and set your prices.") % _int("quality"))
		&"rebrand":
			return _info(PhoneFeed.NEWS, _paper() + _t("%s is now %s") % [_str("old"), _str("name")],
				_t("New name, new colors, same garage. Signs and van are already repainted."), false)
		&"training_rollback":
			var why := _t("A GPU failed") if e.get("reason", &"") == &"gpu" else _t("The power went out")
			var body := _t("%s. Training rolled back to the last save at %s.") % [why, _percent("saved")]
			if _flag("evaluation"):
				body = _t("%s. The evaluation has to start over.") % why
			return _warn(PhoneFeed.COMPUTE, _t("Progress lost: %s") % _percent("lost"), body)
		&"evaluation_started":
			return _info(PhoneFeed.COMPUTE, _t("Evaluation started"), _t("Training pauses while the checkpoint is tested."), false)
		&"evaluation_done":
			if _flag("found"):
				return _warn(PhoneFeed.COMPUTE, _t("Evaluation found a flaw"), _t("Patched before release. Small quality cost."))
			return _good(PhoneFeed.COMPUTE, _t("Evaluation passed"), _t("No flaws found. Safe to release."))
		&"release_scandal":
			var sname := _str("name")
			feed.message(PhoneFeed.REPORTER, _t("Press"), t, _t("Hi, we're running a story on %s confidently calling the moon a cheese wheel. Any comment before we publish?") % sname)
			return _alert(PhoneFeed.PRICING, _t("Scandal: %s misbehaves") % sname,
				_t("An untested flaw went live. Users are leaving and trust is down for a while."))
		&"research_done":
			return _good(PhoneFeed.RESEARCH, _t("Research done: %s") % _str("name"),
				_t("Pick the next topic in the Research app."))
		&"candidate_available":
			var c: Dictionary = e.get("candidate", {})
			var name := String(c.get("name", "?"))
			var hello := _t("Hey! Heard you're building an AI startup in a garage. I'd love to join. Salary: %s a month.")
			if _flag("conference"):
				hello = _t("Hi! We met at the Neural Nonsense Summit, the one with the tote bags. I'd love to join. Salary: %s a month.")
			elif _flag("favor"):
				hello = _t("Hello! Grandma says you are the nice one with the loud garage. I train neural nets. I told her it was fishing. Salary: %s a month.")
			feed.message(name, _t("Candidate"), t, hello % _money("salary", c))
			return _info(PhoneFeed.TEAM, _t("%s wants to join") % name, _t("Check the Team app."), true, name)
		&"favor_tip":
			var who: Array = e.get("people", []).map(func(p: Array) -> String: return _t("%s (No. %d)") % [_t(p[0]), p[1]])
			feed.message(PhoneFeed.NEIGHBOR, _t("Neighbor"), t,
				_t("Is it thinking now, dear? Then you have time. Somebody on the street could use a hand: %s. Doris") % _t(" and ").join(who))
			return _info(PhoneFeed.MESSAGES, _t("Doris (No. 42)"), _t("The neighbors could use a hand while it trains."), true, PhoneFeed.NEIGHBOR)
		&"favor_open":
			return _info(PhoneFeed.FAVORS, _t(_str("title")), _t(_str("task")), false)
		&"favor_ready":
			return _good(PhoneFeed.FAVORS, _t(_str("title")), _t("Done. Now tell %s.") % _t(_str("name")))
		&"favor_done":
			return _good(PhoneFeed.FAVORS, _t("Favor done: %s") % _t(_str("title")), _reward(), false)
		&"gig_tip":
			feed.message(_str("boss"), _t("Trattoria RackLord"), t,
				_t("Ciao! Raidolfo here. My scooter is broken since March, and you have a van the size of my kitchen. While your computer thinks, you drive: %d pizzas, %s a door, tips are yours. The boxes are by the counter.") % [int(e.get("pieces", 0)), _money("pay")])
			return _info(PhoneFeed.GIGS, _t("%s needs a driver") % _t(_str("boss")), _t("Earn a little on the side while it trains."), true, _str("boss"))
		&"gig_done":
			return _good(PhoneFeed.GIGS, _t("Tour done: %s") % _money("cash"),
				_t("%s of that were tips. Tours left today: %d.") % [_money("tip"), int(e.get("left", 0))])
		&"gig_over":
			return _info(PhoneFeed.GIGS, _t("Tour ended: %s") % _t(_str("title")),
				_t("The customers have cooked pasta by now.") if _flag("late") else _t("Raidolfo eats the rest himself. No hard feelings."), false)
		&"taxi_stuck":
			var where := _str("road") if _str("road") != "" else _t("your street")
			feed.message(_str("boss"), _t("Robotaxi fleet"), t, _taxi_plea(where))
			return _info(PhoneFeed.GIGS, _t("A robotaxi is stuck on %s") % where,
				_t("It is blinking and very sorry. %s plus tip for a human.") % _money("pay"), true, _str("boss"))
		&"taxi_done":
			return _good(PhoneFeed.GIGS, _t("Robotaxi set free: %s") % _money("cash"),
				_t("%s of that was a tip. Rescues left today: %d.") % [_money("tip"), int(e.get("left", 0))], false)
		&"taxi_over":
			return _info(PhoneFeed.GIGS, _t("The robotaxi is moving again"), _t(_str("text")), false)
		&"hired":
			return _good(PhoneFeed.TEAM, _t("%s joined the team") % _str("name"), _t("Research gets faster."), false)
		&"seed_offer":
			return _offer(_t("Love the traction! %s offers %s for %s of the company. Conditions:"), _t("Seed round offer: %s"))
		&"series_a_offer":
			return _offer(_t("Ten paying companies in a garage-born startup? We're in. %s offers %s for %s of the company. Terms:"),
				_t("Series A offer: %s"))
		&"bridge_offer":
			return _offer(_t("Your mother mentioned the electricity bill. %s offers %s for %s of the company. Conditions:"),
				_t("Bridge money offer: %s"))
		&"bridge_closed":
			return _good(PhoneFeed.BANK, _t("Bridge money arrived"),
				_t("%s landed in your account. Spend it on something that earns money.") % _money("amount"))
		&"series_a_closed":
			return _good(PhoneFeed.BANK, _t("Series A closed"),
				_t("%s landed in your account. Time to think about a real data centre.") % _money("amount"))
		&"lead_new":
			var l: Dictionary = e.get("lead", {})
			return _info(PhoneFeed.CLIENTS, _t("%s wants a contract") % _str("company", l),
				_t("%d CE for %s a month. Answer in the Clients app.") % [_int("ce", l), _money("price", l)]
				+ ("" if bool(e.get("fits", true)) else " " + _t("They want a better model, though.")))
		&"lead_expired":
			return _info(PhoneFeed.CLIENTS, _t("%s went elsewhere") % _str("company"),
				_t("Nobody answered their request."), false)
		&"contract_signed":
			return _good(PhoneFeed.CLIENTS, _t("Contract with %s") % _str("company"),
				_t("%s a month. %d CE are now reserved for them.") % [_money("price"), _int("ce")], false)
		&"sla_breach":
			return _warn(PhoneFeed.CLIENTS, _t("SLA missed: %s") % _str("company"),
				_t("Uptime %s instead of %s. Credit: %s. Strike %d of %d.") % [_percent("uptime"),
					_percent("sla"), _money("credit"), int(e.get("strikes", 1)), int(e.get("max", 3))])
		&"contract_lost":
			return _alert(PhoneFeed.CLIENTS, _t("%s cancelled") % _str("company"),
				_t("Three missed SLAs were enough. %s a month less.") % _money("mrr"))
		&"seed_closed":
			return _good(PhoneFeed.BANK, _t("Seed round closed"),
				_t("%s landed in your account.") % _money("amount"))
		&"event_started":
			return _event_started()
		&"event_ended":
			if _str("end_text") == "":
				return {}
			return _good(StringName(e.get("app", PhoneFeed.NEWS)), _t("Over: %s") % _t(_str("name")),
				_t(String(e.end_text)), false)
		&"neighbors":
			var stage := clampi(_int("stage"), 0, NEIGHBOR_UP.size() - 1)
			var site_name := _t(_str("site_name"))
			if bool(e.get("up", true)) and stage > 0:
				var up: Array = NEIGHBOR_UP[stage] if _str("why") != "outage" else NEIGHBOR_OUTAGE
				if bool(e.get("main", true)):
					var away := _str("why") == "outage" and not bool(e.get("home", true))
					feed.message(PhoneFeed.NEIGHBOR, _t("Neighbor"), t, _t(up[2]) if not away else _t(NEIGHBOR_OUTAGE_AWAY) % _t(_str("district")))
				return _note(PhoneFeed.NEWS, _paper() + _fill(_t(up[0]), site_name),
					_fill(_t(up[1]), site_name), [PhoneFeed.INFO, PhoneFeed.INFO, PhoneFeed.WARN, PhoneFeed.ALERT][stage])
			if stage == 0:
				return _good(PhoneFeed.NEWS, _paper() + _t("Quiet returns"),
					_t("The signs near %s are gone. Someone even waved.") % site_name, false)
			return _good(PhoneFeed.NEWS, _paper() + _t("Neighbors \"cautiously calmer\""),
				_t("Things settle down a little around %s. The signs stay, for now.") % site_name, false)
		&"street_wreck":
			feed.message("Valley Roadworks", _t("Town hall"), t,
				_t("Dear citizens: street furniture is not a collectible. We have run out of traffic cones to cordon off the traffic cones."))
			return _info(PhoneFeed.NEWS, _paper() + _t("White van \"redesigns\" roadside"),
				_t("%d items flattened today. The town asks all drivers to try the road. It is the grey bit.") % _int("count"), false)
		&"street_party":
			if bool(e.get("main", true)):
				feed.message(PhoneFeed.NEIGHBOR, _t("Neighbor"), t, _t("Lovely party! The bouncy castle was a nice touch. The humming is still there, though."))
			return _good(PhoneFeed.NEWS, _paper() + _t("Local tech firm sponsors street party"),
				_t("Free sausages, a bouncy castle and a speech about \"community\". Cost: %s. The goodwill lasts a few days.")
				% _money("cost"))
		&"blackout":
			var hit: Array = e.get("sites", [])
			if hit.is_empty():
				return _good(PhoneFeed.STATUS, _t("Grid outage, no harm done"),
					_t("The town lost power for a moment, but your backup power kept everything running."))
			var names := ", ".join(hit.map(func(x: Variant) -> String: return _t(String(x))))
			var body := _t("A digger found a power cable the hard way. Main breaker out at: %s. Reset it at the breaker box.") % names
			if _int("saved") > 0:
				body += " " + _t("Sites with backup power kept running.")
			return _alert(PhoneFeed.STATUS, _t("Grid outage"), body)
		&"press_fallout":
			feed.message(PhoneFeed.REPORTER, _t("Press"), t, _t("Hi, we're running a story on your service falling over again. Any comment? No? Great, that's the headline."))
			return _alert(PhoneFeed.BANK, _t("Outage in the press"),
				_t("Customer credits: %s. About %d users left after the article.") % [_money("credits"),
				_int("users")])
		&"coin_jump":
			var price := "€%.2f" % float(e.get("price", 0.0))
			if float(e.get("change", 0.0)) > 0.0:
				return _good(PhoneFeed.BANK, _t("Blobcoin jumps to %s") % price,
					_t("Idle GPUs? This would be the moment to mine."), false)
			return _info(PhoneFeed.BANK, _t("Blobcoin drops to %s") % price,
				_t("Check whether mining still pays for its power."), false)
		&"staff_poached":
			var rival := _str("rival")
			return _alert(PhoneFeed.TEAM, _t("%s left the team") % _str("name"),
				(_t("%s offered more money and a nap pod. Motivated people stay.") % rival) if rival != ""
				else _t("A rival offered more money and a nap pod. Motivated people stay."))
		&"poach_failed":
			return _good(PhoneFeed.TEAM, _t("%s stays") % _str("name"),
				_t("Turned down a recruiter with a very large signing bonus. Motivation is up a little."), false)
		&"investor_result":
			if _flag("ok"):
				return _good(PhoneFeed.BANK, _t("The investor is impressed"),
					_t("%s grant landed in your account.") % _money("amount"))
			var reason := _t("No compute was running during the visit.")
			match StringName(e.get("why", &"")):
				&"hot":
					reason = _t("The racks were overheating during the visit.")
				&"dark":
					reason = _t("A main breaker was out during the visit.")
				&"slow":
					reason = _t("The service was too slow during the visit.")
			return _warn(PhoneFeed.STATUS, _t("The investor left without a cheque"), reason)
	return {}


## Ereignis beginnt: Schlagzeile in der passenden App. Sofortige Ereignisse mit eigener
## Folgemeldung (Netzausfall, Presse, Abwerben) melden sich erst mit ihrem Ergebnis.
func _event_started() -> Dictionary:
	var fx: Dictionary = e.get("effects", {})
	if fx.has(&"blackout") or fx.has(&"credits_days") or fx.has(&"churn") or fx.has(&"poach"):
		return {}
	var level := PhoneFeed.WARN
	if fx.has(&"demand"):
		level = PhoneFeed.GOOD
	elif fx.has(&"recruit") or fx.has(&"grant"):
		level = PhoneFeed.INFO
	return _note(StringName(e.get("app", PhoneFeed.NEWS)), _t(_str("name")), _t(_str("desc")), level)


## Ereignis aus einem anderen Standort als der Garage?
func _away() -> bool:
	return StringName(e.get("site", &"garage")) != &"garage" and _str("site_name") != ""


func _order_title(o: Dictionary) -> String:
	var qty := int(o.get("qty", 1))
	return "%d× %s" % [qty, o.get("name", "")] if qty > 1 else _str("name", o)


## Angebot eines Investors: der Brief mit den Bedingungen als Chat-Nachricht, dazu die Meldung.
func _offer(letter: String, headline: String) -> Dictionary:
	var o: Dictionary = e.get("offer", {})
	var who := String(o.get("investor", "Investor"))
	var amount := Fmt.money_short(float(o.get("amount", 0.0)))
	var lines := PackedStringArray([letter % [_str("fund", o), amount, _percent("equity", o)]])
	for c in o.get("conditions", []):
		lines.append("• " + _t(String(c)))
	feed.message(who, _str("fund", o), t, "\n".join(lines))
	return _alert(PhoneFeed.MESSAGES, _t("Message from %s") % who, headline % amount, true, who)


# --- Meldungen je Dringlichkeit ---

func _note(app: StringName, title: String, body: String, level: StringName, buzz := true, thread := "") -> Dictionary:
	return {"t": t, "app": app, "title": title, "body": body, "level": level, "buzz": buzz, "read": false, "thread": thread}


## Womit sich jemand für einen Gefallen bedankt hat
func _reward() -> String:
	var out := []
	if _int("cash") > 0:
		out.append(_money("cash"))
	for id: Variant in e.get("gifts", []):
		var it := ItemDB.get_item(StringName(id))
		if it:
			out.append(_t(it.display_name))
	if _str("candidate") != "":
		out.append(_t("a very good application"))
	return _t("You got: %s") % ", ".join(out)


func _info(app: StringName, title: String, body: String, buzz := true, thread := "") -> Dictionary:
	return _note(app, title, body, PhoneFeed.INFO, buzz, thread)


func _good(app: StringName, title: String, body: String, buzz := true) -> Dictionary:
	return _note(app, title, body, PhoneFeed.GOOD, buzz)


func _warn(app: StringName, title: String, body: String, buzz := true) -> Dictionary:
	return _note(app, title, body, PhoneFeed.WARN, buzz)


func _alert(app: StringName, title: String, body: String, buzz := true, thread := "") -> Dictionary:
	return _note(app, title, body, PhoneFeed.ALERT, buzz, thread)


# --- Felder des Ereignisses als Text (d: Unterverzeichnis wie order oder lead) ---

static func _t(key: String) -> String:
	return Fmt.t(key)


## Vorspann für Schlagzeilen aus der Nachbarschaft
static func _paper() -> String:
	return _t(PhoneFeed.LOCAL_PAPER) + ": "


## Setzt den Standort ein, wenn der Text einen Platzhalter hat.
static func _fill(text: String, site_name: String) -> String:
	return text % site_name if text.contains("%s") else text


## Eine der Text-Varianten, gewählt von der Simulation
func _variant(options: Array) -> Variant:
	return options[clampi(_int("variant"), 0, options.size() - 1)]


func _flag(key: String) -> bool:
	return bool(e.get(key, false))


func _str(key: String, d := e) -> String:
	return String(d.get(key, ""))


## Nummer des Stellplatzes, wie sie am jeweiligen Standort dransteht
func _spot_nr() -> int:
	return TurnkeyFloor.feed_of(_int("spot")) + 1


func _int(key: String, d := e) -> int:
	return roundi(float(d.get(key, 0)))


func _money(key: String, d := e) -> String:
	return Fmt.money(float(d.get(key, 0.0)))


func _percent(key: String, d := e) -> String:
	return Fmt.percent(float(d.get(key, 0.0)))


func _duration(key: String, d := e) -> String:
	return Fmt.duration(float(d.get(key, 0.0)))
