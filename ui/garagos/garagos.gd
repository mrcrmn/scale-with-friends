class_name GaragOS
extends Control
## Das Betriebssystem des Laptops: Topbar, App-Leiste und die Apps (Shop, Lieferungen, Compute,
## Modelle, Team, Bank, Nachrichten). Läuft in einem SubViewport auf der Werkbank oder als Probe.
## Daten kommen aus Game.snapshot(), Befehle gehen über Game.command().

signal close_requested

const SIZE := Vector2i(1280, 800)
## Neuaufbau höchstens so oft (Sekunden echt), und nur wenn sich die Anzeige geändert hat
const REFRESH_S := 1.0
## App-Leiste: Knopfhöhe und Abstand. 13 Apps passen so unter die Topbar (10 + 13·53 + 12·4 + 4 < 756).
const DOCK_BUTTON := 53
const DOCK_GAP := 4
## So weit wächst ein App-Knopf beim Überfahren
const DOCK_HOVER := 1.06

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
const PowerApp := preload("res://ui/garagos/apps/power_app.gd")

## Spalten der App-Tabelle: Name, Icon, Titel, Untertitel, Icon-Farbe, Skript, Feed-App für Badges
enum { ID, ICON, TITLE, SUBTITLE, COLOR, SCRIPT, FEED }

var apps: Array = [
	[&"home", "laptop", "Home", "What's next for your garage AI company", UiKit.CREAM, HomeApp, &""],
	[&"shop", "app-shop", "Shop", "Hardware, delivered or picked up", UiKit.CORAL_BG, ShopApp, &""],
	[&"deliveries", "app-deliveries", "Deliveries", "Track parcels and pickups", UiKit.BUTTER_BG, DeliveriesApp, PhoneFeed.DELIVERIES],
	[&"compute", "app-compute", "Compute", "Split your GPUs, watch heat and power", UiKit.SKY_BG, ComputeApp, PhoneFeed.COMPUTE],
	[&"models", "app-models", "Models & Pricing", "Train, release, set prices", UiKit.LILAC_BG, ModelsApp, PhoneFeed.PRICING],
	[&"team", "app-team", "Team", "Hire people who believe in you", UiKit.MINT_BG, TeamApp, PhoneFeed.TEAM],
	[&"research", "app-research", "Research", "Unlock better models", UiKit.BUTTER_BG, ResearchApp, PhoneFeed.RESEARCH],
	[&"sites", "app-realestate", "Property", "Rent more space, move your racks", UiKit.LILAC_BG, SitesApp, PhoneFeed.SITES],
	[&"power", "power", "Power", "The valley's grid and what you take from it", UiKit.BUTTER_BG, PowerApp, PhoneFeed.POWER],
	[&"clients", "app-clients", "Clients", "Company contracts with an SLA", UiKit.SKY_BG, ClientsApp, PhoneFeed.CLIENTS],
	[&"bank", "app-bank", "Bank", "Money in, money out, runway", UiKit.MINT_BG, BankApp, PhoneFeed.BANK],
	[&"messages", "app-mail", "Messages", "Investors, suppliers, family", UiKit.SKY_BG, MessagesApp, PhoneFeed.MESSAGES],
	[&"brand", "graphics", "Brand", "Name, logo colors, model family", UiKit.CORAL_BG, BrandApp, &""],
]

## Am Terminal vor dem Händler (site = ShipTo.SHOP) gibt es nur diese Apps
const KIOSK_APPS: Array[StringName] = [&"shop", &"deliveries"]

var app := &"home"
## Standort des Laptops: dorthin schickt der Shop, solange man nichts anderes wählt
var site := &"garage"
## Zustand der Apps über Neuaufbauten hinweg (Filter, Warenkorb, Auswahl, …)
var state := {}
## Solange > 0 wird nicht neu aufgebaut (z. B. beim Ziehen eines Reglers)
var hold := 0

var _body_holder: MarginContainer
var _header: HBoxContainer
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
var pace := REFRESH_S          ## Sekunden zwischen zwei Auffrischungen (INF = niemand sieht hin). Ein Neuaufbau kostet rund 15 ms.
var _scroll: ScrollContainer
var _dirty := true
## Führung: Ziel in der Welt (GoalGuide.plan, setzt die Welt), angemeldete Knöpfe und Anzeige
var world_goal := Callable()
var _marks := {}
var _guide := {}
var _guide_bar: MarginContainer
var _spot: Spotlight


