class_name Phone
extends Control
## Smartphone: schlanke Ansicht auf Bank, Lieferungen, Status, Nachrichten und Karte.
## Wer mehr will (Shop, Preise, Team), muss an den Laptop. Bedient wird mit der Maus.

const SIZE := Vector2i(390, 844)
const REFRESH_S := 1.0
const MAX_TX := 8
const MAX_NOTES := 6

## Apps: id, Icon, Titel, Kachelfarbe, Feed-App für Ungelesen-Zähler
const APPS := [
	[&"bank", "app-bank", "Bank", UiKit.MINT_BG, PhoneFeed.BANK],
	[&"deliveries", "app-deliveries", "Deliveries", UiKit.SKY_BG, PhoneFeed.DELIVERIES],
	[&"status", "app-status", "Status", UiKit.BUTTER_BG, PhoneFeed.STATUS],
	[&"messages", "app-mail", "Messages", UiKit.LILAC_BG, PhoneFeed.MESSAGES],
	[&"news", "app-news", "News", UiKit.CORAL_BG, PhoneFeed.NEWS],
	[&"map", "app-map", "Map", UiKit.MINT_BG, &""],
]

var screen := &"home"
var world: Node          ## für die Karte (setzt PhoneOverlay)
var map_zoom := 1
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
	if _since < REFRESH_S and not _dirty:
		return
	if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		return
	_since = 0.0
	_dirty = false
	_refresh(false)


## Wechselt den Bildschirm (home, bank, deliveries, status, messages, news, map, thread).
func open(id: StringName, contact := "") -> void:
	if id != screen or contact != thread:
		Sfx.play("ui_tab", null, -12.0)
	screen = id
	thread = contact
	for a: Array in APPS:
		if a[0] == id and Game.feed and a[4] != &"":
			Game.feed.mark_app_read(a[4])
	if id == &"thread" and Game.feed:
		Game.feed.open_thread(contact)
	_refresh(true)


func back() -> void:
	open(&"messages" if screen == &"thread" else &"home")


# --- Rahmen ---------------------------------------------------------------------

func _build_frame() -> void:
	var shell := PanelContainer.new()
	shell.add_theme_stylebox_override("panel", UiKit.box(UiKit.NIGHT, 52, 3, UiKit.INK, 8, 12))
	shell.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(shell)
	var glass := PanelContainer.new()
	glass.add_theme_stylebox_override("panel", UiKit.box(UiKit.PAPER, 42, 0, UiKit.INK, 0, 0))
	glass.clip_contents = true
	shell.add_child(glass)
	var v := UiKit.vbox(0)
	glass.add_child(v)
	# Statusleiste mit Kamera-Pille
	var bar := MarginContainer.new()
	bar.add_theme_constant_override("margin_left", 28)
	bar.add_theme_constant_override("margin_right", 24)
	bar.add_theme_constant_override("margin_top", 14)
	bar.add_theme_constant_override("margin_bottom", 6)
	var bh := UiKit.hbox(6)
	bar.add_child(bh)
	_clock = UiKit.label("09:00", 15, UiKit.INK, &"bold")
	_clock.custom_minimum_size.x = 90
	bh.add_child(_clock)
	var notch := PanelContainer.new()
	notch.add_theme_stylebox_override("panel", UiKit.box(UiKit.NIGHT, 14, 0, UiKit.INK, 0, 0))
	notch.custom_minimum_size = Vector2(96, 26)
	notch.size_flags_horizontal = Control.SIZE_SHRINK_CENTER | Control.SIZE_EXPAND
	bh.add_child(notch)
	var right := UiKit.hbox(4)
	right.custom_minimum_size.x = 90
	right.alignment = BoxContainer.ALIGNMENT_END
	right.add_child(UiKit.label("5G", 13, UiKit.INK, &"bold"))
	right.add_child(_battery())
	bh.add_child(right)
	v.add_child(bar)
	# Inhalt
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var pad := MarginContainer.new()
	pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side: String in ["left", "right"]:
		pad.add_theme_constant_override("margin_" + side, 18)
	pad.add_theme_constant_override("margin_top", 6)
	pad.add_theme_constant_override("margin_bottom", 18)
	_body = UiKit.vbox(12)
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pad.add_child(_body)
	_scroll.add_child(pad)
	v.add_child(_scroll)
	# Home-Balken unten
	var home := PanelContainer.new()
	home.add_theme_stylebox_override("panel", UiKit.box(UiKit.INK, 3, 0, UiKit.INK, 0, 0))
	home.custom_minimum_size = Vector2(130, 6)
	home.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var hm := MarginContainer.new()
	hm.add_theme_constant_override("margin_bottom", 10)
	hm.add_theme_constant_override("margin_top", 4)
	hm.add_child(home)
	v.add_child(hm)


