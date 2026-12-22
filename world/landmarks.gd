class_name Landmarks
extends Node3D
## Wahrzeichen und Ausstattung der Karte: Rathaus, Leuchtturm, Windräder, Felsbogen,
## Tankstelle, Solarfeld, Sprungrampe „Park & Fly“, Laternen, Bänke, Werbetafeln, abgesteckte
## Bauplätze, dazu Stausee, Teich und Wasserfall. Wo etwas steht, sagt TownPlan (Parzellen der
## Arten in SOLIDS) bzw. die Listen hier; die Modelle kommen aus town.glb (build_town.py).
## Reine Kulisse mit einfacher Kollision, auf jedem Rechner gleich, nichts wird übertragen.

const FILE := "town.glb"
## Parzellenart → [Teil im Modell, Kollision als Quader [Mitte, Größe]]
const SOLIDS := {
	&"townhall": [&"TownHall", [[Vector3(0, 5.0, 0), Vector3(25, 10, 14.6)], [Vector3(0, 14, -0.5), Vector3(6.5, 20, 6.5)], [Vector3(0, 0.4, 0), Vector3(27, 0.8, 17)], [Vector3(0, 0.2, 9.4), Vector3(11, 0.4, 2.0)]]],
	&"fountain": [&"Fountain", [[Vector3(0, 0.31, 0), Vector3(5.6, 0.62, 5.6)], [Vector3(0, 2, 0), Vector3(1, 4, 1)]]],
	&"pavilion": [&"Pavilion", [[Vector3(0, 0.18, 0), Vector3(7, 0.36, 7)]]],
	&"lighthouse": [&"Lighthouse", [[Vector3(0, 9, 0), Vector3(4.8, 18, 4.8)], [Vector3(0, 0.55, 0), Vector3(7.4, 1.1, 7.4)]]],
	&"turbine": [&"TurbineTower", [[Vector3(0, 8, 0), Vector3(2.6, 16, 2.6)]]],
	&"gas_station": [&"GasStation", [[Vector3(0, 1.9, -6.6), Vector3(12, 3.8, 5.4)], [Vector3(-4, 1.1, 4), Vector3(1.5, 2.2, 6.2)], [Vector3(4, 1.1, 4), Vector3(1.5, 2.2, 6.2)], [Vector3(-6.8, 3.4, 8.6), Vector3(0.5, 6.8, 0.5)]]],
	&"arch": [&"RockArch", [[Vector3(-13, 4, 0), Vector3(7.6, 10, 8)], [Vector3(13, 4, 0), Vector3(7.6, 10, 8)], [Vector3(0, 11.8, 0), Vector3(18, 4, 6)]]],
	&"park_fly": [&"ParkFly", []],
}
const SIGN_POLE := Color("8c8aa0")
const ROTOR_SPEED := 0.55       ## rad/s
const BEAM_SPEED := 0.7
const STRIDE := Vector2(6.4, 6.0)     ## Raster des Solarfelds

