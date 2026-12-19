class_name GaragOS
extends Control
## Das Betriebssystem des Laptops: Topbar, App-Leiste und die Apps (Shop, Lieferungen, Compute,
## Modelle, Team, Bank, Nachrichten). Läuft in einem SubViewport auf der Werkbank oder als Probe.
## Daten kommen aus Game.snapshot(), Befehle gehen über Game.command().

signal close_requested

const SIZE := Vector2i(1280, 800)
## Neuaufbau höchstens so oft (Sekunden echt), und nur wenn sich die Anzeige geändert hat
const REFRESH_S := 1.0
## App-Leiste: Knopfhöhe und Abstand. 12 Apps passen so unter die Topbar (10 + 12·58 + 11·4 < 756).
const DOCK_BUTTON := 58
const DOCK_GAP := 4

const HomeApp := preload("res://ui/garagos/apps/home_app.gd")
const ShopApp := preload("res://ui/garagos/apps/shop_app.gd")
const DeliveriesApp := preload("res://ui/garagos/apps/deliveries_app.gd")
const ComputeApp := preload("res://ui/garagos/apps/compute_app.gd")
const ModelsApp := preload("res://ui/garagos/apps/models_app.gd")
const TeamApp := preload("res://ui/garagos/apps/team_app.gd")
const ResearchApp := preload("res://ui/garagos/apps/research_app.gd")
const BankApp := preload("res://ui/garagos/apps/bank_app.gd")
const SitesApp := preload("res://ui/garagos/apps/sites_app.gd")
const ClientsApp := preload("res://ui/garagos/apps/clients_app.gd")
const MessagesApp := preload("res://ui/garagos/apps/messages_app.gd")
const BrandApp := preload("res://ui/garagos/apps/brand_app.gd")

## id, Icon, Beschriftung, Untertitel, Icon-Farbe, Skript, Feed-App für Badges
var apps: Array = [
	[&"home", "laptop", "Home", "What's next for your garage AI company", UiKit.CREAM, HomeApp, &""],
	[&"shop", "app-shop", "Shop", "Hardware, delivered or picked up", UiKit.CORAL_BG, ShopApp, &""],
	[&"deliveries", "app-deliveries", "Deliveries", "Track parcels and pickups", UiKit.BUTTER_BG, DeliveriesApp, PhoneFeed.DELIVERIES],
	[&"compute", "app-compute", "Compute", "Split your GPUs, watch heat and power", UiKit.SKY_BG, ComputeApp, PhoneFeed.COMPUTE],
	[&"models", "app-models", "Models & Pricing", "Train, release, set prices", UiKit.LILAC_BG, ModelsApp, PhoneFeed.PRICING],
	[&"team", "app-team", "Team", "Hire people who believe in you", UiKit.MINT_BG, TeamApp, PhoneFeed.TEAM],
	[&"research", "app-research", "Research", "Unlock better models", UiKit.BUTTER_BG, ResearchApp, PhoneFeed.RESEARCH],
	[&"sites", "app-realestate", "Property", "Rent more space, move your racks", UiKit.LILAC_BG, SitesApp, PhoneFeed.SITES],
	[&"clients", "app-clients", "Clients", "Company contracts with an SLA", UiKit.SKY_BG, ClientsApp, PhoneFeed.CLIENTS],
	[&"bank", "app-bank", "Bank", "Money in, money out, runway", UiKit.MINT_BG, BankApp, PhoneFeed.BANK],
	[&"messages", "app-mail", "Messages", "Investors, suppliers, family", UiKit.SKY_BG, MessagesApp, PhoneFeed.MESSAGES],
	[&"brand", "graphics", "Brand", "Name, logo colors, model family", UiKit.CORAL_BG, BrandApp, &""],
]

var app := &"home"
## Zustand der Apps über Neuaufbauten hinweg (Filter, Warenkorb, Auswahl, …)
var state := {}
## Solange > 0 wird nicht neu aufgebaut (z. B. beim Ziehen eines Reglers)
var hold := 0

