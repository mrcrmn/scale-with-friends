class_name FriendsOverlay
extends CanvasLayer
## Freunde einladen ohne Steam-Overlay (I im Spiel): Steam-Freunde mit Suche, ein Klick
## schickt die Einladung in den Steam-Chat. Das Steam-Overlay hängt sich nur ein, wenn Steam
## das Spiel startet; diese Liste geht immer. Ist das Overlay doch da, führt ein Knopf hin.
## Ohne Steam (--friends mit --no-steam) zeigt sie Beispielfreunde. I oder Esc schließt.

signal closed

const REFRESH := 3.0     ## Sekunden zwischen zwei Abfragen bei Steam

var blob: Blob
var steam: SteamLobby
var _preview := false
var _search: LineEdit
var _rows: VBoxContainer
var _count: Label
var _friends: Array = []
var _invited := {}       ## Steam-ID -> true, bleibt beim Neuladen der Liste erhalten
var _shown := ""         ## Schlüssel der zuletzt gezeichneten Liste
var _refresh_in := REFRESH
var _had_mouse := false


func _init(who: Blob, lobby: SteamLobby) -> void:
	blob = who
	steam = lobby
	_preview = not lobby.available
	layer = 6
	name = "Friends"


func _ready() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = UiKit.theme()
	add_child(root)
	var card := UiKit.panel(UiKit.PAPER, 26, 8, 22)
	card.custom_minimum_size.x = 500
	card.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_MINSIZE)
	card.grow_horizontal = Control.GROW_DIRECTION_BOTH
	card.grow_vertical = Control.GROW_DIRECTION_BOTH
	root.add_child(card)
	var v := UiKit.vbox(12)
	card.add_child(v)

	var head := UiKit.hbox(12)
	head.add_child(UiKit.icon_tile("invite", UiKit.MINT, 44))
	var hv := UiKit.vbox(2)
	hv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hv.add_child(UiKit.title(tr("Invite friends"), 24))
	var sub_text := tr("Preview with sample friends: Steam is not running.") if _preview \
			else tr("They get the invite in their Steam chat and join with one click.")
	var sub := UiKit.para(sub_text, 14)
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hv.add_child(sub)
	head.add_child(hv)
	v.add_child(head)
	v.add_child(UiKit.rule())

	_search = LineEdit.new()
	_search.placeholder_text = tr("Search friends")
	_search.clear_button_enabled = true
	_search.custom_minimum_size.y = 46
	_search.add_theme_font_override("font", UiKit.font(&"bold"))
	_search.text_changed.connect(func(_t: String) -> void: _redraw())
	v.add_child(_search)
	_count = UiKit.caps("")
	v.add_child(_count)

	_rows = UiKit.vbox(6)
	var sc := UiKit.scroll(_rows)
	sc.custom_minimum_size.y = 380
	v.add_child(sc)

	var foot := UiKit.hbox(8)
	if not _preview and steam.overlay_ready():
		var ov := UiKit.button(tr("Steam overlay"), &"secondary", "users")
		ov.pressed.connect(_open_overlay)
		foot.add_child(ov)
	var done := UiKit.button(tr("Done"), &"primary", "check")
	done.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	done.pressed.connect(close)
	foot.add_child(done)
	v.add_child(foot)
	var hint := UiKit.para(tr("I or Esc closes the list."), 13)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(hint)

	_load()


func _load() -> void:
	_friends = SteamFriends.sample(SteamConnect.APP_ID) if _preview else steam.friends()
	_redraw()


