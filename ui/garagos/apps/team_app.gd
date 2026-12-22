extends RefCounted
## Team: Kandidatenkarten mit Einstellen/Später, rechts das eigene Team.


static func data(os: Control, snap: Dictionary) -> Dictionary:
	var v := AppViews.team(snap)
	var later: Array = os.get_state("team_later", [])
	v.candidates = v.candidates.filter(func(c: Dictionary) -> bool: return not later.has(c.id))
	v.hidden = later.size()
	return v


static func build(os: Control, d: Dictionary) -> Control:
	var show_all: Button = null
	if int(d.hidden) > 0:
		show_all = UiKit.button(Fmt.t("Show %d hidden") % int(d.hidden), &"ghost", "", 32,
			func() -> void: os.set_state("team_later", []))
	var g := OsUi.grid(2)
	for i in d.candidates.size():
		g.add_child(_candidate(os, d.candidates[i], i))
	return UiKit.hbox(18, [
		OsUi.column(0, 18, [
			UiKit.card_head("new-candidate", Fmt.t("Candidates"), show_all),
			OsUi.empty("app-team", d.no_candidates_text) if d.candidates.is_empty() else null,
			g]),
		OsUi.column(340, 18, [_team(d)])])


## Farbe der i-ten Person (die erste gehört dem Spieler selbst)
static func _face_color(i: int) -> Color:
	return UiKit.BLOBS[(i + 1) % UiKit.BLOBS.size()]


static func _candidate(os: Control, c: Dictionary, i: int) -> Control:
	var bio: Label = null
	if String(c.get("bio", "")) != "":
		bio = UiKit.para("“%s”" % c.bio, 14, UiKit.SOFT, &"italic")
		bio.custom_minimum_size.x = 220
	var skill: Array = range(5).map(func(k: int) -> Control:
		var sq := Panel.new()
		sq.custom_minimum_size = Vector2(16, 16)
		sq.add_theme_stylebox_override("panel", UiKit.box(UiKit.LILAC if k < int(c.skill) else UiKit.CREAM, 4))
		return sq)
	var hire := UiKit.button(Fmt.t("Hire"), &"ok", "check", 40,
		func() -> void: os.run(AppCommands.hire(c.id), Fmt.t("%s joined the team!") % c.name))
	if i == 0:
		os.mark(&"hire", hire)
	var later := UiKit.button(Fmt.t("Later"), &"secondary", "", 40,
		func() -> void: os.set_state("team_later", os.get_state("team_later", []) + [c.id]))
	return OsUi.sheet([
		UiKit.hbox(12, [UiKit.BlobFace.new(_face_color(i), 56),
			UiKit.vbox(0, [UiKit.title(c.name, 20), UiKit.caps(c.role_text)])]),
		bio,
		UiKit.spread([UiKit.caps(Fmt.t("Skill"))], skill, 4),
		UiKit.spread([UiKit.caps(Fmt.t("Salary"))], [UiKit.mono(c.salary_text, 15)]),
		UiKit.hbox(8, [UiKit.caps(Fmt.t("Motivation")), UiKit.row_bar(float(c.motivation))]),
		UiKit.flow(6, Array(c.traits).map(func(t: String) -> Control: return UiKit.tag(t, &"cream"))) if not c.traits.is_empty() else null,
		UiKit.put(UiKit.card(UiKit.MINT_BG, 12, 2, 10), UiKit.para(c.effect_text, 13, UiKit.INK)) if c.effect_text != "" else null,
		UiKit.hbox(8, [UiKit.expand(UiKit.gate(hire, c.affordable, Fmt.t("You can't cover the first salary"))), later])])


static func _team(d: Dictionary) -> Control:
	var s := OsUi.section("app-team", Fmt.t("Your team"), UiKit.badge(d.members.size() + 1), [
		_member(Net.player_name(Net.my_id()) if Net.is_online() else Fmt.t("You"), Fmt.t("Founder"), Fmt.t("Equity only"), UiKit.BLOBS[0])])
	for i in d.members.size():
		var m: Dictionary = d.members[i]
		OsUi.add(s, _member(m.name, m.role_text, m.salary_text, _face_color(i)))
	if d.members.is_empty():
		OsUi.add(s, UiKit.para(d.empty_text, 14))
	OsUi.add(s, UiKit.rule())
	OsUi.add(s, UiKit.hbox(8, [UiKit.icon("checkpoint", 20), UiKit.label(d.rp_text, 15, UiKit.INK, &"bold")]))
	return s


static func _member(who: String, role: String, salary: String, color: Color) -> Control:
	return UiKit.put(UiKit.card(UiKit.CREAM, 14, 2, 10), UiKit.hbox(10, [
		UiKit.BlobFace.new(color, 36),
		UiKit.expand(UiKit.vbox(0, [UiKit.label(who, 15, UiKit.INK, &"bold"), UiKit.caps(role)])),
		UiKit.mono(salary, 13, UiKit.SOFT)]))