## Werbetafeln: {pos, yaw (Blickrichtung +Z), text}. Texte über tr().
const BILLBOARDS := [
	{"pos": Vector2(-128, 4), "yaw": 60.0, "text": "THE CLOUD IS JUST\nSOMEONE ELSE'S GARAGE"},
	{"pos": Vector2(196, 2), "yaw": -120.0, "text": "VALLEY COUNTY\nPopulation: 4,096"},
	{"pos": Vector2(250, -198), "yaw": -125.0, "text": "DESERT AHEAD\nCooling not included"},
	{"pos": Vector2(-452, -146), "yaw": 170.0, "text": "INDUSTRIAL PARK\nNow with 100% more megawatts"},
	{"pos": Vector2(282, 418), "yaw": -165.0, "text": "HARBOR SEAFOOD\nFresh from the pipeline"},
	{"pos": Vector2(-540, 118), "yaw": 100.0, "text": "NO SIGNAL\nfor the next 1.1 km. Enjoy."},
	{"pos": Vector2(716, 60), "yaw": 95.0, "text": "GRADIENT DESCENT\nUse low gear"},
]
## Kleine Schilder am Straßenrand: {pos, yaw, text}
const SIGNS := [
	{"pos": Vector2(33.4, 31.0), "yaw": 180.0, "text": "EASY STREET\nIt isn't."},
	{"pos": Vector2(-78.0, 193.0), "yaw": 90.0, "text": "SNAKE LANE\nServers: hold on tight"},
	{"pos": Vector2(79.0, 158.0), "yaw": 0.0, "text": "PARK & FLY\nLong-term parking only"},
	{"pos": Vector2(277.0, -224.0), "yaw": 30.0, "text": "RATTLESNAKE TRAIL\nVoids all warranties"},
	{"pos": Vector2(-147.0, -400.0), "yaw": 0.0, "text": "MEMORY LEAK DAM\nReboot daily"},
	{"pos": Vector2(43.5, 256.0), "yaw": 180.0, "text": "SCENIC OVERLOOK\nLatency: 4 ms"},
	{"pos": Vector2(-2.6, 24.6), "yaw": 180.0, "text": "THE HUNDRED STEPS\n120, actually"},
]
const LANTERN_ROWS := [        ## von, bis (x/z), Abstand
	[Vector2(-50, 195.2), Vector2(96, 195.2), 18.0], [Vector2(-22, 206), Vector2(26, 206), 12.0],
	[Vector2(-22, 226), Vector2(-22, 226), 12.0], [Vector2(26, 226), Vector2(26, 226), 12.0],
	[Vector2(-50, 79.2), Vector2(96, 79.2), 24.0], [Vector2(-50, 137.2), Vector2(96, 137.2), 24.0],
	[Vector2(-40, 259.5), Vector2(66, 259.5), 15.0], [Vector2(44, -34), Vector2(88, -34), 14.0],
]
const WALK_ROOM := 0.85            ## Abstand der Parklaternen von den Wegen der Bewohner
const LANTERN_ROOM := 0.8        ## Abstand zu Hauswänden
const LANTERN_GLASS := 3.4       ## Höhe der Lampe über dem Fuß
const PANE_DAY := Color("8cb0cc")   ## Rathausfenster, hinter denen abends Licht brennt: am Tag wie die anderen …
const PANE_NIGHT := Color("ffd88c") ## … und nachts warm
const PANE_GLOW := 1.1
const BENCHES := [             ## x, z, Blickrichtung
	Vector3(-16, 257.5, 0), Vector3(14, 257.5, 0), Vector3(36, 257.5, 0), Vector3(-6, 206.6, 0), Vector3(12, 224.6, 180),
	Vector3(58, -37, 180), Vector3(72, -36, 180), Vector3(86, -48, -90), Vector3(-20, 62.6, 180), Vector3(44, 62.6, 180),
	Vector3(-20, 178.6, 180), Vector3(52, 178.6, 180),
]
const TELESCOPES := [Vector3(41, 259.6, 180), Vector3(56, 259.6, 180), Vector3(-4, 177.6, 0)]

var layout: ValleyLayout
var town: TownPlan
var clock: DayClock             ## Uhrzeit für Turmuhr und Leuchtfeuer (null = steht)
var plots := {}                 ## Bauplatz → Knoten der Absteckung; sie verschwindet, sobald dort gebaut wird
var _rotors: Array[Node3D] = []
var _beam: Node3D
var _hands: Array[Node3D] = []       ## abwechselnd Stunden- und Minutenzeiger
var _lamps: Array[OmniLight3D] = []  ## Licht der Parklaternen, brennt wie das der Straßenlaternen
var _pane: StandardMaterial3D        ## Scheiben der Rathausfenster mit Licht, dazu Oberlicht und Wandleuchten
var _model: Node3D
var _parts := {}                     ## Teil → Mesh mit zusammengelegten Farben