func _ready() -> void:
	theme = UiKit.theme()
	custom_minimum_size = Vector2(SIZE)
	size = Vector2(SIZE)
	clip_contents = true
	if site == ShipTo.SHOP:
		apps = apps.filter(func(a: Array) -> bool: return a[ID] in KIOSK_APPS)
		app = &"shop"
	_build_frame()
	Game.command_done.connect(func(_r: Dictionary) -> void: _dirty = true)
	Game.notified.connect(func(_items: Array) -> void: _dirty = true)
	open(app)


func _process(delta: float) -> void:
	_since += delta
	if is_inf(pace) and _sig != 0:
		return
	_update_topbar()
	if _since < pace and not _dirty:
		return
	if hold > 0 or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) or typing():
		return
	_since = 0.0
	_dirty = false
	_refresh(false)


## Tippt gerade jemand in ein Feld? Dann nicht neu aufbauen, sonst ginge der Fokus verloren.
func typing() -> bool:
	return get_viewport() != null and get_viewport().gui_get_focus_owner() is LineEdit


## Wechselt die App (mit Klang, Scroll nach oben). Was es hier nicht gibt, öffnet die erste.
func open(id: StringName) -> void:
	id = info(id)[ID]
	if id != app:
		Sfx.play("ui_tab", null, -10.0)
	app = id
	hold = 0
	var feed_app: StringName = info(id)[FEED]
	if feed_app != &"" and Game.feed:
		Game.feed.mark_app_read(feed_app)
	_refresh(true)


## Nächste oder vorige App der Leiste (Schultertasten des Gamepads)
func step_app(dir: int) -> void:
	var ids := apps.map(func(a: Array) -> StringName: return a[ID])
	open(ids[posmod(ids.find(app) + dir, ids.size())])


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


## Meldet einen Knopf unter dem Namen an, unter dem LaptopGuide ihn hervorheben kann.
func mark(key: StringName, c: Control) -> Control:
	_marks[key] = c
	return c


func has_mark(key: StringName) -> bool:
	return _marks.has(key)


# --- Aufbau -------------------------------------------------------------------------

func _build_frame() -> void:
	var bg := ColorRect.new()
	bg.color = UiKit.NIGHT
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var row := UiKit.hbox(0, [_build_dock(), _build_main()])
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var root := UiKit.vbox(0, [_build_topbar(), row])
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(root)
	_toast_box = UiKit.vbox(8)
	_toast_box.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_toast_box.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_toast_box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_toast_box.position = Vector2(SIZE) - Vector2(24, 24)
	_toast_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_spot = Spotlight.new()
	_spot.viewport_of = _scroll
	add_child(_spot)
	add_child(_toast_box)


func _build_topbar() -> Control:
	_crumb = UiKit.label("/ Home", 15, UiKit.MUTE, &"bold")
	_cash = UiKit.pill("€0", &"ok", "money", 14, true)
	_temp = UiKit.pill("20°C", &"ok", "temperature", 14, true)
	_clock = UiKit.mono("Day 1 · 09:00", 15, UiKit.PAPER)
	var h := UiKit.spread([UiKit.icon("laptop", 22, UiKit.NEON), UiKit.label("GaragOS", 17, UiKit.PAPER, &"title"), _crumb],
		[_cash, _temp, UiKit.hspace(4), _clock], 10)
	for c: Control in h.get_children():
		c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var sb := UiKit.box(UiKit.NIGHT, 0, 0, UiKit.INK, 0, 0)
	sb.content_margin_left = 18
	sb.content_margin_right = 14
	var bar := UiKit.framed(sb, h)
	bar.custom_minimum_size.y = 44
	return bar


func _build_dock() -> Control:
	# Bei vielen Apps rollt die Leiste, statt GaragOS über den Bildschirmrand zu drücken
	# Der Rand liegt im Rollbereich: Der schneidet ab, und die Knöpfe wachsen beim Überfahren
	var scroll := UiKit.scroll(UiKit.margin(6, 10, 6, 4, UiKit.vbox(DOCK_GAP, apps.map(_dock_button))))
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	var dock := UiKit.framed(UiKit.insets(UiKit.box(UiKit.NIGHT2, 0, 0), 0, 0), scroll)
	dock.custom_minimum_size.x = 84
	return dock


