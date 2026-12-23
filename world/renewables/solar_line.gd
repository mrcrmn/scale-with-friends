class_name SolarLine
extends Node3D
## Freileitung vom Solarfeld zum Umspannwerk: Umspannplatz am Nordzaun, Masten, Seile. Alles steht von Anfang an
## bereit und erscheint, sobald das Feld der Firma gehört (Quelle „solar“ in Game.sim, bei Gästen der Spiegel des
## Hosts). Übertragen wird nichts; nach dem Laden und für späte Gäste gilt dasselbe. Maße in SolarLinePlan.

const LOOK_EVERY := 0.5          ## s: so oft wird der Zustand gelesen
const GROUP := 7                 ## so viele Masten je MultiMesh, damit weit entfernte nicht mitgezeichnet werden
const WIRE := 0.05               ## Dicke der Seile, wie bei den alten Leitungen
const MAST := Vector3(3.2, 6.0, 3.2)     ## Kollision eines Masts am Fuß, wie in Scenery
const CLEAR := 4.5               ## m: steht jemand näher, wartet die Kollision
const FIELD := 3.0               ## Breite eines Zaunfelds aus substation.glb
const FENCE_H := 2.2
const TEXT_SIGHT := 60.0
const BOARD_TEXT := "Feeder 5: Sunny side up\nTwo rows of panels,\neighteen pylons of ambition."

var plan: SolarLinePlan
var shown := false
var _in_the_way: Callable        ## (Ort, Abstand) → steht dort gerade jemand?
var _bodies: Array[StaticBody3D] = []
var _hum: AudioStreamPlayer3D
var _t := INF


func _init(p: SolarLinePlan, in_the_way := Callable()) -> void:
	plan = p
	_in_the_way = in_the_way
	name = "Solarleitung"
	visible = false


func _ready() -> void:
	if plan == null:
		set_process(false)
		return
	var list := plan.stops()
	list.resize(list.size() - 1)             # das Portal am Umspannwerk steht schon (Scenery)
	for i in range(0, list.size(), GROUP):
		_batch(Kit.mesh(&"pylon"), list.slice(i, i + GROUP), &"pylon")
	for i in range(0, list.size(), GROUP):
		var wires: Array[PackedVector3Array] = []
		for k in range(i, mini(i + GROUP, list.size())):
			wires.append_array(plan.wires(k))
		if i == 0:
			wires.append_array(plan.leads())
		_string(wires)
	for m in plan.masts:
		_solid(m.origin, MAST, m.basis)
	_build_yard()
	refresh()


func _build_yard() -> void:
	var at := Transform3D(Basis.IDENTITY, plan.yard)
	var size := SolarLinePlan.YARD
	var gravel := Shapes.box(Vector3(size.x, 0.1, size.y), Color("d6d0c6"), 0.03)
	gravel.position = plan.yard + Vector3.UP * 0.03
	add_child(gravel)
	_batch(Kit.mesh(&"transformer"), [plan.trafo], &"transformer")
	# Kabelkanal vom Hof der Wechselrichter herüber, unter dem Zaun hindurch
	var duct := Shapes.box(Vector3(0.5, 0.16, 6.4), Color("b9b5ad"), 0.03)
	duct.position = plan.yard + Vector3(0.0, 0.08, size.y * 0.5 + 0.6)
	add_child(duct)
	var fence: Array = []
	for side in 4:
		var turn := Basis(Vector3.UP, side * PI * 0.5)
		for i in int(size.x / FIELD):
			fence.append(at * Transform3D(turn * Basis(Vector3.UP, PI), turn * Vector3(-size.x * 0.5 + FIELD * (i + 0.5), 0.0, size.y * 0.5)))
	_batch(SolarFarm.mesh_of("substation.glb", &"sub_fence"), fence)
	_solid(plan.yard, Vector3(size.x, FENCE_H, size.y), Basis.IDENTITY)
	var west := Basis(Vector3.UP, PI * 0.5)
	var sign_xf := Transform3D(west, plan.yard + Vector3(-size.x * 0.5 - 0.03, 1.25, 0.0))
	_batch(SolarFarm.mesh_of("substation.glb", &"sub_warning"), [sign_xf])
	_text(sign_xf * Vector3(0.0, -0.2475, -0.0235), west, "DANGER\nHIGH VOLTAGE", 0.115, 0.56, Palette.INK)
	var board := Transform3D(west, plan.yard + Vector3(-size.x * 0.5 - 0.35, 0.0, size.y * 0.5 - 1.2))
	_batch(SolarFarm.mesh_of("substation.glb", &"sub_board"), [board])
	_text(board * Vector3(0.0, 1.715, -0.0215), west, "VALLEY GRID CO.", 0.20, 1.6, Palette.WHITE)
	_text(board * Vector3(0.0, 1.29, -0.0215), west, BOARD_TEXT, 0.105, 1.6, Palette.INK)
	_hum = AudioStreamPlayer3D.new()
	_hum.stream = Sfx.loop("hum")
	_hum.position = plan.trafo.origin + Vector3.UP * 1.6
	_hum.unit_size = 4.0
	_hum.max_distance = 45.0
	_hum.volume_db = -10.0
	add_child(_hum)


