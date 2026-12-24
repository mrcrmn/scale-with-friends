class_name NoseCone
extends Area3D
## Pylon auf der Frontscheibe eines Robotaxis: E gehalten rüttelt ihn los, mit einem Plopp geht er ab. Der Kasten
## deckt die ganze Front ab, damit man nicht genau zielen muss.

const HOLD_S := 1.3

var taxis: TaxiSync
var _body: Node3D
var _t := 0.0                    ## so lange schon gezogen
var _sent := 0.0
var _creak := 0.0
var _phase := 0.0


func _init(t: TaxiSync) -> void:
	taxis = t
	name = "Pylon"
	collision_layer = 1
	collision_mask = 0
	monitoring = false
	_body = ItemVisual.build(ItemDB.get_item(TaxiSync.CONE))
	_body.transform = TaxiStage.NOSE
	add_child(_body)
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(2.1, 2.2, 1.15)
	col.shape = shape
	col.position = Vector3(0, 1.1, -1.80)
	add_child(col)


func _waits() -> bool:
	return taxis.waiting() != null and _sent <= 0.0


func _process(delta: float) -> void:
	var blob: Blob = taxis.world.local_blob
	var pull := _waits() and blob != null and is_instance_valid(blob.focus) and blob.focus == self and blob.input_enabled and Input.is_action_pressed("interact")
	_sent -= delta
	if pull:
		_t += delta
		_creak -= delta
		if _creak <= 0.0:
			_creak = 0.3
			Sfx.play("squeak", _body.global_position, -9.0, 0.7 + 0.5 * _t / HOLD_S)
			if blob.viewmodel:
				blob.viewmodel.poke(0.4)
		if _t >= HOLD_S:
			_t = 0.0
			_sent = 1.5
			taxis.pull()
	else:
		_t = move_toward(_t, 0.0, delta * 2.5)
	# Je länger man zieht, desto weiter dehnt er sich und zittert
	var f := _t / HOLD_S
	_phase += delta * (14.0 + 26.0 * f)
	var lean := Basis(Vector3.RIGHT, sin(_phase) * 0.12 * f) * Basis(Vector3.BACK, sin(_phase * 0.73) * 0.14 * f)
	var foot := Vector3.DOWN * 0.3             # dreht um den Saugfuß, nicht um die Mitte
	var local := Transform3D(lean, foot - lean * foot + Vector3.UP * 0.05 * f)
	_body.transform = TaxiStage.NOSE * local * Transform3D(Basis.from_scale(Vector3(1.0 - 0.10 * f, 1.0 + 0.16 * f, 1.0 - 0.10 * f)), Vector3.ZERO)


## Balken unter dem Hinweistext (HUD)
func hold_progress() -> float:
	return clampf(_t / HOLD_S, 0.0, 1.0)


func interaction_prompt(_blob: Node) -> String:
	return tr("Hold E: Pull off the cone") if _waits() else ""
