extends RefCounted
## Research: Tech Tree mit fünf Zweigen à drei Stufen, oben Punkte und das laufende Thema.

## Kartenfarben je Zustand
const STATE_BG := {&"done": UiKit.MINT_BG, &"active": UiKit.BUTTER_BG, &"available": UiKit.PAPER, &"locked": UiKit.CREAM}


static func data(_os: Control, snap: Dictionary) -> Dictionary:
	return AppViews.research(snap)


static func build(os: Control, d: Dictionary) -> Control:
	var branches: Array = d.branches.map(func(b: Dictionary) -> Control: return OsUi.column(0, 10,
		[UiKit.caps(b.name, UiKit.INK, 13)] + b.nodes.map(func(n: Dictionary) -> Control: return _node(os, n))))
	return OsUi.column(0, 18, [_head(os, d), UiKit.hbox(12, branches)])


static func _head(os: Control, d: Dictionary) -> Control:
	var a: Dictionary = d.active
	var s := OsUi.section("app-research", Fmt.t("Research"), UiKit.tag(d.done_text, &"lilac"), [
		OsUi.grid(3, 10, [
			OsUi.figure(Fmt.t("Points"), d.bank_text, 18),
			OsUi.figure(Fmt.t("Rate"), d.rate_text, 18),
			OsUi.figure(Fmt.t("Researching"), a.name if not a.is_empty() else "—", 16)])])
	if not a.is_empty():
		OsUi.add(s, UiKit.hbox(10, [
			UiKit.row_bar(float(a.fraction), UiKit.BUTTER, 16), UiKit.mono(a.percent_text, 15), UiKit.para(a.eta_text, 13),
			UiKit.button(Fmt.t("Pause"), &"ghost", "", 32, func() -> void: os.run(AppCommands.set_research(&"")))]))
	if d.hint != "":
		OsUi.add(s, UiKit.callout("checkpoint", "", d.hint, &"info"))
	return s


static func _node(os: Control, n: Dictionary) -> Control:
	var state := StringName(n.state)
	var corner: Control
	match state:
		&"done":
			corner = UiKit.icon("check", 18)
		&"locked":
			corner = UiKit.icon("lock", 16)
		_:
			corner = UiKit.mono(n.cost_text, 12, UiKit.SOFT)
	var name := UiKit.label(n.name, 15, UiKit.INK, &"bold")
	name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var foot: Control = null
	if state == &"active":
		foot = UiKit.bar(float(n.fraction), UiKit.BUTTER, 8)
	elif n.can_pick:
		foot = UiKit.button(Fmt.t("Research"), &"lilac", "", 32,
			func() -> void: os.run(AppCommands.set_research(n.id), Fmt.t("Researching %s") % n.name))
	var c := UiKit.card(STATE_BG.get(state, UiKit.CREAM), 14, 2, 10)
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.tooltip_text = n.desc
	c.modulate.a = 0.6 if state == &"locked" else 1.0
	c.add_child(UiKit.vbox(6, [UiKit.spread([UiKit.caps(Fmt.t("Tier %d") % int(n.tier))], [corner], 6),
		name, UiKit.para(n.effects_text, 12), foot]))
	return c
