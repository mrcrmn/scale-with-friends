class_name HaulSite
extends FindSpot
## Carls „Liquid Cooling“: Ein Fass voll Rechner liegt im flachen See, die Boje verrät es. Mit der Handwinde
## am Ufer kurbelt man es an Land, dann geht der Deckel auf. −Z zeigt aufs Wasser, bedient wird vom Land aus.

const WORK_TIME := 0.55          ## s je Kurbelumdrehung
const END := Vector2(1.25, -0.75) ## hier kommt das Fass an (x, z)
const END_YAW := PI - 0.30       ## Deckel zum Land, leicht zum Spieler gedreht
const LID := 1.95                ## so weit schwingt der Deckel auf (rad)
const WET: Array[Color] = [Color("a8d4e6"), Color("d8eef6"), Color("7fb9d4")]

var _winch: Node3D
var _crank: Node3D
var _barrel: Node3D
var _lid: Node3D
var _led: Node3D
var _buoy: Node3D
var _glow: OmniLight3D
var _rope := MeshInstance3D.new()
var _solid: CollisionShape3D
var _start := Vector2(0, -7)
var _shown := 0.0                ## gezeigter Fortschritt, läuft dem Stand nach
var _clicks := 0
var _open := 0.0
var _time := randf() * 10.0
var _water := 0.0


func _ready() -> void:
	var valley: ValleyLayout = world.valley
	var yaw := global_rotation.y
	var far := FindPlan.haul_from(valley, Vector2(global_position.x, global_position.z), yaw)
	_start = Vector2(-0.6, -(far if far > 0.0 else 7.0))
	_water = ValleyLayout.WATER_LEVEL - global_position.y
	_winch = _take(&"winde", MORE)
	_winch.rotation.y = PI
	_crank = _winch.get_node("Kurbel")
	print_on(_winch, "head", tr("LIQUID COOLING"), Color("2f6f9a"))
	print_on(_winch, "line", tr("Please do not crank"), Palette.INK)
	_barrel = _take(&"fass", MORE)
	_lid = _barrel.get_node("FassDeckel")
	_led = _barrel.get_node("FassLed")
	print_on(_barrel, "plate", tr("DEEP LEARNING"), Palette.INK, Vector3.UP, Vector3.FORWARD)
	_buoy = _take(&"boje", MORE)
	_glow = OmniLight3D.new()
	_glow.light_color = Color("7dffb0")
	_glow.omni_range = 2.2
	_glow.light_energy = 0.7
	_glow.shadow_enabled = false
	_glow.distance_fade_enabled = true
	_glow.distance_fade_begin = 45.0
	_glow.distance_fade_length = 15.0
	_barrel.add_child(_glow)
	_glow.position = Vector3(0.32, 0.45, -0.12)
	_rope.material_override = ModelLib.material("ind_rope")
	_rope.visibility_range_end = SEEN
	add_child(_rope)
	var body := _body()
	_box(body, Vector3(0.80, 1.30, 0.30), Transform3D(Basis(), Vector3(0, 0.62, 0)))
	add_child(body)
	var hull := _body()
	_solid = _box(hull, Vector3(0.70, 0.70, 1.45), Transform3D())
	_barrel.add_child(hull)
	_shown = share()
	_open = 1.0 if taken else 0.0
	_pose()


func interaction_prompt(blob: Node) -> String:
	if taken or blob.get("carried"):
		return ""
	if done():
		return tr("E: Open the hatch")
	return tr("Hold E: Crank it in") if stage == 0 else tr("Hold E: Crank it in (%d %%)") % roundi(share() * 100.0)


func work_time() -> float:
	return WORK_TIME


func start_work() -> void:
	Sfx.play("squeak", _crank.global_position, -13.0, randf_range(0.6, 0.75))


func show_stage(n: int, from: Blob = null) -> void:
	var before := stage
	stage = n
	if from == null or n <= before:
		_shown = share()
		_pose()
		return
	if done():
		_arrive()
	elif Fx._on():
		var at := _barrel.global_position
		at.y = ValleyLayout.WATER_LEVEL
		Fx.stage.burst(FxParticles.Form.PUFF, 6, at, {"colors": WET, "dir": Vector3.UP * 0.6, "spread": 0.9, "speed": Vector2(0.4, 1.0),
			"life": Vector2(0.4, 0.8), "size": Vector2(0.10, 0.22), "ground": at.y, "alpha": 0.6})


## Das Fass rumpelt an Land.
func _arrive() -> void:
	Sfx.play("thud", _barrel.global_position, 2.0, 0.75)
	Sfx.play("sparkle", _barrel.global_position, -6.0)
	if Fx._on():
		Fx.stage.word(tr("CLONK!"), _barrel.global_position + Vector3.UP * 0.9, UiKit.BUTTER, 0.22)
		Fx.stage.shake(0.15, _barrel.global_position)
		_spill(_barrel.global_position + Vector3.UP * 0.25, Vector3.UP, 26)


