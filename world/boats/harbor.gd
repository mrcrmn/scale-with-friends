class_name Harbor
extends Node3D
## Die Anlegestellen in der Welt: zeichnet HarborPlan (je Steg ein verschmolzenes Netz), stellt Kollision,
## Schrift, Abnutzung und Lampen dazu, spannt die Leinen der Boote, setzt den Hafenmeister ins Büro und meldet
## die Leitern, an denen Schwimmer herauskommen. Alles hier ist auf jedem Rechner gleich; im Netz läuft nichts.

const SEEN := 420.0
const NIGHT := Color("ffcf8f")
const CLOTH := preload("res://world/boats/pennant.gdshader")

var world: Node
var docks: Array[Dictionary] = []
var _glow: Array[StandardMaterial3D] = []
var _lights: Array[OmniLight3D] = []
var _power := PackedFloat32Array()
var _ropes: Array = []                   ## je Boot zwei Leinen
var _keeper: Sailor
var _seat: Node3D
var _wait := 0.0
var _lit := -1.0


func _init(w: Node) -> void:
	world = w
	name = "Anleger"


func _ready() -> void:
	docks = HarborPlan.docks(world.valley.height)
	BlobSwim.ladders.clear()
	for d in docks:
		_build(d)
	for i in world.boats.boats.size():
		_ropes.append([_rope(), _rope()])


func _exit_tree() -> void:
	BlobSwim.ladders.clear()


func _rope() -> Mooring:
	var m := Mooring.new()
	m.visible = false
	add_child(m)
	return m


func _build(d: Dictionary) -> void:
	var root := Node3D.new()
	root.name = "Steg_%s" % d.id
	add_child(root)
	root.position = d.mid
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	root.add_child(body)
	for s: Array in d.solids:
		var col := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = s[1]
		col.shape = box
		col.transform = Transform3D(Basis(), -d.mid) * (s[0] as Transform3D)
		body.add_child(col)
	for l: Array in d.ladders:
		BlobSwim.ladders.append([l[0], l[1]])
	if Args.is_headless():
		return
	_draw(root, d.parts, d.mid, false)
	var glows := []
	for xf: Transform3D in d.lamps:
		glows.append({"file": HarborPlan.FILE, "model": &"DockGlow", "xf": xf, "tint": Color.WHITE})
		_light(root, xf * Vector3(0, 0.95, 0) - d.mid, 0.55, 3.4, 26.0)
	for xf: Transform3D in d.posts:
		glows.append({"file": HarborPlan.FILE, "model": &"PostGlow", "xf": xf, "tint": Color.WHITE})
		_light(root, xf * Vector3(0, 2.95, -0.44) - d.mid, 1.8, 9.5, 60.0)
	for e: Dictionary in d.live:
		match e.kind:
			&"office":
				glows.append({"file": HarborPlan.FILE, "model": &"OfficeGlow", "xf": e.xf, "tint": Color.WHITE})
				_light(root, e.xf * Vector3(0, 2.3, -1.6) - d.mid, 1.4, 6.0, 45.0)
				_light(root, e.xf * Vector3(0, 2.2, 0.1) - d.mid, 0.7, 3.2, 40.0)
				_seat_keeper(root, Transform3D(Basis(), -d.mid) * e.xf)
			&"flag":
				_flag(root, Transform3D(Basis(), -d.mid) * e.xf, e.color)
			&"plate":
				var plate := Shapes.box(e.size, Palette.CONCRETE.lightened(0.05), 0.03)
				plate.transform = Transform3D(Basis(), -d.mid) * e.xf
				root.add_child(plate)
	_draw(root, glows, d.mid, true)
	if not d.ladders.is_empty():
		root.add_child(_ladders(d.ladders, d.mid))
	for t: Dictionary in d.texts:
		_write(root, t, d.mid)
	for e: Array in d.wear:
		var at: Array = e.duplicate()
		at[1] = (e[1] as Vector3) - d.mid
		Wear.add_all(root, [at])


func _draw(root: Node3D, items: Array, mid: Vector3, glow: bool) -> void:
	if items.is_empty():
		return
	var mi := MeshInstance3D.new()
	mi.mesh = MergedMesh.build(items, mid)
	mi.visibility_range_end = SEEN * (0.7 if glow else 1.0)
	if glow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for i in mi.mesh.get_surface_count():
			var m := mi.mesh.surface_get_material(i) as StandardMaterial3D
			if m and m.emission_enabled:
				m = m.duplicate()
				mi.set_surface_override_material(i, m)
				_glow.append(m)
	root.add_child(mi)


func _light(root: Node3D, at: Vector3, power: float, reach: float, seen: float) -> void:
	var l := OmniLight3D.new()
	l.position = at
	l.light_color = NIGHT
	l.omni_range = reach
	l.omni_attenuation = 1.3
	l.light_specular = 0.3
	l.distance_fade_enabled = true
	l.distance_fade_begin = seen
	l.distance_fade_length = 12.0
	l.visible = false
	root.add_child(l)
	_lights.append(l)
	_power.append(power)


