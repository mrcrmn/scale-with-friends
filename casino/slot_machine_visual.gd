class_name SlotMachineVisual
extends Node3D
## Aussehen und Animation eines Spielautomaten (assets/models/casino.glb, tools/blender/casino_slot.py).
## Kennt keine Regeln: spin() bekommt die fertigen Fächer und den Gewinn. Die Animation ist eine reine
## Funktion der Zeit seit dem Start; im Ruhezustand rechnet nichts (die Lampen blinken im Shader).
## Ursprung am Boden in der Mitte, Vorderseite nach −Z.

signal reel_stopped(index: int)
## Einmal je Dreh, wenn alle Walzen stehen; danach läuft die Gewinnanzeige.
signal finished(win: int)

const FILE := "casino.glb"
const REELS := 3
const SLOTS := 10
## Bilder in Fach 0 bis 9, auf allen Walzen gleich
const STRIP: Array[StringName] = [&"unicorn", &"fan", &"gpu", &"coffee", &"fan", &"server", &"gpu", &"fan", &"coffee", &"server"]
## Drehung einer Walze um X je Fach. Negativ: Fach s liegt bei rotation.x = s * STEP auf der Gewinnlinie,
## die Bilder laufen nach unten durchs Fenster, darüber steht Fach s + 1, darunter s − 1.
const STEP := -TAU / SLOTS
const STOP_AT: Array[float] = [0.9, 1.4, 1.9]   ## s nach dem Start, von links nach rechts
const SETTLE := 0.2                             ## Nachfedern einer Walze
## Dauer bis finished; bei zwei gleichen großen Symbolen kommt TEASE_TIME dazu (siehe duration).
const SPIN_TIME := 2.1
const TEASE_TIME := 0.8
const TEASE: Array[StringName] = [&"unicorn", &"gpu", &"server"]
const BIG_WIN := 10
const JACKPOT := 100

const SPEED := 15.0            ## rad/s der laufenden Walzen
const RUN_UP := 0.18           ## s bis zum vollen Tempo
const RECOIL := 0.11           ## rad, die eine Walze beim Anhalten überschwingt
const LEVER_PULL := -1.1       ## rad, Hebel ganz gezogen
const LEVER_TIME := 1.0
const BUTTON_DEPTH := 0.012
const DETAIL_RANGE := 22.0     ## weiter weg (von der Straße aus) bleibt nur das Gehäuse
const TITLE_HEIGHT := 0.13
const TEXT_HEIGHT := 0.062

static var _bulb_mat: ShaderMaterial

var tint := Color.WHITE
var title := ""
var _model: MeshInstance3D
var _reels: Array[Node3D] = []
var _lever: Node3D
var _button: MeshInstance3D
var _button_rest := Vector3.ZERO
var _lamp: MeshInstance3D
var _bulbs: MeshInstance3D
var _line: MeshInstance3D
var _text: Label3D
var _text_width := 0.44
var _light: OmniLight3D        ## nur bei Gewinn an
var _coins: CPUParticles3D
var _confetti: CPUParticles3D

var _t := 0.0                  ## s seit dem Start des Drehs
var _spinning := false
var _stops := PackedInt32Array([0, 0, 0])
var _from: Array[float] = [0.0, 0.0, 0.0]        ## Winkel der Walzen beim Start
var _way: Array[float] = [0.0, 0.0, 0.0]         ## Weg der Walzen (rad)
var _stop_at: Array[float] = [0.0, 0.0, 0.0]
var _stopped := 0
var _tease := false
var _win := 0
var _show := 0.0               ## s der Gewinnanzeige, die noch laufen


func _init(tint_color := Color("e85d3a"), machine_title := "") -> void:
	tint = tint_color
	title = machine_title
	name = "SlotMachine"
	# Alles bewegt sich je Bild, nicht im Physiktakt
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	set_process(false)
	_model = ModelShelf.take(FILE, &"SlotMachine")
	if _model == null:
		return
	add_child(_model)
	var swap := {
		"tint": Palette.mat(tint),
		"tint_dark": Palette.mat(tint.darkened(0.25)),
		"tint_light": Palette.mat(tint.lightened(0.35)),
		"casino_sign": Palette.mat(tint.darkened(0.12), 0.35),
	}
	for mi in ModelLib.meshes(_model):
		ModelLib.paint(mi, swap)
	for i in REELS:
		_reels.append(_model.get_node("Reel%d" % i) as Node3D)
	_lever = _model.get_node("Lever") as Node3D
	# Feste und drehende Teile je zu einer Fläche; Knopf, Leuchte und Linie wechseln ihr Material
	for mi: MeshInstance3D in [_model, _reels[0], _reels[1], _reels[2], _lever]:
		BakedMesh.bake(mi)
	_button = _model.get_node("Button") as MeshInstance3D
	_button_rest = _button.position
	_lamp = _model.get_node("Lamp") as MeshInstance3D
	_bulbs = _model.get_node("Bulbs") as MeshInstance3D
	_bulbs.material_override = bulb_material()
	_line = _model.get_node("Line") as MeshInstance3D
	for mi: MeshInstance3D in [_reels[0], _reels[1], _reels[2], _button, _lamp, _bulbs, _line, _model.get_node("Screen")]:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visibility_range_end = DETAIL_RANGE
	_build_texts()


