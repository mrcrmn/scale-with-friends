class_name TipsyOverlay
extends CanvasLayer
## Was der eigene Blob betrunken sieht: rosige Ränder, Doppelbilder, weiches Wabern, schwere Lider
## und der Filmriss. Unter dem HUD, ohne Wirkung unsichtbar und kostenlos. Wie stark, bestimmt der
## Regler „Drunk camera“ (FxSettings); Laufen und Lenken ändert er nicht.

const LIDS_CLOSE := 0.5            ## s, bis beim Filmriss alles dunkel ist
const LIDS_OPEN := 1.6             ## s, in denen die Augen danach wieder aufgehen

var blob: Blob
var _rect := ColorRect.new()
var _mat := ShaderMaterial.new()


func _init(owner_blob: Blob) -> void:
	blob = owner_blob
	name = "TipsyOverlay"
	layer = 4
	_mat.shader = load("res://ui/tipsy_overlay.gdshader")
	_rect.material = _mat
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rect.visible = false
	add_child(_rect)


func _process(_delta: float) -> void:
	if blob == null or not is_instance_valid(blob):
		return
	show_state(blob.get(&"tipsy") as Tipsy)


func show_state(tipsy: Tipsy) -> void:
	var dark := lids(tipsy.blackout) if tipsy else 0.0
	var power := tipsy.power * FxSettings.amount(&"sway") if tipsy else 0.0
	_rect.visible = power > 0.001 or dark > 0.0
	if not _rect.visible:
		return
	_mat.set_shader_parameter(&"power", power)
	_mat.set_shader_parameter(&"lids", dark)
	_mat.set_shader_parameter(&"aspect", _rect.size.x / maxf(_rect.size.y, 1.0))
	_mat.set_shader_parameter(&"clock", fmod(Time.get_ticks_msec() / 1000.0, 3600.0))


## 0 offen bis 1 zu, für die übrigen Sekunden des Filmrisses.
static func lids(left: float) -> float:
	if left <= 0.0:
		return 0.0
	return smoothstep(0.0, LIDS_CLOSE, Tipsy.BLACKOUT_TIME - left) * smoothstep(0.0, LIDS_OPEN, left)
