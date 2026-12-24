class_name Phone
extends Control
## Smartphone: schlanke Ansicht auf Bank, Lieferungen, Status, Nachrichten und Karte.
## Wer mehr will (Shop, Preise, Team), muss an den Laptop. Bedient wird mit der Maus.

const PowerSale := preload("res://ui/garagos/apps/power_sale.gd")
const SIZE := Vector2i(390, 844)
const MAP_SMALL := Vector2(350, 350)
const MAP_BIG := Vector2(350, 610)      ## gerade so hoch, dass die Seite nicht rollt
const REFRESH_S := 1.0
const MAX_TX := 8
const MAX_NOTES := 6

## Spalten der App-Tabelle: Name, Icon, Titel, Kachelfarbe, Feed-App für Ungelesen-Zähler
enum { ID, ICON, TITLE, COLOR, FEED }

const APPS := [
	[&"bank", "app-bank", "Bank", UiKit.MINT_BG, PhoneFeed.BANK],
	[&"deliveries", "app-deliveries", "Deliveries", UiKit.SKY_BG, PhoneFeed.DELIVERIES],
	[&"status", "app-status", "Status", UiKit.BUTTER_BG, PhoneFeed.STATUS],
	[&"messages", "app-mail", "Messages", UiKit.LILAC_BG, PhoneFeed.MESSAGES],
	[&"news", "app-news", "News", UiKit.CORAL_BG, PhoneFeed.NEWS],
	[&"map", "app-map", "Map", UiKit.MINT_BG, &""],
	[&"favors", "app-favors", "Favors", UiKit.BUTTER_BG, PhoneFeed.FAVORS],
	[&"gigs", "app-gigs", "Gigs", UiKit.CORAL_BG, PhoneFeed.GIGS],
]

var screen := &"home"
var world: Node          ## für die Karte (setzt PhoneOverlay)
var map_zoom := 1
var map_look := Vector2.INF   ## von Hand verschobene Karte, INF = folgt dem eigenen Blob
var map_big := false          ## Karte füllt den Bildschirm, ohne die Liste darunter: Dann rollt nichts außer ihr
var thread := ""

var _body: VBoxContainer
var _scroll: ScrollContainer
var _clock: Label
var _sig := 0
var _since := 0.0
var _dirty := true


func _ready() -> void:
	theme = UiKit.theme()
	custom_minimum_size = Vector2(SIZE)
	size = Vector2(SIZE)
	_build_frame()
	Game.command_done.connect(func(_r: Dictionary) -> void: _dirty = true)
	Game.notified.connect(func(_items: Array) -> void: _dirty = true)
	_refresh(true)


func _process(delta: float) -> void:
	_since += delta
	if (_since < REFRESH_S and not _dirty) or not is_visible_in_tree():
		return
	if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		return
	_since = 0.0
	_dirty = false
	_refresh(false)


## Wechselt den Bildschirm (home, bank, deliveries, status, messages, news, map, weather, thread).
func open(id: StringName, contact := "") -> void:
	if id != screen or contact != thread:
		Sfx.play("ui_tab", null, -12.0)
	screen = id
	thread = contact
	map_look = Vector2.INF
	map_big = id == &"map" and InputDevice.on_pad()   # der Stick soll sofort die Karte bewegen
	var a := _app(id)
	if not a.is_empty() and Game.feed and a[FEED] != &"":
		Game.feed.mark_app_read(a[FEED])
	if id == &"thread" and Game.feed:
		Game.feed.open_thread(contact)
	_refresh(true)


## Von der großen Karte zur Liste darunter, sonst eine Seite zurück.
func back() -> void:
	if screen == &"map" and map_big:
		_size_map(false)
	else:
		open(&"messages" if screen == &"thread" else &"home")


func _size_map(big: bool) -> void:
	map_big = big
	Sfx.play("ui_tab", null, -12.0)
	_refresh(true)


## Zeile der App-Tabelle (leer: keine App, z. B. Startseite oder Verlauf)
static func _app(id: StringName) -> Array:
	for a: Array in APPS:
		if a[ID] == id:
			return a
	return []


