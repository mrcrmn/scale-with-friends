extends RefCounted
## Shop: Produktkarten nach Kategorie, Warenkorb mit Paket/Abholung, Gesamtpreis, Bestellen.

const FILTERS := [[&"all", "All"], [&"setup", "Setup"], [&"gpu", "GPUs"], [&"server", "Servers"], [&"cooling", "Cooling"]]

## Reihenfolge der Gruppen in „Alle“ (Einrichtung zuerst)
const GROUP_ORDER := [&"setup", &"server", &"gpu", &"cooling", &""]


static func _group(kind: StringName) -> StringName:
	if kind in [&"fan", &"ac"]:
		return &"cooling"
	if kind in [&"tool", &"rack"]:
		return &"setup"
	return kind if kind in [&"server", &"gpu"] else &""


static func data(os: Control, snap: Dictionary) -> Dictionary:
	var kinds := {}
	for c: Dictionary in snap.get("catalog", []):
		kinds[c.id] = StringName((c.get("spec", {}) as Dictionary).get("kind", &""))
	var filter: StringName = os.get_state("shop_filter", &"all")
	var cart: Dictionary = os.get_state("cart", {})
	var items: Array = []
	var counts := {&"all": 0, &"setup": 0, &"gpu": 0, &"server": 0, &"cooling": 0}
	for it: Dictionary in AppViews.shop(snap):
		var kind: StringName = kinds.get(it.id, &"")
		var group := _group(kind)
		it.kind = kind
		it.rank = GROUP_ORDER.find(group) * 100 + counts[&"all"]
		var data := ItemDB.get_item(it.id)
		it.icon = data.icon if kind in [&"tool", &"rack"] and data and data.icon != "" else OsUi.kind_icon(kind)
		counts[&"all"] += 1
		if counts.has(group):
			counts[group] += 1
		if filter == &"all" or group == filter:
			items.append(it)
	# Einrichtung zuerst: so steht vorn, was das Tutorial gerade will
	items.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.rank) < int(b.rank))
	var lines: Array = []
	var total := 0.0
	for id: StringName in cart:
		var q := AppViews.quote(snap, id, int(cart[id]))
		var item := {}
		for it: Dictionary in AppViews.shop(snap):
			if it.id == id:
				item = it
		if item.is_empty():
			continue
		total += float(q.total)
		lines.append({"id": id, "name": item.name, "qty": int(cart[id]), "total_text": q.total_text,
			"pickup": item.pickup, "kind": kinds.get(id, &""), "max_qty": item.max_qty, "shop": item.shop})
	var st: Dictionary = snap.stats
	var after := float(st.get("cash", 0.0)) - total
	return {
		"filter": filter, "counts": counts, "items": items, "lines": lines,
		"total": total, "total_text": Fmt.money(total),
		"after_text": Fmt.money(after), "after_level": &"ok" if after >= 0.0 else (&"warn" if float(st.get("available", 0.0)) >= total else &"alert"),
		"can_order": not lines.is_empty() and float(st.get("available", 0.0)) >= total,
	}


static func build(os: Control, d: Dictionary) -> Control:
	var root := UiKit.hbox(18)
	var left := OsUi.column(0, 14)
	var right := OsUi.column(330, 14)
	root.add_child(left)
	root.add_child(right)
	var opts: Array = []
	for f: Array in FILTERS:
		opts.append([f[0], Fmt.t(f[1]), int(d.counts.get(f[0], 0))])
	left.add_child(OsUi.chips(opts, d.filter, func(id: StringName) -> void: os.set_state("shop_filter", id)))
	var g := OsUi.grid(3)
	for it: Dictionary in d.items:
		g.add_child(_card(os, it))
	left.add_child(g)
	if d.items.is_empty():
		left.add_child(OsUi.empty("app-shop", Fmt.t("Sold out. Check back tomorrow.")))
	right.add_child(_cart(os, d))
	return root


