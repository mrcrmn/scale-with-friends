class_name TrailerModel
extends Node3D
## Aussehen des Turbinen-Anhängers: Modell aus turbines.glb mit Rädern, Lüfter, Klappe, Trommel, Zeigern,
## Lampen, Abgasfahne und Klang. Zeigt nur, was TurbineSync hineinschreibt; entscheidet nichts.

const FILE := "turbines.glb"
const W := 0.93                        ## halbe Breite der Haube, wie in build_turbines.py
const NOSE := -1.46
const TAIL := 1.98
const STACK := Vector3(0.0, 2.80, 1.30)      ## Öffnung des Auspuffs
const DRUM := Vector3(0.0, 0.94, -1.92)
const CABLE_EXIT := Vector3(-0.17, 0.74, -2.10)
const FILLER := Vector3(-1.0, 1.42, 1.30)    ## Tankstutzen, offen nach −X
const JOCKEY := Vector3(0.20, 0.0, -2.36)
const GAUGES: Array[float] = [-1.22, -1.00, -0.78]     ## z der Instrumente: Tank, Last, Drehzahl
const IDLE_SPIN := 0.62
const SPIN_UP := 0.16                  ## Anteil der Drehzahl je Sekunde
const SPIN_DOWN := 0.11
const SEE := 220.0

var trailer: Trailer
var number := 1
var running := false                   ## Zustand aus der Simulation
var share := 0.0                       ## Last 0–1
var fuel := 0.5
var lamp := &"off"                     ## off, ready, on, low, dry
var owned := false
var days := 0
var paid := 0.0                        ## so viel Kabel ist von der Trommel (0–1)
var night := false
var spin := 0.0
var sound: TurbineSound

var _wheels: Array[Node3D] = []
var _fan: Node3D
var _flap: Node3D
var _coil: Node3D
var _drum: Node3D
var _jockey: Node3D
var _chocks: Array[Node3D] = []
var _needles: Array[Node3D] = []
var _lamp: MeshInstance3D
var _lamp_mat := StandardMaterial3D.new()
var _beacon: MeshInstance3D
var _beacon_mat: StandardMaterial3D
var _sweep: SpotLight3D
var _panel_light: OmniLight3D
var _smoke: MeshInstance3D
var _smoke_mat: ShaderMaterial
var _air: MeshInstance3D
var _air_mat: ShaderMaterial
var _board: Label3D
var _plank: Label3D
var _logo: BrandSign
var _down := 1.0                       ## Stützrad: 1 = steht darauf
var _wind_drum := 0.0
var _shake := 0.0

static var _puffs: ArrayMesh


func _init(t: Trailer, n: int) -> void:
	trailer = t
	number = n
	name = "Model"
	_take(&"trailer")
	for i in Trailer.WHEELS.size():
		var w := _take(&"trailer_tire")
		w.position = Trailer.WHEELS[i]
		_wheels.append(w)
	_fan = _take(&"trailer_fan")
	_fan.position = Vector3(0, 1.40, NOSE - 0.024)
	_flap = _take(&"trailer_flap")
	_flap.position = STACK + Vector3(0, 0.0, 0.21)
	_drum = _take(&"trailer_drum")
	_drum.position = DRUM
	_coil = _take(&"trailer_coil")
	_coil.position = DRUM
	_jockey = _take(&"trailer_jockey")
	_jockey.position = JOCKEY
	for s: float in [-1.0, 1.0]:
		var c := _take(&"trailer_chock")
		c.position = Vector3(s * 0.82, 0.0, -0.39 - 0.42)
		_chocks.append(c)
	for z in GAUGES:
		var needle := _take(&"trailer_needle")
		needle.position = Vector3(-W - 0.049, 1.66, z)
		_needles.append(needle)
	_signs()
	_lights()
	_heat()


func _take(id: StringName) -> MeshInstance3D:
	var mi := ModelShelf.take(FILE, id)
	mi.visibility_range_end = SEE * 2.0 if id == &"trailer" or id == &"trailer_tire" else 60.0
	add_child(mi)
	return mi