func _init(valley: ValleyLayout, plan: TownPlan, time: DayClock = null) -> void:
	layout = valley
	town = plan
	clock = time
	name = "Wahrzeichen"


func _ready() -> void:
	_model = ModelLib.scene(FILE)
	if _model:
		for lot in town.lots:
			if SOLIDS.has(lot.kind):
				_place(lot)
			elif lot.kind == &"solar_field":
				_solar(lot)
		_lanterns()
		var benches: Array[Transform3D] = []
		for b: Vector3 in BENCHES:
			benches.append(_on_ground(Vector2(b.x, b.y), deg_to_rad(b.z)))
		_scatter(&"Bench", benches)
		for t: Vector3 in TELESCOPES:
			var scope := _part(&"Telescope")
			scope.transform = _on_ground(Vector2(t.x, t.y), deg_to_rad(t.z) + PI)
			add_child(scope)
		for b: Dictionary in BILLBOARDS:
			_billboard(b)
		_model.queue_free()
	for s: Dictionary in SIGNS:
		_sign(s)
	for p in TownPlan.PLOTS:
		_plot(p)
	for p: Dictionary in ValleyLayout.POOLS:
		_pool(p)
	_waterfall()


func _process(delta: float) -> void:
	for i in _rotors.size():
		_rotors[i].rotate_object_local(Vector3.BACK, -delta * ROTOR_SPEED * (1.0 + 0.13 * (i % 3)))
	if clock == null:
		return
	var lit := Street.lamps_on(clock.hours)
	if not _lamps.is_empty() and _lamps[0].visible != lit:
		for l in _lamps:
			l.visible = lit
	if _pane:
		_pane.emission_energy_multiplier = PANE_GLOW if lit else 0.0
		_pane.albedo_color = Palette.natural(PANE_NIGHT if lit else PANE_DAY)
	if _beam:
		_beam.visible = clock.is_night()
		_beam.rotate_y(delta * BEAM_SPEED)
	for i in _hands.size():
		var turn := clock.hours / 12.0 if i % 2 == 0 else fposmod(clock.hours, 1.0)
		_hands[i].rotation.z = -turn * TAU


# --- Modelle aus town.glb ---------------------------------------------------------------------

func _part(part: StringName) -> MeshInstance3D:
	var src := _model.find_child(part, true, false) as MeshInstance3D
	var mi := MeshInstance3D.new()
	mi.name = part
	if not _parts.has(part):
		var mats: Array[Material] = []
		for i in src.mesh.get_surface_count():
			var mat := src.get_active_material(i)
			# Das Glas der Parklaternen und die Rathausfenster leuchten nur nachts
			if part == &"Lantern" and mat == ModelLib.material("light"):
				mat = PorchLights.glass()
			elif part == &"TownHall" and mat == ModelLib.material("window"):
				mat = _night_pane()
			mats.append(mat)
		_parts[part] = SolidBuilder.merged(src.mesh, mats)
	mi.mesh = _parts[part]
	return mi


func _on_ground(p: Vector2, yaw: float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, yaw), Vector3(p.x, layout.height(p.x, p.y), p.y))


func _place(lot: Dictionary) -> void:
	var info: Array = SOLIDS[lot.kind]
	var mi := _part(info[0])
	mi.transform = Transform3D(Basis(Vector3.UP, float(lot.yaw)), Vector3(lot.pos.x, float(lot.height), lot.pos.y))
	add_child(mi)
	var body := StaticBody3D.new()
	body.collision_layer = SolidBuilder.LAYER
	body.collision_mask = 0
	for box: Array in info[1]:
		var c := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = box[1]
		c.shape = shape
		c.position = box[0]
		body.add_child(c)
	mi.add_child(body)
	match lot.kind:
		&"townhall":
			_town_hall(mi)
		&"turbine":
			var rotor := _part(&"TurbineRotor")
			rotor.position = Vector3(0, 34.2, 2.2)
			rotor.rotation.z = _rotors.size() * 1.3
			mi.add_child(rotor)
			_rotors.append(rotor)
		&"lighthouse":
			_light(mi)
		&"gas_station":
			_text(mi, "CHARGE & GO\nkWh 0.42\nTokens ask inside", Vector3(-6.8, 5.6, 8.87), 40, Palette.INK)
		&"park_fly":
			# Fahrbahn der Rampe als Dreiecke: glatt, sonst bliebe der Van an der Kante hängen
			var c := CollisionShape3D.new()
			c.shape = mi.mesh.create_trimesh_shape()
			body.add_child(c)


