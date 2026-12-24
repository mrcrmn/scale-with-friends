class_name TaxiTablet
extends Area3D
## Tablet an der Tür eines Robotaxis: klappt an seinem Scherenarm heraus, E öffnet das CAPTCHA (CaptchaOverlay).
## Mehrere dürfen zugleich davorstehen, sie klicken auf dieselben Kacheln.

const OUT_S := 0.85

var taxis: TaxiSync
var _arm: Node3D
var _tick: MeshInstance3D
var _overlay: CaptchaOverlay


func _init(t: TaxiSync) -> void:
	taxis = t
	name = "Tablet"
	collision_layer = 1
	collision_mask = 0
	monitoring = false
	rotation.y = PI * 0.5                      # vorn (+Z) zeigt vom Auto weg
	_arm = ModelShelf.take("taxi.glb", &"taxi_tablet")
	add_child(_arm)
	var label := Shapes.label("I'm not a robot", 40)
	label.pixel_size = 0.00058
	label.outline_size = 0
	label.double_sided = false
	label.modulate = Palette.INK
	var lean := Transform3D(Basis(Vector3.RIGHT, -0.30), Vector3(0, 0.020, 0.024 + 3 * 0.105 + 0.020))
	label.transform = lean * Transform3D(Basis(), Vector3(-0.012, 0.0, 0.0402))
	label.visibility_range_end = 14.0
	_arm.add_child(label)
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.9, 0.9, 0.62)
	col.shape = shape
	col.position = Vector3(0, 0.05, 0.36)
	add_child(col)
	_arm.scale = Vector3(0.75, 0.75, 0.06)


func _ready() -> void:
	Sfx.play("taxi_arm", global_position, -8.0)
	var tw := create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(_arm, "scale", Vector3.ONE, OUT_S)


## Einklappen und verschwinden
func fold() -> void:
	collision_layer = 0
	if is_instance_valid(_overlay):
		_overlay.done()
	Sfx.play("taxi_arm", global_position, -10.0, 1.15)
	var tw := create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tw.tween_property(_arm, "scale", Vector3(0.75, 0.75, 0.06), OUT_S * 0.8)
	tw.tween_callback(queue_free)


func interaction_prompt(_blob: Node) -> String:
	return tr("E: Prove that you are not a robot") if taxis.waiting() and taxis.round.is_running() else ""


func interact(blob: Node) -> void:
	open(blob)


func open(blob: Blob) -> void:
	if is_instance_valid(_overlay) or not taxis.round.is_running():
		return
	_overlay = CaptchaOverlay.new(blob, taxis)
	taxis.world.add_child(_overlay)
	_overlay.open()
