extends RefCounted
## Power: das Netz des Tals, der eigene Verbrauch, Last und Strompreis im Tagesverlauf, der Anschluss
## am Umspannwerk und die eigenen Stromquellen. Texte und Zahlen rechnet PowerView.

const DayChart := preload("res://ui/kit/day_chart.gd")
## Karten der späteren Strom-Etappen. Jede Datei hat wie eine App data(os, snap) und build(os, d),
## auf Wunsch auch banner(os, d) für Dringendes ganz oben (oder null);
## fehlt sie, bleibt der Platz leer.
const CARDS: Array[String] = ["res://ui/garagos/apps/power_turbines.gd", "res://ui/garagos/apps/power_renewables.gd", "res://ui/garagos/apps/power_sale.gd",
	"res://ui/garagos/apps/plant_card.gd"]
const RIGHT := 430


static func data(os: Control, snap: Dictionary) -> Dictionary:
	var d := PowerView.build(snap)
	d.cards = cards().map(func(s: GDScript) -> Variant: return s.call("data", os, snap))
	d.minute = snappedf(float(d.hour), 0.25)    # die Uhrmarke rückt viertelstündlich, sonst baut die App ständig neu
	d.erase("hour")
	return d


static func cards() -> Array:
	return CARDS.filter(func(p: String) -> bool: return ResourceLoader.exists(p)).map(func(p: String) -> GDScript: return load(p))


static func build(os: Control, d: Dictionary) -> Control:
	var s: Dictionary = d.status
	var extra: Array = []
	var urgent: Array = []       # was eine Karte ganz oben zeigen will
	var scripts := cards()
	for i in scripts.size():
		extra.append((scripts[i] as GDScript).call("build", os, d.cards[i]))
		if scripts[i].get_script_method_list().any(func(m: Dictionary) -> bool: return m.name == "banner"):
			urgent.append((scripts[i] as GDScript).call("banner", os, d.cards[i]))
	return UiKit.vbox(18, urgent + [
		UiKit.callout(UiKit.level_icon(s.level), s.title, s.body, UiKit.level_tone(s.level) if s.level != &"ok" else &"ok"),
		UiKit.hbox(18, [
			OsUi.column(0, 18, [_grid(d), _price(d), _sources(d)] + extra),
			OsUi.column(RIGHT, 18, [_usage(d), _policy(os, d)] + (d.hookups as Array).map(func(h: Dictionary) -> Control: return _hookup(os, h)))])])


## Wem gerade welcher Teil des Netzes gehört, und wie es über den Tag aussieht
static func _grid(d: Dictionary) -> Control:
	var bar := UiKit.bar(0.0, UiKit.SKY, 22, [d.limit_at] if d.limit_at < 1.0 else [])
	bar.segments = [[d.town_share, UiKit.SKY], [d.you_share, UiKit.CORAL]]
	var c: Dictionary = d.chart
	var chart := DayChart.new()
	chart.areas = [[c.town, UiKit.SKY], [c.you, UiKit.CORAL]]
	chart.limit = c.limit
	chart.high = maxf(float(c.limit) * 1.2, (float(c.town.max()) + float(c.you.max())) * 1.05 if not c.town.is_empty() else 0.0)
	chart.now = d.minute
	chart.custom_minimum_size.y = 150
	return OsUi.section("power", Fmt.t("Valley grid"), UiKit.mono(d.load_text, 14), [
		bar,
		UiKit.flow(14, [_key(UiKit.SKY, d.town_text), _key(UiKit.CORAL, d.you_text), _key(UiKit.CREAM, d.free_text)]),
		chart,
		UiKit.para(d.evening_text, 14)])


static func _price(d: Dictionary) -> Control:
	var p: Dictionary = d.price
	var values: Array = d.chart.prices
	var chart := DayChart.new()
	chart.line = values
	chart.line_color = UiKit.BUTTER
	chart.high = maxf(float(values.max()) if not values.is_empty() else 0.0, 0.1) * 1.15
	chart.now = d.minute
	chart.custom_minimum_size.y = 110
	return OsUi.section("power-price", Fmt.t("Price today"), UiKit.mono(p.now_text, 16), [
		chart,
		UiKit.flow(8, [UiKit.tag(p.low_text, &"ok"), UiKit.tag(p.high_text, &"warn")]),
		UiKit.para(p.tariff_text, 14)])


