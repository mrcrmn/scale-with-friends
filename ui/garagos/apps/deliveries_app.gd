extends RefCounted
## Lieferungen: Filter, Zeilen mit Status und Aktion, Detail mit Zeitleiste.

const FILTERS := [[&"all", "All"], [&"way", "On the way"], [&"arrived", "Arrived"],
	[&"received", "Received"], [&"problems", "Problems"]]


static func data(os: Control, snap: Dictionary) -> Dictionary:
	var v := AppViews.deliveries(snap)
	var filter: StringName = os.get_state("del_filter", &"all")
	var all: Array = v.open + v.done
	var counts := {}
	var rows: Array = []
	for f: Array in FILTERS:
		counts[f[0]] = 0
	for r: Dictionary in all:
		r.erase("progress_raw")
		for f: Array in FILTERS:
			if _match(r, f[0]):
				counts[f[0]] += 1
		if _match(r, filter):
			rows.append(r)
	var sel: int = os.get_state("del_sel", -1)
	var selected := {}
	for r: Dictionary in all:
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
	var root := UiKit.vbox(14)
	var opts: Array = []
	for f: Array in FILTERS:
		opts.append([f[0], Fmt.t(f[1]), int(d.counts.get(f[0], 0))])
	root.add_child(OsUi.chips(opts, d.filter, func(id: StringName) -> void: os.set_state("del_filter", id)))
	var h := UiKit.hbox(18)
	root.add_child(h)
	var left := OsUi.column(0, 10)
	h.add_child(left)
	if d.rows.is_empty():
		left.add_child(OsUi.empty("app-deliveries", d.empty_text if d.filter == &"all" else Fmt.t("Nothing here.")))
	for r: Dictionary in d.rows:
		left.add_child(_row(os, r, not d.sel.is_empty() and int(d.sel.id) == int(r.id)))
	if not d.sel.is_empty():
		var right := OsUi.column(360, 14)
		right.add_child(_detail(os, d.sel, d.waypoint))
		h.add_child(right)
	return root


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
	var c := UiKit.card(UiKit.PAPER, 16, 2, 12)
	var h := UiKit.hbox(12)
	var tile := UiKit.icon_tile(_icon(r), UiKit.TONES[tone][0], 44, 12)
	h.add_child(tile)
	var v := UiKit.vbox(4)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var top := UiKit.hbox(8)
	var t := UiKit.label(r.title, 16, UiKit.INK, &"bold")
	t.clip_text = true
	t.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(t)
	top.add_child(UiKit.mono("#%d" % int(r.id), 13, UiKit.SOFT))
	v.add_child(top)
	var mid := UiKit.hbox(8)
	mid.add_child(UiKit.tag(r.status_text, tone))
	mid.add_child(UiKit.para(r.shop, 13))
	v.add_child(mid)
	if r.status == OrderBook.UNTERWEGS:
		v.add_child(UiKit.bar(float(r.progress), UiKit.SKY, 10))
	h.add_child(v)
	var act := _action(os, r)
	if act:
		h.add_child(act)
	c.add_child(h)
	return OsUi.clickable(c, func() -> void: os.set_state("del_sel", int(r.id)), selected)


static func _action(os: Control, r: Dictionary) -> Control:
	if &"return" in r.actions:
		var b := UiKit.button(Fmt.t("Send back"), &"danger", "delivery-damaged", 36)
		b.pressed.connect(func() -> void: os.run(AppCommands.return_order(int(r.id)), Fmt.t("Return label printed. Replacement on its way.")))
		return b
	if r.status == OrderBook.ANGEKOMMEN and r.pickup:
		var b := UiKit.button(Fmt.t("Waypoint"), &"butter", "waypoint", 36)
		b.pressed.connect(func() -> void:
			Game.set_waypoint(Fmt.t("Pick up at %s") % r.shop, StringName(r.shop))
			os.toast(Fmt.t("Waypoint set: %s") % r.shop, &"info"))
		return b
	return null


static func _detail(os: Control, r: Dictionary, waypoint: Dictionary) -> Control:
	var s := OsUi.section(_icon(r), Fmt.t("Order #%d") % int(r.id))
	OsUi.add(s, UiKit.label(r.title, 18, UiKit.INK, &"bold"))
	var g := OsUi.grid(2, 10)
	g.add_child(OsUi.figure(Fmt.t("Total"), r.total_text, 18))
	g.add_child(OsUi.figure(Fmt.t("Ordered"), r.placed_text, 18))
	OsUi.add(s, g)
	# Zeitleiste: bestellt → unterwegs → angekommen → erhalten
	var steps := [
		["check", Fmt.t("Ordered"), true],
		["car" if r.pickup else "package", Fmt.t("Being prepared") if r.pickup else Fmt.t("On the way"), true],
		["delivery-arrived", Fmt.t("Ready at %s") % r.shop if r.pickup else Fmt.t("At the front door"),
			r.status != OrderBook.UNTERWEGS],
		["status-ok", Fmt.t("Received"), r.status == OrderBook.ERHALTEN or r.status == OrderBook.RETOURE],
	]
	if r.status == OrderBook.RETOURE:
		steps.append(["continue", Fmt.t("Sent back · replacement coming"), true])
	elif r.level == AppViews.ALERT:
		steps.append(["delivery-damaged", r.status_text, true])
	for i in steps.size():
		var st: Array = steps[i]
		var row := UiKit.hbox(10)
		var tile := UiKit.icon_tile(st[0], UiKit.MINT_BG if st[2] else UiKit.CREAM, 30, 999)
		if not st[2]:
			tile.modulate = Color(1, 1, 1, 0.5)
		row.add_child(tile)
		row.add_child(UiKit.label(st[1], 15, UiKit.INK if st[2] else UiKit.SOFT, &"bold" if st[2] else &"body"))
		OsUi.add(s, row)
	OsUi.add(s, UiKit.para(r.status_text, 14))
	if r.status == OrderBook.ANGEKOMMEN:
		var hint := Fmt.t("Drive the station wagon to %s and grab it from the counter.") % r.shop if r.pickup \
			else Fmt.t("It's waiting at the front door. Carry it in.")
		OsUi.add(s, UiKit.callout("status-info", "", hint, &"info"))
		if r.pickup and String(waypoint.get("place", "")) == String(r.shop):
			OsUi.add(s, UiKit.tag(Fmt.t("Waypoint active"), &"ok", "waypoint"))
	var act := _action(os, r)
	if act:
		OsUi.add(s, act)
	return s
