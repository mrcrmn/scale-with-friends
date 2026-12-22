extends Node
## Zeichnet die Übersichten für grip_review.gd: je Zeile ein Gegenstand (oder eine Haltung), je
## Spalte eine Kamera.

const TILE := Vector2i(480, 360)
const ROWS := 4
const FRAMES := 45            ## so lange einschwingen lassen
const SKIN := Color("ff9aa2")
## Kameras außen: Stelle, Ziel, Öffnungswinkel (Blob im Ursprung, schaut nach −z)
const HAND_VIEWS := [
	[Vector3(-1.5, 1.35, -2.1), Vector3(0.22, 0.78, -0.2), 34.0],
	[Vector3(2.2, 1.35, -1.2), Vector3(0.25, 0.75, -0.25), 34.0],
	[Vector3(-0.05, 1.05, -1.25), Vector3(0.53, 0.70, -0.42), 32.0],
]
const LOAD_VIEWS := [
	[Vector3(-2.0, 1.6, -2.4), Vector3(0, 0.8, -0.45), 44.0],
	[Vector3(2.7, 1.3, -0.5), Vector3(0, 0.8, -0.45), 44.0],
	[Vector3(-1.3, 0.35, -1.3), Vector3(-0.1, 0.8, -0.5), 46.0],
]
const POSES: Array[String] = ["stand", "run", "jump", "drive", "passenger", "mask", "look_up", "hat"]

var folder := ""
var what := "hand"
var only := PackedStringArray()

var _env := Environment.new()
var _page: Control
var _moving: Array[Callable] = []   ## je Bild mit der Zeit aufgerufen


func _ready() -> void:
	_env.background_mode = Environment.BG_COLOR
	_env.background_color = Color("b9c6d0")
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.ambient_light_color = Color("dfe8f2")
	_env.ambient_light_energy = 0.55
	_env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	_env.ssao_enabled = true
	get_window().content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	get_window().size = TILE * Vector2i(4, ROWS)
	_draw_all()


func _process(delta: float) -> void:
	for m in _moving:
		m.call(delta)


func _draw_all() -> void:
	var jobs: Array[Callable] = []
	if what == "pose":
		for pose in POSES:
			jobs.append(_pose_row.bind(pose))
	else:
		for data: ItemData in ItemDB.all():
			if data.is_small() == (what == "hand") and (only.is_empty() or only.has(String(data.id))):
				jobs.append((_hand_row if what == "hand" else _load_row).bind(data))
	var sheet := 0
	while not jobs.is_empty():
		_page = Control.new()
		add_child(_page)
		for row in mini(ROWS, jobs.size()):
			(jobs.pop_front() as Callable).call(row)
		for i in FRAMES:
			await get_tree().process_frame
		sheet += 1
		var file := "%s/%s_%d.png" % [folder, what, sheet]
		get_viewport().get_texture().get_image().save_png(file)
		print("GRIFFE ", file)
		_moving.clear()
		_page.free()
	get_tree().quit()


func _hand_row(row: int, data: ItemData) -> void:
	var r := Grips.of(data)
	var mm := func(v: float) -> String: return "%.1f" % (v * 1000.0)
	print("GRIFF %-24s %-6s Finger %s  Daumen %s  Hand %s mm" % [data.id, GripData.Style.keys()[r.style],
		" ".join(Array(r.gaps).slice(0, 3).map(mm)), mm.call(r.gaps[3]), mm.call(r.palm)])
	var item := ItemInstance.new(data, 1)
	var world := _world()
	var b := _blob(world)
	b.hold_item(item)
	_inside(row, func(vm: Viewmodel) -> void: vm.show_item(item))
	for i in HAND_VIEWS.size():
		_outside(world, HAND_VIEWS[i], row, i + 1)
	_label(String(data.id), row)


func _load_row(row: int, data: ItemData) -> void:
	var world := _world()
	var b := _blob(world)
	var make := func(to: Node) -> Node3D:
		var n := Node3D.new()
		n.add_child(ItemVisual.build(data))
		to.add_child(n)
		n.position = Vector3(0, Blob.EYE_HEIGHT - 0.45, -0.55 - data.size.z * 0.5)   # wie Blob.hold_point
		n.rotation = Vector3(0.06, 0.08, -0.05)                                      # hängt etwas schief
		return n
	b.hold_load(make.call(world), LoadGrip.of(data))
	b.carry_pose = 1.0
	_inside(row, func(vm: Viewmodel) -> void:
		vm.carry_pose = 1.0
		vm.hold_load(make.call(vm.body), LoadGrip.of(data)), -0.25)
	for i in LOAD_VIEWS.size():
		_outside(world, LOAD_VIEWS[i], row, i + 1)
	_label(String(data.id), row)