static func _usage(d: Dictionary) -> Control:
	var rows: Array = (d.sites as Array).map(func(s: Dictionary) -> Control:
		return UiKit.vbox(4, [UiKit.spread([UiKit.line(s.name)], [UiKit.mono(s.text, 13)]),
			UiKit.bar(s.ratio, UiKit.load_color(s.ratio, 0.8, 0.95), 10)]))
	return OsUi.section("breaker-box", Fmt.t("Your usage"), UiKit.mono(d.total_text, 16), rows + [
		UiKit.rule(),
		UiKit.para(d.from_text, 14),
		UiKit.para(d.cost_text, 14),
		UiKit.callout("status-warn", "", d.throttle_text, &"warn") if d.throttle_text != "" else null])


## Wer im Zweifel zu kurz kommt: die Stadt oder das eigene Rechenzentrum
static func _policy(os: Control, d: Dictionary) -> Control:
	if not d.can_choose:
		return null
	var full: bool = d.policy == ValleyGrid.FULL
	return OsUi.section("neighbor-complaint", Fmt.t("When it gets tight"), null, [
		UiKit.hbox(8, [
			UiKit.expand(UiKit.button(Fmt.t("Us first"), &"night" if full else &"secondary", "", 40,
				func() -> void: os.run(AppCommands.set_grid_policy(ValleyGrid.FULL)))),
			UiKit.expand(UiKit.button(Fmt.t("Town first"), &"secondary" if full else &"night", "", 40,
				func() -> void: os.run(AppCommands.set_grid_policy(ValleyGrid.SHARE))))]),
		UiKit.para(Fmt.t("The racks take what they want. If that is too much, a district goes dark.") if full
			else Fmt.t("The racks slow down before the town has to. Nobody goes dark because of you."), 14)])


static func _hookup(os: Control, h: Dictionary) -> Control:
	var order := UiKit.button(h.order_text, &"primary", "power", 44,
		func() -> void: os.run(AppCommands.order_hookup(h.id), Fmt.t("Ordered. The street will be dug up shortly.")))
	return OsUi.section("breaker-box", Fmt.t("Grid connection"), null, [
		UiKit.para(h.name, 14),
		UiKit.bar(h.ratio, UiKit.load_color(h.ratio, 0.8, 0.95), 12),
		UiKit.para(h.text, 14),
		UiKit.vbox(6, [UiKit.bar(h.progress, UiKit.SKY, 12), UiKit.para(h.pending_text, 14)]) if h.pending
			else UiKit.gate(order, h.can_order and h.affordable, Fmt.t("Not enough money") if h.can_order else h.order_text),
		UiKit.para(h.wait_text, 14) if h.wait_text != "" else null,
		UiKit.rule(),
		UiKit.spread([UiKit.caps(Fmt.t("Popularity"))], [UiKit.mono(h.popularity_text, 13)]),
		UiKit.bar(h.popularity, UiKit.traffic(h.popularity, 0.6, 0.3), 10),
		UiKit.para(h.mood_text, 14)])


static func _sources(d: Dictionary) -> Control:
	var rows: Array = (d.sources as Array).map(func(s: Dictionary) -> Control:
		return UiKit.vbox(4, [
			UiKit.spread([UiKit.line(s.name), UiKit.tag(s.state_text, UiKit.level_tone(s.level))], [UiKit.mono(s.output_text, 13)]),
			UiKit.bar(s.ratio, UiKit.SKY if s.charging else UiKit.MINT, 10),
			UiKit.caps(s.cost_text) if s.cost_text != "" else null]))
	if rows.is_empty():
		rows = [OsUi.empty("power", Fmt.t("No power of your own yet. Everything you use comes out of the same wire as Main Street's toasters."))]
	return OsUi.section("power", Fmt.t("Own power"), null, rows)


## Farbfeld mit Text als Legende
static func _key(color: Color, text: String) -> Control:
	var dot := UiKit.framed(UiKit.box(color, 5, 2, UiKit.INK, 0, 0))
	dot.custom_minimum_size = Vector2(16, 16)
	dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return UiKit.hbox(6, [dot, UiKit.label(text, 14, UiKit.INK, &"bold")])
