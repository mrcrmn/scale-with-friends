class_name TurbineYard
extends Node3D
## „Megawatt Mike“: der Verleih für Gasturbinen an der Mill Road. Vier Plätze, ein Bürowagen, ein Schild und
## viel Zeug, das Mike noch reparieren will. Turbinen, die niemand gemietet hat, stehen auf ihren Plätzen.
## Liegt fest in der Welt (TurbinePlan), nur die vier Plätze folgen der Simulation.

const SEE := 260.0

var sync: Node
var _idle: Array[Node3D] = []          ## Turbinen, die noch zu haben sind
var _idle_body: Array[StaticBody3D] = []
var _body := StaticBody3D.new()
var _lights: Array[Light3D] = []
var _t := 0.0


func _init(s: Node) -> void:
	sync = s
	name = "Yard"


func _ready() -> void:
	_body.name = "Solid"
	_body.collision_layer = 1
	_body.collision_mask = 0
	add_child(_body)
	_wagon()
	_sign()
	_fence()
	_stuff()
	_bays()


func _y(x: float, z: float) -> float:
	return sync.ground(x, z)


func _put(id: StringName, x: float, z: float, yaw := 0.0, see := SEE) -> MeshInstance3D:
	var mi := ModelShelf.take(TrailerModel.FILE, id)
	mi.transform = Transform3D(Basis(Vector3.UP, yaw), Vector3(x, _y(x, z), z))
	mi.visibility_range_end = see
	add_child(mi)
	return mi


func _solid(size: Vector3, at: Transform3D, body: Node3D = _body) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	var col := CollisionShape3D.new()
	col.shape = shape
	col.transform = at
	body.add_child(col)


func _wagon() -> void:
	var at := TurbinePlan.WAGON
	var w := _put(&"mike_wagon", at.x, at.y, PI)
	_solid(Vector3(5.4, 3.2, 2.5), w.transform * Transform3D(Basis(), Vector3(0, 1.6, 0)))
	_solid(Vector3(1.3, 0.5, 0.8), w.transform * Transform3D(Basis(), Vector3(-1.45, 0.2, 1.62)))
	var lamp := OmniLight3D.new()
	lamp.position = w.transform * Vector3(-0.6, 2.7, 1.9)
	lamp.light_color = Color(1.0, 0.82, 0.55)
	lamp.omni_range = 7.0
	lamp.light_energy = 1.1
	_lamp(lamp)


func _sign() -> void:
	var at := TurbinePlan.SIGN
	var s := _put(&"mike_sign", at.x, at.y)
	for side: float in [1.0, -1.0]:
		var turn := Transform3D(Basis(Vector3.UP, 0.0 if side > 0.0 else PI), Vector3.ZERO)
		for e: Array in [["MEGAWATT MIKE", 74, 4.82, Color("ffe2a8")], [tr("Turbines. By the day."), 40, 4.42, Color("ffc06a")], [tr("Neighbors hate them!"), 32, 4.16, Color("ff9a6a")]]:
			var l := Shapes.label(e[0], e[1], e[3])
			l.outline_size = 0
			l.double_sided = false
			l.pixel_size = 0.0034
			l.width = 2.7 / l.pixel_size
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			l.shaded = false
			l.transform = s.transform * turn * Transform3D(Basis(), Vector3(0, e[2], 0.135))
			l.visibility_range_end = 130.0
			add_child(l)
	_solid(Vector3(0.35, 5.5, 0.35), s.transform * Transform3D(Basis(), Vector3(0, 2.75, 0)))
	var glow := OmniLight3D.new()
	glow.position = s.transform * Vector3(0, 4.6, 1.4)
	glow.light_color = Color(1.0, 0.72, 0.4)
	glow.omni_range = 5.0
	glow.light_energy = 0.7
	_lamp(glow)


func _lamp(l: OmniLight3D) -> void:
	l.shadow_enabled = false
	l.distance_fade_enabled = true
	l.distance_fade_begin = 70.0
	l.distance_fade_length = 25.0
	l.visible = false
	add_child(l)
	_lights.append(l)


