class_name PhoneOverlay
extends CanvasLayer
## Telefon in der Hand: Tab holt es von unten rechts ins Bild, Tab oder Esc steckt es weg.
## Solange es offen ist, geht der Blob langsam und die Maus bedient den Bildschirm.
## Ist es weggesteckt, erscheinen neue Meldungen als kleine Push-Karten (mit Vibration).

const MARGIN := 28.0
const SCALE := 0.86
const PEEK_S := 4.0
const MAX_PEEKS := 3

var blob: Blob
var world: Node
var phone: Phone
var is_open := false

var _holder: Control
var _peeks: VBoxContainer
var _tween: Tween


func _init(owner_blob: Blob, game_world: Node) -> void:
	blob = owner_blob
	world = game_world
	layer = 15
	name = "PhoneOverlay"


func _ready() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = UiKit.theme()
	add_child(root)
	_holder = Control.new()
	_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_holder.size = Vector2(Phone.SIZE)
	_holder.pivot_offset = Vector2(Phone.SIZE) * Vector2(0.5, 1.0)
	_holder.visible = false
	root.add_child(_holder)
	phone = Phone.new()
	phone.world = world
	_holder.add_child(phone)
	_peeks = VBoxContainer.new()
	_peeks.add_theme_constant_override("separation", 10)
	_peeks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_peeks.custom_minimum_size.x = 340
	root.add_child(_peeks)
	get_viewport().size_changed.connect(_layout)
	_layout()
	Game.notified.connect(_on_notified)


func _layout() -> void:
	var vp := get_viewport().get_visible_rect().size
	var s := minf(SCALE, (vp.y - MARGIN * 2.0) / float(Phone.SIZE.y))
	_holder.scale = Vector2.ONE * s
	_holder.position = Vector2(vp.x - MARGIN - Phone.SIZE.x * s, vp.y - MARGIN - Phone.SIZE.y * s) \
		- _holder.pivot_offset * (1.0 - s)
	_peeks.position = Vector2(vp.x - 340 - MARGIN, 96)


## Warum das Telefon gerade nicht geht (leer = geht)
func blocked_reason() -> String:
	if blob == null or not is_instance_valid(blob):
		return "-"
	if blob.carried != null:
		return Fmt.t("Hands full. Put it down first.")
	if blob.vehicle != null or blob.is_ragdoll():
		return "-"
	if not blob.input_enabled:
		return "-"   # Laptop oder Minigame offen
	return ""


func toggle() -> void:
	if is_open:
		close()
	else:
		open()


func open(app := &"home") -> bool:
	if is_open:
		return true
	var why := blocked_reason()
	if why != "":
		if why != "-":
			Sfx.play("ui_deny", null, -10.0)
			var hud: Variant = world.get("hud") if world else null
			if hud:
				hud.toast(why, Palette.WHITE)
		return false
	is_open = true
	blob.phone_open = true
	blob.capture_mouse(false)
	phone.open(app)
	_clear_peeks()
	Sfx.play("ui_open", null, -10.0, 1.25)
	_slide(true)
	return true


func close() -> void:
	if not is_open:
		return
	is_open = false
	if is_instance_valid(blob):
		blob.phone_open = false
		blob.capture_mouse(true)
	Sfx.play("ui_close", null, -10.0, 1.25)
	_slide(false)


func _slide(show: bool) -> void:
	if _tween and _tween.is_valid():
		_tween.kill()
	var vp := get_viewport().get_visible_rect().size
	_layout()
	var rest := _holder.position
	_holder.visible = true
	_tween = create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT if show else Tween.EASE_IN)
	if show:
		_holder.position.y = vp.y + 40.0
		_holder.rotation = 0.12
		_tween.set_parallel()
		_tween.tween_property(_holder, "position:y", rest.y, 0.32)
		_tween.tween_property(_holder, "rotation", 0.0, 0.32)
	else:
		_tween.set_parallel()
		_tween.tween_property(_holder, "position:y", vp.y + 40.0, 0.22)
		_tween.tween_property(_holder, "rotation", 0.12, 0.22)
		_tween.chain().tween_callback(func() -> void:
			_holder.visible = false
			_layout())


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("phone") and not event.is_echo():
		if is_open or blocked_reason() != "-":
			toggle()
			get_viewport().set_input_as_handled()
		return
	if is_open and event.is_action_pressed("pause"):
		close()
		get_viewport().set_input_as_handled()