## Fläche mit Blick nach −X bzw. +X, ein Stück vor der Haube
static func on_side(left: bool, y: float, z: float, out := 0.02) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, -PI * 0.5 if left else PI * 0.5), Vector3((-W - out) if left else (W + out), y, z))


func _text(text: String, size: int, at: Transform3D, wide: float, color := Palette.INK) -> Label3D:
	var l := Shapes.label(text, size, color)
	l.outline_size = 0
	l.double_sided = false
	SignText.fit(l, wide, 1.0, size * 0.0025)
	l.transform = at
	l.visibility_range_end = 45.0
	add_child(l)
	return l


func _signs() -> void:
	_board = _text("", 62, on_side(false, 1.50, 1.30, 0.017), 0.86)
	_logo = BrandSign.new()
	_logo.kind = BrandSign.Kind.CAR
	_logo.transform = on_side(false, 1.54, -1.00, 0.016)
	add_child(_logo)
	_plank = _text("", 52, Transform3D(Basis(), Vector3(-0.48, 1.50, TAIL + 0.026)), 0.52, Color("4a3428"))
	_text("MW 50%d" % number, 34, Transform3D(Basis(), Vector3(0, 0.90, TAIL + 0.028)), 0.6)
	for l: Array in [[Transform3D(Basis(Vector3.UP, PI), Vector3(-0.70, 1.26, NOSE - 0.005)), 120], [on_side(true, 1.80, 1.62, 0.005), 90]]:
		var big := _text(str(number), l[1], l[0], 0.4, Palette.WHITE)
		big.visibility_range_end = 120.0
	for i in GAUGES.size():
		_text([tr("FUEL"), tr("LOAD"), tr("SPEED")][i], 13, on_side(true, 1.615, GAUGES[i], 0.048), 0.13)


func _lights() -> void:
	_lamp = _take(&"feed_lamp")
	_lamp.transform = Transform3D(Basis(Vector3.UP, PI), Vector3(-W - 0.018, 1.46, GAUGES[2]))
	_lamp_mat.roughness = 0.3
	_lamp_mat.emission_enabled = true
	_lamp.material_override = _lamp_mat
	_beacon = _take(&"trailer_beacon")
	_beacon.position = Vector3(-0.70, 2.075, 1.72)
	_beacon_mat = ModelLib.material("ind_lamp").duplicate()
	_beacon_mat.emission_enabled = true
	_beacon_mat.emission = Color(1.0, 0.45, 0.08)
	_beacon.material_override = _beacon_mat
	_sweep = SpotLight3D.new()
	_sweep.position = _beacon.position + Vector3.UP * 0.08
	_sweep.light_color = Color(1.0, 0.55, 0.18)
	_sweep.spot_range = 15.0
	_sweep.spot_angle = 38.0
	_sweep.spot_attenuation = 0.8
	_panel_light = OmniLight3D.new()
	_panel_light.position = Vector3(-1.55, 2.15, -0.7)
	_panel_light.light_color = Color(1.0, 0.86, 0.62)
	_panel_light.omni_range = 4.2
	for l: Light3D in [_sweep, _panel_light]:
		l.shadow_enabled = false
		l.distance_fade_enabled = true
		l.distance_fade_begin = 45.0
		l.distance_fade_length = 15.0
		l.visible = false
		add_child(l)


## Wölkchen für die Abgasfahne, ein Netz für alle Turbinen
static func puffs() -> ArrayMesh:
	if _puffs:
		return _puffs
	const COUNT := 32
	var ball := SphereMesh.new()
	ball.radius = 1.0
	ball.height = 2.0
	ball.radial_segments = 10
	ball.rings = 5
	var source := ball.get_mesh_arrays()
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in COUNT:
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		for channel: int in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_INDEX]:
			arrays[channel] = source[channel]
		var uv := PackedVector2Array()
		uv.resize((source[Mesh.ARRAY_VERTEX] as PackedVector3Array).size())
		uv.fill(Vector2(float(k) / COUNT, 0))
		arrays[Mesh.ARRAY_TEX_UV2] = uv
		var part := ArrayMesh.new()
		part.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		tool.append_from(part, 0, Transform3D())
	_puffs = tool.commit()
	return _puffs


