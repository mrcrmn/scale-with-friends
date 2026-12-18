extends RefCounted
## Research: Tech Tree mit fünf Zweigen à drei Stufen, oben Punkte und das laufende Thema.

## Kartenfarben je Zustand
const STATE_BG := {&"done": UiKit.MINT_BG, &"active": UiKit.BUTTER_BG, &"available": UiKit.PAPER, &"locked": UiKit.CREAM}


static func data(_os: Control, snap: Dictionary) -> Dictionary:
	return AppViews.research(snap)


static func build(os: Control, d: Dictionary) -> Control:
	var root := UiKit.vbox(18)
	root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root.add_child(_head(os, d))
	var cols := UiKit.hbox(12)
	cols.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for b: Dictionary in d.branches:
		cols.add_child(_branch(os, b))
	root.add_child(cols)
	return root


static func _head(os: Control, d: Dictionary) -> Control:
	var s := OsUi.section("app-research", Fmt.t("Research"), UiKit.tag(d.done_text, &"lilac"))
	var nums := OsUi.grid(3, 10)
	nums.add_child(OsUi.figure(Fmt.t("Points"), d.bank_text, 18))
	nums.add_child(OsUi.figure(Fmt.t("Rate"), d.rate_text, 18))
	var a: Dictionary = d.active
	nums.add_child(OsUi.figure(Fmt.t("Researching"), a.name if not a.is_empty() else "—", 16))
	OsUi.add(s, nums)
	if not a.is_empty():
		var row := UiKit.hbox(10)
		var bar := UiKit.bar(float(a.fraction), UiKit.BUTTER, 16)
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(bar)
		row.add_child(UiKit.mono(a.percent_text, 15))
		row.add_child(UiKit.para(a.eta_text, 13))
		var stop := UiKit.button(Fmt.t("Pause"), &"ghost", "", 32)
		stop.pressed.connect(func() -> void: os.run(AppCommands.set_research(&"")))
		row.add_child(stop)
		OsUi.add(s, row)
	if d.hint != "":
		OsUi.add(s, UiKit.callout("checkpoint", "", d.hint, &"info"))
	return s


static func _branch(os: Control, b: Dictionary) -> Control:
	var v := UiKit.vbox(10)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(UiKit.caps(b.name, UiKit.INK, 13))
	for n: Dictionary in b.nodes:
		v.add_child(_node(os, n))
	return v


static func _node(os: Control, n: Dictionary) -> Control:
	var state := StringName(n.state)
	var c := UiKit.card(STATE_BG.get(state, UiKit.CREAM), 14, 2, 10)
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.tooltip_text = n.desc
	if state == &"locked":
		c.modulate = Color(1, 1, 1, 0.6)
	var v := UiKit.vbox(6)
	c.add_child(v)
	var top := UiKit.hbox(6)
	top.add_child(UiKit.caps(Fmt.t("Tier %d") % int(n.tier)))
	top.add_child(UiKit.hspace())
	match state:
		&"done":
			top.add_child(UiKit.icon("check", 18))
		&"locked":
			top.add_child(UiKit.icon("lock", 16))
		_:
			top.add_child(UiKit.mono(n.cost_text, 12, UiKit.SOFT))
	v.add_child(top)
	var name := UiKit.label(n.name, 15, UiKit.INK, &"bold")
	name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(name)
	var eff := UiKit.para(n.effects_text, 12, UiKit.SOFT)
	eff.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(eff)
	if state == &"active":
		v.add_child(UiKit.bar(float(n.fraction), UiKit.BUTTER, 8))
	elif n.can_pick:
		var b := UiKit.button(Fmt.t("Research"), &"lilac", "", 32)
		b.pressed.connect(func() -> void: os.run(AppCommands.set_research(n.id), Fmt.t("Researching %s") % n.name))
		v.add_child(b)
	return c
