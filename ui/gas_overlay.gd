class_name GasOverlay
extends CanvasLayer
## Bildschirmeffekte des Lachgases für den eigenen Blob, unter dem HUD. Ohne Wirkung unsichtbar
## und kostenlos; was zu sehen ist, steckt in gas_overlay.gdshader.

const BURST_TIME := 0.9

var blob: Blob
var _rect := ColorRect.new()
var _mat := ShaderMaterial.new()
var _burst := 1.0
var _was_low := true


func _init(owner_blob: Blob) -> void:
	blob = owner_blob
	name = "GasOverlay"
	layer = 4
	_mat.shader = load("res://ui/gas_overlay.gdshader")
	_rect.material = _mat
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rect.visible = false
	add_child(_rect)


func _process(delta: float) -> void:
	if blob == null or not is_instance_valid(blob):
		return
	var gas := blob.gas
	var mask := gas.mask_pose()
	# Ring genau in dem Moment, in dem er sich aufbläht
	if gas.level > 0.35 and _was_low and gas.phase != GasBoost.Phase.DEFLATE:
		_burst = 0.0
	_was_low = gas.level <= 0.35
	_burst = minf(_burst + delta / BURST_TIME, 1.0)
	_rect.visible = gas.level > 0.0 or mask > 0.0
	if not _rect.visible:
		return
	var size := _rect.size
	_mat.set_shader_parameter(&"level", gas.level)
	_mat.set_shader_parameter(&"mask", mask)
	_mat.set_shader_parameter(&"burst", ease(_burst, 0.55))
	_mat.set_shader_parameter(&"leak", gas.level if gas.phase == GasBoost.Phase.DEFLATE else 0.0)
	_mat.set_shader_parameter(&"beat", 1.0 if gas.ending() else 0.0)
	_mat.set_shader_parameter(&"aspect", size.x / maxf(size.y, 1.0))
	_mat.set_shader_parameter(&"clock", Time.get_ticks_msec() / 1000.0)