func _process(_delta: float) -> void:
	# Wer plötzlich etwas trägt, einsteigt oder umfällt, steckt das Telefon weg
	if is_open and blocked_reason() != "":
		close()


# --- Push-Karten ------------------------------------------------------------------

func _on_notified(items: Array) -> void:
	if is_open or items.is_empty():
		return
	var buzz := false
	for it: Dictionary in items:
		buzz = buzz or bool(it.get("buzz", false))
	Sfx.play("ui_notify", null, -8.0 if buzz else -12.0)
	for it: Dictionary in items.slice(maxi(items.size() - MAX_PEEKS, 0)):
		_peek(it, buzz)
	while _peeks.get_child_count() > MAX_PEEKS:
		var old := _peeks.get_child(0)
		_peeks.remove_child(old)
		old.queue_free()


func _peek(it: Dictionary, buzz: bool) -> void:
	var tone := UiKit.level_tone(StringName(it.get("level", &"info")))
	var c := UiKit.card(UiKit.PAPER, 18, 2, 12)
	c.add_theme_stylebox_override("panel", UiKit.panel_box(UiKit.PAPER, 18, 4, 12))
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var h := UiKit.hbox(10)
	h.add_child(UiKit.icon_tile(_app_icon(StringName(it.get("app", &""))), UiKit.TONES[tone][0], 36, 10))
	var v := UiKit.vbox(2)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var t := UiKit.label(String(it.get("title", "")), 15, UiKit.INK, &"bold")
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	t.custom_minimum_size.x = 250
	v.add_child(t)
	var body := String(it.get("body", ""))
	if body != "":
		var b := UiKit.para(body, 13)
		b.custom_minimum_size.x = 250
		b.max_lines_visible = 2
		v.add_child(b)
	v.add_child(UiKit.caps(Fmt.t("Tab to open")))
	h.add_child(v)
	c.add_child(h)
	_peeks.add_child(c)
	c.modulate.a = 0.0
	c.pivot_offset = Vector2(170, 30)
	var tw := c.create_tween()
	tw.tween_property(c, "modulate:a", 1.0, 0.12)
	if buzz:
		# Vibration: kurzes Zittern
		for r: float in [0.05, -0.05, 0.04, -0.04, 0.02, 0.0]:
			tw.tween_property(c, "rotation", r, 0.035)
	tw.tween_interval(PEEK_S)
	tw.tween_property(c, "modulate:a", 0.0, 0.3)
	tw.tween_callback(c.queue_free)


func _clear_peeks() -> void:
	for c in _peeks.get_children():
		c.queue_free()


static func _app_icon(app: StringName) -> String:
	match app:
		PhoneFeed.BANK:
			return "app-bank"
		PhoneFeed.DELIVERIES:
			return "app-deliveries"
		PhoneFeed.STATUS:
			return "app-status"
		PhoneFeed.MESSAGES:
			return "app-mail"
		PhoneFeed.COMPUTE:
			return "app-compute"
		PhoneFeed.PRICING:
			return "app-models"
		PhoneFeed.TEAM:
			return "app-team"
		PhoneFeed.RESEARCH:
			return "app-research"
		PhoneFeed.NEWS:
			return "app-news"
		PhoneFeed.CLIENTS:
			return "app-clients"
		PhoneFeed.SITES:
			return "app-realestate"
	return "phone"
