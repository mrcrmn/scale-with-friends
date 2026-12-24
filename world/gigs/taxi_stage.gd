class_name TaxiStage
extends Node
## Was ein wartendes Robotaxi auf jedem Rechner zeigt: Pylon auf der Scheibe, ausgeklapptes Tablet, Bannkreis,
## Zeichen über dem Dach, eigene Anzeigetexte und die Ansprechstelle. Liest nur Game.sim.taxis; hängt sich an
## das Verkehrsauto, sobald es da ist, auch wenn dessen Bild erst später oder neu entsteht.

const SIGN_Y := 2.95
const SIGN_SIZE := 0.55
const SIGN_SIGHT := 90.0
const PLEA := Vector2(8.0, 15.0) ## s zwischen zwei Seufzern
const HEAR := 45.0
const SHOW_S := 2.6              ## so lange steht ein Satz auf der Anzeige
## Pylon mitten auf der Frontscheibe, senkrecht zu ihr wie ein Horn (Fahrzeugkoordinaten, y = Achse des Pylons)
const NOSE := Transform3D(Vector3(1, 0, 0), Vector3(0, 0.5433, -0.8396), Vector3(0, 0.8396, 0.5433), Vector3(0, 1.5, -1.832))
const FACES := {
	&"cone": ["All dark", "So orange", "Hello?", "Unicorn?", "Sorry!"],
	&"ring": ["Help?", "Stuck here", "Is it magic?", "6 cones", "Sorry!"],
	&"captcha": ["Not a robot", "I am human", "Honestly", "Click here", "Sorry!"],
}
const HAPPY := "THANK YOU!"

var taxis: TaxiSync
var talk: TalkSpot
var cone: NoseCone
var tablet: TaxiTablet
var _visual: TrafficVisual
var _car_id := 0
var _cause := &""
var _open := false
var _free := false
var _sign: Sprite3D
var _face: CarText
var _face_i := -1
var _marks: Array[Node] = []
var _t := 0.0
var _plea := 3.0


func _init(t: TaxiSync) -> void:
	taxis = t
	name = "Stage"


func _process(delta: float) -> void:
	var c := taxis.call_now()
	if not is_instance_valid(_visual):
		_forget()
	if c == null:
		if _visual:
			_strip()                           # fährt weiter; was auf der Anzeige steht, bleibt stehen
			_visual = null
			_car_id = 0
		return
	var v: TrafficVisual = taxis.world.traffic.visuals.get(c.car)
	if v != _visual or c.car != _car_id or c.id() != _cause:
		_strip()
		_visual = v
		_car_id = c.car
		_cause = c.id()
		_open = false
		_free = false
		_face_i = -1
		if v:
			_dress(c)
	if _visual == null:
		return
	if c.is_open() and not _open:
		_open = true
		_unfold(c)
	if c.stage == TaxiCall.Stage.FREE and not _free:
		_free = true
		_cheer()
	_t += delta
	_animate(c, delta)


func _forget() -> void:
	_visual = null
	_car_id = 0
	cone = null
	tablet = null
	talk = null
	_sign = null
	_face = null


## Gleich beim Auftauchen: der Pylon, und jemand zum Reden
func _dress(c: TaxiCall) -> void:
	for old in taxis.get_tree().get_nodes_in_group(&"talk_spots"):
		if (old as TalkSpot).key == TaxiSync.KEY:
			old.remove_from_group(&"talk_spots")
			old.queue_free()
	if c.cause == TaxiCall.Cause.CONE and c.stage != TaxiCall.Stage.FREE:
		cone = NoseCone.new(taxis)
		_visual.hull.add_child(cone)