func _battery() -> Control:
	var b := PanelContainer.new()
	b.add_theme_stylebox_override("panel", UiKit.box(UiKit.MINT, 4, 2, UiKit.INK, 0, 0))
	b.custom_minimum_size = Vector2(26, 13)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return b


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
		&"thread":
			_build_thread(data)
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
		&"map":
			return {"zoom": map_zoom, "legend": _legend()}
		&"news":
			return {"market": AppViews.market(snap),
				"items": Game.feed.view(st, PhoneFeed.NEWS).slice(0, MAX_NOTES) if Game.feed else []}
		&"thread":
			var msgs: Array = []
			var role := ""
			if Game.feed and Game.feed.threads.has(thread):
				var th: Dictionary = Game.feed.threads[thread]
				role = th.role
				for m: Dictionary in th.messages:
					msgs.append({"text": m.text, "mine": m.mine, "time_text": Fmt.stamp(float(m.t), st)})
			var offer: Dictionary = st.get("offer", {})
			return {"messages": msgs, "role": role,
				"offer": not offer.is_empty() and String(offer.get("investor", "")) == thread}
	var unread := {}
	for a: Array in APPS:
		unread[a[0]] = Game.feed.unread(a[4]) if Game.feed and a[4] != &"" else 0
	if Game.feed:
		unread[&"messages"] = Game.feed.unread_messages()
	var notes: Array = Game.feed.view(st).slice(0, MAX_NOTES) if Game.feed else []
	return {"home": AppViews.home(snap), "next": AppViews.next_step(snap), "unread": unread, "notes": notes,
		"near_text": _nearest_place_text(),
		"share_text": AppViews.market(snap).share_text}


## Kopf einer App: Zurück-Knopf, Icon und Titel
func _head(icon_name: String, title: String, bg: Color) -> void:
	var h := UiKit.hbox(10)
	var b := UiKit.button("‹ " + Fmt.t("Back"), &"secondary", "", 36)
	b.pressed.connect(back)
	h.add_child(b)
	h.add_child(UiKit.icon_tile(icon_name, bg, 36, 10))
	var t := UiKit.title(title, 22)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(t)
	_body.add_child(h)


func _build_home(d: Dictionary) -> void:
	var h: Dictionary = d.home
	var top := UiKit.vbox(0)
	var clock := UiKit.title(h.time_text, 56)
	clock.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	top.add_child(clock)
	var day := UiKit.label(h.day_text, 16, UiKit.SOFT, &"bold")
	day.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	top.add_child(day)
	_body.add_child(top)
	# App-Kacheln
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	var values := {
		&"bank": h.cash_text, &"deliveries": Fmt.t("%d open") % int(h.orders),
		&"status": h.temp_text, &"messages": "%s %s" % [h.round_short, h.seed_text],
		&"news": Fmt.t("Share %s") % d.share_text,
		&"map": d.near_text,
	}
	var tones := {&"bank": h.bank_level, &"status": h.temp_level}
	for a: Array in APPS:
		grid.add_child(_tile(a, values[a[0]], int(d.unread.get(a[0], 0)), tones.get(a[0], &"ok")))
	_body.add_child(grid)
	# Nächster Schritt
	var n: Dictionary = d.next
	if not n.is_empty() and n.has("title"):
		_body.add_child(UiKit.callout("goal", String(n.title), String(n.get("body", "")), &"lilac"))
	# Meldungen
	_body.add_child(UiKit.caps(Fmt.t("Notifications")))
	if d.notes.is_empty():
		_body.add_child(UiKit.para(Fmt.t("Nothing new. Enjoy the silence."), 14))
	for it: Dictionary in d.notes:
		_body.add_child(_note(it))
	var hint := UiKit.para(Fmt.t("Tab to put the phone away"), 13)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_body.add_child(hint)


