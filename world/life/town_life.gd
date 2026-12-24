class_name TownLife
extends Node3D
## Zeichnet, was StoryPlan über die Bewohner weiß: Fassadenteile und Schilder je Haus, Rauch aus den
## Schornsteinen, Proteste gegen das Brummen der Garage, die Fenster von Nr. 42 und die Bewohner
## selbst. Stellt den Fenstern jede Bildrunde die Uhr. Reine Kulisse: Alles folgt aus Seed, Spieluhr
## und Nachbarschaftsstufe, deshalb sehen alle dasselbe, ohne dass etwas übertragen wird.

const FAR := 170.0
const NEAR := 55.0               ## Sichtweite von Kleinkram wie Klingel und Türschild
const READ := 32.0               ## Sichtweite kleiner Schrift
const SMALL: Array[StringName] = [&"nameplate", &"door_card", &"watch_camera", &"papers", &"cat_sit", &"cat_loaf", &"no_board", &"directory"]
## Liegt flach auf Wand oder Dach oder ist zu dünn für einen Schatten
const FLAT: Array[StringName] = [&"ivy", &"ivy_window", &"roof_patch", &"roof_tarp", &"roof_solar", &"fairy_lights", &"tv_antenna", &"antenna_farm", &"tesla",
	&"weather_vane", &"rig_fans", &"mattress", &"sheet_rope", &"arrow_sign", &"old_sign", &"neon_bbq", &"ear_muffs", &"kite"]
const MEET := 42.0               ## bis hier sieht man Bewohner
const CLOSE := 16.0
const CROWD := 5                 ## so viele gleichzeitig
const AT_DOOR := 0.62            ## m vor der Haustür: Dort steht, wer herausgeklingelt wurde
const TO_DOOR := 0.6             ## s vom Klingeln, bis die Tür aufgeht
const STEP_OUT := 0.8            ## s über die Schwelle
const COOL := Vector2(17.0, 13.5)        ## Außentemperatur: ab hier rauchen die ersten, alle Schornsteine
const GARAGE_HOME := Vector3(-8.2, 0.0, -0.6)    ## Mitte von Nr. 42 (tools/blender/build_garage.py: HC, HD0, HD1)
## Fenster von Nr. 42: [Drehung, Abstand von der Mitte, Geschoss, x, y, Breite, Höhe]
const DORIS_PANES := [
	[0.0, 5.0, 0, -2.6, 0.95, 1.3, 1.3], [0.0, 5.0, 0, 2.4, 0.95, 1.3, 1.3],
	[0.0, 5.0, 1, -2.6, 3.45, 1.2, 1.25], [0.0, 5.0, 1, 0.0, 3.45, 1.2, 1.25], [0.0, 5.0, 1, 2.4, 3.45, 1.2, 1.25],
	[PI, 5.0, 0, -2.4, 0.95, 1.2, 1.3], [PI, 5.0, 0, 2.4, 0.95, 1.2, 1.3], [PI, 5.0, 1, -2.4, 3.45, 1.2, 1.25], [PI, 5.0, 1, 2.4, 3.45, 1.2, 1.25],
	[-PI * 0.5, 4.5, 0, -2.6, 0.95, 1.2, 1.3], [-PI * 0.5, 4.5, 0, 2.6, 0.95, 1.2, 1.3],
	[PI * 0.5, 4.5, 1, -2.2, 3.45, 1.2, 1.25], [PI * 0.5, 4.5, 1, 2.2, 3.45, 1.2, 1.25],
]

static var _neon: StandardMaterial3D

var plan: TownPlan
var stories: StoryPlan
var stage := 0
var clocks := TalkClock.new()            ## wer angesprochen wird, bleibt stehen
## Herausgeklingelte: Schlüssel → {"t": s seit dem Klingeln, "stay": so lange bleibt er, "back": s auf dem Rückweg}
var called := {}
var _people: Array[Dictionary] = []      ## {"house", "errands", "person", "look", "index", "upset", "door", "at", "node"}
var _doors := {}                         ## Haus → Node3D der offenen Tür
var _stages: Array[Dictionary] = []      ## {"node", "stage"}
var _lit: Array[MeshInstance3D] = []
var _smoke: ShaderMaterial
var _tick := 0.0
var _evening := false
var _near: Array[Dictionary] = []
var _frame := 0
var _day_night: DayNight
var _daylight := -1.0


