extends RefCounted
## Shop: Produktkarten nach Kategorie, Warenkorb, Gesamtpreis, Bestellen.
## Im Warenkorb wählt man, wohin der Bote kommt (ShipTo) oder dass man selbst abholt (SelfPickup). Vorgegeben
## ist der Standort des Laptops; am Terminal vor dem Händler also das Abholen.

const FILTERS := [[&"all", "All"], [&"setup", "Setup"], [&"gpu", "GPUs"], [&"server", "Servers"], [&"turnkey", "Racks"], [&"cooling", "Cooling"], [&"extra", "Extras"]]

## Reihenfolge der Gruppen in „Alle“ (Einrichtung zuerst)
const GROUP_ORDER := [&"setup", &"server", &"gpu", &"turnkey", &"cooling", &"extra", &""]


static func _group(kind: StringName) -> StringName:
	if kind in [&"fan", &"ac"]:
		return &"cooling"
	if kind in [&"tool", &"rack"]:
		return &"setup"
	if kind == &"boost":
		return &"extra"
	return kind if kind in [&"server", &"gpu", &"turnkey"] else &""


static func data(os: Control, snap: Dictionary) -> Dictionary:
	var kinds := {}
	for c: Dictionary in snap.get("catalog", []):
		kinds[c.id] = StringName((c.get("spec", {}) as Dictionary).get("kind", &""))
	var filter: StringName = os.get_state("shop_filter", &"all")
	var wish: StringName = os.get_state(ShipTo.STATE, os.site)
	var own := (snap.get("sites", []) as Array).filter(func(s: Dictionary) -> bool: return bool(s.get("rented", false)))
	var offers := AppViews.shop(snap, wish)
	var items: Array = []
	var counts := {&"all": 0, &"setup": 0, &"gpu": 0, &"server": 0, &"turnkey": 0, &"cooling": 0, &"extra": 0}
	for it: Dictionary in offers:
		var kind: StringName = kinds.get(it.id, &"")
		var group := _group(kind)
		it.kind = kind
		# Karten und Server nützen im Rechenzentrum nichts und gehen dorthin, wo Racks stehen
		it.rerouted = it.to != wish and wish != ShipTo.SHOP and not it.pickup and kind in ShipTo.NEEDS_RACK
		it.rank = GROUP_ORDER.find(group) * 100 + counts[&"all"]
		var item := ItemDB.get_item(it.id)
		it.icon = item.icon if kind in [&"tool", &"rack", &"gpu"] and item and item.icon != "" else OsUi.kind_icon(kind)
		counts[&"all"] += 1
		if counts.has(group):
			counts[group] += 1
		if filter == &"all" or group == filter:
			items.append(it)
	# Einrichtung zuerst: so steht vorn, was das Tutorial gerade will
	items.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.rank) < int(b.rank))
	var lines := _cart_lines(snap, offers, os.get_state("cart", {}), wish)
	var total := 0.0
	var saves := 0.0       # so viel weniger kostet es, wenn man selbst fährt
	for l: Dictionary in lines:
		total += l.total
		saves += l.saves
	var st: Dictionary = snap.stats
	var after := float(st.get("cash", 0.0)) - total
	var affordable := float(st.get("available", 0.0)) >= total
	return {
		"filter": filter, "counts": counts, "items": items, "lines": lines,
		"total": total, "total_text": Fmt.money(total),
		"after_text": Fmt.money(after), "after_level": &"ok" if after >= 0.0 else (&"warn" if affordable else &"alert"),
		"can_order": not lines.is_empty() and affordable, "to": wish,
		"sites": own.map(func(s: Dictionary) -> StringName: return StringName(s.id)), "kiosk": os.site == ShipTo.SHOP,
		"saves": saves, "saves_text": Fmt.money(saves),
		"rest": wish == ShipTo.SHOP and lines.any(func(l: Dictionary) -> bool: return not l.pickup),
		"rerouted": lines.any(func(l: Dictionary) -> bool: return l.rerouted),
	}