var _body_holder: MarginContainer
var _header_icon: PanelContainer
var _header_title: Label
var _header_sub: Label
var _crumb: Label
var _cash: PanelContainer
var _temp: PanelContainer
var _clock: Label
var _app_buttons := {}
var _badges := {}
var _toast_box: VBoxContainer
var _sig := 0
var _since := 0.0
var _scroll: ScrollContainer
var _dirty := true


func _ready() -> void:
	theme = UiKit.theme()
	custom_minimum_size = Vector2(SIZE)
	size = Vector2(SIZE)
	clip_contents = true
	_build_frame()
	Game.command_done.connect(func(_r: Dictionary) -> void: _dirty = true)
	Game.notified.connect(func(_items: Array) -> void: _dirty = true)
	open(app)


func _process(delta: float) -> void:
	_since += delta
	_update_topbar()
	if _since < REFRESH_S and not _dirty:
		return
	if hold > 0 or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) or typing():
		return
	_since = 0.0
	_dirty = false
	_refresh(false)


## Tippt gerade jemand in ein Feld? Dann nicht neu aufbauen, sonst ginge der Fokus verloren.
func typing() -> bool:
	return get_viewport() != null and get_viewport().gui_get_focus_owner() is LineEdit


## Wechselt die App (mit Klang, Scroll nach oben).
func open(id: StringName) -> void:
	if id != app:
		Sfx.play("ui_tab", null, -10.0)
	app = id
	hold = 0
	var feed_app: StringName = _info(id)[6]
	if feed_app != &"" and Game.feed:
		Game.feed.mark_app_read(feed_app)
	_refresh(true)


## Befehl an die Simulation; Fehler erscheinen als Toast im Laptop.
func run(c: Dictionary, success := "") -> bool:
	var r := Game.command(c)
	if not bool(r.get("ok", false)):
		toast(String(r.get("reason", "Didn't work")), &"alarm")
		Sfx.play("ui_deny", null, -8.0)
		return false
	if success != "":
		toast(success, &"ok")
	_dirty = true
	_since = REFRESH_S
	return true


## Kurzer Hinweis unten rechts
func toast(text: String, tone := &"info") -> void:
	var t := UiKit.callout(UiKit.level_icon(&"alert" if tone == &"alarm" else tone), "", text, tone)
	t.custom_minimum_size.x = 320
	_toast_box.add_child(t)
	t.modulate.a = 0.0
	var tw := t.create_tween()
	tw.tween_property(t, "modulate:a", 1.0, 0.15)
	tw.tween_interval(2.6)
	tw.tween_property(t, "modulate:a", 0.0, 0.3)
	tw.tween_callback(t.queue_free)


## Lokalen App-Zustand lesen bzw. schreiben (mit Neuaufbau)
func get_state(key: String, default: Variant = null) -> Variant:
	return state.get(key, default)


func set_state(key: String, value: Variant) -> void:
	state[key] = value
	_refresh(false)


func snapshot() -> Dictionary:
	return Game.snapshot()


# --- Aufbau -------------------------------------------------------------------------

func _build_frame() -> void:
	var bg := ColorRect.new()
	bg.color = UiKit.NIGHT
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var root := VBoxContainer.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_theme_constant_override("separation", 0)
	add_child(root)
	root.add_child(_build_topbar())
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 0)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(row)
	row.add_child(_build_dock())
	row.add_child(_build_main())
	_toast_box = VBoxContainer.new()
	_toast_box.add_theme_constant_override("separation", 8)
	_toast_box.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_toast_box.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_toast_box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_toast_box.position = Vector2(SIZE) - Vector2(24, 24)
	_toast_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_toast_box)


