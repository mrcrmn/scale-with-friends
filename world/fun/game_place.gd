class_name GamePlace
extends Node3D
## Bausteine für die Orte von „Rolling Release“ und „Full Stack“: Modelle hinstellen, feste Körper,
## Schrift, Glühbirnen, Fallblatt-Tafel und Punkte, die über einem Treffer aufsteigen.

const SEEN := 230.0                            ## m, ab denen hier nichts mehr gezeichnet wird
const LETTERS := 60.0                          ## so weit sind kleine Schilder zu lesen
const INK_ON := Color("ffe9b8")                ## Schrift auf den Klappen

var world: Node
var file := ""                                 ## .glb mit allen Modellen des Orts
var _lines: Array[Dictionary] = []             ## {"flap", "label"}
var _look := 0.0


func _init(w: Node, models: String) -> void:
	world = w
	file = models


func take(id: StringName) -> MeshInstance3D:
	return ModelShelf.take(file, id)


func put(id: StringName, at: Vector3, yaw := 0.0) -> MeshInstance3D:
	var m := take(id)
	m.transform = Transform3D(Basis(Vector3.UP, yaw), at)
	add_child(m)
	return m


static func extras(m: Node) -> Dictionary:
	return m.get_meta("extras", {})


static func write(on: Node3D, spot: String, text: String, kind := &"title", color := UiKit.CREAM, far := LETTERS) -> Label3D:
	return ArcheryRange.lettering(on, (extras(on).texts as Dictionary)[spot], text, kind, color, far)


## Kisten [Mitte, Größe, Drehung um x?] als ein fester Körper.
func solid(parts: Array, at := Transform3D()) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = SolidBuilder.LAYER
	body.collision_mask = 0
	body.transform = at
	for box: Array in parts:
		var c := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = box[1]
		c.shape = shape
		c.position = box[0]
		if box.size() > 2:
			c.rotation.x = box[2]
		body.add_child(c)
	add_child(body)
	return body


## Birnen und Röhren leuchten nur nachts.
static func glass(m: MeshInstance3D, names: Array = ["light", "home_bulb", "shop_bulb"]) -> void:
	for i in m.mesh.get_surface_count():
		for n in names:
			if m.get_active_material(i) == ModelLib.material(n):
				m.set_surface_override_material(i, PorchLights.glass())


## Lampe an dieser Stelle (Koordinaten des Orts), out: Richtung von der Wand weg.
func lamp(at: Vector3, out: Vector3) -> void:
	var lamps: Variant = world.get("lamps")
	if lamps:
		lamps.add(to_global(at), global_basis * out, 0.5, PorchLights.ON, PorchLights.OFF)


## Stelle auf dem Gelände (Koordinaten des Orts).
func ground(at: Vector3) -> Vector3:
	var p := transform * at
	return Vector3(at.x, world.valley.height(p.x, p.z) - position.y, at.z)


func near(distance: float) -> bool:
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	return cam != null and cam.global_position.distance_to(global_position) < distance


## Ab und zu nachsehen, ob jemand in der Nähe ist. false = gerade sieht es niemand.
func watched(delta: float) -> bool:
	_look -= delta
	if _look <= 0.0:
		_look = 0.4
		var cam := get_viewport().get_camera_3d()
		visible = cam == null or cam.global_position.distance_to(global_position) < SEEN
	return visible


# --- Tafel ----------------------------------------------------------------------------------------

## Zeile einer Fallblatt-Tafel an einer Stelle aus den Modelldaten.
func add_line(on: Node3D, spot: String, flaps: int) -> void:
	var at: Array = (extras(on).texts as Dictionary)[spot]
	var l := Shapes.label("", 96, INK_ON)
	l.outline_size = 0
	l.double_sided = false
	l.shaded = false
	l.position = Vector3(at[0], at[1], at[2])
	l.visibility_range_end = 120.0
	on.add_child(l)
	JumpCourse._print_on_flaps(l, float(at[5]) / flaps, float(at[6]))
	_lines.append({"flap": FlapText.new(flaps), "label": l})


func show_rows(rows: Array[String], instant := false) -> void:
	var turned := false
	for i in _lines.size():
		var flap: FlapText = _lines[i].flap
		flap.set_text(rows[i] if i < rows.size() else "", instant)
		turned = turned or flap.busy()
		if instant:
			(_lines[i].label as Label3D).text = flap.text()
	if turned and near(40.0):
		Sfx.play("flap", (_lines[0].label as Label3D).global_position, -8.0, 1.25)


func turn_flaps(delta: float) -> void:
	for line in _lines:
		if (line.flap as FlapText).step(delta):
			(line.label as Label3D).text = (line.flap as FlapText).text()


## Links- und rechtsbündig in eine Zeile mit so vielen Klappen.
static func wide(left: String, right: String, flaps: int) -> String:
	return left.left(flaps - right.length() - 1).rpad(flaps - right.length()) + right


# --- Punkte ---------------------------------------------------------------------------------------

func pop(at: Vector3, text: String, color := UiKit.PAPER, big := false) -> void:
	var l := Shapes.label(text, 96, color)
	l.font = UiKit.font(&"title")
	l.outline_size = 26
	l.outline_modulate = UiKit.INK
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.fixed_size = true
	l.pixel_size = 0.0009 if big else 0.0006
	l.no_depth_test = true
	l.position = at
	add_child(l)
	var way := create_tween().set_parallel()
	way.tween_property(l, ^"position:y", at.y + 0.7, 1.5).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	way.tween_property(l, ^"modulate:a", 0.0, 0.5).set_delay(1.0)
	way.tween_property(l, ^"outline_modulate:a", 0.0, 0.5).set_delay(1.0)
	way.chain().tween_callback(l.queue_free)


## Großes Schild quer über den Bildschirm (Rekorde).
static func banner(kicker: String, headline: String, color: Color, tier: int) -> void:
	if Fx.stage and is_instance_valid(Fx.stage):
		Fx.stage.overlay.banner(kicker, headline, color, tier)
