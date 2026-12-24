extends Control
## Hauptmenü im Stil „Soft Toy Tech“: Hinter der Navigation links steht die Garage in 3D (MenuStage), wo der
## Paketbote gerade liefert; bis sie aufgebaut ist, und headless immer, das gezeichnete Nachtbild. Rechts unten
## die Blob-Karte (Name und Farbe). Vor dem Start erscheint der Ladebildschirm.
## Signale und set_status() bleiben wie gehabt, core/main.gd verdrahtet sie mit Net.

signal host_pressed(player_name: String, port: int)
signal join_pressed(player_name: String, ip: String, port: int)
signal offline_pressed(player_name: String)
signal host_steam_pressed(player_name: String)
signal join_steam_pressed(player_name: String, lobby_id: int)

const MenuBackdrop := preload("res://ui/menu_backdrop.gd")
const VERSION := "v0.2 · M2 prototype"
## Wie lange der Ladebildschirm mindestens zu sehen ist, bevor die Sitzung startet
const LOAD_DELAY := 0.9
const FADE_S := 0.9             ## so weich löst die 3D-Bühne das gezeichnete Bild ab
const LEFT := 72.0              ## Rand und Breite der Navigation
const NAV_W := 460.0

var _name_edit: LineEdit
var _ip_edit: LineEdit
var _port_edit: LineEdit
var _join_panel: Control
var _continue_panel: Control
var _save := ""                 ## neuester Spielstand (leer: keiner da)
var _status_box: Control
var _color_buttons: Array[UiKit.BlobButton] = []
var _color := 0
var _saved_name := ""
var _nav: VBoxContainer
var _loading: LoadingScreen
var _bg: MenuBackdrop
var _stage: MenuStage
var _drawers: Array[Control] = []


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UiKit.theme()
	_load_profile()
	_bg = MenuBackdrop.new()
	add_child(_bg)
	add_child(_shade())
	_raise_stage()
	_build_left()
	_build_card()
	var ver_text := VERSION
	if Net.steam_ready():
		ver_text += " · " + tr("Steam: %s") % Net.steam.persona
	var ver := UiKit.mono(ver_text, 12, UiKit.MUTE)
	ver.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT, Control.PRESET_MODE_MINSIZE, 24)
	ver.grow_vertical = Control.GROW_DIRECTION_BEGIN
	ver.offset_left = LEFT
	add_child(ver)
	_select_color(_color, false)
	_intro()


# --- Hintergrund --------------------------------------------------------------------

## Dunkler Verlauf hinter der Navigation, damit die Schrift auf Himmel und Hauswand lesbar bleibt.
static func _shade() -> TextureRect:
	var g := Gradient.new()
	g.offsets = [0.0, 0.25, 0.42, 0.58]
	g.colors = [Color(UiKit.NIGHT, 0.94), Color(UiKit.NIGHT, 0.86), Color(UiKit.NIGHT, 0.45), Color(UiKit.NIGHT, 0.0)]
	g.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CUBIC
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.height = 1
	var r := TextureRect.new()
	r.texture = tex
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


## Stellt die 3D-Bühne auf, falls sie fehlt: beim ersten Mal und nach einer Welt, die wieder weg ist.
func _raise_stage() -> void:
	if Args.is_headless() or _stage:
		return
	_bg.visible = true
	_bg.modulate.a = 1.0
	_stage = MenuStage.new()
	_stage.dress(UiKit.BLOBS[_color], StringName(Net.preferred_hat))
	_stage.built.connect(_reveal, CONNECT_ONE_SHOT)
	add_child(_stage)


## Erst einige Bilder verdeckt zeichnen: Die ersten übersetzen noch Shader und ruckeln.
func _reveal() -> void:
	for i in 6:
		await get_tree().process_frame
	var tw := create_tween()
	tw.tween_property(_bg, "modulate:a", 0.0, FADE_S)
	tw.tween_callback(_bg.hide)


# --- Aufbau -------------------------------------------------------------------------