func _build_topbar() -> Control:
	var bar := PanelContainer.new()
	var sb := UiKit.box(UiKit.NIGHT, 0, 0, UiKit.INK, 0, 0)
	sb.content_margin_left = 18
	sb.content_margin_right = 14
	bar.add_theme_stylebox_override("panel", sb)
	bar.custom_minimum_size.y = 44
	var h := UiKit.hbox(10)
	bar.add_child(h)
	h.add_child(UiKit.icon("laptop", 22, UiKit.NEON))
	var os_name := UiKit.label("GaragOS", 17, UiKit.PAPER, &"title")
	h.add_child(os_name)
	_crumb = UiKit.label("/ Home", 15, UiKit.MUTE, &"bold")
	h.add_child(_crumb)
	h.add_child(UiKit.hspace())
	_cash = UiKit.pill("€0", &"ok", "money", 14, true)
	h.add_child(_cash)
	_temp = UiKit.pill("20°C", &"ok", "temperature", 14, true)
	h.add_child(_temp)
	_clock = UiKit.mono("Day 1 · 09:00", 15, UiKit.PAPER)
	h.add_child(UiKit.hspace(4))
	h.add_child(_clock)
	for c in h.get_children():
		if c is Control:
			c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return bar


func _build_dock() -> Control:
	var dock := PanelContainer.new()
	var sb := UiKit.box(UiKit.NIGHT2, 0, 0, UiKit.INK, 0, 0)
	sb.content_margin_top = 10
	sb.content_margin_left = 6
	sb.content_margin_right = 6
	dock.add_theme_stylebox_override("panel", sb)
	dock.custom_minimum_size.x = 84
	# Bei vielen Apps rollt die Leiste, statt GaragOS über den Bildschirmrand zu drücken
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	dock.add_child(scroll)
	var v := UiKit.vbox(DOCK_GAP)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(v)
	for a: Array in apps:
		var b := _dock_button(a)
		v.add_child(b)
	return dock


func _dock_button(a: Array) -> Control:
	var id: StringName = a[0]
	var b := Button.new()
	b.custom_minimum_size = Vector2(72, DOCK_BUTTON)
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.tooltip_text = Fmt.t(a[2])
	for st: String in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
		b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	var v := UiKit.vbox(3)
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ic := UiKit.icon(a[1], 28)
	ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(ic)
	var short := String(a[2]).get_slice(" ", 0)
	var l := UiKit.label(Fmt.t(short), 11, UiKit.MUTE, &"bold")
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(l)
	var bg := Panel.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(bg)
	b.add_child(v)
	var badge := UiKit.badge(0)
	badge.position = Vector2(46, 2)
	badge.visible = false
	b.add_child(badge)
	b.pressed.connect(open.bind(id))
	# Ohne eigenen Klang: der Tab-Klang kommt aus open()
	UiKit.juice(b, &"", 1.06)
	_app_buttons[id] = [b, bg, l]
	_badges[id] = badge
	return b


func _build_main() -> Control:
	var main := PanelContainer.new()
	var sb := UiKit.box(UiKit.PAPER, 0, 0, UiKit.INK, 0, 0)
	main.add_theme_stylebox_override("panel", sb)
	main.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var v := UiKit.vbox(0)
	main.add_child(v)
	# App-Kopf
	var head := MarginContainer.new()
	for side: String in ["left", "right"]:
		head.add_theme_constant_override("margin_" + side, 28)
	head.add_theme_constant_override("margin_top", 18)
	head.add_theme_constant_override("margin_bottom", 12)
	var h := UiKit.hbox(14)
	head.add_child(h)
	_header_icon = UiKit.icon_tile("laptop", UiKit.CREAM, 48, 14)
	h.add_child(_header_icon)
	var tv := UiKit.vbox(0)
	_header_title = UiKit.title("Home", 26)
	_header_sub = UiKit.para("", 14)
	tv.add_child(_header_title)
	tv.add_child(_header_sub)
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(tv)
	var close := UiKit.button("", &"secondary", "close", 44)
	close.custom_minimum_size.x = 44
	close.tooltip_text = Fmt.t("Close laptop (Esc)")
	close.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	close.pressed.connect(func() -> void: close_requested.emit())
	h.add_child(close)
	v.add_child(head)
	v.add_child(UiKit.rule())
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body_holder = MarginContainer.new()
	_body_holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side: String in ["left", "right", "top", "bottom"]:
		_body_holder.add_theme_constant_override("margin_" + side, 24 if side != "left" else 28)
	_scroll.add_child(_body_holder)
	v.add_child(_scroll)
	return main


