extends GutTest
## Tasten in Texten: Tastatur unverändert, mit dem Pad die richtigen Namen, und kein Hinweis bleibt stehen.

const PS := PadMap.PLAYSTATION


func after_each() -> void:
	var dev := InputDevice.shared()
	dev.forced = &""
	dev.pad = false


## Lesbare Schreibweise der Erwartung → Zeichen der Icons
static func _icons(text: String) -> String:
	for pair: Array in [["D-pad ←", "van_rescue"], ["D-pad →", "invite"], ["D-pad ↑", "phone"], ["Options", "pause"], ["△", "interact"],
			["◯", "drop"], ["□", "inspect"], ["✕", "jump"], ["R3", "camera"], ["L3", "sprint"], ["R2", "use"], ["L2", "aim"], ["L1", "slot_prev"], ["R1", "slot_next"],
			["LS", "stick_l"], ["RS", "stick_r"]]:
		text = text.replace(pair[0], PadMap.sign_of(pair[1], PS))
	return text


func test_ohne_pad_bleibt_alles_wie_es_ist() -> void:
	assert_eq(KeyText.show("E: Pick up (Server)"), "E: Pick up (Server)")
	assert_eq(KeyText.caps(["W", "A", "S", "D"]), ["W", "A", "S", "D"])


func test_hinweise() -> void:
	for pair: Array in [
		["E: Exit · Tab: Map · V: Camera · H: Horn", "△: Exit · D-pad ↑: Map · R3: Camera · L3: Horn"],
		["Tab: Back · Wheel: Zoom", "D-pad ↑: Back · L1/R1: Zoom"],
		["E: Carry (Server, 24 kg) · Hold LMB: Cut open", "△: Carry (Server, 24 kg) · Hold R2: Cut open"],
		["E: Open hood   X: Exploded view", "△: Open hood   □: Exploded view"],
		["LMB: Wipe · hold E: Wipe everything", "R2: Wipe · hold △: Wipe everything"],
		["Hold R: Put the van back on the road", "Hold D-pad ←: Put the van back on the road"],
		["Press E to carry it. Heavy things are easier with a friend.", "Press △ to carry it. Heavy things are easier with a friend."],
		["Its plug lies next to it. Press E to take it, then press E at a power strip.", "Its plug lies next to it. Press △ to take it, then press △ at a power strip."],
		["Hold LMB on the crate.", "Hold R2 on the crate."],
		["Press 3 for the box cutter. Hold LMB on the box.", "Press L1/R1 for the box cutter. Hold R2 on the box."],
		["Get up with E and turn it yourself", "Get up with △ and turn it yourself"],
		["Final score · E at the bow rack: Rematch", "Final score · △ at the bow rack: Rematch"],
		["LMB in the green zone: screw 1/4", "R2 in the green zone: screw 1/4"],
		["Q/R: turn the plug · LMB: plug in", "L1/R1: turn the plug · R2: plug in"],
		["Esc: Back to the game · Leaving saves your progress", "◯: Back to the game · Leaving saves your progress"],
		["Close laptop (Esc)", "Close laptop (◯)"],
		["Tab to put the phone away", "◯ to put the phone away"],
		["X again: Leave the game", "□ again: Leave the game"],
		["Practice · LMB: Draw · RMB: Zoom · F: Return the bow", "Practice · R2: Draw · L2: Zoom · ◯: Return the bow"],
		["Press I to invite Steam friends", "Press D-pad → to invite Steam friends"],
		["Mouse: line it up · Hold LMB: lower", "LS/RS: line it up · Hold R2: lower"],
		["Too loose! Hold LMB: Reel in", "Too loose! Hold R2: Reel in"],
		["Too big for the line · X: Net it when it holds still, or ask a friend", "Too big for the line · □: Net it when it holds still, or ask a friend"],
	]:
		assert_eq(KeyText.translate(pair[0], PS), _icons(pair[1]), pair[0])


func test_xbox_namen() -> void:
	assert_eq(KeyText.translate("E: Exit · Tab: Map", PadMap.XBOX), "Y: Exit · D-pad ↑: Map")
	assert_eq(KeyText.translate("Hold LMB: Dig", PadMap.XBOX), "Hold RT: Dig")
	assert_eq(KeyText.translate("Hold LMB: Reel in · A D: Lean against it", PadMap.XBOX), "Hold RT: Reel in · Left stick ↔: Lean against it")
	assert_eq(KeyText.translate("Mouse: line it up · Hold LMB: lower", PadMap.XBOX), "Left stick/Right stick: line it up · Hold RT: lower")


func test_normaler_text_bleibt() -> void:
	for text: String in ["Press the marked + Add button.", "Pick a model in the Models app and press Train.",
		"Series E: closed", "Everything waits for you.", "Hold it steady", "Congrats! Hold on tight."]:
		assert_eq(KeyText.translate(text, PS), text)


func test_kappen() -> void:
	for pair: Array in [[["W", "A", "S", "D"], ["LS"]], [["W", "S"], ["R2", "L2"]], [["1–6"], ["L1", "R1"]], [["Space"], ["✕"]]]:
		assert_eq(KeyText.caps_for(pair[0], PS), (pair[1] as Array).map(_icons), str(pair[0]))
	assert_eq(KeyText.caps_for(["W", "A", "S", "D"], PadMap.XBOX), ["Left stick"])