## Material der Lampenketten, auch für das Vordach des Casinos.
static func bulb_material() -> ShaderMaterial:
	if _bulb_mat == null:
		_bulb_mat = ShaderMaterial.new()
		_bulb_mat.shader = load("res://casino/bulbs.gdshader")
	return _bulb_mat


func _build_texts() -> void:
	# Lage der Schrift aus Blender: x, y, z, Drehung, Breite
	var at: Array = (_model.get_meta("extras", {}) as Dictionary).get("labels", [0.0, 1.538, -0.25, PI, 0.54])
	var sign_text := _label(title, UiKit.font(&"title"), Color("fff6df"))
	sign_text.outline_size = 18
	sign_text.outline_modulate = tint.darkened(0.62)
	sign_text.position = Vector3(at[0], at[1], at[2])
	fit(sign_text, at[4], TITLE_HEIGHT)
	_model.add_child(sign_text)
	_text = _label("", UiKit.font(&"mono"), Color("ffd98a"))
	_text.position = Vector3(0, 0, -0.002)
	_model.get_node("Screen").add_child(_text)


func _label(text: String, font: Font, color: Color) -> Label3D:
	var l := Shapes.label(text, 72, color)
	l.font = font
	l.outline_size = 0
	l.double_sided = false
	l.visibility_range_end = DETAIL_RANGE * 0.7
	l.rotation.y = PI   # Vorderseite zeigt nach −Z
	return l


## Schrift so groß, dass sie in Breite und Höhe passt.
static func fit(label: Label3D, width: float, height: float) -> void:
	var size := label.font.get_multiline_string_size(label.text, HORIZONTAL_ALIGNMENT_CENTER, -1, label.font_size)
	label.pixel_size = minf(height / maxf(size.y, 1.0), width / maxf(size.x, 1.0))


# --- Bedienung ------------------------------------------------------------------------------------

## Text auf der Anzeige unter den Walzen.
func set_text(text: String, color := Color("ffd98a")) -> void:
	if _text == null:
		return
	_text.text = text
	_text.modulate = color
	fit(_text, _text_width, TEXT_HEIGHT)


## Walzen ohne Animation stellen (neu verbundene Mitspieler).
func set_stops(stops: PackedInt32Array) -> void:
	_spinning = false
	_show = 0.0
	_stopped = REELS
	for i in REELS:
		_stops[i] = posmod(stops[i], SLOTS)
		_reels[i].rotation.x = angle_of(_stops[i])
	_rest()


func is_spinning() -> bool:
	return _spinning


## Fach, das gerade auf der Gewinnlinie liegt (aus der Drehung gelesen).
func shown_stop(reel: int) -> int:
	return posmod(roundi(_reels[reel].rotation.x / STEP), SLOTS)


## Drehung einer Walze, bei der dieses Fach auf der Linie liegt.
static func angle_of(stop: int) -> float:
	return posmod(stop, SLOTS) * STEP


## Zappelt die dritte Walze länger? Ja, wenn die ersten beiden dasselbe große Symbol zeigen.
static func is_tease(stops: PackedInt32Array) -> bool:
	var a := STRIP[posmod(stops[0], SLOTS)]
	return a in TEASE and a == STRIP[posmod(stops[1], SLOTS)]


## Zeit von spin() bis finished.
static func duration(stops: PackedInt32Array) -> float:
	return SPIN_TIME + (TEASE_TIME if is_tease(stops) else 0.0)