func show_taken(finder: Blob) -> void:
	taken = true
	stage = FindLog.steps(id)
	if finder == null:
		_open = 1.0
		_shown = 1.0
		_pose()
		return
	Sfx.play("latch", _lid.global_position, 0.0, 0.8)
	Sfx.play("squeak", _lid.global_position, -6.0, 0.5)
	Sfx.play("hydrant_spray", _lid.global_position, -9.0, 1.2)
	if Fx._on():
		_spill(_lid.global_position, -_barrel.global_basis.z * 1.5 + Vector3.UP * 0.3, 60)
	var card := ItemVisual.build(ItemDB.get_item(FindPlan.FINDS[id].item))
	add_child(card)
	card.position = _barrel.transform * _point(_barrel, "slot")
	var out := -_barrel.basis.z
	launch(card, out * 0.95 + Vector3.UP * 0.55, finder)


## Wasser schwappt heraus.
static func _spill(at: Vector3, dir: Vector3, n: int) -> void:
	Fx.stage.burst(FxParticles.Form.DOT, n, at, {"colors": WET, "dir": dir, "spread": 0.55, "speed": Vector2(0.8, 2.8), "gravity": 9.8,
		"life": Vector2(0.5, 1.0), "size": Vector2(0.03, 0.09), "ground": at.y - 0.4, "over": 0.35})


func _live(dt: float) -> void:
	_time += dt
	var want := clampf((stage + minf(turning, 1.0)) / FindLog.steps(id), 0.0, 1.0)
	var moving := absf(_shown - want) > 0.0005
	var swinging := absf(_open - (1.0 if taken else 0.0)) > 0.001
	if moving:
		_shown = lerpf(_shown, want, 1.0 - exp(-10.0 * dt))
		var clicks := floori(_shown * FindLog.steps(id) * 5.0)
		if clicks != _clicks:
			_clicks = clicks
			Sfx.play("click", _crank.global_position, -9.0, 0.8)
	if swinging:
		_open = move_toward(_open, 1.0 if taken else 0.0, dt * 1.5)
	if moving or swinging:
		_pose()
	_led.visible = not taken and fmod(_time, 2.6) > 0.25
	_glow.visible = _led.visible
	_float()


func _pose() -> void:
	var p := _start.lerp(END, smoothstep(0.0, 1.0, _shown) * 0.35 + _shown * 0.65)
	var yaw := lerp_angle(PI, END_YAW, smoothstep(0.7, 1.0, _shown))
	_barrel.transform = _lie(p, yaw)
	_solid.disabled = _shown < 0.2
	_crank.rotation.x = -_shown * FindLog.steps(id) * TAU
	_lid.rotation.y = ease(_open, 0.5) * LID
	var a := _winch.transform * _point(_winch, "rope")
	var b := _barrel.transform * _point(_barrel, "ring")
	_rope.mesh = CableShape.mesh(_line(a, b, 0.10 + 0.12 * (1.0 - _shown)), 0.013)
	_float()


## Boje über dem Fass, am Ende bleibt sie am Wassersaum liegen.
func _float() -> void:
	var at := Vector2(_barrel.position.x, _barrel.position.z) + Vector2(-0.35, -1.0) * smoothstep(0.55, 1.0, _shown)
	var ground := _ground(at).y
	var afloat := clampf((_water - ground - 0.10) / 0.25, 0.0, 1.0)
	var y := lerpf(ground + 0.17, _water + 0.03 * sin(_time * 1.9), afloat)
	var sway := Vector3(0.10 * sin(_time * 1.3), 0.0, 0.12 * sin(_time * 1.7 + 1.0)) * afloat
	_buoy.transform = Transform3D(Basis.from_euler(sway + Vector3(0.0, 0.5, 1.1 * (1.0 - afloat))), Vector3(at.x, y, at.y))


## Fass auf dem Grund, der Länge nach am Hang ausgerichtet.
func _lie(p: Vector2, yaw: float) -> Transform3D:
	var ahead := Vector2(-sin(yaw), -cos(yaw))
	var a := _ground(p + ahead * 0.55)
	var b := _ground(p - ahead * 0.55)
	var pitch := atan2(a.y - b.y, 1.1)
	return Transform3D(Basis.from_euler(Vector3(pitch, yaw, 0.05)), Vector3(p.x, (a.y + b.y) * 0.5 + 0.345, p.y))


static func _line(a: Vector3, b: Vector3, sag: float) -> PackedVector3Array:
	var out := PackedVector3Array()
	for i in 15:
		var t := i / 14.0
		out.append(a.lerp(b, t) + Vector3.DOWN * sag * 4.0 * t * (1.0 - t))
	return out
