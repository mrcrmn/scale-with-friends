class_name TurbineNews
extends EventNews
## Meldungen rund um die Gasturbinen (Ereignisse „turbine_…“ aus TurbineFleet).

const RENTAL := "Megawatt Mike"


func write() -> Dictionary:
	var title := _t(_str("name"))
	match e.get("type", &""):
		&"turbine_ordered":
			feed.message(RENTAL, _t("Turbine rental"), t,
				_t("She is standing in my yard, tank half full. Bring a van with a hitch and good insurance. It is only temporary, right? Everybody says that."))
			return _info(PhoneFeed.SITES, _t("%s is ready for pickup") % title,
				_t("Hitch it to the van at Megawatt Mike's and tow it to the data center."), true, RENTAL)
		&"turbine_plugged":
			return _good(PhoneFeed.SITES, _t("%s is online") % title,
				_t("%s more for the data center. The windows hum along.") % Fmt.kw(float(e.get("kw", 0.0))))
		&"turbine_low":
			return _warn(PhoneFeed.STATUS, _t("%s is running low") % title,
				_t("Tank at %d %%, good for about %s. Refuel it at the fuel station next to the pads.")
				% [roundi(float(e.get("fuel", 0.0)) * 100.0), Fmt.duration(float(e.get("hours", 0.0)))])
		&"turbine_dry":
			return _alert(PhoneFeed.STATUS, _t("%s ran dry") % title,
				_t("%s less for the data center. If the racks need more than the grid connection, the main breaker trips.")
				% Fmt.kw(TurbineSource.KW))
		&"turbine_returned":
			if _flag("owned"):
				return _info(PhoneFeed.BANK, _t("%s sold") % title, _t("Megawatt Mike paid %s and did not ask questions.") % _money("amount"), false)
			return _info(PhoneFeed.SITES, _t("%s returned") % title, _t("Megawatt Mike picked it up. So it was temporary after all."), false)
	return {}