func _heat() -> void:
	_smoke_mat = ShaderMaterial.new()
	_smoke_mat.shader = load("res://vehicles/trailer/exhaust.gdshader")
	_smoke_mat.set_shader_parameter("seed", number * 0.37)
	_smoke = MeshInstance3D.new()
	_smoke.mesh = puffs()
	_smoke.material_override = _smoke_mat
	_smoke.custom_aabb = AABB(Vector3(-4, -1, -4), Vector3(12, 12, 10))
	_smoke.visibility_range_end = 420.0
	_air_mat = ShaderMaterial.new()
	_air_mat.shader = load("res://vehicles/trailer/shimmer.gdshader")
	_air_mat.render_priority = -1       # zeigt das Bild ohne Durchsichtiges, also vor dem Rauch zeichnen, sonst verschluckt es ihn
	var quad := QuadMesh.new()
	quad.size = Vector2(2.6, 4.2)
	quad.center_offset = Vector3(0, 2.0, 0)
	_air = MeshInstance3D.new()
	_air.mesh = quad
	_air.material_override = _air_mat
	_air.custom_aabb = AABB(Vector3(-1.4, 0, -1.4), Vector3(2.8, 4.3, 2.8))
	_air.visibility_range_end = 55.0
	for mi: MeshInstance3D in [_smoke, _air]:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visible = false
		mi.top_level = true             # Rauch steigt senkrecht, auch wenn der Anhänger schief steht
		add_child(mi)
	sound = TurbineSound.new()
	sound.position = STACK + Vector3.DOWN * 0.8
	add_child(sound)


## Zustand aus der Simulation übernehmen.
func show_source(t: TurbineSource) -> void:
	running = t.is_running()
	share = t.load_share()
	fuel = t.fuel
	var day := int(t.run_h / 24.0) + 1
	if day != days or owned != t.owned or _board.text == "":
		days = day
		owned = t.owned
		_board.text = tr("PROPERTY OF YOU.\nFINALLY.") if owned else tr("MEGAWATT MIKE'S\nPower to go")
		SignText.fit(_board, 0.82, 0.62, 0.16)
		_plank.text = tr("TEMPORARY\nDay %d") % days
		SignText.fit(_plank, 0.49, 0.46, 0.17)
	lamp = &"off"
	if t.state == TurbineSource.DRY:
		lamp = &"dry"
	elif running:
		lamp = &"low" if fuel < TurbineSource.LOW else &"on"
	elif t.socket >= 0:
		lamp = &"ready"