## Jeder Text im Quelltext, der eine Taste nennt, muss mit dem Pad ohne sie dastehen.
func test_kein_text_nennt_mit_dem_pad_noch_eine_taste() -> void:
	var quoted := RegEx.create_from_string("(?:\\btr|_t|Fmt\\.t|\\.tr|_goal|_cutter_hint|_in_hand)\\([^\\n]*")
	var strings := RegEx.create_from_string("\"((?:[^\"\\\\]|\\\\.)*)\"")
	var left := RegEx.create_from_string("\\b(LMB|RMB|Tab|Esc|F10)\\b|(^|· |\\s{2,}|[Hh]old )([EFGHIQRVX]|Space|Shift|Wheel|Mouse|1–6)(?=: )|\\b([Pp]ress|with) [EFGHIQRVX]\\b")
	var seen := 0
	for path in _scripts(["res://actors", "res://building", "res://core", "res://items", "res://minigames", "res://ui", "res://vehicles", "res://world"]):
		if path.contains("/pad/"):
			continue
		for line in quoted.search_all(FileAccess.get_file_as_string(path)):
			for m in strings.search_all(line.get_string()):
				var text := m.get_string(1).c_unescape()
				if left.search(text) == null:
					continue
				seen += 1
				var now := KeyText.translate(text, PS)
				assert_null(left.search(now), "%s: „%s“ → „%s“" % [path, text, now])
	assert_gt(seen, 60, "die Suche findet die Hinweise wirklich")


func _scripts(dirs: Array) -> Array[String]:
	var out: Array[String] = []
	for d: String in dirs:
		for f in DirAccess.get_files_at(d):
			if f.ends_with(".gd"):
				out.append(d.path_join(f))
		out.append_array(_scripts(Array(DirAccess.get_directories_at(d)).map(func(s: String) -> String: return d.path_join(s))))
	return out


func test_saetze_gibt_es_noch() -> void:
	# Ein Satz, der im Spiel umformuliert wurde, fiele sonst still auf die Regeln zurück
	var all := ""
	for path in _scripts(["res://actors", "res://core", "res://minigames", "res://ui", "res://world"]):
		if not path.contains("/pad/"):
			all += FileAccess.get_file_as_string(path)
	for s: String in KeyText.SENTENCES:
		assert_true(all.contains("\"%s\"" % s), s)


func test_jede_schrift_kennt_icons_und_pfeile() -> void:
	for c: String in ["←", "→", "↑", "↓", "↔", "↕"]:
		assert_true(UiKit.symbols().has_char(c.unicode_at(0)), c)
	for icon in PadMap.all_icons():
		var c := PadMap.char_of(icon).unicode_at(0)
		for kind: StringName in [&"body", &"bold", &"title", &"mono"]:
			assert_true(UiKit.font(kind).has_char(c), "%s in %s" % [icon, kind])
		assert_true(UiTheme.make().default_font.has_char(c), icon)


func test_auf_dunklem_grund_mit_rand() -> void:
	var text := KeyText.on_dark("Get up with %s now" % PadMap.sign_of("interact", PS))
	assert_eq(text.length(), "Get up with E now".length())
	assert_eq(text.unicode_at(12), PadMap.sign_of("interact", PS).unicode_at(0) + PadFont.ON_DARK)
	assert_eq(KeyText.on_dark("Get up with E now"), "Get up with E now")
	for icon in PadMap.all_icons():
		assert_true(UiKit.font(&"bold").has_char(PadMap.char_of(icon).unicode_at(0) + PadFont.ON_DARK), icon)
		var tex := load(UiKit.ICON_DIR % icon) as DPITexture
		assert_eq(PadFont.rimmed(tex.get_source()).count("#595a65"), tex.get_source().count("#595a65") + 1, "%s: die Taste ist das erste Element" % icon)


func test_icon_macht_die_zeile_nicht_hoeher() -> void:
	# Sonst springt die Karte, wenn man das Gerät wechselt
	for kind: StringName in [&"body", &"bold"]:
		var f := UiKit.font(kind)
		assert_almost_eq(f.get_string_size("Press %s to" % PadMap.sign_of("interact", PS), HORIZONTAL_ALIGNMENT_LEFT, -1, 20).y,
			f.get_string_size("Press E to", HORIZONTAL_ALIGNMENT_LEFT, -1, 20).y, 1.0)


func test_labels_und_kappen_wechseln_mit() -> void:
	var l: Label = autofree(Label.new())
	add_child(l)
	KeyText.follow(l, "E: Get up")
	var cap: KeyCap = autofree(KeyCap.new("E"))
	add_child(cap)
	assert_eq(l.text, "E: Get up")
	assert_eq((cap.get_child(0) as Label).text, "E")
	InputDevice.shared().force(PS)
	KeyText.refresh(get_tree())
	assert_eq(l.text, _icons("△: Get up"))
	assert_true(cap.get_child(0) is TextureRect, "das Icon ohne Kästchen")
	InputDevice.shared().force(PadMap.XBOX)
	KeyText.refresh(get_tree())
	assert_eq(l.text, "Y: Get up")
	assert_eq((cap.get_child(0) as Label).text, "Y")
