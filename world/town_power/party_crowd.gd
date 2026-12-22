class_name PartyCrowd
extends Node3D
## Publikum und Bürgermeister bei der Stromfeier (nur Optik und je ein Rempelkörper). Die Figuren entstehen
## erst, wenn jemand in der Nähe ist, wie bei CityDecor.

const FILE := "town_power.glb"
const NEAR := 85.0
const FAR := 100.0
const WAVE := 45.0                             ## so nah winken sie auch wirklich, dahinter halten sie still
const BUBBLE := Vector3(-1.85, 1.65, -0.15)    ## neben dem Kopf, vom Schild auf der Bühne weg
const LISTEN := 13.0                           ## so nah liest man die Sprechblase
const LINE_S := 5.5
const COLORS: Array[Color] = [Color("c98f7a"), Color("9fb59a"), Color("d8b48a"), Color("a7b8c4"), Color("e0a6bd"), Color("b9a3cf"),
	Color("d9a441"), Color("8fb8b2"), Color("cfa08f"), Color("a9b26f")]
const HATS: Array[StringName] = [&"beanie", &"", &"party", &"cap", &"propeller", &"party", &"", &"cap", &"beanie", &"party"]
const SIZES: Array[float] = [1.16, 1.08, 1.2, 1.12, 0.74, 1.14, 0.8, 1.1, 1.18, 1.06]
const MAYOR := Color("7d9bb0")
const NO_SHADOW: Array[String] = ["Eye", "Lid", "Pupil", "Brow", "Mouth", "Arm", "Foot"]

var places: Array[Transform3D] = []            ## Publikum in der Welt
var mayor := Transform3D()
var flag: Material                             ## Firmenfarbe
var cheering := false

var _people: Array[BlobModel] = []
var _moods: Array[BlobMood] = []
var _flags := {}                               ## Nummer → Fähnchen
var _bubble: Label3D
var _t := 0.0
var _near := false
var _held := {}                                ## wer sein Fähnchen schon in der Hand hat


func _init(spots: Array[Transform3D], speaker: Transform3D, cloth: Material) -> void:
	name = "PartyCrowd"
	places = spots
	mayor = speaker
	flag = cloth


func _ready() -> void:
	for i in places.size() + 1:
		var size := SIZES[i % SIZES.size()] if i < places.size() else 1.2
		var body := StaticBody3D.new()
		body.collision_layer = 1
		body.collision_mask = 0
		var col := CollisionShape3D.new()
		var shape := CapsuleShape3D.new()
		shape.radius = 0.38 * size
		shape.height = 1.2 * size
		col.shape = shape
		col.position.y = shape.height * 0.5
		body.add_child(col)
		add_child(body)
		body.global_transform = _spot(i)


func _spot(i: int) -> Transform3D:
	return places[i] if i < places.size() else mayor


func _process(delta: float) -> void:
	_t += delta
	var cam := get_viewport().get_camera_3d()
	var d := cam.global_position.distance_to(mayor.origin) if cam else INF
	if _people.is_empty() and d < NEAR:
		_enter()
	elif not _people.is_empty() and d > FAR:
		_leave()
	_near = d < WAVE
	for i in _people.size():
		_act(i, delta)
	if _bubble:
		_bubble.visible = d < LISTEN
		_speak()


func _enter() -> void:
	for i in places.size() + 1:
		var speaker := i == places.size()
		var m := BlobModel.new(MAYOR if speaker else COLORS[i % COLORS.size()], &"" if speaker else HATS[i % HATS.size()])
		m.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		add_child(m)
		m.global_transform = _spot(i).scaled_local(Vector3.ONE * (1.2 if speaker else SIZES[i % SIZES.size()]))
		if speaker:
			if m.antenna:
				m.antenna.hide()
			var hat := ModelShelf.take(FILE, &"tp_tophat")
			hat.position.y = HatBuilder.TOP
			m.pivot.add_child(hat)
			m.pivot.add_child(ModelShelf.take(FILE, &"tp_chain"))
		elif i % 2 == 0:
			_flags[i] = _give_flag(m)
		for mi: MeshInstance3D in m.find_children("*", "MeshInstance3D", true, false):
			if NO_SHADOW.any(func(part: String) -> bool: return mi.name.begins_with(part)):
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_people.append(m)
		_moods.append(BlobMood.new(i * 17 + 5))
	_bubble = Shapes.label("", 44, Palette.INK)
	_bubble.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_bubble.pixel_size = 0.005
	_bubble.outline_size = 24                    # dicker heller Rand: lesbar vor Rathaus und Boxen
	_bubble.no_depth_test = true                 # sonst hängen die Wimpel vor dem Text
	_bubble.render_priority = 11
	_bubble.outline_render_priority = 10
	_bubble.width = 520.0
	_bubble.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_bubble.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_bubble.position = mayor * BUBBLE
	add_child(_bubble)