## Scheibe, hinter der erst im Dunkeln Licht brennt (_process schaltet um).
func _night_pane() -> StandardMaterial3D:
	if _pane == null:
		_pane = StandardMaterial3D.new()
		_pane.roughness = 0.5
		_pane.albedo_color = Palette.natural(PANE_DAY)
		_pane.emission_enabled = true
		_pane.emission = PANE_NIGHT
		_pane.emission_energy_multiplier = 0.0
	return _pane


## Rathaus: Uhrzeiger, Inschrift am Gebälk, Sprechzeiten neben der Tür und Licht unter dem Portikus.
func _town_hall(mi: Node3D) -> void:
	_clock_hands(mi)
	_text(mi, "TOWN HALL", Vector3(0, 8.35, 9.52), 120, Palette.INK)
	_text(mi, "OPENING HOURS\nTue 10:00 - 10:15\nplease queue\nin the cloud", Vector3(1.95, 2.45, 6.89), 14, Palette.WHITE)
	var l := OmniLight3D.new()
	l.light_color = PANE_NIGHT
	l.light_energy = 1.4
	l.omni_range = 9.0
	l.shadow_enabled = false
	l.position = Vector3(0, 3.6, 8.0)
	l.visible = false
	l.distance_fade_enabled = true
	l.distance_fade_begin = 60.0
	l.distance_fade_length = 20.0
	mi.add_child(l)
	_lamps.append(l)


## Zeiger auf allen vier Seiten des Uhrturms.
func _clock_hands(hall: Node3D) -> void:
	for k in 4:
		var face := Node3D.new()
		face.position = Vector3(0, 16.6, -0.5)
		face.rotation.y = k * PI * 0.5
		hall.add_child(face)
		for hand: Vector2 in [Vector2(0.2, 0.95), Vector2(0.13, 1.5)]:
			var pivot := Node3D.new()
			pivot.position.z = 3.3
			face.add_child(pivot)
			pivot.add_child(Shapes.at(Shapes.box(Vector3(hand.x, hand.y, 0.05), Palette.INK, 0.02), Vector3(0, hand.y * 0.42, 0)))
			_hands.append(pivot)


## Leuchtfeuer: Lampe und zwei Lichtkegel, die nachts kreisen.
func _light(tower: Node3D) -> void:
	_beam = Node3D.new()
	_beam.position.y = 18.8
	_beam.visible = false
	tower.add_child(_beam)
	_beam.add_child(_part(&"LighthouseLamp"))
	# Lichtkegel, der nach außen verblasst (UV.y der Zylinderwand läuft von 0 bis 0,5)
	var fade := Gradient.new()
	fade.set_color(0, Color(1.0, 0.93, 0.7, 0.2))
	fade.set_color(1, Color(1.0, 0.93, 0.7, 0.0))
	var tex := GradientTexture2D.new()
	tex.gradient = fade
	tex.width = 4
	tex.height = 64
	tex.fill_from = Vector2.ZERO
	tex.fill_to = Vector2(0.0, 0.48)
	var light := StandardMaterial3D.new()
	light.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	light.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	light.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	light.cull_mode = BaseMaterial3D.CULL_DISABLED
	light.disable_fog = true
	light.albedo_texture = tex
	for dir: float in [-1.0, 1.0]:
		var cone := MeshInstance3D.new()
		var mesh := CylinderMesh.new()
		mesh.top_radius = 0.5
		mesh.bottom_radius = 7.0
		mesh.height = 90.0
		mesh.radial_segments = 20
		mesh.cap_bottom = false
		mesh.cap_top = false
		cone.mesh = mesh
		cone.material_override = light
		cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		cone.rotation.x = -PI * 0.5 * dir
		cone.position.z = 46.0 * dir
		_beam.add_child(cone)