func _init(town: TownPlan, story_plan: StoryPlan) -> void:
	plan = town
	stories = story_plan
	name = "Bewohner"
	add_to_group(&"town_life")


func _ready() -> void:
	_doris()
	var chimneys: Array[Dictionary] = []
	for lot in plan.of_kind(&"house"):
		var xf := house_transform(lot)
		var facade: FacadePlan = stories.facades[lot.id]
		_dress(facade.pieces, facade.texts, xf)
		for box in facade.solids:
			_block(xf, box)
		for s in facade.smoke:
			chimneys.append({"at": xf * (s.at as Vector3), "always": s.always, "seed": fposmod(float(int(lot.seed) % 997) / 997.0, 1.0)})
		_move_in(lot, facade, xf)
	for lot in plan.of_kind(&"office"):
		_directory(lot)
	PlantWind.forget()
	_draw_smoke(chimneys)
	Kit.set_life(&"window_table", stories.windows.texture())
	_apply_stage(_read_stage(), false)
	_set_clock()


static func house_transform(lot: Dictionary) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, float(lot.yaw)), Vector3(lot.pos.x, float(lot.height), lot.pos.y))


# --- Fassaden ---------------------------------------------------------------------------------

## Alle Stücke eines Hauses, je Stufe und Art zu einem Netz verschmolzen, dazu die Schrift.
func _dress(pieces: Array[Dictionary], texts: Array[Dictionary], xf: Transform3D) -> void:
	var roots := {}
	var tools := {}
	var windy := {}
	for p in pieces:
		var meshes := HomesDecor.baked(p.model, p.color, FacadePlan.FILE)
		var mark := BreakMark.piece(FacadePlan.FILE, p.model, xf * p.xf) if p.stage == 0 else null
		for kind: String in meshes:
			var key := "%d|%d|%s" % [p.stage, 2 if p.model in SMALL else 1 if p.model in FLAT else 0, kind]
			if not tools.has(key):
				tools[key] = SurfaceTool.new()
				(tools[key] as SurfaceTool).begin(Mesh.PRIMITIVE_TRIANGLES)
			BreakMark.append(tools[key], PlantWind.along_wall(meshes[kind], p.xf.basis, p.model, FacadePlan.FILE), 0, p.xf, mark)
			if kind == "solid" and PlantWind.moves(p.model, FacadePlan.FILE):
				windy[key] = true
	for key: String in tools:
		var mi := MeshInstance3D.new()
		mi.mesh = (tools[key] as SurfaceTool).commit()
		mi.material_override = PlantWind.material() if windy.has(key) else Kit.material("tint")
		BreakMark.seal(tools[key], mi.mesh, xf, mi.material_override)
		var group := key.get_slice("|", 1).to_int()
		var lit := key.ends_with("neon") or key.ends_with("glow")
		mi.visibility_range_end = NEAR if group == 2 else FAR
		mi.visibility_range_end_margin = DecorSet.FADE
		mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		if lit or group > 0:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if lit:
			_lit.append(mi)
		_root(roots, key.get_slice("|", 0).to_int(), xf).add_child(mi)
	for t in texts:
		var label := Shapes.label(t.text, fit(t.text, t.size, t.box), t.color)
		label.outline_size = 0
		label.double_sided = false
		label.transform = t.xf
		label.visibility_range_end = READ if t.size < 50 else READ * 2.5
		_root(roots, t.stage, xf).add_child(label)


## Größte Schrift bis size, mit der ein Text in box (Meter) passt; auch übersetzte Texte laufen so nicht
## über den Rand.
static func fit(text: String, size: int, box: Vector2) -> int:
	var at := ThemeDB.fallback_font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, -1, 64) * 0.004 / 64.0
	return clampi(floori(minf(box.x / maxf(at.x, 1e-5), box.y / maxf(at.y, 1e-5))), 6, size)