func _dock_button(a: Array) -> Control:
	var id: StringName = a[ID]
	var b := Button.new()
	b.custom_minimum_size = Vector2(72, DOCK_BUTTON)
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.tooltip_text = Fmt.t(a[TITLE])
	UiKit.bare(b)
	var bg := Panel.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(bg)
	var ic := UiKit.icon(a[ICON], 28)
	ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var l := UiKit.label(Fmt.t(String(a[TITLE]).get_slice(" ", 0)), 11, UiKit.MUTE, &"bold")
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var v := UiKit.vbox(3, [ic, l])
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(v)
	var badge := UiKit.badge(0)
	badge.position = Vector2(46, 2)
	badge.visible = false
	b.add_child(badge)
	b.pressed.connect(open.bind(id))
	# Ohne eigenen Klang: der Tab-Klang kommt aus open()
	UiKit.juice(b, &"", DOCK_HOVER)
	_app_buttons[id] = [b, bg, l]
	mark(StringName("dock:%s" % id), b)
	_badges[id] = badge
	return b


func _build_main() -> Control:
	_header_icon = UiKit.icon_tile("laptop", UiKit.CREAM, 48, 14)
	_header_title = UiKit.title("Home", 26)
	_header_sub = UiKit.para("", 14)
	var close := UiKit.button("", &"secondary", "close", 44, func() -> void: close_requested.emit())
	close.custom_minimum_size.x = 44
	KeyText.follow_tip(close, Fmt.t("Close laptop (Esc)"))
	close.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_header = UiKit.hbox(14, [_header_icon, UiKit.expand(UiKit.vbox(0, [_header_title, _header_sub])), close])
	mark(&"close", close)
	_body_holder = UiKit.margin(28, 24, 24, 24)
	_scroll = UiKit.scroll(_body_holder)
	_guide_bar = UiKit.margin(0, 0, 0, 0)
	var main := UiKit.framed(UiKit.box(UiKit.PAPER, 0, 0, UiKit.INK, 0, 0),
		UiKit.vbox(0, [UiKit.margin(28, 18, 28, 12, _header), UiKit.rule(), _guide_bar, _scroll]))
	main.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return main


# --- Aktualisieren -----------------------------------------------------------------

## Zeile der App-Tabelle (unbekannt: Home)
func info(id: StringName) -> Array:
	for a: Array in apps:
		if a[ID] == id:
			return a
	return apps[0]


## App, in der eine Meldung aus dem Feed zu Hause ist (leer: keine)
func app_for(feed_app: StringName) -> StringName:
	match feed_app:
		PhoneFeed.STATUS:
			return &"compute"
		PhoneFeed.NEWS:
			return &"models"
	for a: Array in apps:
		if a[FEED] == feed_app and feed_app != &"":
			return a[ID]
	return &""


func _refresh(force: bool) -> void:
	var snap := snapshot()
	if snap.is_empty():
		return
	var a := info(app)
	var script: GDScript = a[SCRIPT]
	var data: Variant = script.data(self, snap)
	var sig := hash([app, state, data])
	_update_dock(snap)
	if sig == _sig and not force:
		_update_guide(snap)
		return
	_sig = sig
	var keep := _scroll.scroll_vertical if not force else 0
	_crumb.text = "/ " + Fmt.t(a[TITLE])
	_header_title.text = Fmt.t(a[TITLE])
	_header_sub.text = Fmt.t(a[SUBTITLE])
	_header_icon.queue_free()
	_header_icon = UiKit.icon_tile(a[ICON], a[COLOR], 48, 14)
	_header.add_child(_header_icon)
	_header.move_child(_header_icon, 0)
	for c in _body_holder.get_children():
		_body_holder.remove_child(c)
		c.queue_free()
	for key: StringName in _marks.keys():
		if key != &"close" and not String(key).begins_with("dock:"):
			_marks.erase(key)   # Die Knöpfe der alten Seite gibt es nicht mehr
	var body: Control = script.build(self, data)
	_body_holder.add_child(body)
	_scroll.set_deferred("scroll_vertical", keep)
	_update_guide(snap)


# --- Führung ------------------------------------------------------------------------

