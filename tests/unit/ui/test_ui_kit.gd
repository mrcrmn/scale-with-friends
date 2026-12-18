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