## Knoten eines Hauses je Nachbarschaftsstufe (0 = immer da).
func _root(roots: Dictionary, from_stage: int, xf: Transform3D) -> Node3D:
	if not roots.has(from_stage):
		var node := Node3D.new()
		node.transform = xf
		add_child(node)
		roots[from_stage] = node
		if from_stage > 0:
			node.visible = false
			_stages.append({"node": node, "stage": from_stage})
	return roots[from_stage]


func _block(xf: Transform3D, box: AABB) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = box.size
	col.shape = shape
	body.add_child(col)
	body.transform = xf * Transform3D(Basis(), box.get_center())
	add_child(body)


## Tafel mit den Mietern neben der Tür eines Bürohauses.
func _directory(lot: Dictionary) -> void:
	var names: Array = stories.tenants[lot.id]
	var door := GardenPlan.door_x(lot)
	var at := Transform3D(Basis(), Vector3(door - 1.02, 1.55, float(lot.size.y) * 0.5))
	var pieces: Array[Dictionary] = [{"model": &"directory", "xf": at, "color": Color.WHITE, "stage": 0}]
	var texts: Array[Dictionary] = []
	for f in names.size():
		var y := 0.38 - (names.size() - 1 - f) * 0.24
		texts.append({"text": "%d  %s" % [f + 1, tr(names[f])], "size": 22, "color": Color("f3ecdc"), "xf": at.translated_local(Vector3(0, y, 0.066)), "stage": 0, "box": Vector2(0.78, 0.2)})
	_dress(pieces, texts, house_transform(lot))


# --- Nr. 42 -----------------------------------------------------------------------------------

## Das Haus neben der Garage gehört zu garage.glb und hat dort nur leuchtende Flächen: Vor jede kommt
## eine Scheibe mit Zimmer dahinter.
func _doris() -> void:
	var by_size := {}
	for i in DORIS_PANES.size():
		var e: Array = DORIS_PANES[i]
		if e[2] == 0:
			continue                         # Erdgeschoss: die WG (HousePanes, House42)
		var w: float = e[5]
		var h: float = e[6]
		var window := StoryPlan.window_of(stories.doris, &"wall_window", 0 if e[0] == 0.0 else 2, e[2], i, i, 2)
		window.pane = Vector4(-w * 0.5 + 0.05, 1.0, w * 0.5 - 0.05, 0.9 + h)
		var key := Vector2(w, h)
		if not by_size.has(key):
			by_size[key] = []
		var basis := Basis(Vector3.UP, e[0])
		var at := GARAGE_HOME + basis * Vector3(e[3], float(e[4]) - 0.95, float(e[1]) - 0.092)
		by_size[key].append([Transform3D(basis, at), stories.windows.add(window)])
	for key: Vector2 in by_size:
		add_child(_panes(pane_mesh(Rect2(-key.x * 0.5 + 0.055, 1.005, key.x - 0.11, key.y - 0.11)), by_size[key]))
	add_child(HousePanes.new(stories.windows))
	# Runde Fenster unter dem Dach
	var round := []
	for i in 2:
		var attic := StoryPlan.window_of(stories.doris, &"gable_end", 4, 9, i, 21 + i, 2)
		attic.pane = Vector4(-0.36, 0.49, 0.36, 1.21)
		round.append([Transform3D(Basis(Vector3.UP, PI * i), GARAGE_HOME + Vector3(0, 5.2, 5.035 * (1.0 - 2.0 * i))), stories.windows.add(attic)])
	add_child(_panes(disc_mesh(Vector2(0, 0.85), 0.355), round))


static func pane_mesh(r: Rect2) -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3(r.position.x, r.position.y, 0), Vector3(r.position.x, r.end.y, 0), Vector3(r.end.x, r.end.y, 0), Vector3(r.end.x, r.position.y, 0)])
	arrays[Mesh.ARRAY_NORMAL] = PackedVector3Array([Vector3.BACK, Vector3.BACK, Vector3.BACK, Vector3.BACK])
	arrays[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 0, 2, 3])
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, Kit.material("room"))
	return mesh