func _build_left() -> void:
	# Gibt es einen Spielstand, steht „Weiterspielen“ ganz oben, neue Spiele rücken nach unten
	var saves := SaveGame.list()
	var info := SaveGame.summary(saves[0]) if not saves.is_empty() else {}
	_save = saves[0] if not info.is_empty() else ""
	var fresh := _save != ""
	var cont: Button = null
	if fresh:
		_continue_panel = _build_continue_panel()
		cont = _big(UiKit.button(tr("Continue · Day %d · %s") % [info.day, Fmt.money(info.cash)], &"primary", "continue", 62,
			_toggle.bind(_continue_panel)))
	var solo := UiKit.button(tr("New solo game"), &"secondary", "laptop", 54, _on_solo) if fresh \
		else _big(UiKit.button(tr("Play solo"), &"primary", "continue", 62, _on_solo))
	var host_text := tr("Host new game") if fresh else tr("Host game")
	if Net.steam_ready():
		host_text = tr("Host new game on Steam") if fresh else tr("Host on Steam")
	var host := UiKit.button(host_text, &"secondary", "host", 54, _on_host)
	var join := UiKit.button(tr("Join game"), &"secondary", "join", 54, _toggle_join)
	_join_panel = _build_join_panel()
	var settings := UiKit.button(tr("Settings"), &"night", "settings", 48, func() -> void: add_child(SettingsPanel.new()))
	var quit := UiKit.button(tr("Quit"), &"night", "quit", 48, func() -> void: get_tree().quit())
	var triggers: Button = null
	if TriggerFeel.offered():
		triggers = UiKit.button(tr("Trigger lab"), &"night", "controls", 48, _open_triggers)
	for b: Button in [cont, solo, host, join, triggers, settings, quit]:
		if b:
			b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_status_box = UiKit.vbox(0)
	_nav = UiKit.vbox(12, [cont, _continue_panel, solo, host, join, _join_panel, UiKit.vspace(4),
		UiKit.hbox(12, [UiKit.expand(settings), UiKit.expand(triggers) if triggers else null, UiKit.expand(quit)]), _status_box])

	var head := UiKit.logo_head(92, 64, -16, 20)
	var tagline := UiKit.para(tr("Build an AI start-up in your garage. Together. Badly."), 18, UiKit.MUTE)
	tagline.custom_minimum_size.x = NAV_W
	var col := UiKit.vbox(0, [head, UiKit.vspace(12), tagline, UiKit.vspace(44), _nav])
	col.position = Vector2(LEFT, 64)
	col.custom_minimum_size.x = NAV_W
	add_child(col)


## Der wichtigste Knopf im Menü: größere Schrift
static func _big(b: Button) -> Button:
	b.add_theme_font_size_override("font_size", 22)
	b.add_theme_font_override("font", UiKit.font(&"title"))
	return b


## Dunkler Kasten unter einem Menüknopf, anfangs zugeklappt
func _drawer(content: Control) -> PanelContainer:
	var p := UiKit.framed(UiKit.box(UiKit.NIGHT2, 16, 2, UiKit.NIGHT3, 0, 14), content)
	p.visible = false
	_drawers.append(p)
	return p


## Klappt einen Kasten auf oder zu; offen ist immer höchstens einer.
func _toggle(p: Control) -> void:
	for other in _drawers:
		other.visible = other == p and not p.visible
	if p.visible:
		p.modulate.a = 0.0
		create_tween().tween_property(p, "modulate:a", 1.0, 0.18)


## Demo der adaptiven Trigger über dem Menü. Sie schließt sich selbst, danach steht die Auswahl wieder hier.
func _open_triggers() -> void:
	var lab := TriggerLab.new()
	lab.from_menu = true
	lab.closed.connect(lab.queue_free)
	add_child(lab)


func _toggle_join() -> void:
	_toggle(_join_panel)
	if _join_panel.visible:
		_ip_edit.grab_focus()
		_ip_edit.select_all()


func _build_join_panel() -> Control:
	_ip_edit = _field("127.0.0.1")
	_ip_edit.text_submitted.connect(func(_t: String) -> void: _on_join())
	_port_edit = _field(str(Args.port))
	_port_edit.custom_minimum_size.x = 110
	var hint: Label = null
	if Net.steam_ready():
		hint = UiKit.para(tr("Steam friends: accept their invite, or pick Join Game in your friends list."), 14, UiKit.MUTE)
		hint.custom_minimum_size.x = 380
	return _drawer(UiKit.vbox(10, [
		UiKit.hbox(10, [
			UiKit.expand(UiKit.vbox(4, [UiKit.caps(tr("Host address"), UiKit.MUTE), _ip_edit])),
			UiKit.vbox(4, [UiKit.caps(tr("Port"), UiKit.MUTE), _port_edit])]),
		UiKit.button(tr("Connect"), &"ok", "join", 48, _on_join),
		hint]))


