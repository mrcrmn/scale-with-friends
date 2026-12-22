class_name PlantCard
extends RefCounted
## Karte „Kernkraftwerk“: kaufen, restaurieren, Baufortschritt, Betrieb, abschalten. Für die App „Power“
## und den Aushang am Tor des Kraftwerks. run bekommt Befehl und Erfolgsmeldung.

const THANKS := {
	PlantDeal.BUY: "Sold! The town throws in the moss for free.",
	PlantDeal.RESTORE: "The crew is on its way. Hard hats on!",
	PlantDeal.STOP: "The reactor is shutting down.",
}


## In GaragOS: Schnittstelle der Karten in der App „Power“ (PowerApp.CARDS)
static func data(_os: Control, snap: Dictionary) -> Dictionary:
	return PlantView.card(snap.get("plant", {}))


static func build(os: Control, d: Dictionary) -> Control:
	return from_view(d, Callable(os, "run"))


static func from_view(d: Dictionary, run: Callable) -> Control:
	if d.is_empty():
		return UiKit.vbox(0)
	var card := UiKit.panel(UiKit.PAPER, 18, 4, 18)
	card.add_child(UiKit.vbox(12, parts(d, run)))
	return card


## Inhalt ohne Rahmen
static func parts(d: Dictionary, run: Callable) -> Array:
	var out: Array = [
		UiKit.hbox(12, [
			UiKit.icon_tile("power", UiKit.BUTTER_BG, 44),
			UiKit.expand(UiKit.vbox(0, [UiKit.title(d.name, 20), UiKit.caps(Fmt.t("Nuclear plant"))])),
			UiKit.tag(d.status_text, d.tone, "lock" if d.state == PlantView.LOCKED else "")]),
		UiKit.para(d.text, 15),
		_line(Fmt.t("Output"), d.power_text),
		_line(Fmt.t("Running costs"), d.cost_text)]
	if d.price_text != "":
		out.append(_line(d.price_name, d.price_text))
	if d.has("build_text"):
		out.append(_line(Fmt.t("Building time"), d.build_text))
	if d.record_text != "":
		out.append(_line(Fmt.t("Best start"), d.record_text))
	if d.progress >= 0.0:
		out.append(UiKit.hbox(8, [UiKit.caps(d.progress_name), UiKit.row_bar(d.progress, UiKit.SKY), UiKit.mono(d.progress_text, 13)]))
	if d.action != &"":
		var what: StringName = d.action
		var b := UiKit.button(d.action_text, &"secondary" if what == PlantDeal.STOP else &"ok", "close" if what == PlantDeal.STOP else "check", 46,
			func() -> void: run.call(AppCommands.plant(what), Fmt.t(THANKS[what])))
		out.append(UiKit.gate(b, d.affordable, Fmt.t("Not enough money")))
	return out


static func _line(caption: String, value: String) -> Control:
	return UiKit.spread([UiKit.caps(caption)], [UiKit.mono(value, 15)])