## Warenkorb (id → Anzahl) als Zeilen; was es nicht mehr gibt, fällt heraus.
static func _cart_lines(snap: Dictionary, offers: Array, cart: Dictionary, wish: StringName) -> Array:
	var by_id := {}
	for it: Dictionary in offers:
		by_id[it.id] = it
	var lines: Array = []
	for id: StringName in cart:
		if not by_id.has(id):
			continue
		var it: Dictionary = by_id[id]
		var n := int(cart[id])
		var enough: bool = int(it.left) < 0 or n <= int(it.left)
		# Mehr, als am Tresen liegt, bringt der Bote
		var pickup: bool = it.pickup and (enough or it.only_pickup)
		var to: StringName = it.to if pickup or not it.pickup else it.drop
		var q := AppViews.quote(snap, id, n, to)
		lines.append({"id": id, "name": it.name, "qty": n, "total": float(q.total), "total_text": q.total_text,
			"pickup": pickup, "turnkey": it.turnkey, "icon": it.icon, "max_qty": it.max_qty,
			"saves": float(it.saves) * n if enough else 0.0,
			"to": to, "rerouted": it.rerouted, "away": to != wish and not it.only_pickup})
	return lines


static func build(os: Control, d: Dictionary) -> Control:
	var cards: Array = d.items.map(func(it: Dictionary) -> Control: return _card(os, it))
	return UiKit.hbox(18, [
		OsUi.column(0, 14, [
			OsUi.chips(FILTERS, d.counts, d.filter, func(id: StringName) -> void: os.set_state("shop_filter", id), os),
			OsUi.grid(3, 14, cards),
			OsUi.empty("app-shop", Fmt.t("Sold out. Check back tomorrow.")) if cards.is_empty() else null]),
		OsUi.column(330, 14, [_cart(os, d)])])


static func _card(os: Control, it: Dictionary) -> Control:
	var name := UiKit.label(it.name, 17, UiKit.INK, &"bold")
	name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var desc := UiKit.para(it.desc, 13)
	desc.max_lines_visible = 3
	desc.custom_minimum_size.x = 180
	# Lange Händlernamen kürzen, sonst schieben sie die Seite über den Bildschirmrand
	var shop := UiKit.caps(it.shop)
	shop.clip_text = true
	shop.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var in_cart: int = (os.get_state("cart", {}) as Dictionary).get(it.id, 0)
	var b := UiKit.button(Fmt.t("+ Add"), &"primary", "", 36, func() -> void: _change(os, it.id, 1, int(it.max_qty)))
	b.disabled = int(it.max_qty) <= in_cart
	b.tooltip_text = Fmt.t("Not enough money") if not it.affordable else (it.full_text if it.turnkey and int(it.max_qty) == 0 else "")
	var tags: Array = Array(it.specs).map(func(sp: String) -> Control: return UiKit.tag(sp))
	if it.grade != "":   # Rechenzentrumsware fällt durch das blaue Etikett auf
		tags.push_front(UiKit.tag(it.grade, &"info" if it.enterprise else &"cream"))
	os.mark(StringName("item:%s" % it.id), b)
	return OsUi.sheet([
		UiKit.spread([UiKit.icon_tile(it.icon, OsUi.kind_bg(it.kind), 48, 14)],
			[UiKit.tag(it.stock_text, UiKit.level_tone(it.stock_level))], 10),
		name,
		shop,
		desc,
		UiKit.flow(6, tags),
		UiKit.vspace(),
		UiKit.hbox(6, [UiKit.icon("car" if it.pickup else "package", 18), UiKit.expand(UiKit.para(it.delivery_text, 13))]),
		UiKit.spread([UiKit.mono(it.price_text, 20)], [b])], 8, 14)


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
	OsUi.add(s, _ship_to(os, d))
	if d.lines.is_empty():
		OsUi.add(s, OsUi.empty("package", Fmt.t("Your cart is empty.")))
		return s
	for l: Dictionary in d.lines:
		OsUi.add(s, _cart_line(os, l))
	OsUi.add(s, UiKit.rule())
	OsUi.add(s, UiKit.spread([UiKit.label(Fmt.t("Total"), 17, UiKit.INK, &"bold")], [UiKit.mono(d.total_text, 22)]))
	OsUi.add(s, UiKit.spread([UiKit.label(Fmt.t("Balance afterwards"), 14, UiKit.SOFT)], [UiKit.tag(d.after_text, UiKit.level_tone(d.after_level))]))
	OsUi.add(s, os.mark(&"order", UiKit.gate(UiKit.button(Fmt.t("Place order"), &"ok", "check", 44, func() -> void: _order(os, d.lines)),
		d.can_order, Fmt.t("Not enough money, even with credit"))))
	return s


