class_name PhoneOverlay
extends CanvasLayer
## Telefon in der Hand: Tab holt es von unten rechts ins Bild, Tab oder Esc steckt es weg. Das Touchpad des
## Gamepads öffnet gleich die Karte. Ist sie groß, kommt das Telefon näher heran.
## Solange es offen ist, geht der Blob langsam und die Maus bedient den Bildschirm.
## Ist es weggesteckt, erscheinen neue Meldungen als kleine Push-Karten (mit Vibration).

const MARGIN := 28.0
const SCALE := 0.86
const NEAR := 1.12               ## Maßstab bei großer Karte
const NEAR_S := 0.18
const PEEK_S := 4.0
const MAX_PEEKS := 3

## Icon einer Push-Karte je App aus dem Feed
const FEED_ICONS := {
	PhoneFeed.BANK: "app-bank", PhoneFeed.DELIVERIES: "app-deliveries", PhoneFeed.STATUS: "app-status",
	PhoneFeed.MESSAGES: "app-mail", PhoneFeed.COMPUTE: "app-compute", PhoneFeed.PRICING: "app-models",
	PhoneFeed.TEAM: "app-team", PhoneFeed.RESEARCH: "app-research", PhoneFeed.NEWS: "app-news",
	PhoneFeed.CLIENTS: "app-clients", PhoneFeed.SITES: "app-realestate", PhoneFeed.POWER: "power", PhoneFeed.FAVORS: "app-favors",
	PhoneFeed.GIGS: "app-gigs",
}

var blob: Blob
var world: Node
var phone: Phone
var is_open := false

var _holder: Control
var _peeks: VBoxContainer
var _tween: Tween
var _near := 0.0                 ## 0 wie immer … 1 nah vor den Augen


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
	_peeks = UiKit.vbox(10)
	_peeks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_peeks.custom_minimum_size.x = 340
	root.add_child(_peeks)
	get_viewport().size_changed.connect(_layout)
	_layout()
	Game.notified.connect(_on_notified)
	add_to_group(PadRig.BACK)


func _layout() -> void:
	var vp := get_viewport().get_visible_rect().size
	var s := minf(lerpf(SCALE, NEAR, smoothstep(0.0, 1.0, _near)), (vp.y - MARGIN * 2.0) / float(Phone.SIZE.y))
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
	_near = 1.0 if phone.map_big else 0.0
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


## ○ geht im Telefon erst eine Seite zurück; auf der Startseite steckt PadRig es weg.
func pad_back() -> bool:
	if not is_open or phone.screen == &"home":
		return false
	phone.back()
	return true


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
	var maps := event.is_action_pressed("map")
	if (maps or event.is_action_pressed("phone")) and not event.is_echo():
		if is_open:
			close()
		elif blocked_reason() != "-":
			open(&"map" if maps else &"home")
		else:
			return
		get_viewport().set_input_as_handled()
		return
	if is_open and event.is_action_pressed("pause"):
		close()
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	# Wer plötzlich etwas trägt, einsteigt oder umfällt, steckt das Telefon weg
	if is_open and blocked_reason() != "":
		close()
	var goal := 1.0 if phone.map_big else 0.0
	if is_open and _near != goal and not (_tween and _tween.is_running()):
		_near = move_toward(_near, goal, delta / NEAR_S)
		_layout()


# --- Push-Karten ------------------------------------------------------------------

func _on_notified(items: Array) -> void:
	if is_open or items.is_empty() or world.sleep.dreaming():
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
	var title := UiKit.para(String(it.get("title", "")), 15, UiKit.INK, &"bold")
	title.custom_minimum_size.x = 250
	var body: Label = null
	if String(it.get("body", "")) != "":
		body = UiKit.para(it.body, 13)
		body.custom_minimum_size.x = 250
		body.max_lines_visible = 2
	var c := UiKit.panel(UiKit.PAPER, 18, 4, 12)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(UiKit.hbox(10, [
		UiKit.icon_tile(FEED_ICONS.get(StringName(it.get("app", &"")), "phone"), UiKit.TONES[tone][0], 36, 10),
		UiKit.expand(UiKit.vbox(2, [title, body, UiKit.caps(KeyText.show(Fmt.t("Tab to open")))]))]))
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