# --- Rahmen ---------------------------------------------------------------------

func _build_frame() -> void:
	# Statusleiste mit Kamera-Pille
	_clock = UiKit.label("09:00", 15, UiKit.INK, &"bold")
	_clock.custom_minimum_size.x = 90
	var notch := _shape(UiKit.box(UiKit.NIGHT, 14, 0, UiKit.INK, 0, 0), Vector2(96, 26))
	notch.size_flags_horizontal = Control.SIZE_SHRINK_CENTER | Control.SIZE_EXPAND
	var battery := _shape(UiKit.box(UiKit.MINT, 4, 2, UiKit.INK, 0, 0), Vector2(26, 13))
	battery.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var right := UiKit.hbox(4, [UiKit.label("5G", 13, UiKit.INK, &"bold"), battery])
	right.custom_minimum_size.x = 90
	right.alignment = BoxContainer.ALIGNMENT_END
	# Inhalt, darunter der Home-Balken
	_body = OsUi.column(0, 12)
	_scroll = UiKit.scroll(UiKit.margin(18, 6, 18, 18, _body))
	var home := _shape(UiKit.box(UiKit.INK, 3, 0, UiKit.INK, 0, 0), Vector2(130, 6))
	home.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var glass := UiKit.framed(UiKit.box(UiKit.PAPER, 42, 0, UiKit.INK, 0, 0), UiKit.vbox(0, [
		UiKit.margin(28, 14, 24, 6, UiKit.hbox(6, [_clock, notch, right])),
		_scroll,
		UiKit.margin(0, 4, 0, 10, home)]))
	glass.clip_contents = true
	var shell := UiKit.framed(UiKit.box(UiKit.NIGHT, 52, 3, UiKit.INK, 8), glass)
	shell.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(shell)


static func _shape(style: StyleBox, min_size: Vector2) -> PanelContainer:
	var p := UiKit.framed(style)
	p.custom_minimum_size = min_size
	return p


# --- Aufbau der Bildschirme -------------------------------------------------------

func _refresh(force: bool) -> void:
	var snap := Game.snapshot()
	if snap.is_empty():
		return
	var st: Dictionary = snap.stats
	_clock.text = Fmt.clock(float(st.get("hour", 0.0)))
	var data := _data(snap)
	var sig := hash([screen, thread, data])
	if sig == _sig and not force:
		return
	_sig = sig
	var keep := _scroll.scroll_vertical if not force else 0
	for c in _body.get_children():
		_body.remove_child(c)
		c.queue_free()
	match screen:
		&"bank":
			_build_bank(data)
		&"deliveries":
			_build_deliveries(data)
		&"status":
			_build_status(data)
		&"messages":
			_build_messages(data)
		&"map":
			_build_map(data)
		&"news":
			_build_news(data)
		&"favors":
			_build_favors(data)
		&"gigs":
			_build_gigs(data)
		&"thread":
			_build_thread(data)
		&"weather":
			_show(WeatherScreen.build(data, back))
		_:
			_build_home(data)
	_scroll.set_deferred("scroll_vertical", keep)


