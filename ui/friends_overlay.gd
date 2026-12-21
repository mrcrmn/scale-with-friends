class_name FriendsOverlay
extends CardOverlay
## Freunde einladen ohne Steam-Overlay (I im Spiel): Steam-Freunde mit Suche, ein Klick
## schickt die Einladung in den Steam-Chat. Das Steam-Overlay hängt sich nur ein, wenn Steam
## das Spiel startet; diese Liste geht immer. Ist das Overlay doch da, führt ein Knopf hin.
## Ohne Steam (--friends mit --no-steam) zeigt sie Beispielfreunde. I oder Esc schließt.

const REFRESH := 3.0     ## Sekunden zwischen zwei Abfragen bei Steam

var steam: SteamLobby
var _preview := false
var _search: LineEdit
var _rows: VBoxContainer
var _count: Label
var _friends: Array = []
var _invited := {}       ## Steam-ID -> true, bleibt beim Neuladen der Liste erhalten
var _shown := ""         ## Schlüssel der zuletzt gezeichneten Liste
var _refresh_in := REFRESH


func _init(who: Blob, lobby: SteamLobby) -> void:
	super(who, "Friends")
	steam = lobby
	_preview = not lobby.available


func _ready() -> void:
	var sub := tr("Preview with sample friends: Steam is not running.") if _preview \
			else tr("They get the invite in their Steam chat and join with one click.")
	_search = LineEdit.new()
	_search.placeholder_text = tr("Search friends")
	_search.clear_button_enabled = true
	_search.custom_minimum_size.y = 46
	_search.add_theme_font_override("font", UiKit.font(&"bold"))
	_search.text_changed.connect(func(_t: String) -> void: _redraw())
	_count = UiKit.caps("")
	_rows = UiKit.vbox(6)
	var list := UiKit.scroll(_rows)
	list.custom_minimum_size.y = 380
	var overlay: Button = null
	if not _preview and steam.overlay_ready():
		overlay = UiKit.button(tr("Steam overlay"), &"secondary", "users", 44, _open_overlay)
	UiKit.add_all(_build_card(Control.PRESET_CENTER, 0, 500, "invite", UiKit.MINT, tr("Invite friends"), sub), [
		_search, _count, list,
		UiKit.hbox(8, [overlay, UiKit.expand(UiKit.button(tr("Done"), &"primary", "check", 44, close))]),
		_hint(tr("I or Esc closes the list."))])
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
	_count.text = tr("%d of %d friends online") % [_friends.filter(SteamFriends.is_online).size(), _friends.size()]
	if list.is_empty():
		var l := UiKit.para(tr("No friends on Steam yet.") if _friends.is_empty()
			else tr("Nobody matches \"%s\".") % _search.text.strip_edges(), 15)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_rows.add_child(UiKit.put(UiKit.dashed(), l))
	for f: Dictionary in list:
		_rows.add_child(_row(f, app))


func _row(f: Dictionary, app: int) -> Control:
	var online := SteamFriends.is_online(f)
	var tone := SteamFriends.status_tone(f, app)
	# Rundes Kürzel statt Avatar
	var initial := UiKit.label(str(f.name).left(1).to_upper(), 18, UiKit.INK, &"bold")
	initial.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	initial.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var dot := UiKit.framed(UiKit.box(UiKit.TONES[tone][1] if tone != &"neutral" else UiKit.SAND, 999, 2, UiKit.INK, 0, 0), initial)
	dot.custom_minimum_size = Vector2(40, 40)
	dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var card := UiKit.card(UiKit.CREAM if online else UiKit.PAPER, 14, 2, 8)
	card.add_child(UiKit.hbox(10, [dot,
		UiKit.expand(UiKit.vbox(2, [UiKit.line(str(f.name), 17),
			UiKit.hbox(0, [UiKit.pill(tr(SteamFriends.status_text(f, app)), tone, "", 12)])])),
		_invite_button(f)]))
	card.modulate.a = 1.0 if online else 0.6
	return card


func _invite_button(f: Dictionary) -> Button:
	var id := int(f.id)
	var b: Button = null
	if _invited.has(id) and not f.in_lobby:
		b = UiKit.gate(UiKit.button(tr("Invited"), &"ok", "check", 36), false)
	elif SteamFriends.can_invite(f):
		b = UiKit.button(tr("Invite"), &"primary", "invite", 36)
		b.pressed.connect(_invite.bind(id, b))
	if b:
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return b


func _invite(id: int, b: Button) -> void:
	var ok := true if _preview else steam.invite_friend(id)
	if not ok:
		UiKit.deny(b)
		_toast(tr("Steam could not send the invite."))
		return
	_invited[id] = true
	_redraw()


## Zum Steam-Overlay wechseln; die Maus bleibt dabei frei.
func _open_overlay() -> void:
	steam.invite()
	_recapture = false
	close()


func open() -> void:
	_recapture = Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	super()


func _closes(event: InputEvent) -> bool:
	return super(event) or (event.is_action_pressed("invite") and not event.is_echo() and not _search.has_focus())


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