## Weiterspielen allein oder als Host (Gäste treten dem gespeicherten Spiel bei).
func _build_continue_panel() -> Control:
	return _drawer(UiKit.hbox(10, [
		UiKit.expand(UiKit.button(tr("Solo"), &"ok", "continue", 48, _on_continue.bind(false))),
		UiKit.expand(UiKit.button(tr("Host"), &"secondary", "host", 48, _on_continue.bind(true)))]))


func _build_card() -> void:
	_name_edit = _field(_saved_name, true)
	_name_edit.max_length = 16
	_name_edit.text_submitted.connect(func(_t: String) -> void: _on_solo())
	for i in UiKit.BLOBS.size():
		_color_buttons.append(UiKit.BlobButton.new(UiKit.BLOBS[i], 64, 48, _select_color.bind(i)))
	var card := UiKit.panel(UiKit.PAPER, 24, 8, 20)
	card.custom_minimum_size.x = 336
	card.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, 40)
	card.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	card.grow_vertical = Control.GROW_DIRECTION_BEGIN
	add_child(card)
	card.add_child(UiKit.vbox(12, [
		UiKit.vbox(2, [UiKit.title(tr("Your blob"), 22), UiKit.para(tr("Others see this name and color."), 14)]),
		_name_edit, UiKit.hbox(8, _color_buttons)]))


## Eingabefeld im Kit-Stil: Papier, Tintenrand, beim Fokus Korallenrand.
func _field(text: String, big := false) -> LineEdit:
	var e := LineEdit.new()
	e.text = text
	e.custom_minimum_size.y = 52 if big else 46
	e.add_theme_font_override("font", UiKit.font(&"bold"))
	e.add_theme_font_size_override("font_size", 19 if big else 17)
	e.add_theme_color_override("font_color", UiKit.INK)
	e.add_theme_color_override("caret_color", UiKit.CORAL)
	e.add_theme_color_override("selection_color", Color(UiKit.BUTTER, 0.7))
	var bg := UiKit.PAPER if big else UiKit.CREAM
	e.add_theme_stylebox_override("normal", UiKit.box(bg, 12, 2, UiKit.INK, 0, 12))
	e.add_theme_stylebox_override("focus", UiKit.box(Color(0, 0, 0, 0), 12, 3, UiKit.CORAL, 0, 12))
	e.focus_entered.connect(func() -> void: Sfx.play("ui_tab", null, -18.0))
	return e


# --- Verhalten ----------------------------------------------------------------------

func set_status(text: String) -> void:
	modulate.a = 1.0
	if _loading:
		_loading.queue_free()
		_loading = null
	_raise_stage()
	if text == "":
		_clear_status()
	else:
		_show_status(text, &"alarm")


## Bühne abbauen, sobald der Ladebildschirm sie verdeckt. Klappt der Start nicht, stellt set_status() eine
## neue auf.
func _drop_stage() -> void:
	if _stage:
		_stage.free()
		_stage = null


## Gleich entsteht die Welt: Der Ladebildschirm läuft dabei weiter.
func world_building() -> void:
	_drop_stage()          # sofort: Die Welt braucht dieselben Plätze und den Himmel für sich
	if _loading:
		_loading.begin_build()
		BuildPulse.start(get_tree(), _loading.paint_now)


## Sitzung läuft und die Welt steht: Ladebalken füllen, dann das Menü ausblenden.
func session_ready() -> void:
	BuildPulse.stop()
	if _loading == null:
		visible = false
		return
	_loading.set_target(1.0, tr("Ready · say hi to your friends"))
	_loading.finish()
	await _loading.finished
	RoomLight.refresh(get_tree())      # noch hinter dem Ladebildschirm
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 0.0, 0.35)
	await tw.finished
	visible = false
	if _loading:
		_loading.queue_free()
		_loading = null
	modulate.a = 1.0


func _player_name() -> String:
	var n := _name_edit.text.strip_edges()
	if n == "":
		n = "Blob %d" % (randi() % 90 + 10)
		_name_edit.text = n
	return n


func _on_continue(as_host: bool) -> void:
	Game.load_name = _save
	Game.save_name = _save
	if as_host:
		_begin_host(KeyText.on_dark(KeyText.show(tr("Opening your garage on Steam · press I to invite"))), tr("Opening your garage on port %d"))
	else:
		_begin(tr("Opening your garage · offline"), func(n: String) -> void: offline_pressed.emit(n))