## Liefern lassen (an welchen Standort?) oder selbst abholen.
static func _ship_to(os: Control, d: Dictionary) -> Control:
	var pick := func(id: StringName, text: String, icon: String) -> Control:
		return os.mark(StringName("to:%s" % id), UiKit.button(text, &"night" if id == d.to else &"secondary", icon, 34,
			func() -> void: os.set_state(ShipTo.STATE, id)))
	var picks: Array = d.sites.map(func(id: StringName) -> Control: return pick.call(id, ShipText.short(id), "package"))
	picks.append(pick.call(ShipTo.SHOP, Fmt.t("Pick up −%d%%") % roundi(SelfPickup.SHARE * 100.0), "car"))
	var saves := UiKit.para(_pickup_text(d), 13, UiKit.INK if d.saves > 0.0 else UiKit.SOFT)
	return UiKit.vbox(6, [UiKit.caps(Fmt.t("Delivery or pickup")), UiKit.flow(6, picks), saves,
		UiKit.para(Fmt.t("Cards and servers need a rack, so they go %s.") % ShipText.way(d.lines.filter(
			func(l: Dictionary) -> bool: return l.rerouted)[0].to), 13) if d.rerouted else null,
		UiKit.para(Fmt.t("What isn't on the shelf comes by courier, at full price."), 13) if d.rest else null])


## Was das Abholen bringt, bzw. wo die Ware dann steht.
static func _pickup_text(d: Dictionary) -> String:
	if d.to == ShipTo.SHOP:
		var where := Fmt.t("It lands in the yellow zone right behind you.") if d.kiosk else Fmt.t("Ready right away at Blitzbyte on Main Street. Bring the van.")
		return "%s %s" % [where, Fmt.t("You save %s.") % d.saves_text] if d.saves > 0.0 else where
	if d.saves > 0.0:
		return Fmt.t("Fetch it with the van and save %s. No waiting, never the wrong box.") % d.saves_text
	return Fmt.t("Fetching it with the van is cheaper and there's no waiting.")


static func _cart_line(os: Control, l: Dictionary) -> Control:
	var step := func(text: String, delta: int) -> Button:
		var b := UiKit.button(text, &"secondary", "", 30, func() -> void: _change(os, l.id, delta, int(l.max_qty)))
		b.custom_minimum_size.x = 30
		return b
	var delivery := UiKit.tag(Fmt.t("Pickup"), &"ok", "car") if l.pickup \
		else UiKit.tag(ShipText.short(l.to), &"warn" if l.away else &"info", "package")
	return UiKit.put(UiKit.card(UiKit.CREAM, 14, 2, 10), UiKit.vbox(6, [
		UiKit.hbox(8, [UiKit.icon(l.icon, 22), UiKit.line(l.name), UiKit.mono(l.total_text, 15)]),
		UiKit.spread([delivery], [step.call("−", -1), UiKit.mono(str(l.qty), 15),
			UiKit.gate(step.call("+", 1), int(l.qty) < int(l.max_qty))], 6)]))


static func _order(os: Control, lines: Array) -> void:
	var placed := []
	for l: Dictionary in lines:
		if os.run(AppCommands.order(l.id, int(l.qty), l.to)):
			placed.append(l)
	if not placed.is_empty():
		os.state.erase("cart")
		os.toast(Fmt.t("Paid. It's waiting out front at Blitzbyte.") if placed.all(func(l: Dictionary) -> bool: return l.pickup)
			else Fmt.t("Order placed. Track it in Deliveries."), &"ok")
		os.set_state("shop_filter", os.get_state("shop_filter", &"all"))