## Gleiche Teile mit einem Aufruf; piece = Teil aus dem Bausatz, dann ist es auch im Umfahren-Verzeichnis gemeldet
func _batch(mesh: Mesh, places: Array, piece := &"") -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = piece != &""
	mm.mesh = mesh
	mm.instance_count = places.size()
	for i in places.size():
		mm.set_instance_transform(i, places[i])
		if piece != &"":
			mm.set_instance_color(i, Palette.natural(Color.WHITE))
			BreakMark.instance(BreakMark.kit(piece, places[i]), mm, i, places[i], Transform3D())
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	add_child(node)


func _string(wires: Array[PackedVector3Array]) -> void:
	var places: Array[Transform3D] = []
	for w in wires:
		for k in w.size() - 1:
			places.append(Scenery._stretch(w[k], w[k + 1]))
	var box := BoxMesh.new()
	box.size = Vector3(WIRE, WIRE, 1.0)
	box.material = Palette.mat(Scenery.WIRE)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = box
	mm.instance_count = places.size()
	for i in places.size():
		mm.set_instance_transform(i, places[i])
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)


func _solid(at: Vector3, size: Vector3, basis_: Basis) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = 0                 # erst mit refresh() fest
	body.collision_mask = 0
	body.transform = Transform3D(basis_.orthonormalized(), at)
	var c := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = size
	c.shape = s
	c.position.y = size.y * 0.5
	body.add_child(c)
	add_child(body)
	_bodies.append(body)


## Schrift auf einer Tafel, die nach −Z zeigt; tall = Zeilenhöhe, wide = Platz in Metern
func _text(at: Vector3, face: Basis, text: String, tall: float, wide: float, color: Color) -> void:
	var l := Shapes.label(tr(text), 64, color)
	l.outline_size = 0
	l.double_sided = false
	l.shaded = true
	l.line_spacing = -8.0
	l.visibility_range_end = TEXT_SIGHT
	var font := l.font if l.font else ThemeDB.fallback_font
	l.pixel_size = tall / font.get_height(l.font_size)
	var width := font.get_multiline_string_size(l.text, HORIZONTAL_ALIGNMENT_CENTER, -1, l.font_size).x * l.pixel_size
	l.pixel_size *= minf(1.0, wide / width)
	l.transform = Transform3D(face * Basis(Vector3.UP, PI), at)
	add_child(l)


func _process(delta: float) -> void:
	_t += delta
	if _t >= LOOK_EVERY:
		_t = 0.0
		refresh()


func refresh() -> void:
	if plan == null:
		return
	var s := SolarFarm.source()
	shown = s != null and s.rows > 0
	visible = shown
	for b in _bodies:
		if not shown:
			b.collision_layer = 0
		elif b.collision_layer == 0 and not (_in_the_way.is_valid() and _in_the_way.call(b.global_position, CLEAR + (b.get_child(0) as CollisionShape3D).shape.size.x * 0.5)):
			b.collision_layer = SolidBuilder.LAYER
	var busy := shown and s.output_kw > 0.5
	if _hum and _hum.stream and busy != _hum.playing:
		_hum.playing = busy