## Es steht: Zeichen übers Dach, Ansprechstelle, dazu was die Ursache verlangt
func _unfold(c: TaxiCall) -> void:
	var data := _visual.car.data
	# Beim Pylon gehört die Front ihm, sonst redet man, statt zu ziehen
	var front := -1.25 if c.cause == TaxiCall.Cause.CONE else data.span.x - 0.12
	var back := data.span.y + 0.12
	talk = TalkSpot.new(&"robotaxi", TaxiSync.KEY, 0, Vector3(data.width + 0.24, data.height + 0.1, back - front))
	talk.get_child(0).position.z = (front + back) * 0.5
	_visual.add_child(talk)
	_sign = Sprite3D.new()
	_sign.texture = UiKit.icon_tex("robot" if c.cause == TaxiCall.Cause.CAPTCHA else "pylon", 96)
	_sign.pixel_size = SIGN_SIZE / 96.0
	_sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_sign.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	_sign.position.y = SIGN_Y
	_sign.visibility_range_end = SIGN_SIGHT
	_sign.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_visual.add_child(_sign)
	if c.cause == TaxiCall.Cause.CAPTCHA:
		tablet = TaxiTablet.new(taxis)
		tablet.position = Vector3(data.width * 0.5 - 0.015, 1.02, -0.45)
		_visual.hull.add_child(tablet)
	if c.cause == TaxiCall.Cause.RING:
		var size := Vector2(data.width + 2.3, data.length() + 2.7)
		_mark(&"taxi_circle", Vector3.ZERO, size)
	else:
		_mark(&"taxi_tears", Vector3(0.35, 0.0, data.span.x - 0.25), Vector2(1.0, 1.0))


func _mark(id: StringName, at: Vector3, size: Vector2) -> void:
	var d := Wear.add(taxis.world, id, _visual.global_transform * at, _visual.global_basis.y, size, 0.0, 0.92)
	if d == null:
		return
	d.basis = _visual.global_basis.orthonormalized()
	d.size.y = 0.5                             # die Straße ist gewölbt
	d.distance_fade_begin = 45.0
	d.cull_mask = 1
	_marks.append(d)


## Frei: Hinweise weg, Freude an
func _cheer() -> void:
	if cone:
		cone.queue_free()
		cone = null
	if tablet:
		tablet.fold()
		tablet = null
	if _sign:
		_sign.queue_free()
		_sign = null
	_write(HAPPY)


## Alles vom Auto abnehmen, nur die Anzeige und die Ansprechstelle bleiben (es redet beim Losfahren noch).
func _strip() -> void:
	for n: Node in [cone, tablet, _sign]:
		if is_instance_valid(n):
			n.queue_free()
	cone = null
	tablet = null
	_sign = null
	for d in _marks:
		if is_instance_valid(d):
			var tw := d.create_tween()
			tw.tween_property(d, "modulate:a", 0.0, 25.0)
			tw.tween_callback(d.queue_free)
	_marks.clear()


func _animate(c: TaxiCall, delta: float) -> void:
	if _sign:
		_sign.position.y = SIGN_Y + 0.08 * sin(_t * 2.6)
	if _free:
		# hüpft vor Freude auf den Federn
		_visual.hull.position.y = absf(sin(_t * 9.0)) * 0.05
		return
	if not _open:
		return
	var texts: Array = FACES[c.id()]
	var i := int(_t / SHOW_S) % texts.size()
	if i != _face_i:
		_face_i = i
		_write(texts[i])
	_plea -= delta
	if _plea <= 0.0:
		_plea = randf_range(PLEA.x, PLEA.y)
		var cam := get_viewport().get_camera_3d()
		if cam and cam.global_position.distance_to(_visual.global_position) < HEAR:
			Sfx.play("taxi_plea", _visual.global_position + Vector3.UP * 1.4, -4.0, randf_range(0.96, 1.04))


## Eigener Text auf den Anzeigen vorn und hinten
func _write(text: String) -> void:
	var old := _visual.hull.get_node_or_null(^"Text") as Node3D
	if is_instance_valid(_face):
		_face.queue_free()
	elif old:
		old.visible = false
	var look := CarLook.new()
	look.side_text = _visual.look.side_text
	look.text_color = _visual.look.text_color
	look.front_text = tr(text)
	look.rear_text = tr(text)
	_face = CarText.new(_visual.car.data, look)
	_face.name = "Notiz"
	_visual.hull.add_child(_face)