## Als Host starten: über Steam, wenn es läuft, sonst auf dem eingestellten Port.
func _begin_host(steam_text: String, port_text: String) -> void:
	if Net.steam_ready():
		_begin(steam_text, func(n: String) -> void: host_steam_pressed.emit(n))
		return
	var port := _port()
	_begin(port_text % port, func(n: String) -> void: host_pressed.emit(n, port))


## Neues Spiel: nichts laden, beim ersten Speichern einen neuen Namen vergeben.
func _new_game() -> void:
	Game.load_name = ""
	Game.save_name = Args.save_name


func _on_solo() -> void:
	_new_game()
	_begin(tr("Starting your garage · offline"), func(n: String) -> void: offline_pressed.emit(n))


func _on_host() -> void:
	_new_game()
	_begin_host(KeyText.on_dark(KeyText.show(tr("Opening a Steam lobby · press I to invite"))), tr("Hosting on port %d · waiting for friends"))


func _on_join() -> void:
	var ip := _ip_edit.text.strip_edges()
	if ip == "":
		UiKit.deny(_ip_edit)
		return
	var port := _port()
	_begin(tr("Joining %s · syncing world") % ip, func(n: String) -> void: join_pressed.emit(n, ip, port), 0.55)


## Einer Steam-Lobby beitreten (Einladung angenommen, Freundesliste, --lobby).
func join_lobby(lobby_id: int) -> void:
	_begin(tr("Joining your friend via Steam · syncing world"), func(n: String) -> void: join_steam_pressed.emit(n, lobby_id), 0.55)


func _port() -> int:
	var p := _port_edit.text.strip_edges()
	return int(p) if p.is_valid_int() else Args.port


## Speichert das Profil, zeigt den Ladebildschirm und startet nach kurzer Zeit die Sitzung.
func _begin(detail: String, start: Callable, target := 0.85) -> void:
	if _loading:
		return
	var n := _player_name()
	Net.preferred_color = _color
	PlayerProfile.save({"name": n, "color": _color})
	_clear_status()
	Sfx.play("ui_open", null, -8.0)
	_loading = LoadingScreen.new(UiKit.BLOBS[_color])
	_loading.set_target(target, detail)
	_loading.modulate.a = 0.0
	add_child(_loading)
	var fade := create_tween()
	fade.tween_property(_loading, "modulate:a", 1.0, 0.25)
	fade.tween_callback(_drop_stage)
	var ls := _loading
	get_tree().create_timer(LOAD_DELAY).timeout.connect(func() -> void:
		if _loading == ls:
			start.call(n))


func _select_color(i: int, sound := true) -> void:
	_color = i
	for k in _color_buttons.size():
		_color_buttons[k].mark(k == i)
	_bg.player_color = UiKit.BLOBS[i]
	if _stage:
		_stage.dress(UiKit.BLOBS[i], StringName(Net.preferred_hat))


func _show_status(text: String, tone: StringName) -> void:
	_clear_status()
	var alarm := tone == &"alarm"
	_status_box.add_child(UiKit.vspace(6))
	_status_box.add_child(UiKit.callout("status-alarm" if alarm else "status-info", "", text, tone))
	Sfx.play("ui_deny" if alarm else "ui_notify", null, -10.0 if alarm else -12.0)


func _clear_status() -> void:
	for c in _status_box.get_children():
		c.queue_free()


## Kleiner Auftritt: die Buttons blenden nacheinander ein.
func _intro() -> void:
	var i := 0
	for c in _nav.get_children():
		if c is Control and (c as Control).visible:
			var cc := c as Control
			cc.modulate.a = 0.0
			var tw := create_tween()
			tw.tween_interval(0.08 * i + 0.1)
			tw.tween_property(cc, "modulate:a", 1.0, 0.25)
			i += 1


# --- Profil -------------------------------------------------------------------------

func _load_profile() -> void:
	var cfg := PlayerProfile.open()
	if cfg:
		_saved_name = str(PlayerProfile.value(cfg, "name", ""))
		_color = clampi(int(PlayerProfile.value(cfg, "color", 0)), 0, UiKit.BLOBS.size() - 1)
		if Args.hat == "":
			Net.preferred_hat = str(PlayerProfile.value(cfg, "hat", ""))
	else:
		_color = randi() % UiKit.BLOBS.size()
	if _saved_name == "" and Args.player_name != "":
		_saved_name = Args.player_name
	if _saved_name == "" and Net.steam_ready():
		_saved_name = Net.steam.persona.substr(0, 16)
	if _saved_name == "":
		_saved_name = "Blob %d" % (randi() % 90 + 10)