## Ein Dreh: Hebel, Walzen, Signale, danach die Gewinnanzeige. win zählt in Einsätzen.
func spin(stops: PackedInt32Array, win: int) -> void:
	if _reels.is_empty():
		return
	if _spinning:
		set_stops(_stops)   # vorigen Dreh sofort zu Ende bringen
	_rest()
	_win = win
	_t = 0.0
	_stopped = 0
	_show = 0.0
	_tease = is_tease(stops)
	for i in REELS:
		_stops[i] = posmod(stops[i], SLOTS)
		_stop_at[i] = STOP_AT[i] + (TEASE_TIME if _tease and i == REELS - 1 else 0.0)
		_from[i] = _reels[i].rotation.x
		# Weg in Laufrichtung (Winkel nimmt ab): Rest bis zum Fach plus ganze Umdrehungen
		var rest := fposmod(_from[i] - angle_of(_stops[i]), TAU)
		var turns := maxi(1, roundi((SPEED * (_stop_at[i] - RUN_UP * 0.5) * (0.7 if _stop_at[i] > STOP_AT[i] else 1.0) - rest) / TAU))
		_way[i] = rest + turns * TAU
	_spinning = true
	_button.set_surface_override_material(_surface(_button, "casino_button"), Palette.mat(Color("8f2f2a"), 0.05))
	_bulbs.set_instance_shader_parameter(&"run", 1.0)
	set_process(true)


# --- Ablauf ---------------------------------------------------------------------------------------

func _process(delta: float) -> void:
	_t += delta
	if _spinning:
		_pose_controls()
		for i in REELS:
			_reels[i].rotation.x = _from[i] - _travel(i, _t)
		while _stopped < REELS and _t >= _stop_at[_stopped]:
			_stopped += 1
			reel_stopped.emit(_stopped - 1)
		if _spinning and _t >= _stop_at[REELS - 1] + SETTLE:
			_finish()
	elif _show > 0.0:
		_show -= delta
		_pose_show()
		if _show <= 0.0:
			_rest()
	else:
		_rest()


## Zurückgelegter Weg einer Walze: Anlauf, gleichmäßiger Lauf, harter Halt mit Nachfedern.
func _travel(i: int, t: float) -> float:
	var way := _way[i]
	var end := _stop_at[i]
	if t >= end:
		var s := (t - end) / SETTLE
		return way + (RECOIL * sin(s * 7.5) * (1.0 - s) * (1.0 - s) if s < 1.0 else 0.0)
	var slow_from := STOP_AT[i] - 0.5 if end > STOP_AT[i] else end   # Zappeln: ab hier wird sie langsamer
	const SLOWDOWN := 2.4
	var v := way / (slow_from - RUN_UP * 0.5 + (end - slow_from) / SLOWDOWN)
	if t < RUN_UP:
		return v * t * t / (2.0 * RUN_UP)
	if t <= slow_from:
		return v * (t - RUN_UP * 0.5)
	var u := (t - slow_from) / (end - slow_from)
	var run := v * (slow_from - RUN_UP * 0.5) + v * (end - slow_from) / SLOWDOWN * (1.0 - pow(1.0 - u, SLOWDOWN))
	return run + sin(t * 34.0) * 0.06 * smoothstep(0.35, 0.7, u) * (1.0 - u)


## Hebel zieht durch und federt zurück, der Startknopf ist gedrückt.
func _pose_controls() -> void:
	var a := 0.0
	if _t < 0.28:
		a = smoothstep(0.0, 0.28, _t)
	elif _t < LEVER_TIME:
		var u := (_t - 0.28) / (LEVER_TIME - 0.28)
		a = exp(-5.5 * u) * cos(u * 11.0) * (1.0 - u)
	_lever.rotation.x = LEVER_PULL * a
	var press := smoothstep(0.0, 0.06, _t) * (1.0 - smoothstep(0.3, 0.5, _t))
	_button.position = _button_rest - _button.basis.y * BUTTON_DEPTH * press


func _finish() -> void:
	_spinning = false
	for i in REELS:
		_reels[i].rotation.x = angle_of(_stops[i])
	_rest()
	if _win > 0:
		_start_show()
	finished.emit(_win)


## Alles in Ruhelage; ab hier rechnet nichts mehr.
func _rest() -> void:
	if _reels.is_empty():
		return
	set_process(false)
	_lever.rotation.x = 0.0
	_button.position = _button_rest
	_button.set_surface_override_material(_surface(_button, "casino_button"), ModelLib.material("casino_button"))
	_lamp.rotation.y = 0.0
	_lamp.set_surface_override_material(_surface(_lamp, "casino_beacon"), ModelLib.material("casino_beacon"))
	_lamp.set_surface_override_material(_surface(_lamp, "casino_flash"), ModelLib.material("casino_flash"))
	_line.material_override = null
	_model.rotation.z = 0.0
	_bulbs.set_instance_shader_parameter(&"run", 0.0)
	if _light:
		_light.visible = false
	if _coins:
		_coins.emitting = false


