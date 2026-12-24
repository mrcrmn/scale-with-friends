extends RefCounted
## Lieferungen: Filter, Zeilen mit Status und Aktion, Detail mit Zeitleiste.

const FILTERS := [[&"all", "All"], [&"way", "On the way"], [&"arrived", "Arrived"],
	[&"received", "Received"], [&"problems", "Problems"]]


static func data(os: Control, snap: Dictionary) -> Dictionary:
	var v := AppViews.deliveries(snap)
	var filter: StringName = os.get_state("del_filter", &"all")
	var sel: int = os.get_state("del_sel", -1)
	var counts := {}
	var rows: Array = []
	var selected := {}
	for r: Dictionary in v.open + v.done:
		for f: Array in FILTERS:
			counts[f[0]] = int(counts.get(f[0], 0)) + (1 if _match(r, f[0]) else 0)
		if _match(r, filter):
			rows.append(r)
		if int(r.id) == sel:
			selected = r
	if selected.is_empty() and not rows.is_empty():
		selected = rows[0]
	return {"filter": filter, "counts": counts, "rows": rows, "sel": selected, "empty_text": v.empty_text,
		"waypoint": Game.waypoint.duplicate()}


static func _match(r: Dictionary, f: StringName) -> bool:
	match f:
		&"way":
			return r.status == OrderBook.UNTERWEGS
		&"arrived":
			return r.status == OrderBook.ANGEKOMMEN
		&"received":
			return r.status == OrderBook.ERHALTEN or r.status == OrderBook.RETOURE
		&"problems":
			return r.level == AppViews.ALERT or r.delayed
	return true


static func build(os: Control, d: Dictionary) -> Control:
	var has_sel: bool = not d.sel.is_empty()
	var rows: Array = d.rows.map(func(r: Dictionary) -> Control: return _row(os, r, has_sel and int(d.sel.id) == int(r.id)))
	if rows.is_empty():
		rows = [OsUi.empty("app-deliveries", d.empty_text if d.filter == &"all" else Fmt.t("Nothing here."))]
	return UiKit.vbox(14, [
		OsUi.chips(FILTERS, d.counts, d.filter, func(id: StringName) -> void: os.set_state("del_filter", id)),
		UiKit.hbox(18, [
			OsUi.column(0, 10, rows),
			OsUi.column(360, 14, [_detail(os, d.sel, d.waypoint)]) if has_sel else null])])


static func _icon(r: Dictionary) -> String:
	if r.damaged and r.status == OrderBook.ERHALTEN:
		return "delivery-damaged"
	if r.wrong and r.status == OrderBook.ERHALTEN:
		return "delivery-wrong"
	if r.status == OrderBook.ANGEKOMMEN:
		return "delivery-arrived"
	if r.delayed and r.status == OrderBook.UNTERWEGS:
		return "delivery-late"
	return "car" if r.pickup else "package"


static func _row(os: Control, r: Dictionary, selected: bool) -> Control:
	var tone := UiKit.level_tone(r.level)
	var c := UiKit.card(UiKit.PAPER, 16)
	c.add_child(UiKit.hbox(12, [
		UiKit.icon_tile(_icon(r), UiKit.TONES[tone][0], 44),
		UiKit.expand(UiKit.vbox(4, [
			UiKit.hbox(8, [UiKit.line(r.title, 16), UiKit.mono("#%d" % int(r.id), 13, UiKit.SOFT)]),
			UiKit.hbox(8, [UiKit.tag(r.status_text, tone), UiKit.line(r.shop if r.to_text == "" else "%s → %s" % [r.shop, r.to_text], 13, UiKit.SOFT, &"body")]),
			UiKit.bar(float(r.progress), UiKit.SKY, 10) if r.status == OrderBook.UNTERWEGS else null])),
		_action(os, r)]))
	return OsUi.clickable(c, func() -> void: os.set_state("del_sel", int(r.id)), selected)


static func _action(os: Control, r: Dictionary) -> Control:
	if &"return" in r.actions:
		return UiKit.button(Fmt.t("Send back"), &"danger", "delivery-damaged", 36, func() -> void:
			os.run(AppCommands.return_order(int(r.id)), Fmt.t("Return label printed. Replacement on its way.")))
	if r.status == OrderBook.ANGEKOMMEN and r.pickup:
		return UiKit.button(Fmt.t("Waypoint"), &"butter", "waypoint", 36, func() -> void:
			Game.set_waypoint(Fmt.t("Pick up at %s") % r.shop, _place(r))
			os.toast(Fmt.t("Waypoint set: %s") % r.shop, &"info"))
	return null


## Ort des Ladens auf Karte und Navi
static func _place(r: Dictionary) -> StringName:
	return StoreShelf.PLACES.get(StoreShelf.NAMES.find_key(r.shop), &"shop")


static func _detail(os: Control, r: Dictionary, waypoint: Dictionary) -> Control:
	var s := OsUi.section(_icon(r), Fmt.t("Order #%d") % int(r.id), null, [
		UiKit.label(r.title, 18, UiKit.INK, &"bold"),
		OsUi.grid(2, 10, [OsUi.figure(Fmt.t("Total"), r.total_text, 18), OsUi.figure(Fmt.t("Ordered"), r.placed_text, 18)]),
		UiKit.hbox(8, [UiKit.label(Fmt.t("Deliver to"), 14, UiKit.SOFT), UiKit.tag(r.to_text, &"info", "package")]) if r.to_text != "" else null])
	# Zeitleiste: bestellt → unterwegs → angekommen → erhalten
	var steps := [
		["check", Fmt.t("Ordered"), true],
		["car" if r.pickup else "package", Fmt.t("Being prepared") if r.pickup else Fmt.t("On the way"), true],
		["delivery-arrived", Fmt.t("Ready at %s") % r.shop if r.pickup else r.door_text,
			r.status != OrderBook.UNTERWEGS],
		["status-ok", Fmt.t("Received"), r.status == OrderBook.ERHALTEN or r.status == OrderBook.RETOURE],
	]
	if r.pickup and r.status == OrderBook.ERHALTEN:
		steps = [["car", Fmt.t("Taken off the shelf"), true], ["check", Fmt.t("Paid at the checkout"), true]]
	if r.status == OrderBook.RETOURE:
		steps.append(["continue", Fmt.t("Sent back · replacement coming"), true])
	elif r.level == AppViews.ALERT:
		steps.append(["delivery-damaged", r.status_text, true])
	for st: Array in steps:
		OsUi.add(s, _step(st[0], st[1], st[2]))
	OsUi.add(s, UiKit.para(r.status_text, 14))
	if r.status == OrderBook.ANGEKOMMEN:
		var hint := Fmt.t("Drive the van to %s and grab it from the counter.") % r.shop if r.pickup \
			else Fmt.t("It's %s. Carry it in.") % r.at_text
		OsUi.add(s, UiKit.callout("status-info", "", hint, &"info"))
		if r.pickup and StringName(waypoint.get("place", &"")) == _place(r):
			OsUi.add(s, UiKit.tag(Fmt.t("Waypoint active"), &"ok", "waypoint"))
	var act := _action(os, r)
	if act:
		OsUi.add(s, act)
	return s


static func _step(icon_name: String, text: String, reached: bool) -> Control:
	var tile := UiKit.icon_tile(icon_name, UiKit.MINT_BG if reached else UiKit.CREAM, 30, 999)
	tile.modulate.a = 1.0 if reached else 0.5
	return UiKit.hbox(10, [tile, UiKit.label(text, 15, UiKit.INK, &"bold") if reached else UiKit.label(text, 15, UiKit.SOFT)])