func _pose_row(row: int, pose: String) -> void:
	var world := _world()
	var b := _blob(world)
	var walker: Node3D = b.target
	b.hold_item(ItemInstance.new(ItemDB.get_item(&"lachgas" if pose == "mask" else &"akkuschrauber"), 1))
	match pose:
		"run":
			_moving.append(func(delta: float) -> void: walker.position.z -= 5.0 * delta)
		"jump":
			_moving.append(func(delta: float) -> void: walker.position.y += 3.0 * delta)
		"drive", "passenger":
			b.seated = true
			b.driving = pose == "drive"
		"mask":
			b.gas = GasBoost.new()
			b.gas.start()
			_moving.append(func(delta: float) -> void:
				if b.gas.mask_pose() < 1.0:
					b.gas.step(delta))
		"look_up":
			b.look_pitch = 0.6
		"hat":
			b.restyle(Palette.blob(2), Wardrobe.all()[0].id)
	for i in HAND_VIEWS.size():
		_outside(world, HAND_VIEWS[i], row, i + 1, walker)
	_label(pose, row)


# --- Bausteine ----------------------------------------------------------------------------

## Eigene kleine Welt mit Boden und Licht, in die mehrere Kameras schauen.
func _world() -> Node3D:
	var vp := SubViewport.new()
	vp.own_world_3d = true
	vp.size = Vector2i(2, 2)
	_page.add_child(vp)
	var root := Node3D.new()
	vp.add_child(root)
	_light(root)
	root.add_child(Shapes.at(Shapes.box(Vector3(60, 0.1, 60), Color("8fa58a"), 0.0), Vector3(0, -0.05, 0)))
	return root


func _light(root: Node3D) -> void:
	var we := WorldEnvironment.new()
	we.environment = _env
	root.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, 200, 0)
	sun.shadow_enabled = true
	root.add_child(sun)


func _blob(world: Node3D) -> BlobVisual:
	var walker := Node3D.new()
	walker.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	world.add_child(walker)
	var b := BlobVisual.new(SKIN, walker)
	walker.add_child(b)
	return b


## Kamera in einer Welt; mit follow wandert sie mit.
func _outside(world: Node3D, view: Array, row: int, column: int, follow: Node3D = null) -> void:
	var vp := _tile(row, column)
	vp.world_3d = world.get_viewport().find_world_3d()
	var cam := Camera3D.new()
	cam.fov = view[2]
	vp.add_child(cam)
	cam.look_at_from_position(view[0], view[1])
	cam.make_current()
	if follow:
		_moving.append(func(_d: float) -> void: cam.position = (view[0] as Vector3) + follow.position)


## Ich-Ansicht wie im Spiel, mit Fadenkreuz und Platz der Hotbar.
func _inside(row: int, setup: Callable, pitch := 0.0) -> void:
	var vp := _tile(row, 0)
	vp.own_world_3d = true
	var body := Node3D.new()
	vp.add_child(body)
	_light(body)
	body.add_child(Shapes.at(Shapes.box(Vector3(60, 0.1, 60), Color("8fa58a"), 0.0), Vector3(0, -0.05, 0)))
	var cam := Camera3D.new()
	cam.fov = Blob.FOV
	cam.near = 0.04
	cam.position.y = Blob.EYE_HEIGHT
	cam.rotation.x = pitch
	body.add_child(cam)
	var vm := Viewmodel.new(SKIN)
	vm.body = body
	cam.add_child(vm)
	setup.call(vm)
	# Bild 4:3 statt 16:9: Höhe und Öffnungswinkel wie im Spiel, seitlich abgeschnitten
	var mid := Vector2(TILE) * 0.5
	for r: Rect2 in [Rect2(mid - Vector2(3, 3), Vector2(6, 6)), Rect2(mid.x - 80, TILE.y * 0.905, 160, TILE.y * 0.068)]:
		var mark := ColorRect.new()
		mark.color = Color(1, 1, 1, 0.55)
		mark.position = r.position
		mark.size = r.size
		vp.add_child(mark)


func _tile(row: int, column: int) -> SubViewport:
	var box := TextureRect.new()
	box.position = Vector2(TILE * Vector2i(column, row))
	_page.add_child(box)
	var vp := SubViewport.new()
	vp.size = TILE
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	box.add_child(vp)
	box.texture = vp.get_texture()
	return vp


func _label(text: String, row: int) -> void:
	var l := Label.new()
	l.text = text
	l.position = Vector2(8, TILE.y * row + 4)
	l.add_theme_color_override("font_color", Color.BLACK)
	_page.add_child(l)