func _write(root: Node3D, t: Dictionary, mid: Vector3) -> void:
	var text := tr(t.text)
	var l := Shapes.label(text, 64, t.color)
	l.outline_size = 0
	l.double_sided = false
	l.shaded = t.color != HarborPlan.LCD
	l.pixel_size = float(t.height) / 64.0
	var wide := l.font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 64).x * l.pixel_size if l.font else 0.0
	if wide > t.width:
		l.pixel_size *= float(t.width) / wide
	l.visibility_range_end = clampf(float(t.height) * 420.0, 16.0, 90.0)
	l.transform = Transform3D(Basis(), -mid) * (t.xf as Transform3D)
	root.add_child(l)


## Eisenleitern an Kai und Mole, ein Netz für alle.
func _ladders(list: Array, mid: Vector3) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var box := BoxMesh.new()
	box.size = Vector3.ONE
	for l: Array in list:
		var foot: Vector3 = l[0]
		var out: Vector3 = l[2]
		var top := HarborPlan.QUAY + 0.75
		var side := out.cross(Vector3.UP)
		var turn := Basis(side, Vector3.UP, side.cross(Vector3.UP))
		var low := foot.y - 0.3
		for s: float in [-0.21, 0.21]:
			st.append_from(box, 0, Transform3D(turn.scaled_local(Vector3(0.05, top - low, 0.05)), Vector3(foot.x, (top + low) * 0.5, foot.z) + side * s - mid))
		var y := low + 0.15
		while y < HarborPlan.QUAY:
			st.append_from(box, 0, Transform3D(turn.scaled_local(Vector3(0.42, 0.035, 0.035)), Vector3(foot.x, y, foot.z) - mid))
			y += 0.30
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = Palette.mat(Color("e8b53a"))
	mi.visibility_range_end = 160.0
	return mi


func _flag(root: Node3D, xf: Transform3D, color: Color) -> void:
	var mi := ModelShelf.take(HarborPlan.FILE, &"FlagCloth")
	if mi == null:
		return
	mi.transform = xf
	var mat := ShaderMaterial.new()
	mat.shader = CLOTH
	mat.set_shader_parameter(&"color", Palette.natural(color))
	mat.set_shader_parameter(&"root", 0.05)
	mi.material_override = mat
	mi.visibility_range_end = 220.0
	root.add_child(mi)


## Skipper Moore hinter der Theke. Ansprechen geht über TalkSpot, das Modell steht nur da, wenn jemand nah ist.
func _seat_keeper(root: Node3D, office: Transform3D) -> void:
	_seat = Node3D.new()
	_seat.transform = office * Transform3D(Basis(), Vector3(0.05, 0.64, -0.42))
	root.add_child(_seat)
	var spot := TalkSpot.new(&"marina", "marina", 0, Vector3(1.6, 1.5, 0.9))
	_seat.add_child(spot)
	_keeper = Sailor.new(&"keeper", Color("e2a65b"), &"captain", 5)
	_keeper.spot = spot


func _process(dt: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam and _keeper:
		var far := cam.global_position.distance_to(_seat.global_position)
		if _keeper.model == null and far < 42.0:
			_keeper.enter(_seat, Transform3D())
		elif _keeper.model and far > 50.0:
			_keeper.leave()
		if _keeper.model:
			_keeper.step(dt, {})
	_tie(cam)
	_wait -= dt
	if _wait > 0.0:
		return
	_wait = 0.5
	var h := BoatLights.hours(self)
	var level := 1.0 if h > Traffic.LIGHTS_FROM or h < Traffic.LIGHTS_TO else 0.0
	if level == _lit:
		return
	_lit = level
	for m in _glow:
		m.emission_energy_multiplier = lerpf(0.35, 4.5, level)
	for i in _lights.size():
		_lights[i].visible = level > 0.0
		_lights[i].light_energy = _power[i] * level


## Leinen: gespannt, solange das Boot an seinem Platz ruht.
func _tie(cam: Camera3D) -> void:
	for i in _ropes.size():
		var b: Boat = world.boats.boats[i]
		var berth: Dictionary = world.boats.berths[i]
		var home: Vector3 = berth.xf.origin
		var near := cam != null and cam.global_position.distance_squared_to(home) < Mooring.SEEN * Mooring.SEEN
		var tied := near and b.resting and b.global_position.distance_to(home) < 1.6 and (-b.global_basis.z).dot(-(berth.xf as Transform3D).basis.z) > 0.7
		var cleats: Array = HarborPlan.CLEATS[b.tune.id]
		for k in 2:
			var rope: Mooring = _ropes[i][k]
			if rope.visible != tied:
				rope.visible = tied
				if k == 0 and cam and cam.global_position.distance_to(home) < 14.0:
					Sfx.play("rope", home, -8.0)
			if tied:
				rope.span(berth.ties[k], b.deck_smooth() * (cleats[k] as Vector3), 0.16 if k == 0 else 0.12)
