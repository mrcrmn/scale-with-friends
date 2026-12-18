class_name WardrobeOverlay
extends CanvasLayer
## Kleiderschrank am Spiegel: Blobfarbe und Hut wählen. Die Kamera schaut dabei von vorn
## auf den eigenen Blob, jede Wahl geht sofort an den Host (Net.request_look) und ins Profil.
## Gesperrte Hüte zeigen, welcher Meilenstein sie freischaltet. Esc oder „Done“ schließt.

signal closed

const PROFILE := "user://profile.cfg"

var blob: Blob
var _color_buttons: Array[Button] = []
var _hat_buttons := {}          ## id (StringName, &"" = ohne Hut) -> Button
var _flags := {}
var _shown := ""                ## Spielerliste/Meilensteine beim letzten Zeichnen


func _init(who: Blob) -> void:
	blob = who
	layer = 6
	name = "Wardrobe"


## Farbe und Hut im Profil merken, damit sie beim nächsten Start wieder da sind.
static func save_look(color: int, hat: StringName) -> void:
	var cfg := ConfigFile.new()
	cfg.load(PROFILE)
	cfg.set_value("player", "color", color)
	cfg.set_value("player", "hat", str(hat))
	cfg.save(PROFILE)


static func saved_hat() -> String:
	var cfg := ConfigFile.new()
	if cfg.load(PROFILE) != OK:
		return ""
	return str(cfg.get_value("player", "hat", ""))


func _ready() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = UiKit.theme()
	add_child(root)
	var card := UiKit.panel(UiKit.PAPER, 26, 8, 22)
	card.custom_minimum_size.x = 488
	card.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT, Control.PRESET_MODE_MINSIZE, 44)
	card.grow_vertical = Control.GROW_DIRECTION_BOTH   # wächst von der Mitte aus nach oben und unten
	root.add_child(card)
	var v := UiKit.vbox(12)
	card.add_child(v)

	var head := UiKit.hbox(12)
	head.add_child(UiKit.icon_tile("users", UiKit.LILAC, 44))
	var hv := UiKit.vbox(2)
	hv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hv.add_child(UiKit.title(tr("Wardrobe"), 24))
	var sub := UiKit.para(tr("Everyone sees your color and hat right away."), 14)
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hv.add_child(sub)
	head.add_child(hv)
	v.add_child(head)
	v.add_child(UiKit.rule())

	v.add_child(UiKit.caps(tr("Color")))
	var colors := UiKit.hbox(8)
	for i in Palette.BLOBS.size():
		var b := Button.new()
		b.custom_minimum_size = Vector2(64, 64)
		b.focus_mode = Control.FOCUS_NONE
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var face := UiKit.BlobFace.new(Palette.BLOBS[i], 48)
		face.position = Vector2(8, 8)
		b.add_child(face)
		UiKit.juice(b, &"ui_toggle", 1.08)
		b.pressed.connect(_pick_color.bind(i))
		_color_buttons.append(b)
		colors.add_child(b)
	v.add_child(colors)

	v.add_child(UiKit.caps(tr("Hat")))
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	grid.add_child(_hat_button(&"", tr("No hat")))
	for h: HatData in Wardrobe.all():
		grid.add_child(_hat_button(h.id, tr(h.display_name)))
	v.add_child(grid)

	var done := UiKit.button(tr("Done"), &"primary", "check")
	done.pressed.connect(close)
	v.add_child(done)
	var hint := UiKit.para(tr("Esc closes the wardrobe."), 13)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(hint)

	Net.players_changed.connect(_refresh)
	_refresh()


func _hat_button(id: StringName, text: String) -> Button:
	var b := UiKit.button(text, &"secondary", "", 46)
	b.custom_minimum_size.x = 144
	b.clip_text = true
	b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	b.expand_icon = false
	b.add_theme_constant_override("icon_max_width", 18)
	b.pressed.connect(_pick_hat.bind(id))
	_hat_buttons[id] = b
	return b


## Auswahl, belegte Farben und gesperrte Hüte neu darstellen.
func _refresh() -> void:
	_flags = Game.sim.milestone_flags() if Game.sim else {}
	var me := Net.my_id()
	var mine := Net.player_color_index(me)
	var taken := []
	for id: int in Net.players:
		if id != me:
			taken.append(int(Net.players[id].color))
	for i in _color_buttons.size():
		var on := i == mine
		var b := _color_buttons[i]
		var normal := UiKit.box(UiKit.BUTTER_BG if on else Color(0, 0, 0, 0), 16, 3 if on else 2, UiKit.INK if on else Color(UiKit.INK, 0.0), 0, 0)
		var hover := UiKit.box(UiKit.BUTTER_BG if on else UiKit.CREAM, 16, 3 if on else 2, UiKit.INK if on else UiKit.SAND, 0, 0)
		for st: String in ["normal", "pressed", "disabled", "focus"]:
			b.add_theme_stylebox_override(st, normal)
		b.add_theme_stylebox_override("hover", hover)
		# Farben anderer Spieler sind belegt
		b.modulate.a = 0.3 if i in taken else 1.0
		b.tooltip_text = tr("Taken by another player") if i in taken else ""
	var hat := Net.player_hat(me)
	for id: StringName in _hat_buttons:
		var b: Button = _hat_buttons[id]
		var open := Wardrobe.unlocked(id, _flags)
		var h := Wardrobe.find(id)
		b.icon = null if open else UiKit.icon_tex("lock")
		b.modulate.a = 1.0 if open else 0.55
		b.tooltip_text = "" if open or h == null else tr(h.hint)
		var bg := UiKit.BUTTER if id == hat else UiKit.PAPER
		for st: String in ["normal", "hover", "pressed", "disabled"]:
			b.add_theme_stylebox_override(st, UiKit.button_box(st, bg))


func _pick_color(i: int) -> void:
	var me := Net.my_id()
	for id: int in Net.players:
		if id != me and int(Net.players[id].color) == i:
			UiKit.deny(_color_buttons[i])
			return
	Net.request_look(i, Net.player_hat(me))
	WardrobeOverlay.save_look(i, Net.player_hat(me))


func _pick_hat(id: StringName) -> void:
	if not Wardrobe.unlocked(id, _flags):
		UiKit.deny(_hat_buttons[id])
		var h := Wardrobe.find(id)
		var w := blob.get_tree().get_first_node_in_group("world") if blob else null
		if h and w and w.get("hud"):
			w.hud.toast(tr("Locked: %s") % tr(h.hint), Palette.WHITE)
		return
	var me := Net.my_id()
	Net.request_look(Net.player_color_index(me), id)
	WardrobeOverlay.save_look(Net.player_color_index(me), id)


func open() -> void:
	blob.input_enabled = false
	blob.capture_mouse(false)
	blob.mirror_view = true
	Sfx.play("ui_open", null, -6.0)


func close() -> void:
	if is_queued_for_deletion():
		return
	Sfx.play("ui_close", null, -6.0)
	if is_instance_valid(blob):
		blob.mirror_view = false
		blob.input_enabled = true
		blob.capture_mouse(true)
	closed.emit()
	queue_free()


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("pause") or (event.is_action_pressed("interact") and not event.is_echo()):
		close()
		get_viewport().set_input_as_handled()


func _process(_delta: float) -> void:
	# Meilensteine können sich während des Umziehens ändern (z. B. erstes Modell erschienen)
	var key := str(Net.players) + str(Game.sim.milestone_flags() if Game.sim else {})
	if key != _shown:
		_shown = key
		_refresh()
	if not is_instance_valid(blob) or blob.is_ragdoll() or blob.carried or blob.vehicle:
		close()