## Viele gleiche Teile in einer MultiMesh.
func _scatter(part: StringName, places: Array[Transform3D]) -> void:
	var src := _part(part)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = src.mesh
	mm.instance_count = places.size()
	for i in places.size():
		mm.set_instance_transform(i, places[i])
		BreakMark.instance(BreakMark.piece("town.glb", part, places[i]), mm, i, places[i], Transform3D())
	var node := MultiMeshInstance3D.new()
	node.name = part
	node.multimesh = mm
	add_child(node)
	src.free()


func _solar(lot: Dictionary) -> void:
	var rect := TownPlan.footprint(lot)
	var list: Array[Transform3D] = []
	var solids := SolidBuilder.new()
	var z := rect.position.y + 3.0
	while z < rect.end.y - 1.0:
		var x := rect.position.x + 3.2
		while x < rect.end.x - 2.0:
			list.append(Transform3D(Basis.IDENTITY, Vector3(x, lot.height, z)))
			x += STRIDE.x
		solids.bumper(Vector3(rect.get_center().x, lot.height + 1.0, z), Vector3(rect.size.x - 2.0, 2.0, 1.4))
		z += STRIDE.y
	_scatter(&"SolarPanel", list)
	add_child(solids.build("Solarfeld"))


func _lanterns() -> void:
	var list: Array[Transform3D] = []
	for p in lantern_spots(town):
		list.append(_on_ground(p, 0.0))
	_scatter(&"Lantern", list)
	if DisplayServer.get_name() == "headless":
		return
	for xf in list:
		var l := OmniLight3D.new()
		l.position = xf.origin + Vector3.UP * LANTERN_GLASS
		l.light_color = Street.LAMP_COLOR
		l.light_energy = 2.2
		l.omni_range = 9.0
		l.omni_attenuation = 1.1
		l.light_specular = 0.2
		l.distance_fade_enabled = true
		l.distance_fade_begin = 80.0
		l.distance_fade_length = 30.0
		l.visible = false
		add_child(l)
		_lamps.append(l)


## Fußpunkte der Parklaternen. Steht an ihrem Platz ein Haus, rückt die Laterne in der Reihe weiter.
static func lantern_spots(plan: TownPlan) -> Array[Vector2]:
	var out: Array[Vector2] = []
	var masts := _corner_masts(plan)
	for row: Array in LANTERN_ROWS:
		var from: Vector2 = row[0]
		var to: Vector2 = row[1]
		var n := maxi(0, roundi(from.distance_to(to) / float(row[2])))
		for i in n + 1:
			for shift: float in [0.0, -1.0, 1.0, -2.0, 2.0, -3.0, 3.0]:
				var p := from.lerp(to, float(i) / maxi(n, 1)) + from.direction_to(to) * shift
				if _lantern_fits(plan, p, masts):
					out.append(p)
					break
	return out


## Masten der Straßenschilder an den Kreuzungen (RoadBuilder).
static func _corner_masts(plan: TownPlan) -> Array[Vector2]:
	var out: Array[Vector2] = []
	var crossings := plan.layout.roads.junctions
	for ji in crossings.size():
		if crossings[ji].link:
			out.append(RoadBuilder.link_post(plan.layout.roads, crossings[ji]))
		else:
			for road: int in crossings[ji].roads:
				if road != crossings[ji].host:
					out.append(plan.junctions.corner_post(ji, road))
	return out