static func disc_mesh(c: Vector2, r: float) -> ArrayMesh:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var index := PackedInt32Array()
	const N := 24
	for i in N:
		points.append(Vector3(c.x - cos(TAU * i / N) * r, c.y + sin(TAU * i / N) * r, 0))
		normals.append(Vector3.BACK)
		if i > 1:
			index.append_array([0, i - 1, i])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = index
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, Kit.material("room"))
	return mesh


## Scheiben als MultiMesh, weil der Fenster-Shader seine Nummer in den Zusatzdaten sucht.
static func _panes(mesh: Mesh, list: Array) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = list.size()
	for i in list.size():
		mm.set_instance_transform(i, list[i][0])
		mm.set_instance_custom_data(i, Color(list[i][1], 0, 0, 0))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mmi


# --- Rauch ------------------------------------------------------------------------------------

func _draw_smoke(list: Array[Dictionary]) -> void:
	if list.is_empty():
		return
	const PUFFS := 10
	var ball := SphereMesh.new()
	ball.radius = 1.0
	ball.height = 2.0
	ball.radial_segments = 10
	ball.rings = 5
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var source := ball.get_mesh_arrays()
	for k in PUFFS:
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		for channel: int in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_INDEX]:
			arrays[channel] = source[channel]
		var uv := PackedVector2Array()
		uv.resize((source[Mesh.ARRAY_VERTEX] as PackedVector3Array).size())
		uv.fill(Vector2(float(k) / PUFFS, 0))
		arrays[Mesh.ARRAY_TEX_UV2] = uv
		var part := ArrayMesh.new()
		part.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		tool.append_from(part, 0, Transform3D())
	_smoke = ShaderMaterial.new()
	_smoke.shader = load("res://world/life/chimney_smoke.gdshader")
	var mesh := tool.commit()
	mesh.surface_set_material(0, _smoke)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = list.size()
	for i in list.size():
		mm.set_instance_transform(i, Transform3D(Basis(), list[i].at))
		mm.set_instance_custom_data(i, Color(list[i].seed, 1.0 if list[i].always else 0.0, 0, 0))
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "Rauch"
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.extra_cull_margin = 4.0
	add_child(mmi)


# --- Bewohner ---------------------------------------------------------------------------------

func _move_in(lot: Dictionary, facade: FacadePlan, xf: Transform3D) -> void:
	var home := facade.home
	var errands := Errands.of(home, facade)
	for i in errands.people():
		_people.append({"house": xf, "errands": errands, "person": i, "look": home.data.people[i], "index": _people.size(), "upset": home.upset,
			"tool": home.door, "door": facade.front(facade.door_x, 0.0), "id": lot.id, "node": null, "pose": {},
			"key": "home/%s/%d" % [lot.id, i], "story": home.story})


func _process(delta: float) -> void:
	var hours := _set_clock()
	clocks.step(hours)
	_step_called(delta)
	_tick -= delta
	var look_around := _tick <= 0.0
	if look_around:
		_tick = 0.4
		_choose(hours)
		var s := _read_stage()
		if s != stage:
			_apply_stage(s, true)
		_light(hours >= HomesDecor.EVENING or hours < HomesDecor.MORNING)
	if _near.is_empty():
		return
	var cam := get_viewport().get_camera_3d()
	var players := get_tree().get_nodes_in_group("blobs")
	var open := {}
	_frame += 1
	for i in _near.size():
		var p := _near[i]
		# Wer weiter weg steht, wird nur in jedem zweiten Bild bewegt, wer hinter der Kamera steht, gar nicht
		var skips: bool = p.far > CLOSE and p.node != null
		if skips and ((_frame + i) % 2 == 0 or cam and cam.is_position_behind((p.node as Node3D).global_position)):
			if _doors.has(p.id):
				open[p.id] = 0.0
			continue
		var pose := _pose(p, hours)
		if not pose.out:
			_send_home(p)
			continue
		if p.node == null:
			p.node = Resident.new(p.look, p.index, p.tool)
			p.node.add_child(TalkSpot.new(p.story, p.key, p.person))
			add_child(p.node)
		var node: Resident = p.node
		node.angry = p.upset and stage >= 2
		node.step(delta * (2.0 if skips else 1.0), p.house, pose, _closest(players, node.global_position))
		if pose.door > 0.0:
			open[p.id] = maxf(pose.door, open.get(p.id, 0.0))
			_open_door(p, open[p.id])
	for id: String in _doors.keys():
		if not open.has(id):
			(_doors[id] as Node3D).queue_free()
			_doors.erase(id)


