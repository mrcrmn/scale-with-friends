extends GutTest
## Baukasten: Bausteine lassen sich bauen und in den Baum hängen.


func test_bausteine() -> void:
	var root := Control.new()
	root.theme = UiKit.theme()
	add_child_autofree(root)
	var b := UiKit.button("Buy", &"primary", "app-shop")
	var v := UiKit.vbox(8, [UiKit.title("Hello"), b, UiKit.toggle(true),
		UiKit.pill("€12", &"ok", "money"), UiKit.bar(0.4, UiKit.MINT), UiKit.stat("compute", UiKit.SKY_BG, "CE", "18", UiKit.caps("of 20")),
		UiKit.callout("status-warn", "Hot", "Open the door", &"warn"), UiKit.dashed(8), UiKit.slider(0.5, 0, 1, 0.01)])
	root.add_child(v)
	assert_eq(v.get_child_count(), 9)
	assert_true(b.has_meta(&"juiced"), "Buttons bekommen Hover und Klang")
	assert_not_null(UiKit.icon_tex("app-shop"))


func test_leere_kinder_werden_uebersprungen() -> void:
	var v: VBoxContainer = autofree(UiKit.vbox(4, [UiKit.label("a"), null, UiKit.label("b")]))
	assert_eq(v.get_child_count(), 2, "null heißt: hier steht nichts")
	var m: MarginContainer = autofree(UiKit.margin(1, 2, 3, 4))
	assert_eq(m.get_child_count(), 0)
	assert_eq(m.get_theme_constant("margin_bottom"), 4)


func test_spread_trennt_links_und_rechts() -> void:
	var h: HBoxContainer = autofree(UiKit.spread([UiKit.label("links")], [UiKit.label("rechts")]))
	assert_eq(h.get_child_count(), 3)
	assert_eq((h.get_child(1) as Control).size_flags_horizontal, Control.SIZE_EXPAND_FILL, "dazwischen wächst ein Abstand")
	assert_eq((h.get_child(2) as Label).text, "rechts")


func test_gesperrter_knopf_nennt_den_grund() -> void:
	var b: Button = autofree(UiKit.button("Buy"))
	UiKit.gate(b, false, "Not enough money")
	assert_true(b.disabled)
	assert_eq(b.tooltip_text, "Not enough money")
	UiKit.gate(b, true, "Not enough money")
	assert_false(b.disabled)
	assert_eq(b.tooltip_text, "")


func test_ampelfarben() -> void:
	assert_eq([UiKit.traffic(0.9, 0.8, 0.5), UiKit.traffic(0.8, 0.8, 0.5), UiKit.traffic(0.5, 0.8, 0.5), UiKit.traffic(0.4, 0.8, 0.5)],
		[UiKit.MINT, UiKit.MINT, UiKit.BUTTER, UiKit.ALARM], "viel ist gut")
	assert_eq([UiKit.load_color(0.5, 0.5, 1.0), UiKit.load_color(0.6, 0.5, 1.0), UiKit.load_color(1.1, 0.5, 1.0)],
		[UiKit.SKY, UiKit.BUTTER, UiKit.ALARM], "viel ist schlecht")
	assert_eq(UiKit.level_color(&"alert"), UiKit.tone_of(&"alarm")[1])
	assert_eq(UiKit.tone_of(&"gibt_es_nicht"), UiKit.tone_of(&"neutral"))
