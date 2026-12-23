class_name BeepStump
extends FindSpot
## Tief im Wald piept es alle paar Sekunden: ein Rauchmelder in einem hohlen Baumstumpf, hinter ein paar
## Ästen. Man findet ihn nur nach Gehör. Daneben steht eine Dose mit Geld für die neue Batterie.

const WORK_TIME := 0.5           ## s je Ast
const EVERY := 3.6               ## s zwischen zwei Piepsern
const FAR := 95.0                ## m, ab hier hört man nichts mehr

var _model: Node3D
var _beeper: Node3D
var _led: Node3D
var _jar: Node3D
var _branches: Array[Node3D] = []
var _homes: Array[Transform3D] = []
var _bits := LooseBits.new()
var _voice := AudioStreamPlayer3D.new()
var _time := randf() * EVERY

static var _chirp: AudioStreamWAV


## Kurzer hoher Doppelton, wie er durch jede Wand geht.
static func chirp() -> AudioStreamWAV:
	if _chirp == null:
		_chirp = Sfx._make(0.16, func(t: float) -> float:
			var env := minf(t * 400.0, 1.0) * minf((0.16 - t) * 120.0, 1.0)
			return (sin(TAU * 2950.0 * t) * 0.42 + sin(TAU * 5900.0 * t) * 0.06) * env)
	return _chirp


func _ready() -> void:
	_model = _take(&"stumpf", MORE)
	for i in FindLog.BRANCHES:
		var b: Node3D = _model.get_node("Ast%d" % (i + 1))
		_branches.append(b)
		_homes.append(b.transform)
	_beeper = ItemVisual.build(ItemDB.get_item(&"beeper"))
	add_child(_beeper)
	_beeper.transform = Transform3D(Basis.from_euler(Vector3(-0.85, 0.25, 0.0)), _point(_model, "slot") + Vector3.UP * 0.02)
	_led = _beeper.get_node_or_null("Led")
	_jar = _take(&"spardose", MORE)
	var spot := _point(_model, "jar")
	_jar.transform = Transform3D(Basis(Vector3.UP, 0.25), _ground(Vector2(spot.x + 0.42, spot.z)))
	print_on(_jar, "label", tr("Battery fund.\nNobody dares."), Palette.INK)
	_voice.stream = chirp()
	_voice.unit_size = 11.0
	_voice.max_distance = FAR
	_voice.volume_db = -7.0
	_voice.attenuation_filter_db = -10.0
	_voice.bus = Sfx.BUS_WORLD
	_voice.position = _beeper.position
	add_child(_voice)
	var body := _body()
	var round := CollisionShape3D.new()
	var tube := CylinderShape3D.new()
	tube.radius = 0.60
	tube.height = 1.10
	round.shape = tube
	round.position.y = 0.33
	body.add_child(round)
	add_child(body)
	_show_now()


func interaction_prompt(blob: Node) -> String:
	if taken or blob.get("carried"):
		return ""
	if done():
		return tr("E: Take the beeping thing")
	return tr("Hold E: Pull the branches away (%d/%d)") % [stage, FindLog.BRANCHES]


func work_time() -> float:
	return WORK_TIME


func start_work() -> void:
	Sfx.play("break_leaves", _model.global_position, -9.0, 1.2)


func show_stage(n: int, from: Blob = null) -> void:
	var before := stage
	stage = n
	if from == null or n <= before:
		_show_now()
		return
	for i in range(before, mini(n, FindLog.BRANCHES)):
		# von oben nach unten, abwechselnd nach links und rechts
		var b := _branches[FindLog.BRANCHES - 1 - i]
		var side := 1.0 if i % 2 == 0 else -1.0
		_bits.toss(b, Vector3(side * 1.9, 1.7, -1.1), Vector3(randf_range(-3, 3), side * 4.0, side * -3.0),
			func(p: Vector3) -> float: return _ground(Vector2(p.x, p.z)).y + 0.05, "break_leaves")
		Sfx.play("break_leaves", b.global_position, -2.0, randf_range(0.9, 1.1))
		if Fx._on():
			Fx.stage.burst(FxParticles.Form.DOT, 14, b.global_position, {"colors": [Color("4f8a4a"), Color("6fa65a"), Color("8a6a4a")], "dir": Vector3.UP,
				"spread": 0.8, "speed": Vector2(0.8, 2.2), "gravity": 5.0, "life": Vector2(0.5, 1.0), "size": Vector2(0.03, 0.07), "ground": global_position.y})
	if done():
		_time = EVERY - 0.35       # Er meldet sich sofort


func show_taken(finder: Blob) -> void:
	taken = true
	stage = FindLog.BRANCHES
	_beeper.visible = false
	_jar.visible = false
	if finder == null:
		_show_now()
		return
	Sfx.play("coin", _jar.global_position, -2.0)
	Sfx.play("pop", _beeper.global_position, -2.0, 0.9)
	var gone := ItemVisual.build(ItemDB.get_item(&"beeper"))
	add_child(gone)
	gone.position = _beeper.position
	launch(gone, Vector3(0, 0.45, -0.75), finder)
	if Fx._on():
		Fx.stage.word(tr("…silence."), global_position + Vector3.UP * 1.5, UiKit.BUTTER, 0.20)


func _show_now() -> void:
	_bits.clear()
	for i in _branches.size():
		_branches[i].transform = _homes[i]
		_branches[i].visible = i < FindLog.BRANCHES - stage
	_beeper.visible = not taken
	_jar.visible = not taken


## Piept auch, wenn niemand hinsieht: Man soll es ja hören.
func _process(dt: float) -> void:
	super(dt)
	if taken:
		return
	_time += dt
	if _time >= EVERY:
		_time = 0.0
		var cam := get_viewport().get_camera_3d()
		if cam and cam.global_position.distance_to(global_position) < FAR:
			_voice.play()
	if _led:
		_led.visible = _time < 0.30


func _live(dt: float) -> void:
	_bits.step(dt)
