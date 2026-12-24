class_name PizzaStack
extends Node3D
## Die Kartons einer Tour: Alle liegen auf einem Gegenstand (Prop „pizza“), hier kommen die oberen dazu, die
## Etiketten und der Dampf. Wie viele es sind, steht in Game.sim.gigs. Wer den Van oder den Stapel rechnet,
## misst mit, was der Belag abbekommt, und meldet es dem Host.

const ID := &"pizza"
const FILE := "pizza.glb"
const PITCH := 0.0795            ## m von Karton zu Karton: Karton plus Druck auf dem Deckel
const LID := 0.0411              ## Höhe der Schrift über der Mitte des Kartons
const FRONT := 0.2215            ## Etikett an der Seite
const POLL := 0.25
const TELL_S := 0.4
const SMOOTH := 0.15             ## s: glättet Stöße der Federung aus der Beschleunigung
const LAP_CALM := 0.5            ## auf dem Schoß kommt nur so viel davon an
const STEAM_SIGHT := 14.0
const STEAM: Array[Color] = [Color("fffaf0"), Color("f3ece0")]
const TICKS := ["hot", "flat", "yours"]

var prop: Prop
var level := 1                   ## Kartons, die gerade zu sehen sind
var _more: Array[Node3D] = []
var _shape: CollisionShape3D
var _tags: Array[Label3D] = []
var _lid := Node3D.new()
var _poll := 0.0
var _steam := 0.0
var _mess := 0.0
var _tell := 0.0
var _upside := 0.0
var _flipped := false
var _van_vel := Vector3.INF
var _pull := Vector3.ZERO
var _vel := Vector3.ZERO
var _riding := false


func _init(p: Prop) -> void:
	prop = p
	name = "Kartons"
	add_child(_lid)
	_lid.add_child(_flat("TRATTORIA RACKLORD", 21, Vector3(0.040, LID, 0.150), Color("a8392b")))
	_lid.add_child(_flat("hand-tossed, machine-learned", 12, Vector3(0.040, LID, 0.171), Palette.INK))
	for i in TICKS.size():
		var tick := _flat(TICKS[i], 12, Vector3(-0.150, LID, 0.104 + i * 0.024), Palette.INK)
		tick.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		_lid.add_child(tick)


func _ready() -> void:
	_refresh()


static func text(words: String, size: int, color: Color) -> Label3D:
	var l := Shapes.label(TranslationServer.translate(words), size, color)
	l.font = UiKit.font(&"bold")
	l.outline_size = 0
	l.double_sided = false
	l.pixel_size = 0.001
	l.visibility_range_end = 14.0
	return l


static func _flat(words: String, size: int, at: Vector3, color: Color) -> Label3D:
	var l := text(words, size, color)
	l.position = at
	l.rotation.x = -PI * 0.5
	return l


func _world() -> Node:
	return get_tree().get_first_node_in_group(&"world")


## Kartons in diesem Gegenstand, 1 bei allem anderen
static func boxes(p: Prop) -> int:
	var stack := p.get_node_or_null(^"Kartons") as PizzaStack
	return stack.level if stack else 1


static func run() -> PizzaRun:
	return Game.sim.gigs.run if Game.sim else null


func _process(delta: float) -> void:
	_poll -= delta
	if _poll <= 0.0:
		_poll = POLL
		_refresh()
	_steam -= delta
	if _steam <= 0.0:
		_steam = randf_range(0.5, 0.9)
		_let_steam()


