class_name TalkSpot
extends Area3D
## Ansprechbare Figur: unsichtbarer Kasten um einen Blob. E beginnt das Gespräch (TalkSync). Der Host
## findet jede Figur über ihren Schlüssel, auch wenn sie bei ihm gerade nicht gezeichnet wird.

const SIZE := Vector3(1.05, 1.5, 1.05)
const SIGN_Y := 2.0              ## Sprechblase über dem Hut
const SIGN_SIZE := 0.34          ## m
const SIGN_SIGHT := 26.0

var dialog: StringName
var key: String
var who := 0
var _world: Node
var _sign: Sprite3D


func _init(dialog_id: StringName, spot_key: String, person := 0, size := SIZE) -> void:
	dialog = dialog_id
	key = spot_key
	who = person
	name = "Ansprechen"
	collision_mask = 0
	monitoring = false
	monitorable = false
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	col.shape = shape
	col.position.y = size.y * 0.5
	add_child(col)


func _ready() -> void:
	_world = get_tree().get_first_node_in_group(&"world")
	add_to_group(&"talk_spots")
	visibility_changed.connect(_match_layer)
	_match_layer()


## Wer nicht zu sehen ist, steht auch dem Blick nicht im Weg.
func _match_layer() -> void:
	collision_layer = 1 if is_visible_in_tree() else 0


## Sprechblase über dem Kopf: Diese Figur hat eine Bitte oder wartet auf uns.
func show_wish(on: bool) -> void:
	if on and _sign == null:
		_sign = Sprite3D.new()
		_sign.texture = UiKit.icon_tex("favor", 96)
		_sign.pixel_size = SIGN_SIZE / 96.0
		_sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_sign.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		_sign.position.y = SIGN_Y
		_sign.visibility_range_end = SIGN_SIGHT
		_sign.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_sign)
	if _sign:
		_sign.visible = on


func _talk() -> TalkSync:
	return _world.get("talk") if is_instance_valid(_world) else null


## Ort des Spielers, mit dem er gerade spricht (INF: mit niemandem)
func partner() -> Vector3:
	var t := _talk()
	return t.partner_of(key) if t else Vector3.INF


## Drehung um y, mit der er seinen Gesprächspartner ansieht; sonst die eigene. Vorn ist −Z.
func facing(rest: float) -> float:
	var to := partner()
	if not to.is_finite():
		return rest
	var d := to - global_position
	return atan2(-d.x, -d.z)


## 1, solange sein Satz läuft, sonst 0
func speaking() -> float:
	var t := _talk()
	return t.speaking(key) if t else 0.0


func interaction_prompt(blob: Node) -> String:
	var t := _talk()
	if t == null:
		return ""
	return t.prompt_for(self, blob)


func interact(_blob: Node) -> void:
	var t := _talk()
	if t:
		t.start(key)
