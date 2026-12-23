class_name RenewablesNews
extends EventNews
## Meldungen rund um Sonne, Wind und Batterien (Ereignisse „green_…“ aus Renewables).

const LANDLORD := "Gale from Hot Air Ridge"


func write() -> Dictionary:
	match e.get("type", &""):
		&"green_field_bought":
			return _good(PhoneFeed.SITES, _t("Sunk Cost Solar is yours"),
				_t("%d old rows still work, under a lot of sand. Grab the mop at the gate and wipe them.") % _int("rows"))
		&"green_rows_ordered":
			return _info(PhoneFeed.SITES, _t("Panels ordered"), _t("The crew bolts them down in the desert. Finished in %s.") % Fmt.duration(float(e.get("hours", 0.0))), false)
		&"green_row_done":
			var left := _int("left")
			return _good(PhoneFeed.SITES, _t("Solar row %d is online") % _int("rows"),
				_t("The field peaks at %s now.") % Fmt.kw(float(e.get("kw", 0.0))) + (" " + _t("%d to go.") % left if left > 0 else ""), left == 0)
		&"green_dusty":
			return _warn(PhoneFeed.STATUS, _t("Your solar panels are filthy"),
				_t("Sand swallows %s of the sun. Wipe them on site or pray for rain.") % _percent("loss"))
		&"green_leased":
			feed.message(LANDLORD, _t("Wind park"), t,
				_t("Turbine %d is all yours. I left the rotor brake on, or she runs off without you. The lever is at the foot of the tower.") % (_int("turbine") + 1))
			return _info(PhoneFeed.SITES, _t("Turbine %d leased") % (_int("turbine") + 1),
				_t("Drive up to Hot Air Ridge and release the rotor brake."), true, LANDLORD)
		&"green_started":
			return _good(PhoneFeed.SITES, _t("Turbine %d is turning") % (_int("turbine") + 1), _t("From now on you check the weather for a living."))
		&"green_storm":
			return _warn(PhoneFeed.STATUS, _t("Storm: wind turbines stopped"), _t("They turn their blades out of the wind until it is over."))
		&"green_stuck":
			return _warn(PhoneFeed.STATUS, _t("Turbine %d is stuck") % (_int("turbine") + 1), _t("The storm slammed the rotor brake shut. Someone has to drive up and release it."))
		&"green_battery_ordered":
			return _info(PhoneFeed.DELIVERIES, _t("Battery container ordered"),
				(_t("A truck drops it at the data center in %s.") if e.get("place") == Renewables.BATTERY_DC
					else _t("A truck drops it at the solar field in %s.")) % Fmt.duration(float(e.get("hours", 0.0))), false)
		&"green_battery_ready":
			return _good(PhoneFeed.SITES, _t("Battery %d connected") % _int("units"), _t("It fills up when power is cheap and empties when it is not."))
	return {}