static func _lantern_fits(plan: TownPlan, p: Vector2, masts: Array[Vector2]) -> bool:
	if masts.any(func(m: Vector2) -> bool: return m.distance_to(p) < 1.5):
		return false
	if plan.layout.roads.on_road(p.x, p.y, 0.4) or absf(p.x - RoadStructures.STEPS_X) <= 2.0 or TownPlan.JUMP.has_point(p):
		return false
	if StoryPlan.of(plan).on_walk(plan, p, WALK_ROOM):
		return false
	return not plan.lots.any(func(lot: Dictionary) -> bool: return TownPlan.footprint(lot).grow(LANTERN_ROOM).has_point(p))


## Plätze, die Laternen, Bänke, Fernrohre und Schilder belegen (x, z, Radius), für DecorSpots.
static func taken(plan: TownPlan) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for p in lantern_spots(plan):
		out.append(Vector3(p.x, p.y, 0.5))
	for b: Vector3 in BENCHES:
		out.append(Vector3(b.x, b.y, 1.4))
	for t: Vector3 in TELESCOPES:
		out.append(Vector3(t.x, t.y, 0.9))
	for s: Dictionary in SIGNS:
		out.append(Vector3(s.pos.x, s.pos.y, 1.3))
	for b: Dictionary in BILLBOARDS:
		out.append(Vector3(b.pos.x, b.pos.y, 3.5))
	return out


# --- Schilder und Bauplätze -------------------------------------------------------------------

func _billboard(b: Dictionary) -> void:
	var mi := _part(&"Billboard")
	mi.transform = _on_ground(b.pos, deg_to_rad(b.yaw))
	add_child(mi)
	_text(mi, b.text, Vector3(0, 4.0, 0.14), 110, Palette.INK)
	var solids := SolidBuilder.new()
	for x: float in [-3.0, 3.0]:
		solids.bumper(Vector3(x, 2.5, -0.2), Vector3(0.4, 5.0, 0.4))
	mi.add_child(solids.build("Anstoss"))


func _sign(s: Dictionary) -> void:
	var post := Node3D.new()
	post.name = "Schild"
	post.transform = _on_ground(s.pos, deg_to_rad(s.yaw))
	add_child(post)
	for x: float in [-0.7, 0.7]:
		post.add_child(Shapes.at(Shapes.cylinder(0.045, 1.9, SIGN_POLE), Vector3(x, 0.95, 0)))
	post.add_child(Shapes.at(Shapes.box(Vector3(2.3, 0.85, 0.06), Palette.VAN_TRIM, 0.05), Vector3(0, 1.55, 0.03)))
	_text(post, s.text, Vector3(0, 1.55, 0.07), 36, Palette.INK)
	RoadBuilder.limit_sight(post)


func _text(parent: Node3D, text: String, at: Vector3, size: int, color: Color) -> void:
	var l := Shapes.label(tr(text), size, color)
	l.double_sided = false
	l.outline_size = 0
	l.position = at
	parent.add_child(l)


## Abgesteckter Bauplatz: Pflöcke mit Schnur, Schild an der Zufahrt.
func _plot(p: Dictionary) -> void:
	var before := get_child_count()
	var r := TownPlan.plot_rect(p).grow(-0.5)
	var b := SolidBuilder.new()
	var corners := [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]
	for i in 4:
		var a: Vector2 = corners[i]
		var c: Vector2 = corners[(i + 1) % 4]
		var n := maxi(2, roundi(a.distance_to(c) / 9.0))
		for k in n:
			var q := a.lerp(c, float(k) / n)
			var q2 := a.lerp(c, float(k + 1) / n)
			var foot := Vector3(q.x, layout.height(q.x, q.y), q.y)
			var next := Vector3(q2.x, layout.height(q2.x, q2.y), q2.y)
			b.rod(foot - Vector3.UP * 0.2, foot + Vector3.UP * 0.75, 0.05, Palette.WOOD, 6)
			b.box(foot + Vector3.UP * 0.7, Vector3(0.13, 0.14, 0.13), RoadStructures.CORAL, Basis.IDENTITY, false)
			b.rod(foot + Vector3.UP * 0.62, next + Vector3.UP * 0.62, 0.015, Palette.WHITE, 4)
	add_child(b.build("Bauplatz_%s" % p.id))
	var to := (Vector2(p.access) - Vector2(p.center)).normalized()
	var edge := Vector2(p.center) + Vector2(to.x * p.size.x, to.y * p.size.y) * 0.5 + to.orthogonal() * 5.0
	_sign({"pos": edge, "yaw": rad_to_deg(atan2(to.x, to.y)), "text": "%s\n%s" % [tr(p.name), tr("Reserved for growth")]})
	plots[p.id] = get_children().slice(before)