# --- Gewinnanzeige --------------------------------------------------------------------------------

func _start_show() -> void:
	_show = 8.0 if _win >= JACKPOT else (4.0 if _win >= BIG_WIN else 1.6)
	_t = 0.0
	_bulbs.set_instance_shader_parameter(&"run", 2.0 if _win >= JACKPOT else 1.0)
	_lamp.set_surface_override_material(_surface(_lamp, "casino_beacon"), Palette.mat(Color(1.0, 0.36, 0.12, 0.62), 0.9))
	_lamp.set_surface_override_material(_surface(_lamp, "casino_flash"), Palette.mat(Color("fff0c0"), 3.0))
	if _light == null:
		_light = OmniLight3D.new()
		_light.position = Vector3(0, 1.75, -0.45)
		_light.omni_range = 2.6
		_light.light_color = Color("ff9a4a")
		add_child(_light)
	_light.visible = true
	if _win >= BIG_WIN:
		_coins = _coins if _coins else _build_coins()
		_coins.amount = 90 if _win >= JACKPOT else 26
		_coins.initial_velocity_max = 2.3 if _win >= JACKPOT else 1.7
		_coins.emitting = true
	if _win >= JACKPOT:
		_confetti = _confetti if _confetti else _build_confetti()
		_confetti.restart()
	set_process(true)


func _pose_show() -> void:
	var on := fmod(_t, 0.36) < 0.2
	_line.material_override = Palette.mat(Color("ffe27a"), 2.0) if on else null
	_lamp.rotation.y += get_process_delta_time() * 9.0
	_light.light_energy = 0.5 + 0.5 * sin(_t * 18.0)
	if _win >= BIG_WIN and _coins.emitting and _show < 0.8:
		_coins.emitting = false
	if _win >= JACKPOT:
		_model.rotation.z = sin(_t * 41.0) * 0.006 * clampf(1.6 - _t, 0.0, 1.0)


## Münzen aus dem Auswurf über der Schale; sie verschwinden, bevor sie im Boden stecken.
func _build_coins() -> CPUParticles3D:
	var coin := CylinderMesh.new()
	coin.top_radius = 0.022
	coin.bottom_radius = 0.022
	coin.height = 0.007
	coin.radial_segments = 10
	coin.rings = 0
	coin.material = ModelLib.material("casino_gold")
	var p := _particles(coin, 26, 0.52)
	p.position = Vector3(0, 0.31, -0.29)
	p.direction = Vector3(0, 1.0, -0.75)
	p.spread = 24.0
	p.initial_velocity_min = 1.0
	p.initial_velocity_max = 1.7
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(0.06, 0.004, 0.004)
	return p


func _build_confetti() -> CPUParticles3D:
	var chip := QuadMesh.new()
	chip.size = Vector2(0.035, 0.022)
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 0.6
	chip.material = m
	var p := _particles(chip, 110, 2.6)
	p.one_shot = true
	p.explosiveness = 0.85
	p.position = Vector3(0, 1.75, -0.15)
	p.direction = Vector3(0, 1.0, -0.55)
	p.spread = 38.0
	p.initial_velocity_min = 1.6
	p.initial_velocity_max = 3.6
	p.gravity = Vector3(0, -2.6, 0)
	p.damping_min = 0.6
	p.damping_max = 1.4
	var colors := Gradient.new()
	colors.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
	var list: Array[Color] = [Color("f2669c"), Color("f5bd3a"), Color("4aa3e0"), Color("4fb878"), Color("9b6fe0")]
	for i in list.size():
		if i < 2:
			colors.set_offset(i, i / float(list.size()))
			colors.set_color(i, Palette.natural(list[i]))
		else:
			colors.add_point(i / float(list.size()), Palette.natural(list[i]))
	p.color_initial_ramp = colors
	return p


func _particles(mesh: Mesh, amount: int, lifetime: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.emitting = false
	p.mesh = mesh
	p.amount = amount
	p.lifetime = lifetime
	p.gravity = Vector3(0, -9.8, 0)
	p.angle_max = 360.0
	p.angular_velocity_min = -720.0
	p.angular_velocity_max = 720.0
	p.particle_flag_rotate_y = false
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p)
	return p


## Fläche eines Netzes mit diesem Material aus Blender.
static func _surface(mi: MeshInstance3D, material: String) -> int:
	for i in mi.mesh.get_surface_count():
		var m := mi.mesh.surface_get_material(i)
		if m and m.resource_name.trim_prefix("swf_") == material:
			return i
	return 0