func _process(delta: float) -> void:
	var goal := lerpf(IDLE_SPIN, 1.0, share) if running else 0.0
	spin = move_toward(spin, goal, delta * (SPIN_UP if goal > spin else SPIN_DOWN))
	sound.follow(spin)
	var cam := get_viewport().get_camera_3d()
	var far := cam.global_position.distance_to(global_position) if cam else 0.0
	if far > SEE and spin <= 0.0 and not trailer.is_towed():
		return
	for i in _wheels.size():
		var hub := trailer.hub(i)
		if trailer.wheels[i].at.x < 0.0:
			hub.basis = hub.basis * Basis(Vector3.UP, PI)          # Kappe zeigt nach außen
		_wheels[i].transform = hub
	_down = move_toward(_down, 0.0 if trailer.is_towed() else 1.0, delta * 2.2)
	_jockey.position.y = JOCKEY.y + 0.27 * (1.0 - _down)
	for c in _chocks:
		c.visible = not trailer.is_towed()
	_fan.rotation.z = wrapf(_fan.rotation.z + spin * spin * 34.0 * delta, -PI, PI)
	_fan.scale.z = 0.6
	_flap.rotation.x = lerp_angle(_flap.rotation.x, deg_to_rad(78.0 + sin(Time.get_ticks_msec() * 0.031) * 4.0 * spin) * smoothstep(0.12, 0.5, spin), 1.0 - exp(-delta * 8.0))
	_coil.scale = Vector3(1.0, lerpf(1.0, 0.62, paid), lerpf(1.0, 0.62, paid))
	_wind_drum = lerpf(_wind_drum, paid, 1.0 - exp(-delta * 9.0))
	_drum.rotation.x = _wind_drum * 60.0
	_coil.rotation.x = _drum.rotation.x
	var shiver := sin(Time.get_ticks_msec() * 0.05) * 0.02 * spin
	for i in 3:
		var v: float = [fuel, share if running else 0.0, spin][i]
		var a := deg_to_rad(215.0 - 250.0 * clampf(v + shiver, 0.0, 1.03))
		_needles[i].basis = Basis(Vector3.UP, -PI * 0.5) * Basis(Vector3.BACK, a)
	# Unter Last zittert die Haube ein wenig
	_shake += delta
	position.y = sin(_shake * 71.0) * 0.0016 * spin if not trailer.is_towed() else 0.0
	_shine(delta)
	var up := smoothstep(0.15, 0.9, spin) * lerpf(0.75, 1.0, share)
	_smoke.visible = up > 0.01
	_air.visible = up > 0.01
	if _smoke.visible:
		_smoke.global_transform = Transform3D(Basis(), to_global(STACK))
		_air.global_transform = Transform3D(Basis(), to_global(STACK) + Vector3.UP * 0.05)
		_smoke_mat.set_shader_parameter("power", up)
		_air_mat.set_shader_parameter("power", up)


func _shine(_delta: float) -> void:
	var t := Time.get_ticks_msec() * 0.001
	var color: Color = {&"off": Color("4b4a55"), &"ready": Palette.LED_YELLOW, &"on": Palette.LED_GREEN, &"low": Palette.LED_YELLOW, &"dry": Palette.LED_RED}[lamp]
	var lit := 0.0 if lamp == &"off" else 1.0
	if lamp == &"low" or lamp == &"dry":
		lit = 1.0 if fmod(t, 0.8) < 0.45 else 0.1
	_lamp_mat.albedo_color = color
	_lamp_mat.emission = color
	_lamp_mat.emission_energy_multiplier = lit * 0.75
	var turns := spin > 0.05 or trailer.is_towed()
	var a := t * 5.2 + number
	var facing := 0.0
	var cam := get_viewport().get_camera_3d()
	if cam:
		var to := (cam.global_position - global_position).normalized()
		facing = maxf(0.0, Vector3(sin(a), 0, cos(a)).dot(to))
	_beacon_mat.emission_energy_multiplier = (0.5 + 5.0 * pow(facing, 6.0)) if turns else 0.0
	_sweep.visible = turns and night
	_sweep.light_energy = 3.2
	_sweep.basis = global_basis.inverse() * Basis(Vector3.UP, a + PI) * Basis(Vector3.RIGHT, -0.12)
	_panel_light.visible = night and (spin > 0.05 or lamp != &"off")
	_panel_light.light_energy = 0.9


func cable_exit() -> Vector3:
	return trailer.global_transform * CABLE_EXIT


## Hier hängt der Stecker, solange das Kabel auf der Trommel ist (Kontakte nach oben).
func holster() -> Transform3D:
	return trailer.global_transform * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(-0.41, 0.90, -2.02))


## Stutzen: Die Zapfpistole steckt mit −Z nach innen.
func filler() -> Transform3D:
	return trailer.global_transform * Transform3D(Basis(Vector3.UP, -PI * 0.5) * Basis(Vector3.RIGHT, -0.35), FILLER)
