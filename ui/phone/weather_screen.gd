class_name WeatherScreen
extends RefCounted
## Wetter im Telefon: Streifen auf der Startseite und die Vorhersage dahinter. Die Texte rechnet
## ForecastView.


static func strip(now: Dictionary) -> Control:
	var c := UiKit.card(UiKit.SKY_BG, 18, 2, 10)
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.add_child(UiKit.hbox(10, [
		UiKit.icon(now.icon, 34),
		UiKit.expand(UiKit.vbox(0, [UiKit.line(now.name, 15), UiKit.line(now.next_text, 13, UiKit.SOFT, &"body")])),
		UiKit.mono(now.temp_text, 18)]))
	return c


static func build(d: Dictionary, back: Callable) -> Array:
	var out: Array = [
		UiKit.hbox(10, [UiKit.button("‹ " + Fmt.t("Back"), &"secondary", "", 36, back),
			UiKit.icon_tile("weather-cloud-sun", UiKit.SKY_BG, 36, 10), UiKit.expand(UiKit.title(Fmt.t("Weather"), 22))]),
		UiKit.put(UiKit.card(UiKit.SKY_BG, 18, 2, 14), UiKit.vbox(4, [
			UiKit.hbox(12, [UiKit.icon(d.now.icon, 56), UiKit.expand(UiKit.vbox(0, [
				UiKit.mono(d.now.temp_text, 34), UiKit.line(d.now.name, 16)]))]),
			UiKit.para(d.now.next_text, 14), UiKit.para(d.ground_text, 13)])),
		UiKit.caps(Fmt.t("Next hours"))]
	var row := UiKit.hbox(4, [])
	for s: Dictionary in d.steps:
		var cell := UiKit.vbox(2, [UiKit.label(s.time_text, 12, UiKit.SOFT), UiKit.icon(s.icon, 28), UiKit.mono(s.temp_text, 14)])
		for c: Control in cell.get_children():
			c.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		row.add_child(UiKit.expand(cell))
	out.append(UiKit.put(UiKit.card(UiKit.PAPER, 16, 2, 10), row))
	out.append(UiKit.caps(Fmt.t("Next days")))
	for day: Dictionary in d.days:
		out.append(UiKit.put(UiKit.card(UiKit.PAPER, 16, 2, 10), UiKit.vbox(4, [
			UiKit.hbox(10, [UiKit.icon(day.icon, 32), UiKit.expand(UiKit.vbox(0, [
				UiKit.line(day.title, 15), UiKit.line(day.name, 13, UiKit.SOFT, &"body")])), UiKit.mono(day.range_text, 14)]),
			UiKit.para(day.quip, 13)])))
	out.append(UiKit.para(Fmt.t("Forecast by Blob Weather Service. Accurate since we stopped using our own model."), 12))
	return out