## Die nächsten Häuser, bei denen gerade jemand draußen ist. Alle anderen Blobs verschwinden.
func _choose(hours: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var eye := cam.global_position
	var list: Array[Dictionary] = []
	for p in _people:
		p.far = (p.house as Transform3D).origin.distance_to(eye)
		if p.far < MEET and _pose(p, hours).out:
			if called.has(p.key):
				p.far = 0.0              # geht vor und wird in jedem Bild bewegt
			list.append(p)
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.far < b.far)
	list.resize(mini(list.size(), CROWD))
	for p in _near:
		if not list.any(func(q: Dictionary) -> bool: return is_same(p, q)):
			_send_home(p)
	_near = list


func _pose(p: Dictionary, hours: float) -> Dictionary:
	if called.has(p.key):
		return door_pose(p.door, called[p.key])
	return (p.errands as Errands).pose(p.person, clocks.at(p.key, hours))


# --- An der Haustür ---------------------------------------------------------------------------

## Wer aufmacht, wenn es an diesem Haus klingelt: der Erste, der drinnen ist („“ = alle im Garten).
func who_answers(id: String) -> String:
	var hours := _day_night.clock.hours if _day_night else 12.0
	for p in _people:
		if p.id == id and not called.has(p.key) and not (p.errands as Errands).pose(p.person, clocks.at(p.key, hours)).out:
			return p.key
	return ""


## Es hat geklingelt: Diese Person kommt an die Tür und bleibt stay Sekunden, im Gespräch auch länger.
func call_to_door(key: String, stay: float) -> void:
	called[key] = {"t": 0.0, "stay": stay, "back": 0.0}


func _step_called(delta: float) -> void:
	for key: String in called.keys():
		var c: Dictionary = called[key]
		if c.t < TO_DOOR and c.t + delta >= TO_DOOR:
			_tick = 0.0                      # gleich zeichnen, nicht erst bei der nächsten Runde
		c.t += delta
		if c.t > TO_DOOR + STEP_OUT + c.stay and not clocks.busy(key):
			c.back += delta
		if c.back > STEP_OUT:
			called.erase(key)


## Haltung dazu, wie Errands.pose(). door: Lage der Haustür im Haus
static func door_pose(door: Transform3D, c: Dictionary) -> Dictionary:
	if c.t < TO_DOOR:
		return {"out": false}
	var back := clampf(c.back / STEP_OUT, 0.0, 1.0)
	var way := clampf((c.t - TO_DOOR) / STEP_OUT, 0.0, 1.0) * (1.0 - back)
	return {"out": true, "at": door * Vector3(0, 0.1, lerpf(-0.55, AT_DOOR, way)), "yaw": door.basis.get_euler().y + PI * smoothstep(0.0, 0.35, back),
		"act": &"stand", "walk": 1.0 if way < 0.98 else 0.0, "door": 1.0 - smoothstep(0.7, 1.0, back)}


## Wo jemand gerade ist (INF: drinnen), auch wenn er hier nicht gezeichnet wird. Schlüssel wie TalkSync.
func place_of(key: String) -> Vector3:
	return _standing(key).origin


## Wohin er dort schaut (waagerecht)
func front_of(key: String) -> Vector3:
	return _standing(key).basis.z


func _standing(key: String) -> Transform3D:
	for p in _people:
		if p.key == key:
			var pose := _pose(p, _day_night.clock.hours if _day_night else 12.0)
			if pose.out:
				return (p.house as Transform3D) * Transform3D(Basis(Vector3.UP, pose.yaw), pose.at)
	return Transform3D(Basis(), Vector3.INF)


