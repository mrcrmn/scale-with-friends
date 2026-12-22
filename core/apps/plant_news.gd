class_name PlantNews
extends EventNews
## Meldungen rund ums Kernkraftwerk (Ereignisse, deren Art mit „plant_“ beginnt).

const TOWN := "Town Hall"


func write() -> Dictionary:
	match e.get("type", &""):
		&"plant_offer":
			feed.message(TOWN, _t("Town administration"), t,
				_t("Dear local computer people, you use more power than the rest of us combined. We own a nuclear plant nobody has touched since 1987. %s and it's yours, moss included. The gate is behind the substation.")
				% _money("price"))
			return _info(PhoneFeed.SITES, _t("For sale: one nuclear plant"),
				_t("%s, hardly used. See the notice at the gate behind the substation.") % Fmt.kw(float(e.get("kw", 0.0))), true, TOWN)
		&"plant_bought":
			feed.message(PhoneFeed.NEIGHBOR, _t("Neighbor"), t, _t("Someone told me you bought the nuclear plant. I laughed. Then I stopped laughing. Doris"))
			return _good(PhoneFeed.SITES, _t("%s is yours") % _t(_str("name")),
				_t("There is a tree growing in the turbine hall. Restore the plant to put it to work."))
		&"plant_building":
			return _info(PhoneFeed.SITES, _t("Restoration started: %s") % _t(_str("name")),
				_t("The crew needs %s. They found a calendar from 1987 and a very old sandwich.") % Fmt.duration(float(e.get("hours", 0.0))))
		&"plant_ready":
			feed.message(TOWN, _t("Town administration"), t,
				_t("The inspector signed everything and left in a hurry. The reactor is ready to start. One of you at the desk, the rest at the valves. Please read the labels."))
			return _good(PhoneFeed.STATUS, _t("The reactor is ready to start"),
				_t("Meet in the control room. One runs the desk, the others turn valves. Bring friends."))
		&"plant_online":
			var time := clock(float(e.get("seconds", 0.0)))
			if _flag("first"):
				feed.message(PhoneFeed.NEIGHBOR, _t("Neighbor"), t, _t("My kettle boiled in eleven seconds this morning. I take back some of it. Doris"))
				return _good(PhoneFeed.NEWS, _paper() + _t("The old plant is back online"),
					_t("%s after a start that took %s. The town pays a clean power grant of %s.")
					% [Fmt.kw(float(e.get("kw", 0.0))), time, _money("grant")])
			return _good(PhoneFeed.STATUS, _t("Reactor online"), _t("%s, started in %s.") % [Fmt.kw(float(e.get("kw", 0.0))), time])
		&"plant_scram":
			if _int("trips") == 1:
				feed.message(PhoneFeed.NEIGHBOR, _t("Neighbor"), t, _t("All lights out, in the middle of my quiz show. Was that you? It was you. Doris"))
			return _alert(PhoneFeed.STATUS, _t("Emergency shutdown: the valley is dark"),
				_t("%s. Nothing is broken. The reactor cools down for %s, then you can try again.")
				% [_t(_str("reason")), Fmt.duration(float(e.get("hours", 0.0)))])
		&"plant_cooled":
			return _info(PhoneFeed.STATUS, _t("The reactor has cooled down"), _t("Ready for the next attempt."))
		&"plant_stopped":
			return _info(PhoneFeed.STATUS, _t("Reactor shut down"), _t("Your racks run on grid power again until the next start."), false)
	return {}


## Dauer in echten Minuten, z. B. „2:05“
static func clock(seconds: float) -> String:
	var s := maxi(roundi(seconds), 0)
	return "%d:%02d" % [s / 60, s % 60]