func _tile(a: Array, value: String, unread: int, level: StringName) -> Control:
	var c := UiKit.card(UiKit.PAPER, 18, 2, 12)
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var v := UiKit.vbox(6)
	var top := UiKit.hbox(6)
	top.add_child(UiKit.icon_tile(a[1], a[3], 40, 12))
	top.add_child(UiKit.hspace())
	if unread > 0:
		top.add_child(UiKit.badge(unread))
	v.add_child(top)
	v.add_child(UiKit.label(Fmt.t(a[2]), 15, UiKit.INK, &"bold"))
	var val := UiKit.mono(value, 14, UiKit.RED if level == &"alert" else UiKit.SOFT)
	val.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	v.add_child(val)
	c.add_child(v)
	var id: StringName = a[0]
	return OsUi.clickable(c, func() -> void: open(id))


func _note(it: Dictionary) -> Control:
	var c := UiKit.card(UiKit.CREAM if bool(it.read) else UiKit.PAPER, 14, 2, 10)
	var h := UiKit.hbox(10)
	h.add_child(UiKit.icon(UiKit.level_icon(StringName(it.level)), 22))
	var v := UiKit.vbox(2)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var th := UiKit.hbox(6)
	var title := UiKit.label(String(it.title), 14, UiKit.INK, &"bold")
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	th.add_child(title)
	th.add_child(UiKit.label(String(it.time_text), 12, UiKit.SOFT))
	v.add_child(th)
	if String(it.body) != "":
		v.add_child(UiKit.para(String(it.body), 13))
	h.add_child(v)
	c.add_child(h)
	var app: StringName = it.app
	var contact := String(it.get("thread", ""))
	var target := app
	for a: Array in APPS:
		if a[4] == app:
			target = a[0]
	if contact != "":
		return OsUi.clickable(c, func() -> void: open(&"thread", contact))
	if target in [&"bank", &"deliveries", &"status", &"messages", &"news", &"map"]:
		return OsUi.clickable(c, func() -> void: open(target))
	return c


func _build_bank(d: Dictionary) -> void:
	_head("app-bank", Fmt.t("Bank"), UiKit.MINT_BG)
	var hero := UiKit.card(UiKit.MINT_BG, 18, 2, 14)
	var v := UiKit.vbox(4)
	v.add_child(UiKit.caps(Fmt.t("Balance")))
	v.add_child(UiKit.mono(d.cash_text, 34))
	var r := UiKit.hbox(8)
	r.add_child(UiKit.tag(Fmt.t("Runway %s") % d.runway_text, UiKit.level_tone(d.level), "runway"))
	v.add_child(r)
	v.add_child(UiKit.para(d.available_text, 13))
	hero.add_child(v)
	_body.add_child(hero)
	var g := UiKit.hbox(10)
	for f: Array in [[Fmt.t("Burn"), d.burn_text], [Fmt.t("Revenue"), d.revenue_text]]:
		var fig := OsUi.figure(f[0], f[1], 16)
		fig.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		g.add_child(fig)
	_body.add_child(g)
	_body.add_child(UiKit.caps(Fmt.t("Latest")))
	var entries: Array = d.entries
	if entries.is_empty():
		_body.add_child(UiKit.para(Fmt.t("No transactions yet."), 14))
	var n := 0
	for i in range(entries.size() - 1, -1, -1):
		if n >= MAX_TX:
			break
		n += 1
		var e: Dictionary = entries[i]
		var row := UiKit.hbox(8)
		var tv := UiKit.vbox(0)
		tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var tl := UiKit.label(String(e.text), 14, UiKit.INK, &"bold")
		tl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		tl.custom_minimum_size.x = 150
		tv.add_child(tl)
		tv.add_child(UiKit.label("%s · %s" % [e.time_text, e.category_text], 12, UiKit.SOFT))
		row.add_child(tv)
		row.add_child(UiKit.mono(String(e.amount_text), 14, UiKit.GREEN if bool(e.positive) else UiKit.RED))
		_body.add_child(row)
		_body.add_child(UiKit.rule())
	_body.add_child(_laptop_hint())