func _send_home(p: Dictionary) -> void:
	if p.node:
		(p.node as Node).queue_free()
		p.node = null


static func _closest(players: Array[Node], to: Vector3) -> Vector3:
	var best := Vector3.INF
	var dist := INF
	for blob: Node3D in players:
		var d := blob.global_position.distance_squared_to(to)
		if d < dist:
			dist = d
			best = blob.global_position
	return best


## Haustür offen: Türblatt zur Seite, dahinter der Flur.
func _open_door(p: Dictionary, amount: float) -> void:
	if not _doors.has(p.id):
		var node := Node3D.new()
		node.transform = p.house * p.door
		node.add_child(_panes(pane_mesh(Rect2(-0.54, 0.02, 1.08, 2.16)), [[Transform3D(Basis(), Vector3(0, 0, 0.012)), _hall_index(p.id)]]))
		var hinge := Node3D.new()
		hinge.name = "Hinge"
		hinge.position = Vector3(-0.54, 0, 0.03)
		hinge.add_child(Shapes.at(Shapes.box(Vector3(1.06, 2.12, 0.05), p.tool, 0.02), Vector3(0.53, 1.09, 0.0)))
		node.add_child(hinge)
		add_child(node)
		_doors[p.id] = node
	(_doors[p.id].get_node("Hinge") as Node3D).rotation.y = -1.75 * smoothstep(0.0, 1.0, amount)


## Nummer des Fensters, das zur Haustür gehört: Es zeigt den Flur.
func _hall_index(id: String) -> int:
	for lot in plan.lots:
		if lot.get("id", "") == id:
			return int(stories.custom(lot, 0, 0, int(lot.size.x / TownPlan.MODULE) / 2).r)
	return 0


# --- Uhr, Licht, Nachbarschaft ----------------------------------------------------------------

func _set_clock() -> float:
	if _day_night == null:
		var world := get_tree().get_first_node_in_group("world")
		_day_night = world.day_night if world else null
	var day_night := _day_night
	var hours := day_night.clock.hours if day_night else 12.0
	var sun := 1.0
	if day_night and day_night.sky and day_night.sky.sun:
		sun = 1.0 - DayNight.night_amount(day_night.sky.sun.global_basis.z.y)
	Kit.set_life(&"hours", hours)
	if absf(sun - _daylight) > 0.002:
		_daylight = sun
		Kit.set_life(&"daylight", sun)
	if _smoke:
		var offset := Game.sim.weather_offset + Game.sim.events.offset(&"outside_temp") if Game.sim else 0.0
		_smoke.set_shader_parameter(&"cool", 1.0 - smoothstep(COOL.y, COOL.x, Cooling.outside_temp(hours, offset)))
		_smoke.set_shader_parameter(&"daylight", sun)
	return hours


func _light(on: bool) -> void:
	if on == _evening:
		return
	_evening = on
	for mi in _lit:
		mi.material_override = _neon_material() if on else Kit.material("tint")


## Leuchtet in der eigenen Farbe, etwas über Weiß hinaus, damit der Schein überstrahlt.
static func _neon_material() -> StandardMaterial3D:
	if _neon == null:
		_neon = StandardMaterial3D.new()
		_neon.vertex_color_use_as_albedo = true
		_neon.vertex_color_is_srgb = true
		_neon.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_neon.albedo_color = Color(1.7, 1.7, 1.7)
	return _neon


func _read_stage() -> int:
	if Game.sim == null:
		return 0
	var s := Game.sim.sites.get_site(Neighbors.SITE)
	return (s.footprint as Footprint).stage if not s.is_empty() and s.has("footprint") else 0


func _apply_stage(s: int, animate: bool) -> void:
	stage = s
	Kit.set_life(&"stage", float(s))
	for e in _stages:
		var node: Node3D = e.node
		var on: bool = s >= int(e.stage)
		if node.visible != on:
			node.visible = on
			if on and animate:
				var full := node.scale
				node.scale = full * 0.97
				create_tween().tween_property(node, "scale", full, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
