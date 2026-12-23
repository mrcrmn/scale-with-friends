class_name WardrobeOverlay
extends CardOverlay
## Kleiderschrank am Spiegel: Blobfarbe und Hut wählen. Die Kamera schaut dabei von vorn
## auf den eigenen Blob, jede Wahl geht sofort an den Host (Net.request_look) und ins Profil.
## Gesperrte Hüte zeigen, welcher Meilenstein sie freischaltet. Esc oder „Done“ schließt.

var _color_buttons: Array[UiKit.BlobButton] = []
var _hat_buttons := {}          ## id (StringName, &"" = ohne Hut) -> Button
var _flags := {}
var _shown := ""                ## Spielerliste/Meilensteine beim letzten Zeichnen


func _init(who: Blob) -> void:
	super(who, "Wardrobe")


func _ready() -> void:
	for i in Palette.BLOBS.size():
		_color_buttons.append(UiKit.BlobButton.new(Palette.BLOBS[i], 64, 48, _pick_color.bind(i)))
	var hats := OsUi.grid(3, 8, [_hat_button(&"", tr("No hat"))])
	for h: HatData in Wardrobe.all():
		hats.add_child(_hat_button(h.id, tr(h.display_name)))
	UiKit.add_all(_build_card(Control.PRESET_CENTER_LEFT, 44, 488, "users", UiKit.LILAC, tr("Wardrobe"),
			tr("Everyone sees your color and hat right away.")), [
		UiKit.caps(tr("Color")), UiKit.hbox(8, _color_buttons),
		UiKit.caps(tr("Hat")), hats,
		_intern_note(),
		UiKit.button(tr("Done"), &"primary", "check", 44, close),
		_hint(tr("Esc closes the wardrobe."))])
	Net.players_changed.connect(_refresh)
	_refresh()


## Wer gerade Praktikant ist, sieht seine Wahl erst danach.
func _intern_note() -> Label:
	var l := UiKit.para(tr("Your pick goes on once your internship is over."), 14)
	l.visible = is_instance_valid(blob) and blob.hat == InternSync.HAT
	return l


func _hat_button(id: StringName, text: String) -> Button:
	var b := UiKit.button(text, &"secondary", "", 46, _pick_hat.bind(id))
	b.custom_minimum_size.x = 144
	b.clip_text = true
	b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	b.expand_icon = false
	b.add_theme_constant_override("icon_max_width", 18)
	_hat_buttons[id] = b
	return b


## Trägt ein anderer Spieler diese Farbe?
func _is_taken(color: int) -> bool:
	return Net.players.keys().any(func(id: int) -> bool: return id != Net.my_id() and int(Net.players[id].color) == color)


## Auswahl, belegte Farben und gesperrte Hüte neu darstellen.
func _refresh() -> void:
	_flags = _milestones()
	var me := Net.my_id()
	for i in _color_buttons.size():
		var b := _color_buttons[i]
		var taken := _is_taken(i)
		b.mark(i == Net.player_color_index(me))
		b.modulate.a = 0.3 if taken else 1.0
		b.tooltip_text = tr("Taken by another player") if taken else ""
	for id: StringName in _hat_buttons:
		var b: Button = _hat_buttons[id]
		var open_hat := Wardrobe.unlocked(id, _flags)
		var h := Wardrobe.find(id)
		b.icon = null if open_hat else UiKit.icon_tex("lock", 18)
		b.modulate.a = 1.0 if open_hat else 0.55
		b.tooltip_text = "" if open_hat or h == null else tr(h.hint)
		for st: String in UiKit.BUTTON_STATES:
			b.add_theme_stylebox_override(st, UiKit.button_box(st, UiKit.BUTTER if id == Net.player_hat(me) else UiKit.PAPER))


static func _milestones() -> Dictionary:
	return Game.sim.milestone_flags() if Game.sim else {}


func _pick_color(i: int) -> void:
	if _is_taken(i):
		UiKit.deny(_color_buttons[i])
		return
	_wear(i, Net.player_hat(Net.my_id()))


func _pick_hat(id: StringName) -> void:
	if not Wardrobe.unlocked(id, _flags):
		UiKit.deny(_hat_buttons[id])
		var h := Wardrobe.find(id)
		if h:
			_toast(tr("Locked: %s") % tr(h.hint))
		return
	_wear(Net.player_color_index(Net.my_id()), id)


## Anziehen und im Profil merken, damit es beim nächsten Start wieder da ist.
func _wear(color: int, hat: StringName) -> void:
	Net.request_look(color, hat)
	PlayerProfile.save({"color": color, "hat": str(hat)})


func open() -> void:
	blob.mirror_view = true
	super()


func close() -> void:
	if is_instance_valid(blob):
		blob.mirror_view = false
	super()


func _closes(event: InputEvent) -> bool:
	return super(event) or (event.is_action_pressed("interact") and not event.is_echo())


func _process(_delta: float) -> void:
	# Meilensteine können sich während des Umziehens ändern (z. B. erstes Modell erschienen)
	var key := str(Net.players) + str(_milestones())
	if key != _shown:
		_shown = key
		_refresh()
	if not is_instance_valid(blob) or blob.is_ragdoll() or blob.carried or blob.vehicle:
		close()