func _refresh() -> void:
	var r := run()
	var mine: Array[int] = r.in_stack(prop.uid()) if r else [] as Array[int]
	level = maxi(mine.size(), 1)
	while _more.size() < level - 1:
		var box := ItemVisual.build(prop.data)
		box.position.y = PITCH * (_more.size() + 1)
		add_child(box)
		_more.append(box)
	for i in _more.size():
		_more[i].visible = i < level - 1
	_lid.position.y = PITCH * (level - 1)
	_grow()
	# Die nächste Adresse liegt oben
	while _tags.size() < level * 2:
		var tag := text("", 20, Palette.INK)
		tag.rotation.y = PI * (_tags.size() % 2)
		add_child(tag)
		_tags.append(tag)
	for i in _tags.size():
		var row := i / 2
		_tags[i].visible = row < mine.size()
		if row < mine.size():
			var o: Dictionary = r.orders[mine[mine.size() - 1 - row]]
			var words := tr("No. %d · %s") % [int(o.number), tr(String(o.what))]
			if _tags[i].text != words:
				_tags[i].text = words
				_tags[i].font_size = mini(20, floori(20.0 * 0.250 / maxf(_tags[i].font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x * 0.001, 0.001)))
			_tags[i].position = Vector3(0, PITCH * row + 0.0101, FRONT * (1.0 - 2.0 * (i % 2)))


## Kollision für die oberen Kartons: ein Kasten, so hoch wie sie zusammen
func _grow() -> void:
	var high := PITCH * (level - 1)
	if _shape == null:
		_shape = CollisionShape3D.new()
		_shape.shape = BoxShape3D.new()
		prop.add_child(_shape)
	_shape.set_deferred(&"disabled", level == 1)
	if level > 1:
		(_shape.shape as BoxShape3D).size = Vector3(prop.data.size.x, high, prop.data.size.z)
		_shape.position.y = prop.data.size.y * 0.5 + high * 0.5


func _let_steam() -> void:
	var r := run()
	var cam := get_viewport().get_camera_3d()
	if r == null or cam == null or prop.on_lap():
		return
	var mine := r.in_stack(prop.uid())
	if mine.is_empty() or r.heat(mine[0], Game.sim.time_h) < 0.5 or cam.global_position.distance_to(global_position) > STEAM_SIGHT:
		return
	Fx.steam(to_global(Vector3(randf_range(-0.12, 0.12), _lid.position.y + 0.06, randf_range(-0.12, 0.12))), STEAM, 2, 0.28)


# --- Was der Belag abbekommt ------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	var w := _world()
	var r := run()
	if w == null or w.van == null or r == null or r.in_stack(prop.uid()).is_empty():
		return
	var van: Van = w.van
	var riding: bool = prop.on_lap() or van.in_cargo(prop.global_position)
	if van.simulating and riding:
		_feel_drive(van, delta)
	else:
		_van_vel = Vector3.INF
		_pull = Vector3.ZERO
	if w.sync.owns(prop) and not prop.on_lap():
		_feel_falls(van, riding, delta)
	_tell += delta
	if _tell >= TELL_S and (_mess > 0.004 or _flipped):
		w.gigs.shaken(prop.uid(), _mess, _flipped)
		_tell = 0.0
		_mess = 0.0
		_flipped = false


func _feel_drive(van: Van, delta: float) -> void:
	if _van_vel.is_finite():
		var a := (van.linear_velocity - _van_vel) / delta
		a.y = 0.0
		_pull = _pull.lerp(a, 1.0 - exp(-delta / SMOOTH))
		_mess += PizzaRun.slide(_pull.length() / 9.81, delta) * (LAP_CALM if prop.on_lap() else 1.0)
	_van_vel = van.linear_velocity


## Aufprall zählt gegenüber dem Boden, auf dem er liegt: im Laderaum also gegenüber dem Van.
func _feel_falls(van: Van, riding: bool, delta: float) -> void:
	var v := prop.linear_velocity
	if riding:
		v -= van.linear_velocity + van.angular_velocity.cross(prop.global_position - van.global_position)
	var jolt := (_vel - v).length() if riding == _riding and v.length() < _vel.length() else 0.0
	_vel = v
	_riding = riding
	if prop.is_carried():
		_upside = 0.0
		return
	if jolt > PizzaRun.DROP.x:
		_mess += PizzaRun.fall(jolt)
	_upside = _upside + delta if prop.global_basis.y.y < -0.3 else 0.0
	if _upside > 0.25:
		_flipped = true
		_upside = -INF                       # einmal reicht
