class_name MusicTitle
extends CanvasLayer
## Kleine Einblendung unten links, wenn ein Stück beginnt: Note, Titel, Urheber.
## Gleitet herein, bleibt kurz stehen und verschwindet. Fängt keine Klicks ab.

const LAYER_GAME := 6        ## knapp über dem HUD, unter Telefon und Listen
const LAYER_MENU := 51       ## über dem Hauptmenü
const MARGIN := 24.0
const SLIDE := 40.0
const STAY := 5.0

var _pill: Control
var _tween: Tween


func _init() -> void:
	name = "MusicTitle"


func show_track(track: MusicTrack, in_menu: bool) -> void:
	hide_now()
	layer = LAYER_MENU if in_menu else LAYER_GAME
	_pill = _build(track.credit())
	add_child(_pill)
	_pill.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT, Control.PRESET_MODE_MINSIZE, int(MARGIN))
	var x := _pill.position.x
	_pill.position.x = x - SLIDE
	_pill.modulate.a = 0.0
	_tween = create_tween()
	_tween.tween_property(_pill, "position:x", x, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tween.parallel().tween_property(_pill, "modulate:a", 1.0, 0.25)
	_tween.tween_interval(STAY)
	_tween.tween_property(_pill, "modulate:a", 0.0, 0.6)
	_tween.tween_callback(hide_now)


func hide_now() -> void:
	if _tween:
		_tween.kill()
	if _pill:
		_pill.queue_free()
	_pill = null


static func _build(text: String) -> Control:
	var style := UiKit.box(Color(UiKit.PAPER, 0.95), 14, 2, UiKit.INK, 4, 0)
	style.content_margin_left = 8
	style.content_margin_right = 14
	style.content_margin_top = 5
	style.content_margin_bottom = 5
	var label := UiKit.label(text, 16, UiKit.INK, &"bold")
	var pill := UiKit.framed(style, UiKit.hbox(8, [UiKit.icon_tile("music", UiKit.LILAC, 30, 9), label]))
	for c: Control in [pill, label, label.get_parent()]:
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return pill
