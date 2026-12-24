class_name DoorBell
extends Area3D
## Klingel an der Haustür einer offenen Bestellung: E klingelt, und jemand kommt heraus. Nur da, solange dort
## eine Pizza erwartet wird.

const SIZE := Vector3(1.7, 2.3, 0.5)
const SIGN_Y := 2.62
const SIGN_SIZE := 0.42
const SIGN_SIGHT := 60.0

var lot: String
var _gigs: GigSync
var _sign := Sprite3D.new()
var _t := 0.0


func _init(gigs: GigSync, house: String, door: Transform3D) -> void:
	_gigs = gigs
	lot = house
	name = "Klingel_%s" % house
	transform = door
	collision_layer = 1
	collision_mask = 0
	monitoring = false
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = SIZE
	col.shape = shape
	col.position = Vector3(-0.15, SIZE.y * 0.5, SIZE.z * 0.5)
	add_child(col)
	_sign.texture = UiKit.icon_tex("pizza", 96)
	_sign.pixel_size = SIGN_SIZE / 96.0
	_sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_sign.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	_sign.position = Vector3(0, SIGN_Y, 0.75)
	_sign.visibility_range_end = SIGN_SIGHT
	_sign.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_sign)


func _process(delta: float) -> void:
	_t += delta
	_sign.position.y = SIGN_Y + 0.06 * sin(_t * 2.6)


func interaction_prompt(_blob: Node) -> String:
	var run := PizzaStack.run()
	var i := run.for_lot(lot) if run else -1
	if i < 0 or _gigs.is_ringing(lot):
		return ""
	return tr("E: Ring the bell (No. %d, %s)") % [int(run.orders[i].number), tr(String(run.orders[i].what))]


func interact(_blob: Node) -> void:
	_gigs.ring(lot)
