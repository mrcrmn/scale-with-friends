extends RefCounted
## Team: Kandidatenkarten mit Einstellen/Später, rechts das eigene Team.


static func data(os: Control, snap: Dictionary) -> Dictionary:
	var v := AppViews.team(snap)
	var later: Array = os.get_state("team_later", [])
	var shown: Array = []
	for c: Dictionary in v.candidates:
		if not later.has(c.id):
			shown.append(c)
	v.candidates = shown
	v.hidden = later.size()
	return v


static func build(os: Control, d: Dictionary) -> Control:
	var root := UiKit.hbox(18)
	var left := OsUi.column(0, 18)
	var right := OsUi.column(340, 18)
	root.add_child(left)
	root.add_child(right)
	var head := UiKit.hbox(10)
	head.add_child(UiKit.icon("new-candidate", 24))
	head.add_child(UiKit.title(Fmt.t("Candidates"), 20))
	head.add_child(UiKit.hspace())
	if int(d.hidden) > 0:
		var b := UiKit.button(Fmt.t("Show %d hidden") % int(d.hidden), &"ghost", "", 32)
		b.pressed.connect(func() -> void: os.set_state("team_later", []))
		head.add_child(b)
	left.add_child(head)
	if d.candidates.is_empty():
		left.add_child(OsUi.empty("app-team", d.no_candidates_text))
	var g := OsUi.grid(2)
	for i in d.candidates.size():
		g.add_child(_candidate(os, d.candidates[i], i))
	left.add_child(g)
	right.add_child(_team(d))
	return root


static func _candidate(os: Control, c: Dictionary, i: int) -> Control:
	var p := UiKit.panel(UiKit.PAPER, 18, 6, 16)
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var v := UiKit.vbox(10)
	p.add_child(v)
	var top := UiKit.hbox(12)
	top.add_child(UiKit.BlobFace.new(UiKit.BLOBS[(i + 1) % UiKit.BLOBS.size()], 56))
	var nv := UiKit.vbox(0)
	nv.add_child(UiKit.title(c.name, 20))
	nv.add_child(UiKit.caps(c.role_text))
	top.add_child(nv)
	v.add_child(top)
	if String(c.get("bio", "")) != "":
		var bio := UiKit.para("“%s”" % c.bio, 14, UiKit.SOFT, &"italic")
		bio.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		bio.custom_minimum_size.x = 220
		v.add_child(bio)
	var skill := UiKit.hbox(4)
	skill.add_child(UiKit.caps(Fmt.t("Skill")))
	skill.add_child(UiKit.hspace())
	for k in 5:
		var sq := Panel.new()
		sq.custom_minimum_size = Vector2(16, 16)
		sq.add_theme_stylebox_override("panel", UiKit.box(UiKit.LILAC if k < int(c.skill) else UiKit.CREAM, 4, 2, UiKit.INK, 0, 0))
		skill.add_child(sq)
	v.add_child(skill)
	var sal := UiKit.hbox(8)
	sal.add_child(UiKit.caps(Fmt.t("Salary")))
	sal.add_child(UiKit.hspace())
	sal.add_child(UiKit.mono(c.salary_text, 15))
	v.add_child(sal)
	var mot := UiKit.hbox(8)
	mot.add_child(UiKit.caps(Fmt.t("Motivation")))
	var mb := UiKit.bar(float(c.motivation), UiKit.MINT, 10)
	mb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mot.add_child(mb)
	v.add_child(mot)
	if not (c.traits as PackedStringArray).is_empty():
		var flow := HFlowContainer.new()
		flow.add_theme_constant_override("h_separation", 6)
		flow.add_theme_constant_override("v_separation", 6)
		for t: String in c.traits:
			flow.add_child(UiKit.tag(t, &"cream"))
		v.add_child(flow)
	if c.effect_text != "":
		var eff := UiKit.card(UiKit.MINT_BG, 12, 2, 10)
		var el := UiKit.para(c.effect_text, 13, UiKit.INK)
		el.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		eff.add_child(el)
		v.add_child(eff)
	var btns := UiKit.hbox(8)
	var hire := UiKit.button(Fmt.t("Hire"), &"ok", "check", 40)
	hire.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hire.disabled = not c.affordable
	hire.tooltip_text = "" if c.affordable else Fmt.t("You can't cover the first salary")
	hire.pressed.connect(func() -> void: os.run(AppCommands.hire(c.id), Fmt.t("%s joined the team!") % c.name))
	btns.add_child(hire)
	var later := UiKit.button(Fmt.t("Later"), &"secondary", "", 40)
	later.pressed.connect(func() -> void:
		var l: Array = (os.get_state("team_later", []) as Array).duplicate()
		l.append(c.id)
		os.set_state("team_later", l))
	btns.add_child(later)
	v.add_child(btns)
	return p


static func _team(d: Dictionary) -> Control:
	var s := OsUi.section("app-team", Fmt.t("Your team"), UiKit.badge(d.members.size() + 1))
	var rows: Array = [{"name": Net.player_name(Net.my_id()) if Net.is_online() else Fmt.t("You"), "role_text": Fmt.t("Founder"),
		"salary_text": Fmt.t("Equity only"), "color": UiKit.BLOBS[0]}]
	for i in d.members.size():
		var m: Dictionary = d.members[i].duplicate()
		m.color = UiKit.BLOBS[(i + 1) % UiKit.BLOBS.size()]
		rows.append(m)
	for m: Dictionary in rows:
		var c := UiKit.card(UiKit.CREAM, 14, 2, 10)
		var h := UiKit.hbox(10)
		h.add_child(UiKit.BlobFace.new(m.color, 36))
		var v := UiKit.vbox(0)
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.add_child(UiKit.label(m.name, 15, UiKit.INK, &"bold"))
		v.add_child(UiKit.caps(m.role_text))
		h.add_child(v)
		h.add_child(UiKit.mono(m.salary_text, 13, UiKit.SOFT))
		c.add_child(h)
		OsUi.add(s, c)
	if d.members.is_empty():
		OsUi.add(s, UiKit.para(d.empty_text, 14))
	OsUi.add(s, UiKit.rule())
	var rp := UiKit.hbox(8)
	rp.add_child(UiKit.icon("checkpoint", 20))
	rp.add_child(UiKit.label(d.rp_text, 15, UiKit.INK, &"bold"))
	OsUi.add(s, rp)
	return s