func _build_deliveries(d: Dictionary) -> void:
	_head("app-deliveries", Fmt.t("Deliveries"), UiKit.SKY_BG)
	var open_rows: Array = d.open
	if open_rows.is_empty():
		_body.add_child(UiKit.para(String(d.empty_text), 14))
	for o: Dictionary in open_rows:
		var c := UiKit.card(UiKit.PAPER, 16, 2, 12)
		var v := UiKit.vbox(6)
		var h := UiKit.hbox(8)
		h.add_child(UiKit.icon("car" if bool(o.pickup) else "package", 22))
		var t := UiKit.label(String(o.title), 15, UiKit.INK, &"bold")
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		h.add_child(t)
		v.add_child(h)
		v.add_child(UiKit.label(String(o.status_text), 13, UiKit.SOFT))
		v.add_child(UiKit.bar(float(o.progress), UiKit.SKY if o.level == AppViews.OK else UiKit.BUTTER, 10))
		c.add_child(v)
		_body.add_child(c)
	var done: Array = d.done
	if not done.is_empty():
		_body.add_child(UiKit.caps(Fmt.t("Done")))
		for o: Dictionary in done.slice(maxi(done.size() - 4, 0)):
			var row := UiKit.hbox(8)
			var t := UiKit.label(String(o.title), 14)
			t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			t.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			t.custom_minimum_size.x = 150
			row.add_child(t)
			row.add_child(UiKit.tag(String(o.status_text), UiKit.level_tone(o.level)))
			_body.add_child(row)


## Rangliste der Labs und Schlagzeilen der Konkurrenz
func _build_news(d: Dictionary) -> void:
	_head("app-news", Fmt.t("News"), UiKit.CORAL_BG)
	var m: Dictionary = d.market
	_body.add_child(UiKit.caps(m.bench_text))
	for r: Dictionary in m.rows:
		var row := UiKit.card(UiKit.LILAC_BG if r.mine else UiKit.PAPER, 14, 2, 10)
		var h := UiKit.hbox(10)
		h.add_child(UiKit.mono(r.rank_text, 15))
		var v := UiKit.vbox(0)
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.add_child(UiKit.label(r.name, 15, UiKit.INK, &"bold"))
		var model := UiKit.label(r.model, 12, UiKit.SOFT)
		model.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		model.custom_minimum_size.x = 120
		v.add_child(model)
		h.add_child(v)
		var nums := UiKit.vbox(0)
		nums.add_child(OsUi.right(UiKit.mono(r.quality_text, 15)))
		nums.add_child(OsUi.right(UiKit.label(r.share_text, 12, UiKit.SOFT)))
		h.add_child(nums)
		row.add_child(h)
		_body.add_child(row)
	for text: String in m.pending:
		_body.add_child(UiKit.para(text, 13))
	_body.add_child(UiKit.caps(Fmt.t("Headlines")))
	if d.items.is_empty():
		_body.add_child(UiKit.para(Fmt.t("Quiet day in tech. Suspiciously quiet."), 14))
	for it: Dictionary in d.items:
		_body.add_child(_note(it))