## Leiste mit dem nächsten Schritt und Rahmen um den passenden Knopf.
func _update_guide(snap: Dictionary) -> void:
	var kinds := {}
	for c: Dictionary in snap.get("catalog", []):
		kinds[c.id] = StringName((c.get("spec", {}) as Dictionary).get("kind", &""))
	var step := GoalSteps.next(snap)
	if site == ShipTo.SHOP and not step.get("app", &"") in KIOSK_APPS:
		step = {}   # dafür braucht es den eigenen Laptop
	var g := LaptopGuide.plan(step, {"app": app, "cart": get_state("cart", {}), "kinds": kinds,
		"goal": world_goal.call() if world_goal.is_valid() else {}, "pickup": get_state(ShipTo.STATE, site) == ShipTo.SHOP})
	var found: Array[Control] = []
	for key: StringName in g.get("marks", []):
		if _marks.has(key):
			found.append(_marks[key])
	if found.is_empty() and _marks.has(g.get("fallback", &"")):
		found.append(_marks[g.fallback])
	_spot.targets = found
	var key := [g, app == &"home"]
	if hash(key) == hash(_guide.get("key")):
		return
	_guide = {"key": key}
	for c in _guide_bar.get_children():
		_guide_bar.remove_child(c)
		c.queue_free()
	# Auf der Startseite steht der Schritt schon groß auf der Karte
	if not g.is_empty() and (app != &"home" or g.urgent):
		_guide_bar.add_child(_guide_row(g))


func _guide_row(g: Dictionary) -> Control:
	var go: Button = null
	if g.close:
		go = UiKit.button(Fmt.t("Close laptop"), &"danger" if g.urgent else &"primary", "", 36, func() -> void: close_requested.emit())
	elif g.app != &"":
		var a := info(g.app)
		go = UiKit.button(Fmt.t("Open %s") % Fmt.t(a[TITLE]), &"primary", a[ICON], 36, open.bind(g.app))
	var head := Fmt.t("Urgent") if g.urgent else Fmt.t("Step %d of %d") % [g.step, g.total]
	var hint := KeyText.follow(UiKit.para("", 14, UiKit.INK), g.hint)
	var row := UiKit.hbox(12, [UiKit.icon("status-alarm" if g.urgent else "goal", 26),
		UiKit.expand(UiKit.vbox(0, [
			UiKit.hbox(8, [UiKit.label(g.title, 16, UiKit.INK, &"bold"), UiKit.caps(head)]), hint])),
		UiKit.put(UiKit.margin(0, 0, 0, 0), UiKit.bar(g.progress, UiKit.LILAC)) if g.progress >= 0.0 else null, go])
	for c: Control in row.get_children():
		c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if g.progress >= 0.0:
		row.get_child(2).custom_minimum_size.x = 150
	var sb := UiKit.insets(UiKit.box(UiKit.ALARM_BG if g.urgent else UiKit.LILAC_BG, 0, 0, UiKit.INK, 0, 0), 28, 8)
	sb.border_width_bottom = 2
	sb.border_color = UiKit.INK
	return UiKit.framed(sb, row)


## Rollt den App-Inhalt (Startoption --scroll, für Screenshots).
func scroll_to(px: int) -> void:
	_scroll.scroll_vertical = px


func _update_dock(snap: Dictionary) -> void:
	for a: Array in apps:
		var id: StringName = a[ID]
		var active := id == app
		var bg: Panel = _app_buttons[id][1]
		var text: Label = _app_buttons[id][2]
		(_app_buttons[id][0] as Button).set_meta(PadRig.FIRST, true if active else null)
		bg.add_theme_stylebox_override("panel", UiKit.box(UiKit.NIGHT3, 14, 2, UiKit.PAPER) if active else StyleBoxEmpty.new())
		text.add_theme_color_override("font_color", UiKit.PAPER if active else UiKit.MUTE)
		var n := _badge_count(a, snap)
		_badges[id].visible = n > 0
		if n > 0:
			UiKit.set_badge(_badges[id], n)


## Zahl am App-Icon: angekommene Lieferungen, ungelesene Nachrichten, sonst neue Meldungen
func _badge_count(a: Array, snap: Dictionary) -> int:
	if a[ID] == &"deliveries":
		return snap.get("orders", []).filter(func(o: Dictionary) -> bool: return o.status == OrderBook.ANGEKOMMEN).size()
	if Game.feed == null:
		return 0
	if a[ID] == &"messages":
		return Game.feed.unread_messages()
	return Game.feed.unread(a[FEED]) if a[FEED] != &"" and a[ID] != app else 0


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
