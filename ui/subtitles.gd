class_name Subtitles
extends CanvasLayer
## Untertitel der Gespräche am unteren Bildrand: Name, Satz, darunter nummerierte Antworten. Wer
## spricht, blättert mit E weiter und antwortet mit den Zahlen; die Hotbar bekommt sie so lange nicht.
## Wer nur daneben steht, liest mit (ohne Antworten).

const CPS := 46.0                ## Buchstaben je Sekunde
const SYLLABLE := 0.085          ## s zwischen zwei Silben
const WIDTH := Vector2(460, 700)
const ABOVE_HOTBAR := 138.0
const ABOVE_LOAD := 196.0        ## trägt man etwas, steht dort das Gewicht
const LINGER := 0.25

var talk: TalkSync
var _root := Control.new()
var _card: PanelContainer
var _name: Label
var _tag: PanelContainer
var _text: Label
var _more: Control
var _answers: VBoxContainer
var _key := ""
var _beat := {}
var _shown := 0.0                ## Buchstaben, die schon da sind
var _voice := 0.0
var _pitch := 1.0
var _tween: Tween


func _init(sync: TalkSync) -> void:
	talk = sync
	layer = 6
	name = "Subtitles"


## So lange dauert es, bis der Satz gesprochen ist.
static func seconds(text: String) -> float:
	return text.length() / CPS


func _ready() -> void:
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.theme = UiKit.theme()
	add_child(_root)
	_name = UiKit.label("", 15, UiKit.INK, &"bold")
	_tag = UiKit.framed(UiKit.insets(UiKit.box(UiKit.BUTTER, 11, 2), 12, 3), _name)
	_tag.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_text = UiKit.para("", 20, UiKit.INK, &"body")
	_text.visible_characters_behavior = TextServer.VC_CHARS_AFTER_SHAPING
	_more = _cap_row("E", tr("Next"))
	_answers = UiKit.vbox(6)
	_card = UiKit.framed(UiKit.insets(UiKit.box(Color(UiKit.PAPER, 0.97), 20, 2, UiKit.INK, 5), 20, 14),
		UiKit.vbox(8, [UiKit.spread([_tag], [_more]), _text, _answers]))
	_root.add_child(_card)
	for c: Node in _card.find_children("*", "Control", true, false) + [_card]:
		(c as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card.visible = false
	talk.said.connect(func(key: String) -> void:
		if key == _key:
			_open(key))


## Taste als Kappe, daneben, was sie tut
static func _cap_row(key: String, text: String, size := 14) -> HBoxContainer:
	var cap := UiKit.framed(UiKit.insets(UiKit.box(UiKit.PAPER, 7, 2, UiKit.INK, 3), 8, 1), UiKit.label(key, 14, UiKit.INK, &"bold"))
	cap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var l := UiKit.para(text, size, UiKit.INK if size > 14 else UiKit.SOFT, &"bold")
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if size <= 14:
		l.autowrap_mode = TextServer.AUTOWRAP_OFF
	return UiKit.hbox(8, [cap, l])


func mine() -> bool:
	return _key != "" and talk.key_of(talk.me()) == _key


func _process(delta: float) -> void:
	var blob: Blob = talk.world.local_blob
	if not is_instance_valid(blob):
		return
	var key := talk.nearest_talk(blob.global_position)
	if key != _key:
		_key = key
		if key != "":
			_open(key)
		else:
			_close()
	if _key == "":
		return
	var phone: PhoneOverlay = talk.world.phone
	_root.visible = talk.world.hud.visible and not (phone and phone.is_open)
	var total := _text.get_total_character_count()
	if _shown < total:
		_shown = minf(_shown + CPS * delta, total)
		_voice -= delta
		if _voice <= 0.0:
			_voice = SYLLABLE
			TalkVoice.syllable(talk.where(_key) + Vector3.UP * 0.9, _pitch)
	_text.visible_characters = int(_shown) if _shown < total else -1
	var asks := not (_beat.get("choices", []) as Array).is_empty()
	_answers.visible = mine() and asks and _shown >= total
	_more.visible = mine() and not asks
	if mine():
		blob.prompt = ""             # E gehört gerade dem Gespräch, nicht dem, worauf man schaut
	_place()


func _place() -> void:
	var view := _root.size
	_card.custom_minimum_size.x = clampf(view.x * 0.5, WIDTH.x, WIDTH.y)
	_card.reset_size()
	var blob: Blob = talk.world.local_blob
	var up := ABOVE_LOAD if is_instance_valid(blob) and blob.carried else ABOVE_HOTBAR
	_card.position = Vector2((view.x - _card.size.x) * 0.5, view.y - up - _card.size.y).round()


func _open(key: String) -> void:
	var s := talk.speaker(key)
	_beat = talk.talks[key].beat
	_name.text = talk.title_of(key)
	_text.text = TalkSync.line_of(_beat)
	_shown = 0.0
	_voice = 0.0
	var data := DialogData.of(s.dialog) if not s.is_empty() else null
	_pitch = data.voice if data else 1.0
	for c in _answers.get_children():
		_answers.remove_child(c)
		c.queue_free()
	var i := 0
	for a: Dictionary in _beat.choices:
		i += 1
		_answers.add_child(_cap_row(str(i), TalkSync.line_of(a), 17))
	if not _card.visible:
		_card.visible = true
		_card.modulate.a = 0.0
		_fade(1.0)


func _close() -> void:
	_fade(0.0)
	_tween.tween_callback(func() -> void: _card.visible = false)


func _fade(to: float) -> void:
	if _tween and _tween.is_valid():
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(_card, "modulate:a", to, LINGER * 0.6)


## Vor der Hotbar und dem Blob: Solange man spricht, gehören E und die Zahlen dem Gespräch.
func _input(event: InputEvent) -> void:
	if event.is_echo() or not mine() or not _root.visible:
		return
	var blob: Blob = talk.world.local_blob
	if not is_instance_valid(blob) or not blob.input_enabled or blob.phone_open:
		return
	if event.is_action_pressed("interact"):
		get_viewport().set_input_as_handled()
		press()
		return
	for i in Inventory.HOTBAR_SIZE:
		if event.is_action_pressed("slot_%d" % (i + 1)):
			get_viewport().set_input_as_handled()
			answer(i)
			return


## E: erst den Satz zu Ende zeigen, dann weiter
func press() -> void:
	if _shown < _text.get_total_character_count():
		_shown = _text.get_total_character_count()
	elif (_beat.choices as Array).is_empty():
		Sfx.play("ui_tab", null, -14.0)
		talk.press()


func answer(i: int) -> void:
	if i >= (_beat.choices as Array).size():
		return
	_shown = _text.get_total_character_count()
	Sfx.play("ui_click", null, -8.0)
	talk.pick(i)