func _data(snap: Dictionary) -> Dictionary:
	var st: Dictionary = snap.stats
	match screen:
		&"bank":
			return AppViews.bank(snap)
		&"deliveries":
			return AppViews.deliveries(snap)
		&"status":
			return AppViews.status(snap)
		&"messages":
			return {"threads": Game.feed.thread_list(st) if Game.feed else []}
		&"weather":
			return ForecastView.build(Game.sim)
		&"map":
			return {"zoom": map_zoom, "moved": map_look != Vector2.INF, "big": map_big,
				"legend": [] if map_big else MapView.legend(MapView.collect(world))}
		&"favors":
			return FavorViews.phone(world)
		&"gigs":
			return GigViews.phone(Game.sim)
		&"news":
			return {"market": AppViews.market(snap),
				"items": Game.feed.view(st, PhoneFeed.NEWS).slice(0, MAX_NOTES) if Game.feed else []}
		&"thread":
			var talk: Dictionary = Game.feed.conversation(thread, st) if Game.feed else {"role": "", "messages": []}
			var offer: Dictionary = st.get("offer", {})
			talk.offer = not offer.is_empty() and String(offer.get("investor", "")) == thread
			talk.plea = TownPowerView.plea(snap.get("town_power", {})) if thread == TownNews.MAYOR else {}
			return talk
	var unread := {}
	for a: Array in APPS:
		unread[a[ID]] = Game.feed.unread(a[FEED]) if Game.feed and a[FEED] != &"" else 0
	if Game.feed:
		unread[&"messages"] = Game.feed.unread_messages()
	var notes: Array = Game.feed.view(st).slice(0, MAX_NOTES) if Game.feed else []
	return {"home": AppViews.home(snap), "next": GoalSteps.next(snap), "unread": unread, "notes": notes,
		"near_text": MapView.nearest_place(MapView.collect(world)), "favors_text": FavorViews.tile(world), "gigs_text": GigViews.tile(Game.sim),
		"share_text": AppViews.market(snap).share_text, "weather": ForecastView.now(Game.sim)}


## Hängt Elemente untereinander an den Bildschirm an (null wird übersprungen).
func _show(parts: Array) -> void:
	UiKit.add_all(_body, parts)


## Kopf einer App: Zurück-Knopf, Icon und Titel (ohne title der aus der App-Tabelle)
func _head(id: StringName, title: Variant = null) -> void:
	var a := _app(id)
	_show([UiKit.hbox(10, [
		UiKit.button("‹ " + Fmt.t("Back"), &"secondary", "", 36, back),
		UiKit.icon_tile(a[ICON], a[COLOR], 36, 10),
		UiKit.expand(UiKit.title(Fmt.t(a[TITLE]) if title == null else String(title), 22))])])


static func _centered(l: Label) -> Label:
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l


## Fette Zeile, die bei Platzmangel umbricht
static func _wrapped(text: String, size: int) -> Label:
	var l := UiKit.label(text, size, UiKit.INK, &"bold")
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l


func _build_home(d: Dictionary) -> void:
	var h: Dictionary = d.home
	var values := {
		&"bank": h.cash_text, &"deliveries": Fmt.t("%d open") % int(h.orders),
		&"status": h.temp_text, &"messages": "%s %s" % [h.round_short, h.seed_text],
		&"news": Fmt.t("Share %s") % d.share_text,
		&"map": d.near_text, &"favors": d.favors_text, &"gigs": d.gigs_text,
	}
	var levels := {&"bank": h.bank_level, &"status": h.temp_level}
	var grid := OsUi.grid(2, 12)
	for a: Array in APPS:
		grid.add_child(_tile(a, values[a[ID]], int(d.unread[a[ID]]), levels.get(a[ID], &"ok")))
	var n: Dictionary = d.next
	_show([
		UiKit.vbox(0, [_centered(UiKit.title(h.time_text, 56)), _centered(UiKit.label(h.day_text, 16, UiKit.SOFT, &"bold"))]),
		OsUi.clickable(WeatherScreen.strip(d.weather), open.bind(&"weather")),
		grid,
		UiKit.callout("goal", n.title, n.body, &"lilac"),
		UiKit.caps(Fmt.t("Notifications")),
		UiKit.para(Fmt.t("Nothing new. Enjoy the silence."), 14) if d.notes.is_empty() else null])
	_show(d.notes.map(_note))
	_show([_centered(KeyText.follow(UiKit.para("", 13), Fmt.t("Tab to put the phone away")))])


func _tile(a: Array, value: String, unread: int, level: StringName) -> Control:
	var val := UiKit.mono(value, 14, UiKit.RED if level == &"alert" else UiKit.SOFT)
	val.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var c := UiKit.card(UiKit.PAPER, 18)
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.add_child(UiKit.vbox(6, [
		UiKit.spread([UiKit.icon_tile(a[ICON], a[COLOR])], [UiKit.badge(unread) if unread > 0 else null], 6),
		UiKit.label(Fmt.t(a[TITLE]), 15, UiKit.INK, &"bold"),
		val]))
	return OsUi.clickable(c, open.bind(a[ID]))