# --- Wasser abseits von See und Fluss ---------------------------------------------------------

## Stausee und Teich mit eigenem Spiegel (gleiches Material wie der See).
func _pool(p: Dictionary) -> void:
	const CELL := 4.0
	var c: Vector2 = p.center
	var r: Vector2 = Vector2(p.radius) + Vector2.ONE * 16.0
	var level: float = p.level
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	var limit := float(ValleyLayout.DAM.from.y) if p.has("wall") else INF      # nur bis in die Mauer hinein
	var z := c.y - r.y
	while z < minf(c.y + r.y, limit):
		var x := c.x - r.x
		while x < c.x + r.x:
			var low := INF
			for q: Vector2 in [Vector2(0, 0), Vector2(CELL, 0), Vector2(CELL, CELL), Vector2(0, CELL)]:
				if layout.pool_weight(p, x + q.x, z + q.y) > 0.0:
					low = minf(low, layout.height(x + q.x, z + q.y))
			if low < level:
				var z1 := minf(z + CELL, limit)
				for v: Vector2 in [Vector2(x, z), Vector2(x + CELL, z), Vector2(x + CELL, z1), Vector2(x, z), Vector2(x + CELL, z1), Vector2(x, z1)]:
					st.add_vertex(Vector3(v.x, level, v.y))
			x += CELL
		z += CELL
	st.index()
	var mi := MeshInstance3D.new()
	mi.name = "Wasser_%s" % p.id
	mi.mesh = st.commit()
	mi.material_override = Water.make_material()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


## Überlauf der Staumauer: drei Wasserbahnen den schrägen Rücken hinunter in den Fluss.
func _waterfall() -> void:
	const OPENINGS := [-246.0, -230.0, -214.0]
	var d: Dictionary = ValleyLayout.DAM
	var z: float = d.from.y + float(d.width) * 0.5
	var crest: float = d.crest
	var b := SolidBuilder.new()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for x: float in OPENINGS:
		b.box(Vector3(x, crest - 2.6, z + 1.3), Vector3(9.0, 2.8, 2.2), RoadStructures.CONCRETE_DARK, Basis.IDENTITY, false)
		b.box(Vector3(x, crest - 1.1, z + 1.4), Vector3(9.8, 0.5, 2.8), RoadStructures.COPING, Basis.IDENTITY, false)
		var last := Vector3(0, crest - 1.7, z + 2.5)
		for k in range(1, 9):
			var drop := (crest - 1.7 + 2.2) * k / 8.0
			var next := Vector3(0, crest - 1.7 - drop, z + 2.6 + drop * 0.46)
			var half := 3.6 + k * 0.12
			var v0 := (k - 1) / 8.0
			var v1 := k / 8.0
			for v: Array in [[-half, last, v0, 0.0], [half, last, v0, 1.0], [half, next, v1, 1.0], [-half, last, v0, 0.0], [half, next, v1, 1.0], [-half, next, v1, 0.0]]:
				st.set_uv(Vector2(v[3], v[2]))
				st.set_normal(Vector3(0, 0.4, 0.9))
				st.add_vertex(Vector3(x + v[0], v[1].y, v[1].z))
			last = next
	add_child(b.build("Ueberlauf"))
	var mi := MeshInstance3D.new()
	mi.name = "Wasserfall"
	mi.mesh = st.commit()
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://world/waterfall.gdshader")
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