## Zaun hinten und an den Seiten; vorn zur Straße ist offen.
func _fence() -> void:
	var r := TurbinePlan.YARD.grow(-0.4)
	var runs := [[Vector2(r.position.x + 4.5, r.position.y), Vector2(r.end.x, r.position.y)], [Vector2(r.end.x, r.position.y), Vector2(r.end.x, r.end.y)],
		[Vector2(r.end.x, r.end.y), Vector2(r.position.x + 4.5, r.end.y)]]
	for run: Array in runs:
		var a: Vector2 = run[0]
		var b: Vector2 = run[1]
		var n := roundi(a.distance_to(b) / 2.5)
		var way := (b - a) / n
		var yaw := atan2(-way.y, way.x)
		for i in n:
			var p := a + way * (i + 0.5)
			var f := _put(&"mike_fence", p.x, p.y, yaw, 120.0)
			f.scale.x = way.length() / 2.5
			_put(&"mike_post", (a + way * i).x, (a + way * i).y, yaw, 120.0)
		_put(&"mike_post", b.x, b.y, yaw, 120.0)
		var mid := (a + b) * 0.5
		_solid(Vector3(a.distance_to(b), 1.7, 0.08), Transform3D(Basis(Vector3.UP, yaw), Vector3(mid.x, _y(mid.x, mid.y) + 0.85, mid.y)))


func _stuff() -> void:
	var s := _put(&"mike_scrap", -399.2, -33.4, 0.35, 90.0)
	_solid(Vector3(2.6, 1.1, 0.9), s.transform * Transform3D(Basis(), Vector3(0.4, 0.55, 0.0)))
	_put(&"mike_chair", -404.8, -12.6, 2.5, 60.0)
	var crate := _put(&"trailer_drum", -398.9, -14.6, 0.8, 60.0)
	crate.position.y += 0.28
	_put(&"trailer_wheel", -399.6, -30.9, 0.4, 60.0).position.y += 0.32
	var flat := _put(&"trailer_wheel", -398.7, -15.9, 0.0, 60.0)
	flat.rotation = Vector3(0, 0, PI * 0.5)
	flat.position.y += 0.1
	for z: float in [-28.9, -24.6, -20.2]:
		_put(&"trailer_chock", -407.9, z, 1.2, 50.0)


func _bays() -> void:
	for n in TurbineFleet.MAX:
		var at := TurbinePlan.bay(n, sync.ground)
		var t := Node3D.new()
		t.transform = at
		add_child(t)
		var bits := [[&"trailer", Transform3D()], [&"trailer_fan", Transform3D(Basis(), Vector3(0, 1.40, TrailerModel.NOSE - 0.024))],
			[&"trailer_flap", Transform3D(Basis(), TrailerModel.STACK + Vector3(0, 0, 0.21))], [&"trailer_drum", Transform3D(Basis(), TrailerModel.DRUM)],
			[&"trailer_coil", Transform3D(Basis(), TrailerModel.DRUM)], [&"trailer_jockey", Transform3D(Basis(), TrailerModel.JOCKEY)]]
		for i in Trailer.WHEELS.size():
			bits.append([&"trailer_wheel", Transform3D(Basis(Vector3.UP, 0.0 if Trailer.WHEELS[i].x > 0.0 else PI), Trailer.WHEELS[i])])
		for e: Array in bits:
			var mi := ModelShelf.take(TrailerModel.FILE, e[0])
			mi.transform = e[1]
			mi.visibility_range_end = SEE
			t.add_child(mi)
		var tag := Shapes.label(tr("FOR RENT"), 80, Palette.LED_RED.darkened(0.25))
		tag.outline_size = 0
		tag.double_sided = false
		tag.pixel_size = 0.0025
		tag.transform = TrailerModel.on_side(false, 1.50, 1.30, 0.017)
		tag.visibility_range_end = 50.0
		t.add_child(tag)
		var body := StaticBody3D.new()
		body.collision_layer = 1
		body.collision_mask = 0
		t.add_child(body)
		_solid(Trailer.BOX.size, Transform3D(Basis(), Trailer.BOX.get_center()), body)
		_solid(Vector3(0.5, 0.16, 1.1), Transform3D(Basis(), Vector3(0, 0.46, -2.1)), body)
		body.add_child(TurbineSpot.new(Vector3(2.1, 1.9, 3.9), Vector3(0, 1.3, 0.24),
			func(blob: Blob) -> String: return "" if blob.vehicle else tr("For rent in the Property app"), func(_b: Blob) -> void: Sfx.play("ui_deny", null, -6.0)))
		_idle.append(t)
		_idle_body.append(body)


## Vergebene Turbinen verschwinden vom Platz; dort steht dann der echte Anhänger.
func show_bays(units: Dictionary) -> void:
	for n in _idle.size():
		var free := not units.has(StringName("turbine_%d" % (n + 1)))
		if _idle[n].visible == free:
			continue
		_idle[n].visible = free
		_idle_body[n].process_mode = Node.PROCESS_MODE_INHERIT if free else Node.PROCESS_MODE_DISABLED


func _process(delta: float) -> void:
	_t -= delta
	if _t > 0.0:
		return
	_t = 0.5
	var night: bool = sync.world.day_night.is_night()
	for l in _lights:
		l.visible = night