func _note(it: Dictionary) -> Control:
	var c := UiKit.card(UiKit.CREAM if bool(it.read) else UiKit.PAPER, 14, 2, 10)
	c.add_child(UiKit.hbox(10, [
		UiKit.icon(UiKit.level_icon(StringName(it.level)), 22),
		UiKit.expand(UiKit.vbox(2, [
			UiKit.hbox(6, [_wrapped(it.title, 14), UiKit.label(it.time_text, 12, UiKit.SOFT)]),
			UiKit.para(it.body, 13) if String(it.body) != "" else null]))]))
	var contact := String(it.get("thread", ""))
	if contact != "":
		return OsUi.clickable(c, open.bind(&"thread", contact))
	for a: Array in APPS:
		if a[FEED] == it.app:
			return OsUi.clickable(c, open.bind(a[ID]))
	return c


## Kennzahlen nebeneinander: figures = [[Überschrift, Wert], …]
static func _figures(figures: Array, size: int, sep: int) -> Control:
	return UiKit.hbox(sep, figures.map(func(f: Array) -> Control: return OsUi.figure(f[0], f[1], size)))


func _build_bank(d: Dictionary) -> void:
	_head(&"bank")
	_show([
		UiKit.put(UiKit.card(UiKit.MINT_BG, 18, 2, 14), UiKit.vbox(4, [
			UiKit.caps(Fmt.t("Balance")),
			UiKit.mono(d.cash_text, 34),
			UiKit.hbox(8, [UiKit.tag(Fmt.t("Runway %s") % d.runway_text, UiKit.level_tone(d.level), "runway")]),
			UiKit.para(d.available_text, 13)])),
		_figures([[Fmt.t("Burn"), d.burn_text], [Fmt.t("Revenue"), d.revenue_text]], 16, 10),
		UiKit.caps(Fmt.t("Latest"))])
	var entries: Array = d.entries
	if entries.is_empty():
		_show([UiKit.para(Fmt.t("No transactions yet."), 14)])
	for i in mini(entries.size(), MAX_TX):
		var e: Dictionary = entries[i]   # neueste zuerst
		_show([
			UiKit.hbox(8, [
				UiKit.expand(UiKit.vbox(0, [UiKit.line(e.text, 14), UiKit.label("%s · %s" % [e.time_text, e.category_text], 12, UiKit.SOFT)])),
				UiKit.mono(e.amount_text, 14, UiKit.GREEN if bool(e.positive) else UiKit.RED)]),
			UiKit.rule()])
	_show([_centered(UiKit.para(Fmt.t("Shop, pricing and team live on the laptop."), 13))])


func _build_deliveries(d: Dictionary) -> void:
	_head(&"deliveries")
	if d.open.is_empty():
		_show([UiKit.para(d.empty_text, 14)])
	for o: Dictionary in d.open:
		_show([UiKit.put(UiKit.card(UiKit.PAPER, 16), UiKit.vbox(6, [
			UiKit.hbox(8, [UiKit.icon("car" if bool(o.pickup) else "package", 22), _wrapped(o.title, 15)]),
			UiKit.label(o.status_text, 13, UiKit.SOFT),
			UiKit.bar(float(o.progress), UiKit.SKY if o.level == AppViews.OK else UiKit.BUTTER, 10)]))])
	var done: Array = d.done
	if not done.is_empty():
		_show([UiKit.caps(Fmt.t("Done"))])
	for o: Dictionary in done.slice(0, 4):
		_show([UiKit.hbox(8, [UiKit.line(o.title, 14, UiKit.INK, &"body"), UiKit.tag(o.status_text, UiKit.level_tone(o.level))])])