func _leave() -> void:
	for p in _people:
		p.queue_free()
	_people.clear()
	_moods.clear()
	_flags.clear()
	_held.clear()
	_bubble.queue_free()
	_bubble = null


## Fähnchen für die linke Hand, neben dem Körper; die Hand greift danach (_wave).
func _give_flag(m: BlobModel) -> Node3D:
	var f := ModelShelf.take(FILE, &"tp_flag")
	for s in f.mesh.get_surface_count():
		var src := f.mesh.surface_get_material(s)
		if src and src.resource_name == "swf_tint":
			f.set_surface_override_material(s, flag)
	m.pivot.add_child(f)
	return f


## Fähnchen schwenken; die Hand umfasst den Stock und geht mit.
func _wave(m: BlobModel, flag_root: Node3D, beat: float) -> void:
	var high := cheering
	flag_root.transform = Transform3D(Basis(Vector3.BACK, 0.3 + sin(beat * 1.5) * (0.42 if high else 0.26)) * Basis(Vector3.UP, PI),
		Vector3(-0.66, 0.98 if high else 0.66, -0.18 if high else -0.24))
	var grip := Grips.of_model(FILE, &"tp_flag")
	var arm := m.arms[0]
	var stick := arm.transform.affine_inverse() * flag_root.transform
	arm.reach(stick * HandShape.mirrored(grip.item).affine_inverse(), Vector3(-0.8, 0.2 if high else -0.5, -0.4))
	arm.pose_fingers(grip.fingers)


func _act(i: int, delta: float) -> void:
	var m := _people[i]
	var speaker := i == places.size()
	var beat := _t * (5.2 if cheering else 2.0) + i * 1.9
	if _flags.has(i) and (_near or not _held.has(i)):
		_held[i] = true
		_wave(m, _flags[i], beat)
	_moods[i].step(delta, BlobMood.Mood.JOY if cheering or fposmod(_t * 0.13 + i * 0.37, 1.0) < 0.3 else BlobMood.Mood.HAPPY)
	m.set_face(_moods[i])
	if cheering:
		var hop := absf(sin(beat * 0.5 * (1.0 + 0.1 * (i % 3))))
		m.pivot.position.y = hop * (0.12 if speaker else 0.2)
		m.pivot.scale = Vector3(1.0, 0.95 + hop * 0.08, 1.0)
		for a in ([1] if _flags.has(i) else [0, 1]):
			var side := -1.0 if a == 0 else 1.0
			m.arms[a].rotation = Vector3(0.0, 0.0, side * (2.45 + sin(beat * 1.7 + a) * 0.35))
		return
	m.pivot.position.y = 0.0
	m.pivot.scale = Vector3(1.0, 1.0 + 0.012 * sin(beat), 1.0)
	m.pivot.rotation.z = sin(beat * 0.45) * 0.035
	if speaker:                                   # redet mit den Händen und schaut in die Runde
		m.look(sin(_t * 0.5) * 0.45, -0.12)
		m.arms[1].rotation = Vector3(0.5, 0.0, 0.7 + sin(_t * 2.6) * 0.45)
		m.arms[0].rotation = Vector3(0.7, 0.0, -0.3 - 0.2 * maxf(sin(_t * 1.1), 0.0))
		return
	m.look(sin(_t * 0.31 + i) * 0.3, 0.2)
	if not _flags.has(i):
		m.arms[0].rotation = Vector3(0.35, 0.0, -0.25)
	m.arms[1].rotation = Vector3(0.35, 0.0, 0.25)


## Der Bürgermeister sagt alle paar Sekunden etwas Neues.
func _speak() -> void:
	var lines: Array[String] = []
	if cheering:
		lines = [tr("It works! It actually works!"), tr("Nobody touch it. Ever."), tr("The toasters thank you!"), tr("Cake! It is shaped like a transformer!")]
	else:
		lines = [tr("One, two. Is this thing on? No? Then pull the switch!"), tr("I wrote forty pages. I will read two."),
			tr("Whoever stands closest: just pull it!"), tr("One lever for the whole valley. What could go wrong?")]
	_bubble.text = lines[int(_t / LINE_S) % lines.size()]
