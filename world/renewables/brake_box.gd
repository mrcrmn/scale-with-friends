class_name BrakeBox
extends StaticBody3D
## Schrank am Turmfuß mit dem Hebel der Rotorbremse. E gehalten drückt den Hebel herunter, danach läuft das
## Rad an. Rot = fest, gelb = Sturmabschaltung, grün = dreht.

const HOLD_S := 2.2
const UP := 0.0                  ## Hebel waagerecht zum Betrachter = fest
const FREE := 0.95               ## rad nach unten = gelöst
const RED := Color("ff5a4d")
const AMBER := Color("ffb84d")
const GREEN := Color("5dff9b")

var park: RenewablesWorld
var index := 0
var _lever: Node3D
var _led: MeshInstance3D
var _light := Color.BLACK
var _t := 0.0                    ## so lange schon gedrückt
var _angle := UP
var _creak := 0.0
var _sent := 0.0


func _init(p: RenewablesWorld, i: int, at: Transform3D) -> void:
	park = p
	index = i
	name = "Bremse%d" % (i + 1)
	transform = at
	collision_layer = SolidBuilder.LAYER
	collision_mask = 0
	var body := ModelShelf.take(SolarFarm.FILE, &"rn_brake")
	add_child(body)
	_lever = body.find_child("Lever", true, false)
	_led = body.find_child("LedBrake", true, false)
	var c := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = Vector3(1.0, 1.45, 0.95)
	c.shape = s
	c.position = Vector3(0, 0.72, 0.1)
	add_child(c)


func _wants_push() -> bool:
	var w := WindPark.source()
	return w != null and w.leased[index] and w.locked[index]


func _process(delta: float) -> void:
	var w := WindPark.source()
	var blob: Blob = park.world.local_blob
	var push := _wants_push() and _sent <= 0.0 and blob != null and is_instance_valid(blob.focus) and blob.focus == self and blob.input_enabled \
		and blob.carried == null and Input.is_action_pressed("interact")
	_sent -= delta
	if push:
		_t += delta
		_creak -= delta
		if _creak <= 0.0:
			_creak = 0.28
			Sfx.play("squeak", global_position + Vector3.UP, -6.0, 0.35 + 0.25 * _t / HOLD_S)
			if blob.viewmodel:
				blob.viewmodel.poke(0.5)
		if _t >= HOLD_S:
			_t = 0.0
			_sent = 1.5
			park.release_brake(index)
	else:
		_t = move_toward(_t, 0.0, delta * 3.0)       # losgelassen: Die Feder zieht den Hebel zurück
	var free := w != null and w.leased[index] and not w.locked[index]
	var goal := FREE if free or _sent > 0.0 else UP + (FREE - 0.25) * _t / HOLD_S
	_angle = move_toward(_angle, goal, delta * 3.0)
	_lever.rotation.x = _angle
	var c := Color.BLACK
	if w != null and w.leased[index]:
		c = RED if w.locked[index] else (AMBER if w.halted else GREEN)
	if c != _light:
		_light = c
		_led.material_override = Palette.mat(c, 2.5) if c != Color.BLACK else Palette.mat(Color("6a6a72"))


## Balken unter dem Hinweistext (HUD)
func hold_progress() -> float:
	return clampf(_t / HOLD_S, 0.0, 1.0)


func interaction_prompt(_blob: Node) -> String:
	var w := WindPark.source()
	if w == null or not w.leased[index]:
		return tr("Hot Air Ridge, turbine %d. For lease (laptop, Power)") % (index + 1)
	if w.locked[index]:
		return tr("E (hold): Release the rotor brake")
	if w.halted:
		return tr("Turbine %d · too much wind, even for a wind turbine") % (index + 1)
	return tr("Turbine %d · turning, %s") % [index + 1, Fmt.kw(w.share * w.data.turbine_kw)]