## Rangliste der Labs und Schlagzeilen der Konkurrenz
func _build_news(d: Dictionary) -> void:
	_head(&"news")
	var m: Dictionary = d.market
	_show([UiKit.caps(m.bench_text)])
	for r: Dictionary in m.rows:
		_show([UiKit.put(UiKit.card(UiKit.LILAC_BG if r.mine else UiKit.PAPER, 14, 2, 10), UiKit.hbox(10, [
			UiKit.mono(r.rank_text, 15),
			UiKit.expand(UiKit.vbox(0, [UiKit.label(r.name, 15, UiKit.INK, &"bold"), UiKit.line(r.model, 12, UiKit.SOFT, &"body")])),
			UiKit.vbox(0, [OsUi.right(UiKit.mono(r.quality_text, 15)), OsUi.right(UiKit.label(r.share_text, 12, UiKit.SOFT))])]))])
	for text: String in m.pending:
		_show([UiKit.para(text, 13)])
	_show([UiKit.caps(Fmt.t("Headlines")),
		UiKit.para(Fmt.t("Quiet day in tech. Suspiciously quiet."), 14) if d.items.is_empty() else null])
	_show(d.items.map(_note))


func _build_status(d: Dictionary) -> void:
	_head(&"status")
	_show([
		UiKit.put(UiKit.card(UiKit.TONES[UiKit.level_tone(d.temp_level)][0], 18, 2, 14), UiKit.vbox(4, [
			UiKit.caps(Fmt.t("Garage")),
			UiKit.hbox(10, [UiKit.icon("temperature", 34), UiKit.mono(d.temp_text, 34)]),
			UiKit.para("%s · %s" % [d.outside_text, d.door_text], 13),
			UiKit.tag(d.throttle_text, &"alarm", "overheat") if String(d.throttle_text) != "" else null])),
		_figures([[Fmt.t("Power"), d.power_text], [Fmt.t("Price"), d.price_text], [Fmt.t("Cooling"), d.pue_text]], 14, 8),
		UiKit.label(d.gpus_text, 14, UiKit.SOFT, &"bold"),
		UiKit.callout("breaker-tripped", Fmt.t("Power cut"), d.breaker_note, &"alarm") if String(d.breaker_note) != "" else null])
	_show(UiKit.event_callouts(d.events))
	_show([UiKit.caps(Fmt.t("Circuits"))])
	for c: Dictionary in d.circuits:
		_show([UiKit.vbox(4, [
			UiKit.hbox(6, [UiKit.expand(UiKit.label(c.label, 14, UiKit.INK, &"bold")), UiKit.mono(c.load_text, 13, UiKit.SOFT)]),
			UiKit.bar(minf(float(c.ratio), 1.0), UiKit.level_color(c.level), 10)])])


func _build_messages(d: Dictionary) -> void:
	_head(&"messages")
	if d.threads.is_empty():
		_show([UiKit.para(Fmt.t("No messages. Suspicious."), 14)])
	for th: Dictionary in d.threads:
		var c := UiKit.card(UiKit.PAPER, 16, 2, 10)
		c.add_child(UiKit.hbox(10, [
			UiKit.icon_tile("app-mail", UiKit.LILAC_BG, 36, 18),
			UiKit.expand(UiKit.vbox(0, [
				UiKit.hbox(6, [UiKit.expand(UiKit.label(th.name, 15, UiKit.INK, &"bold")), UiKit.label(th.time_text, 12, UiKit.SOFT)]),
				UiKit.line(th.preview, 13, UiKit.SOFT, &"body")])),
			UiKit.badge(int(th.unread)) if int(th.unread) > 0 else null]))
		_show([OsUi.clickable(c, open.bind(&"thread", String(th.name)))])