## Liste neu zeichnen, wenn sich Freunde, Suche oder Einladungen geändert haben.
func _redraw() -> void:
	var app := SteamConnect.APP_ID
	var list := SteamFriends.filtered(SteamFriends.sorted(_friends, app), _search.text)
	var key := str(list) + str(_invited)
	if key == _shown:
		return
	_shown = key
	for c in _rows.get_children():
		c.queue_free()
	var online := _friends.filter(func(f: Dictionary) -> bool: return SteamFriends.is_online(f)).size()
	_count.text = tr("%d of %d friends online") % [online, _friends.size()]
	if list.is_empty():
		var empty := tr("No friends on Steam yet.") if _friends.is_empty() \
				else tr("Nobody matches \"%s\".") % _search.text.strip_edges()
		var box := UiKit.dashed()
		var l := UiKit.para(empty, 15)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(l)
		_rows.add_child(box)
		return
	for f: Dictionary in list:
		_rows.add_child(_row(f, app))


func _row(f: Dictionary, app: int) -> Control:
	var online := SteamFriends.is_online(f)
	var tone := SteamFriends.status_tone(f, app)
	var card := UiKit.card(UiKit.CREAM if online else UiKit.PAPER, 14, 2, 8)
	var h := UiKit.hbox(10)
	card.add_child(h)

	# Rundes Kürzel statt Avatar
	var dot := PanelContainer.new()
	dot.custom_minimum_size = Vector2(40, 40)
	dot.add_theme_stylebox_override("panel", UiKit.box(UiKit.TONES[tone][1] if tone != &"neutral" else UiKit.SAND, 999, 2, UiKit.INK, 0, 0))
	var initial := UiKit.label(str(f.name).left(1).to_upper(), 18, UiKit.INK, &"bold")
	initial.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	initial.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	dot.add_child(initial)
	dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(dot)

	var nv := UiKit.vbox(2)
	nv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var name_label := UiKit.label(str(f.name), 17, UiKit.INK, &"bold")
	name_label.clip_text = true
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	nv.add_child(name_label)
	var pill_row := UiKit.hbox(0)
	pill_row.add_child(UiKit.pill(tr(SteamFriends.status_text(f, app)), tone, "", 12))
	nv.add_child(pill_row)
	h.add_child(nv)

	var id := int(f.id)
	if _invited.has(id) and not f.in_lobby:
		var sent := UiKit.button(tr("Invited"), &"ok", "check", 36)
		sent.disabled = true
		sent.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(sent)
	elif SteamFriends.can_invite(f):
		var b := UiKit.button(tr("Invite"), &"primary", "invite", 36)
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		b.pressed.connect(_invite.bind(id, b))
		h.add_child(b)
	if not online:
		card.modulate.a = 0.6
	return card


func _invite(id: int, b: Button) -> void:
	var ok := true if _preview else steam.invite_friend(id)
	if not ok:
		UiKit.deny(b)
		_toast(tr("Steam could not send the invite."))
		return
	_invited[id] = true
	_redraw()


func _toast(text: String) -> void:
	var w := blob.get_tree().get_first_node_in_group("world") if is_instance_valid(blob) else null
	if w and w.get("hud"):
		w.hud.toast(text, Palette.WHITE)


## Zum Steam-Overlay wechseln; die Maus bleibt dabei frei.
func _open_overlay() -> void:
	steam.invite()
	close(false)


func open() -> void:
	_had_mouse = Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	if is_instance_valid(blob):
		blob.input_enabled = false
		blob.capture_mouse(false)
	Sfx.play("ui_open", null, -6.0)


func close(recapture := true) -> void:
	if is_queued_for_deletion():
		return
	Sfx.play("ui_close", null, -6.0)
	if is_instance_valid(blob):
		blob.input_enabled = true
		if recapture and _had_mouse:
			blob.capture_mouse(true)
	closed.emit()
	queue_free()


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		close()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("invite") and not event.is_echo() and not _search.has_focus():
		close()
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if not is_instance_valid(blob) or (not _preview and steam.lobby_id == 0):
		close()
		return
	_refresh_in -= delta
	if _refresh_in <= 0.0:
		_refresh_in = REFRESH
		if not _preview:
			_friends = steam.friends()
		_redraw()
