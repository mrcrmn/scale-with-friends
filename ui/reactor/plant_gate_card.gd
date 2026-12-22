class_name PlantGateCard
extends CardOverlay
## Aushang am Tor: dieselbe Karte wie in der App „Power“, direkt vor Ort. E oder Esc schließt.

const REFRESH := 0.5

var _box: VBoxContainer
var _key := ""
var _t := 0.0


func _init(who: Blob) -> void:
	super(who, "PlantCard")


func _ready() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = UiKit.theme()
	add_child(root)
	var card := UiKit.panel(UiKit.PAPER, 26, 8, 22)
	card.custom_minimum_size.x = 500
	card.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_MINSIZE)
	card.grow_vertical = Control.GROW_DIRECTION_BOTH
	card.grow_horizontal = Control.GROW_DIRECTION_BOTH
	root.add_child(card)
	_box = UiKit.vbox(12)
	card.add_child(_box)
	_redraw()


func _process(delta: float) -> void:
	_t += delta
	if _t >= REFRESH:
		_t = 0.0
		_redraw()


func _redraw() -> void:
	var d := PlantView.card(Game.snapshot().get("plant", {}))
	var key := str(d)
	if key == _key:
		return
	_key = key
	for c in _box.get_children():
		c.queue_free()
	UiKit.add_all(_box, PlantCard.parts(d, _run))
	UiKit.add_all(_box, [
		UiKit.button(tr("Close"), &"ghost", "", 40, close),
		_hint(tr("Also on the laptop, in the Power app."))])


func _run(command: Dictionary, thanks: String) -> void:
	var r := Game.command(command)
	if bool(r.get("ok", false)):
		_toast(thanks)
	else:
		Sfx.play("ui_deny", null, -4.0)
		_toast(tr(String(r.get("reason", ""))))
	_redraw()


func _closes(event: InputEvent) -> bool:
	return super(event) or event.is_action_pressed("interact")