func _build_status(d: Dictionary) -> void:
	_head("app-status", Fmt.t("Status"), UiKit.BUTTER_BG)
	var hero := UiKit.card(UiKit.TONES[UiKit.level_tone(d.temp_level)][0], 18, 2, 14)
	var v := UiKit.vbox(4)
	v.add_child(UiKit.caps(Fmt.t("Garage")))
	var h := UiKit.hbox(10)
	h.add_child(UiKit.icon("temperature", 34))
	h.add_child(UiKit.mono(d.temp_text, 34))
	v.add_child(h)
	v.add_child(UiKit.para("%s · %s" % [d.outside_text, d.door_text], 13))
	if String(d.throttle_text) != "":
		v.add_child(UiKit.tag(d.throttle_text, &"alarm", "overheat"))
	hero.add_child(v)
	_body.add_child(hero)
	var g := UiKit.hbox(8)
	for f: Array in [[Fmt.t("Power"), d.power_text], [Fmt.t("Price"), d.price_text], [Fmt.t("Cooling"), d.pue_text]]:
		var fig := OsUi.figure(f[0], f[1], 14)
		fig.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		g.add_child(fig)
	_body.add_child(g)
	_body.add_child(UiKit.label(d.gpus_text, 14, UiKit.SOFT, &"bold"))
	if String(d.breaker_note) != "":
		_body.add_child(UiKit.callout("breaker-tripped", Fmt.t("Power cut"), d.breaker_note, &"alarm"))
	for c in UiKit.event_callouts(d.events):
		_body.add_child(c)
	_body.add_child(UiKit.caps(Fmt.t("Circuits")))
	for c: Dictionary in d.circuits:
		var row := UiKit.vbox(4)
		var top := UiKit.hbox(6)
		var l := UiKit.label(String(c.label), 14, UiKit.INK, &"bold")
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top.add_child(l)
		top.add_child(UiKit.mono(String(c.load_text), 13, UiKit.SOFT))
		row.add_child(top)
		var fill := UiKit.MINT
		if c.level == AppViews.WARN:
			fill = UiKit.BUTTER
		elif c.level == AppViews.ALERT:
			fill = UiKit.ALARM
		row.add_child(UiKit.bar(minf(float(c.ratio), 1.0), fill, 10))
		_body.add_child(row)


func _build_messages(d: Dictionary) -> void:
	_head("app-mail", Fmt.t("Messages"), UiKit.LILAC_BG)
	if d.threads.is_empty():
		_body.add_child(UiKit.para(Fmt.t("No messages. Suspicious."), 14))
	for th: Dictionary in d.threads:
		var c := UiKit.card(UiKit.PAPER, 16, 2, 10)
		var h := UiKit.hbox(10)
		h.add_child(UiKit.icon_tile("app-mail", UiKit.LILAC_BG, 36, 18))
		var v := UiKit.vbox(0)
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var top := UiKit.hbox(6)
		var n := UiKit.label(String(th.name), 15, UiKit.INK, &"bold")
		n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top.add_child(n)
		top.add_child(UiKit.label(String(th.time_text), 12, UiKit.SOFT))
		v.add_child(top)
		var p := UiKit.label(String(th.preview), 13, UiKit.SOFT)
		p.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		p.custom_minimum_size.x = 180
		v.add_child(p)
		h.add_child(v)
		if int(th.unread) > 0:
			h.add_child(UiKit.badge(int(th.unread)))
		c.add_child(h)
		var contact := String(th.name)
		_body.add_child(OsUi.clickable(c, func() -> void: open(&"thread", contact)))


func _build_thread(d: Dictionary) -> void:
	_head("app-mail", thread, UiKit.LILAC_BG)
	if String(d.role) != "":
		_body.add_child(UiKit.caps(String(d.role)))
	for m: Dictionary in d.messages:
		var mine := bool(m.mine)
		var bubble := UiKit.card(UiKit.LILAC_BG if mine else UiKit.CREAM, 16, 2, 10)
		bubble.custom_minimum_size.x = 250
		bubble.size_flags_horizontal = Control.SIZE_SHRINK_END if mine else Control.SIZE_SHRINK_BEGIN
		var v := UiKit.vbox(4)
		var t := UiKit.label(String(m.text), 14)
		t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		t.custom_minimum_size.x = 226
		v.add_child(t)
		var time := UiKit.label(String(m.time_text), 11, UiKit.SOFT)
		time.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		v.add_child(time)
		bubble.add_child(v)
		_body.add_child(bubble)
	if bool(d.offer):
		_body.add_child(UiKit.callout("seed-offer", Fmt.t("Term sheet attached"),
			Fmt.t("Too big for a phone screen. Open it on the laptop to read and sign."), &"lilac"))