func _build_thread(d: Dictionary) -> void:
	_head(&"messages", thread)
	if String(d.role) != "":
		_show([UiKit.caps(d.role)])
	for m: Dictionary in d.messages:
		var text := UiKit.para(m.text, 14, UiKit.INK)
		text.custom_minimum_size.x = 226
		var bubble := UiKit.card(UiKit.LILAC_BG if m.mine else UiKit.CREAM, 16, 2, 10)
		bubble.custom_minimum_size.x = 250
		bubble.size_flags_horizontal = Control.SIZE_SHRINK_END if m.mine else Control.SIZE_SHRINK_BEGIN
		bubble.add_child(UiKit.vbox(4, [text, OsUi.right(UiKit.label(m.time_text, 11, UiKit.SOFT))]))
		_show([bubble])
	if not (d.plea as Dictionary).is_empty():      # die Bitte des Bürgermeisters wartet nicht, bis man am Laptop sitzt
		_show([UiKit.flow(6, (d.plea.tags as Array).map(func(t: Array) -> Control: return UiKit.tag(t[0], t[1], t[2]))),
			PowerSale.answers(d.plea, func(c: Dictionary) -> void: Game.command(c), 40)])
	if bool(d.offer):
		_show([UiKit.callout("seed-offer", Fmt.t("Term sheet attached"),
			Fmt.t("Too big for a phone screen. Open it on the laptop to read and sign."), &"lilac")])


## Offene Bitten der Leute mit Luftlinie, darunter die erledigten
func _build_favors(d: Dictionary) -> void:
	_head(&"favors")
	if d.open.is_empty():
		_show([UiKit.para(d.empty_text, 14)])
	for f: Dictionary in d.open:
		var c := UiKit.card(UiKit.MINT_BG if f.ready else UiKit.PAPER, 16)
		c.add_child(UiKit.vbox(8, [
			UiKit.hbox(8, [UiKit.icon("favor", 24), _wrapped(f.title, 16)]),
			UiKit.para(f.body, 14, UiKit.INK),
			UiKit.hbox(8, [UiKit.line(f.who_text, 13, UiKit.SOFT), UiKit.mono(f.dist_text, 13, UiKit.SOFT)])]))
		_show([OsUi.clickable(c, open.bind(&"map"))])
	if not d.done.is_empty():
		_show([UiKit.caps(Fmt.t("Done"))])
	for f: Dictionary in d.done:
		_show([UiKit.hbox(8, [UiKit.icon("check", 18), UiKit.line(f.title, 14, UiKit.INK, &"body")])])


## Minijobs: laufende Tour mit Wärme und Belag, darunter was es gibt und wer wie viel beigetragen hat
func _build_gigs(d: Dictionary) -> void:
	_head(&"gigs")
	var tour: Dictionary = d.run
	if not tour.is_empty():
		_show([UiKit.caps(Fmt.t("On the road: %s") % tour.title)])
		for o: Dictionary in tour.orders:
			var c := UiKit.card(UiKit.MINT_BG if o.tone == &"good" else UiKit.PAPER, 16)
			c.add_child(UiKit.vbox(6, [
				UiKit.hbox(8, [UiKit.icon("check" if o.tone == &"good" else "pizza", 22), _wrapped(o.title, 15)]),
				UiKit.para(o.body, 13, UiKit.INK),
				_gauge(Fmt.t("Heat"), o.heat, UiKit.CORAL) if o.heat >= 0.0 else null,
				_gauge(Fmt.t("Topping"), o.neat, UiKit.BUTTER) if o.neat >= 0.0 else null]))
			_show([OsUi.clickable(c, open.bind(&"map"))])
		_show([UiKit.button(Fmt.t("Cancel this tour"), &"secondary", "", 40, func() -> void: world.gigs.quit())])
	for j: Dictionary in d.jobs:
		var c := UiKit.card(UiKit.PAPER, 16)
		c.add_child(UiKit.vbox(8, [
			UiKit.hbox(8, [UiKit.icon(j.icon, 26), _wrapped(j.title, 17)]),
			UiKit.para(j.pitch, 14, UiKit.INK),
			UiKit.para(j.boss_text, 13), UiKit.para(j.pay_text, 13), UiKit.para(j.left_text, 13, UiKit.INK, &"bold"),
			_duty(j.duty) if not (j.duty as Dictionary).is_empty() else null,
			UiKit.button(Fmt.t("Show me the way"), &"primary", "", 40, func() -> void: Game.set_waypoint(j.title, j.place)) if j.open else null]))
		_show([c])
		if not (j.book as Dictionary).is_empty():
			_show([_catch_book(j.book)])
	if not d.earners.is_empty():
		_show([UiKit.caps(Fmt.t("Earned on the side: %s") % d.total_text)])
	for e: Array in d.earners:
		_show([UiKit.spread([UiKit.label(e[0], 14, UiKit.INK, &"body")], [UiKit.mono(e[1], 14, UiKit.INK)])])


