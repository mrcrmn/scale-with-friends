class_name PauseMenu
extends CardOverlay
## Pausenmenü (Esc im Spiel). Allein hält es die Zeit an; sind Mitspieler da, läuft das Spiel weiter.
## Knöpfe: weiter, Freunde einladen, Van zurück auf die Straße bzw. herholen, Tasten, Einstellungen, verlassen.

const WIDTH := 440

var world: Node
var _buttons: VBoxContainer
var _keys: VBoxContainer
var _columns: HBoxContainer
var _sub: Label
var _card: Control              ## alles außer der Abdunklung; weicht den Einstellungen


func _init(who: Blob, in_world: Node) -> void:
	super(who, "PauseMenu")
	world = in_world
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	var dim := ColorRect.new()
	dim.color = Color(UiKit.NIGHT, 0.4)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var v := _build_card(Control.PRESET_CENTER, 0, WIDTH, "app-status", UiKit.BUTTER, tr("Paused"), " ")
	_sub = v.get_child(0).find_children("*", "Label", true, false).back()
	_buttons = UiKit.vbox(10, _menu())
	_columns = UiKit.hbox(28)
	_keys = UiKit.vbox(16, [_columns, UiKit.hbox(10, [
		UiKit.expand(UiKit.button(tr("Back"), &"secondary", "continue", 46, _show_keys.bind(false))),
		UiKit.expand(UiKit.button(tr("Change keys"), &"secondary", "controls", 46, _settings.bind(SettingsPanel.Tab.CONTROLS)))])])
	refresh_keys()
	add_to_group(KeyText.GROUP)
	_card = v
	while _card.get_parent() != self:
		_card = _card.get_parent()
	UiKit.add_all(v, [_buttons, _keys, _hint(tr("Esc: Back to the game · Leaving saves your progress") if Net.is_host() else tr("Esc: Back to the game"))])
	_show_keys(false)
	multiplayer.peer_connected.connect(_company)
	multiplayer.peer_disconnected.connect(_company)
	_company()


func _exit_tree() -> void:
	get_tree().paused = false


func _menu() -> Array:
	var list: Array = [UiKit.button(tr("Resume"), &"primary", "continue", 54, close)]
	if Net.via_steam:
		list.append(UiKit.button(tr("Invite friends"), &"secondary", "invite", 48, _then(func() -> void: world.open_friends())))
	if can_rescue():
		var inside := in_van()
		list.append(UiKit.button(tr("Put the van back on the road") if inside else tr("Bring the van to me"), &"secondary", "car", 48,
			_then(func() -> void: world.sync.request_van_rescue(not inside))))
	list.append(UiKit.hbox(10, [
		UiKit.expand(UiKit.button(tr("Controls"), &"secondary", "controls", 48, _show_keys.bind(true))),
		UiKit.expand(UiKit.button(tr("Settings"), &"secondary", "settings", 48, _settings))]))
	list.append(UiKit.hbox(10, [
		UiKit.expand(UiKit.button(tr("Main menu"), &"secondary", "host", 48,
			_leave.bind(false))),
		UiKit.expand(UiKit.button(tr("Quit game"), &"secondary", "quit", 48, _leave.bind(true)))]))
	for b: Node in list:
		for c: Button in [b] if b is Button else b.find_children("*", "Button", true, false):
			c.alignment = HORIZONTAL_ALIGNMENT_LEFT
	return list


## Zurück auf die Straße darf, wer im Van sitzt, sonst holt ihn jeder her, solange niemand fährt.
func can_rescue() -> bool:
	var k: Van = world.get("van")
	return k != null and not k.scripted and (k.seats.driver() == 0 or in_van())


func in_van() -> bool:
	var k: Van = world.get("van")
	return k != null and is_instance_valid(blob) and blob.vehicle == k


## Schließen und danach etwas tun (das Menü hält sonst Zeit und Eingabe an).
func _then(action: Callable) -> Callable:
	return func() -> void:
		close()
		action.call()


## Zeit nur anhalten, wenn niemand sonst mitspielt; stößt jemand dazu, geht es weiter.
func _company(_id := 0) -> void:
	var alone := multiplayer.get_peers().is_empty()
	get_tree().paused = alone and Args.screenshot_path == ""
	_sub.text = tr("Everything waits for you.") if alone else tr("Your friends keep playing, the game goes on.")


func _show_keys(on: bool) -> void:
	_keys.visible = on
	_buttons.visible = not on


## Spalten der Tastenliste für das Gerät in der Hand, auch nach einem Wechsel (KeyText.refresh)
func refresh_keys() -> void:
	for c in _columns.get_children():
		_columns.remove_child(c)
		c.queue_free()
	for col: Array in KeyHelp.columns():
		_columns.add_child(_section(tr(col[0]), col[1]))


func _section(title: String, rows: Array) -> Control:
	var grid := UiKit.vbox(5, [UiKit.caps(title)])
	for r: Array in rows:
		var caps := UiKit.hbox(4)
		caps.custom_minimum_size.x = 128
		for k: String in r[0]:
			caps.add_child(KeyCap.new(k, 13, false))
		var what := UiKit.label(tr(r[1]), 15)
		what.custom_minimum_size.x = 236
		grid.add_child(UiKit.hbox(8, [caps, what]))
	return grid


func _panel() -> SettingsPanel:
	return world.get_node_or_null("SettingsPanel") as SettingsPanel


## Solange die Einstellungen offen sind, liegt die Karte nicht dahinter.
func _process(_delta: float) -> void:
	var p := _panel()
	_card.visible = p == null or not p.is_open()


## tab: Reiter, -1 = der zuletzt offene
func _settings(tab := -1) -> void:
	var p := _panel()
	if p:
		p.open(tab)


func _leave(quit: bool) -> void:
	close()
	world.leave_requested.emit(quit)


## Esc geht einen Schritt zurück: Einstellungen (schließen sich selbst), Tasten, dann das Menü.
func _input(event: InputEvent) -> void:
	var p := _panel()
	if p and p.is_open() or not _closes(event):
		return
	if _keys.visible:
		_show_keys(false)
	else:
		close()
	get_viewport().set_input_as_handled()