static func _card(os: Control, it: Dictionary) -> Control:
	var p := UiKit.panel(UiKit.PAPER, 18, 6, 14)
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var v := UiKit.vbox(8)
	p.add_child(v)
	var top := UiKit.hbox(10)
	top.add_child(UiKit.icon_tile(String(it.get("icon", OsUi.kind_icon(it.kind))), OsUi.kind_bg(it.kind), 48, 14))
	top.add_child(UiKit.hspace())
	top.add_child(UiKit.tag(it.stock_text, UiKit.level_tone(it.stock_level)))
	v.add_child(top)
	var name := UiKit.label(it.name, 17, UiKit.INK, &"bold")
	name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(name)
	v.add_child(UiKit.caps(it.shop))
	var desc := UiKit.para(it.desc, 13)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.max_lines_visible = 3
	desc.custom_minimum_size.x = 180
	v.add_child(desc)
	var specs := HFlowContainer.new()
	specs.add_theme_constant_override("h_separation", 6)
	specs.add_theme_constant_override("v_separation", 6)
	for sp: String in it.specs:
		specs.add_child(UiKit.tag(sp, &"neutral"))
	v.add_child(specs)
	v.add_child(UiKit.vspace())
	var del := UiKit.hbox(6)
	del.add_child(UiKit.icon("car" if it.pickup else "package", 18))
	var del_text := UiKit.para(it.delivery_text, 13)
	del_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	del.add_child(del_text)
	v.add_child(del)
	var bottom := UiKit.hbox(8)
	bottom.add_child(UiKit.mono(it.price_text, 20))
	bottom.add_child(UiKit.hspace())
	var b := UiKit.button(Fmt.t("+ Add"), &"primary", "", 36)
	var in_cart: int = (os.get_state("cart", {}) as Dictionary).get(it.id, 0)
	b.disabled = int(it.max_qty) <= in_cart
	b.tooltip_text = Fmt.t("Not enough money") if not it.affordable else ""
	b.pressed.connect(func() -> void: _change(os, it.id, 1, int(it.max_qty)))
	bottom.add_child(b)
	v.add_child(bottom)
	return p


static func _change(os: Control, id: StringName, delta: int, max_qty: int) -> void:
	var cart: Dictionary = (os.get_state("cart", {}) as Dictionary).duplicate()
	var q := clampi(int(cart.get(id, 0)) + delta, 0, max_qty)
	if q <= 0:
		cart.erase(id)
	else:
		cart[id] = q
	os.set_state("cart", cart)


static func _cart(os: Control, d: Dictionary) -> Control:
	var s := OsUi.section("app-shop", Fmt.t("Cart"), UiKit.badge(d.lines.size()) if not d.lines.is_empty() else null)
	if d.lines.is_empty():
		OsUi.add(s, OsUi.empty("package", Fmt.t("Your cart is empty.")))
		return s
	for l: Dictionary in d.lines:
		var c := UiKit.card(UiKit.CREAM, 14, 2, 10)
		var v := UiKit.vbox(6)
		var top := UiKit.hbox(8)
		top.add_child(UiKit.icon(OsUi.kind_icon(l.kind), 22))
		var n := UiKit.label(l.name, 15, UiKit.INK, &"bold")
		n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		n.clip_text = true
		n.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		top.add_child(n)
		top.add_child(UiKit.mono(l.total_text, 15))
		v.add_child(top)
		var row := UiKit.hbox(6)
		row.add_child(UiKit.tag(Fmt.t("Pickup at %s") % l.shop if l.pickup else Fmt.t("Parcel"), &"warn" if l.pickup else &"info", "car" if l.pickup else "package"))
		row.add_child(UiKit.hspace())
		var minus := UiKit.button("−", &"secondary", "", 30)
		minus.custom_minimum_size.x = 30
		minus.pressed.connect(func() -> void: _change(os, l.id, -1, int(l.max_qty)))
		row.add_child(minus)
		row.add_child(UiKit.mono(str(l.qty), 15))
		var plus := UiKit.button("+", &"secondary", "", 30)
		plus.custom_minimum_size.x = 30
		plus.disabled = int(l.qty) >= int(l.max_qty)
		plus.pressed.connect(func() -> void: _change(os, l.id, 1, int(l.max_qty)))
		row.add_child(plus)
		v.add_child(row)
		c.add_child(v)
		OsUi.add(s, c)
	OsUi.add(s, UiKit.rule())
	var tot := UiKit.hbox(8)
	tot.add_child(UiKit.label(Fmt.t("Total"), 17, UiKit.INK, &"bold"))
	tot.add_child(UiKit.hspace())
	tot.add_child(UiKit.mono(d.total_text, 22))
	OsUi.add(s, tot)
	var after := UiKit.hbox(8)
	after.add_child(UiKit.para(Fmt.t("Balance afterwards"), 14))
	after.add_child(UiKit.hspace())
	after.add_child(UiKit.tag(d.after_text, UiKit.level_tone(d.after_level)))
	OsUi.add(s, after)
	var b := UiKit.button(Fmt.t("Place order"), &"ok", "check")
	b.disabled = not d.can_order
	b.tooltip_text = "" if d.can_order else Fmt.t("Not enough money, even with credit")
	b.pressed.connect(func() -> void: _order(os, d.lines))
	OsUi.add(s, b)
	return s


static func _order(os: Control, lines: Array) -> void:
	var placed := 0
	for l: Dictionary in lines:
		if os.run(AppCommands.order(l.id, int(l.qty))):
			placed += 1
	if placed > 0:
		os.state.erase("cart")
		os.toast(Fmt.t("Order placed. Track it in Deliveries."), &"ok")
		os.set_state("shop_filter", os.get_state("shop_filter", &"all"))