# --- Aktualisieren -----------------------------------------------------------------

func _info(id: StringName) -> Array:
	for a: Array in apps:
		if a[0] == id:
			return a
	return apps[0]


func _refresh(force: bool) -> void:
	var snap := snapshot()
	if snap.is_empty():
		return
	var a := _info(app)
	var script: GDScript = a[5]
	var data: Variant = script.data(self, snap)
	var sig := hash([app, state, data])
	_update_dock(snap)
	if sig == _sig and not force:
		return
	_sig = sig
	var keep := _scroll.scroll_vertical if not force else 0
	_crumb.text = "/ " + Fmt.t(a[2])
	_header_title.text = Fmt.t(a[2])
	_header_sub.text = Fmt.t(a[3])
	_header_icon.queue_free()
	_header_icon = UiKit.icon_tile(a[1], a[4], 48, 14)
	_header_title.get_parent().get_parent().add_child(_header_icon)
	_header_title.get_parent().get_parent().move_child(_header_icon, 0)
	for c in _body_holder.get_children():
		_body_holder.remove_child(c)
		c.queue_free()
	var body: Control = script.build(self, data)
	_body_holder.add_child(body)
	_scroll.set_deferred("scroll_vertical", keep)


## Rollt den App-Inhalt (Startoption --scroll, für Screenshots).
func scroll_to(px: int) -> void:
	_scroll.scroll_vertical = px


func _update_dock(snap: Dictionary) -> void:
	for a: Array in apps:
		var id: StringName = a[0]
		var parts: Array = _app_buttons[id]
		var active := id == app
		var bg: Panel = parts[1]
		bg.add_theme_stylebox_override("panel", UiKit.box(UiKit.NIGHT3, 14, 2, UiKit.PAPER, 0, 0) if active else StyleBoxEmpty.new())
		(parts[2] as Label).add_theme_color_override("font_color", UiKit.PAPER if active else UiKit.MUTE)
		var n := 0
		if Game.feed:
			if id == &"messages":
				n = Game.feed.unread_messages()
			elif a[6] != &"" and not active:
				n = Game.feed.unread(a[6])
		if id == &"deliveries":
			n = 0
			for o: Dictionary in snap.get("orders", []):
				n += 1 if o.status == OrderBook.ANGEKOMMEN else 0
		var badge: PanelContainer = _badges[id]
		badge.visible = n > 0
		if n > 0:
			(badge.get_child(0) as Label).text = str(n) if n < 100 else "99+"


func _update_topbar() -> void:
	var snap := snapshot()
	if snap.is_empty():
		return
	var st: Dictionary = snap.stats
	var b := AppViews.bank(snap)
	var s := AppViews.status(snap)
	_set_pill(_cash, b.cash_text, UiKit.level_tone(b.level))
	_set_pill(_temp, s.temp_text, UiKit.level_tone(s.temp_level))
	_clock.text = "%s · %s" % [Fmt.t("Day %d") % int(st.get("day", 1)), Fmt.clock(float(st.get("hour", 0.0)))]


func _set_pill(p: PanelContainer, text: String, tone: StringName) -> void:
	var l: Label = p.get_child(0).get_child(-1)
	if l.text == text and p.get_meta(&"tone", &"") == tone:
		return
	l.text = text
	p.set_meta(&"tone", tone)
	var sb: StyleBoxFlat = (p.get_theme_stylebox("panel") as StyleBoxFlat).duplicate()
	sb.bg_color = UiKit.TONES[tone][1]
	p.add_theme_stylebox_override("panel", sb)