## Karte: Ausschnitt um den eigenen Blob, darunter Ziele und Orte mit Luftlinie.
func _build_map(d: Dictionary) -> void:
	_head("app-map", Fmt.t("Map"), UiKit.MINT_BG)
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", UiKit.box(UiKit.PAPER, 18, 2, UiKit.INK, 0, 0))
	var view := MapView.new()
	view.world = world
	view.zoom_i = int(d.zoom)
	view.custom_minimum_size = Vector2(350, 350)
	view.zoom_changed.connect(func(i: int) -> void: map_zoom = i)
	frame.add_child(view)
	frame.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	_body.add_child(frame)
	var zoom := UiKit.hbox(8)
	var minus := UiKit.button("−", &"secondary", "", 36)
	minus.pressed.connect(func() -> void: view.set_zoom(view.zoom_i - 1))
	var plus := UiKit.button("+", &"secondary", "", 36)
	plus.pressed.connect(func() -> void: view.set_zoom(view.zoom_i + 1))
	zoom.add_child(minus)
	zoom.add_child(plus)
	var hint := UiKit.label(Fmt.t("Scroll to zoom"), 13, UiKit.SOFT)
	hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	zoom.add_child(hint)
	_body.add_child(zoom)
	for row: Dictionary in d.legend:
		var h := UiKit.hbox(10)
		h.add_child(UiKit.icon_tile(row.icon, row.bg, 30, 15))
		var t := UiKit.label(String(row.title), 14, UiKit.INK, &"bold")
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		t.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		t.custom_minimum_size.x = 150
		h.add_child(t)
		h.add_child(UiKit.mono(String(row.dist_text), 13, UiKit.SOFT))
		_body.add_child(h)


## Liste unter der Karte: Ziel und Lieferungen zuerst, dann Orte nach Luftlinie.
func _legend() -> Array:
	var out: Array = []
	var here := _here()
	if here == Vector2.INF:
		return out
	var pins: Array = []
	for m in MapView.collect(world):
		var dist := here.distance_to(m.pos)
		var row := {"icon": m.icon, "title": m.label, "dist": dist,
			"dist_text": RoadBuilder.distance_text(roundf(dist / 10.0) * 10.0)}
		match m.kind:
			MapView.GOAL:
				row.bg = UiKit.BUTTER_BG
				row.title = Fmt.t("Next: %s") % m.label
				out.push_front(row)
			MapView.DELIVERY:
				row.bg = UiKit.SKY_BG
				row.title = Fmt.t("Delivery: %s") % m.label
				out.append(row)
			Places.PIN:
				row.bg = UiKit.CREAM
				pins.append(row)
	pins.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.dist < b.dist)
	out.append_array(pins)
	for row: Dictionary in out:
		row.erase("dist")   # nur die gerundete Anzeige zählt für die Signatur
	return out


func _here() -> Vector2:
	var b: Blob = world.get("local_blob") if world else null
	if b == null or not is_instance_valid(b):
		return Vector2.INF
	return Vector2(b.global_position.x, b.global_position.z)


## Kachel der Karte: nächster Ort
func _nearest_place_text() -> String:
	var here := _here()
	var pl: Places = world.get("places") if world else null
	if here == Vector2.INF or pl == null:
		return "Valley County"
	var best := {}
	var best_d := INF
	for p in pl.list:
		if p.kind != Places.PIN:
			continue
		var d := here.distance_to(p.pos)
		if d < best_d:
			best_d = d
			best = p
	if best.is_empty():
		return "Valley County"
	return "%s · %s" % [best.name, RoadBuilder.distance_text(roundf(best_d / 10.0) * 10.0)]


func _laptop_hint() -> Control:
	var l := UiKit.para(Fmt.t("Shop, pricing and team live on the laptop."), 13)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l