## Schalter „On call“ für die Robotaxis
func _duty(d: Dictionary) -> Control:
	var on := UiKit.toggle(d.on)
	on.toggled.connect(func(yes: bool) -> void: world.taxis.set_on_call(yes))
	var text := UiKit.para(d.text, 13, UiKit.INK)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return UiKit.hbox(10, [text, on])


## Fangbuch: je Fisch eine Zeile in der Farbe seiner Stufe, was fehlt als Schatten mit einem Hinweis
static func _catch_book(b: Dictionary) -> Control:
	var c := UiKit.card(UiKit.PAPER, 16)
	var list := UiKit.vbox(8, [UiKit.line(b.head, 15), UiKit.bar(b.share, UiKit.MINT, 12)])
	var tier := -1
	for r: Dictionary in b.rows:
		if int(r.tier) != tier:
			tier = int(r.tier)
			list.add_child(UiKit.caps(r.title))
		var pic := UiKit.icon_tile(r.icon, (r.color as Color).lightened(0.35) if r.known else UiKit.SAND, 34, 10)
		if not r.known:
			pic.modulate = Color(0.62, 0.6, 0.66)
		var text := UiKit.vbox(0, [_wrapped(r.name, 14), UiKit.para(r.body, 12)])
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		list.add_child(UiKit.hbox(10, [pic, text]))
	c.add_child(list)
	return c


static func _gauge(title: String, share: float, color: Color) -> Control:
	var name_tag := UiKit.label(title, 13, UiKit.SOFT)
	name_tag.custom_minimum_size.x = 62
	return UiKit.hbox(8, [name_tag, UiKit.expand(UiKit.bar(share, color, 12))])


func _find_me() -> void:
	map_look = Vector2.INF
	_refresh(true)


## Karte: Ausschnitt um den eigenen Blob, darunter Ziele und Orte mit Luftlinie. Ein Klick darauf
## macht sie so groß wie den Bildschirm und wieder klein.
func _build_map(d: Dictionary) -> void:
	_head(&"map")
	var view := MapView.new()
	view.world = world
	view.zoom_i = int(d.zoom)
	view.look = map_look
	view.custom_minimum_size = MAP_BIG if d.big else MAP_SMALL
	view.tapped.connect(func() -> void: _size_map(not map_big))
	view.zoom_changed.connect(func(i: int) -> void: map_zoom = i)
	view.moved.connect(func(to: Vector2) -> void:
		_dirty = _dirty or map_look == Vector2.INF   # der Knopf zurück zu mir erscheint
		map_look = to)
	var side: Control = UiKit.button(Fmt.t("Back to me"), &"secondary", "", 36, _find_me) if d.moved \
		else KeyText.follow(UiKit.label("", 13, UiKit.SOFT), Fmt.t("Drag to move, scroll to zoom"))
	side.size_flags_horizontal = Control.SIZE_EXPAND | Control.SIZE_SHRINK_END
	var frame := UiKit.framed(UiKit.box(UiKit.PAPER, 18, 2, UiKit.INK, 0, 0), view)
	frame.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	_show([frame, UiKit.hbox(8, [
		UiKit.button("−", &"secondary", "", 36, func() -> void: view.set_zoom(view.zoom_i - 1)),
		UiKit.button("+", &"secondary", "", 36, func() -> void: view.set_zoom(view.zoom_i + 1)),
		side])])
	for row: Dictionary in d.legend:
		_show([UiKit.hbox(10, [UiKit.icon_tile(row.icon, row.bg, 30, 15), UiKit.line(row.title, 14),
			UiKit.mono(row.dist_text, 13, UiKit.SOFT)])])
