extends RefCounted
## Immobilien: alle Standorte als Karten. Gemietete zeigen Last, Temperatur und GPUs,
## freie lassen sich mieten (Kaution sofort, Miete monatlich), gesperrte nennen die Bedingung.
## Das Rechenzentrum wird erst gebaut und bekommt später stärkere Netzanschlüsse.


const Turbines := preload("res://ui/garagos/apps/power_turbines.gd")


static func data(os: Control, snap: Dictionary) -> Dictionary:
	var d := AppViews.sites(snap)
	# Die Turbinen gehören in die App „Power“; hier stehen sie nur, solange es die nicht gibt
	d.turbines = {} if ResourceLoader.exists("res://ui/garagos/apps/power_app.gd") else Turbines.data(os, snap)
	return d


static func build(os: Control, d: Dictionary) -> Control:
	return UiKit.vbox(18, [
		OsUi.grid(2, 18, d.rows.map(func(s: Dictionary) -> Control: return _site(os, s))),
		Turbines.build(os, d.turbines) if not d.turbines.is_empty() else null,
		UiKit.callout("car", Fmt.t("Moving day"), d.move_text, &"info"),
		UiKit.callout("compute", Fmt.t("Fiber link"), d.pool_text, &"lilac")])


static func _site(os: Control, s: Dictionary) -> Control:
	var rented: bool = s.state == &"rented"
	var big: bool = int(s.tier) > 1
	var tone := UiKit.level_tone(s.level) if rented else (&"info" if s.state in [&"available", &"building"] else &"cream")
	var parts: Array = [
		UiKit.hbox(12, [
			UiKit.icon_tile("app-realestate" if big else "laptop", UiKit.LILAC_BG if big else UiKit.CREAM, 44),
			UiKit.expand(UiKit.vbox(0, [UiKit.title(s.name, 20), UiKit.caps(Fmt.t("Tier %d") % int(s.tier))])),
			UiKit.tag(s.status_text, tone, "lock" if s.state == &"locked" else "")]),
		_line(Fmt.t("Rent"), s.rent_text),
		_line(s.deposit_name, s.deposit_text) if s.deposit_text != "" and s.state in [&"available", &"locked"] else null,
		_line(Fmt.t("Building time"), s.build_text) if s.build_text != "" and s.state in [&"available", &"locked"] else null,
		_line(Fmt.t("Power"), s.power_text),
		_line(Fmt.t("Space"), s.racks_text)]
	if rented:
		parts.append_array([
			UiKit.rule(),
			_gauge(Fmt.t("Load"), clampf(float(s.load), 0.0, 1.0), UiKit.load_color(s.load, 0.7, 0.9), s.load_text),
			UiKit.flow(6, [UiKit.tag(s.temp_text, UiKit.level_tone(s.level), "temperature"),
				UiKit.tag(s.gpus_text, &"cream", "gpu"), UiKit.tag(s.door_text, &"cream")]),
			_hookup(os, s),
			_neighbors(os, s)])
	elif s.state == &"building":
		parts.append(UiKit.vbox(8, [UiKit.rule(), _gauge(Fmt.t("Progress"), float(s.progress), UiKit.SKY, s.progress_text)]))
	elif s.can_rent and s.build_text != "":
		parts.append(os.mark(&"rent", UiKit.gate(UiKit.button(Fmt.t("Build it"), &"ok", "check", 44,
			func() -> void: os.run(AppCommands.rent_site(s.id), Fmt.t("Construction started. Hard hats on!"))),
			s.affordable, Fmt.t("You can't cover the construction"))))
	elif s.can_rent:
		parts.append(os.mark(&"rent", UiKit.gate(UiKit.button(Fmt.t("Rent it"), &"ok", "check", 44,
			func() -> void: os.run(AppCommands.rent_site(s.id), Fmt.t("%s rented! Keys are in the door.") % s.name)),
			s.affordable, Fmt.t("You can't cover the deposit"))))
	return OsUi.sheet(parts)


static func _line(caption: String, value: String) -> Control:
	return UiKit.spread([UiKit.caps(caption)], [UiKit.mono(value, 15)])


static func _gauge(caption: String, value: float, color: Color, text: String) -> Control:
	return UiKit.hbox(8, [UiKit.caps(caption), UiKit.row_bar(value, color), UiKit.mono(text, 13)])


## Netzanschluss: wie viel der Anschluss bei Volllast noch hergibt, dazu die nächste Ausbaustufe.
static func _hookup(os: Control, s: Dictionary) -> Control:
	var h: Dictionary = s.hookup
	if h.is_empty():
		return null
	var order := UiKit.button(h.order_text, &"secondary", "power", 40,
		func() -> void: os.run(AppCommands.order_hookup(s.id), Fmt.t("Ordered. The street will be dug up shortly.")))
	return UiKit.vbox(8, [
		UiKit.rule(),
		_gauge(Fmt.t("Grid connection"), float(h.ratio), UiKit.load_color(h.ratio, 0.8, 0.95), h.text),
		_gauge(Fmt.t("Upgrade"), float(h.progress), UiKit.SKY, h.pending_text) if h.pending
			else UiKit.gate(order, h.can_order and h.affordable, Fmt.t("Not enough money") if h.can_order else h.order_text),
		UiKit.caps(h.wait_text) if h.wait_text != "" else null])


## Nachbarschaft: Zustimmung als Balken, Stimmung als Schild, dazu das Straßenfest.
static func _neighbors(os: Control, s: Dictionary) -> Control:
	var party := UiKit.button(s.party_text, &"lilac", "users", 40,
		func() -> void: os.run(AppCommands.sponsor_party(s.id), Fmt.t("Party's on! The neighbors love a bouncy castle.")))
	UiKit.gate(party, s.can_party and s.party_affordable, Fmt.t("Not enough money") if s.can_party else s.party_hint)
	return UiKit.vbox(8, [
		UiKit.rule(),
		_gauge(Fmt.t("Neighbors"), float(s.acceptance), UiKit.traffic(s.acceptance, 0.6, 0.3), s.acceptance_text),
		UiKit.tag(s.mood_text, UiKit.level_tone(s.mood_level), "neighbor-complaint"),
		party,
		UiKit.caps(s.party_hint) if s.party_hint != "" else null])
