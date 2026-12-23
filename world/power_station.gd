class_name PowerStation
extends Node3D
## Das alte Atomkraftwerk „Valley Atomic“ hinter dem Umspannwerk: Ruine, Baustelle, Betrieb, Notabschaltung.
## Nur Aussehen, Kollision, Licht und Klang; die Regeln kommen von außen über show_state(), turn_valve()
## und set_dials(). Ursprung am Boden, Norden −Z, Tor bei +X. Maße: PowerStationPlan, Farben und Zustände:
## PowerStationLook, Modell: tools/blender/build_power_station.py.

const RUIN := &"ruin"                       ## amount ohne Bedeutung
const BUILDING := &"building"               ## amount = Baufortschritt
const IDLE := &"idle"                       ## fertig, abgeschaltet
const STARTING := &"starting"               ## amount = Fortschritt des Hochfahrens
const RUNNING := &"running"                 ## amount = Leistung
const FAULT := &"fault"                     ## Notabschaltung; 1 frisch, 0 abgeklungen
const STATES: Array[StringName] = [RUIN, BUILDING, IDLE, STARTING, RUNNING, FAULT]

## Standplatz am Pult, Blick (−Z des Transforms) durchs Fenster auf die Ventile
const DESK := Transform3D(Basis(Vector3(-1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, -1)), Vector3(-1.3, 3.6, 18.45))
## Vier Ventile vor der Turbine: Ursprung am Handrad, +Z zum Spieler. STEAM, FEED WATER, HYPE RELIEF, COOLING
const VALVES: Array[Transform3D] = [
	Transform3D(Basis(Vector3(-1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, -1)), Vector3(-12, 1.25, 28.0)),
	Transform3D(Basis(Vector3(-1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, -1)), Vector3(-4, 1.25, 28.0)),
	Transform3D(Basis(Vector3(-1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, -1)), Vector3(4, 1.25, 28.0)),
	Transform3D(Basis(Vector3(-1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, -1)), Vector3(12, 1.25, 28.0)),
]
## Mitte der Einfahrt, +Z hinaus zum Foundry Loop
const GATE := Transform3D(Basis(Vector3(0, 0, -1), Vector3(0, 1, 0), Vector3(1, 0, 0)), Vector3(44, 0, 20))
## Anzeigen am Pult von links nach rechts, Werte 0–1 für set_dials()
const DIALS: Array[StringName] = [&"heat", &"pressure", &"water", &"power"]

const INSIDE := 130.0                       ## bis hier ist das Innere zu sehen
const DETAIL := 260.0                       ## bis hier Zaun, Gerüst, Schutt und Beiwerk
const NEAR := 60.0                          ## bis hier bewegen sich Zeiger, Ente und Handräder
const POLL := 0.25
const DIAL_SWEEP := deg_to_rad(120.0)
const WHEEL_TURNS := 3.0
const SPIN_SPEED := 13.0                    ## rad/s bei voller Drehzahl
const PUFFS := 40
const NEW := Vector2(90, 99)                ## „rise“ für Teile, die immer neu sind
const OLD := Vector2(-99, -90)              ## … und immer alt
const DOTS: Array[Vector3] = [Vector3(-32, 30.4, 30), Vector3(-15, 45.2, 5)]     ## Warnlichter außer an den Türmen

var state := RUIN
var amount := 0.0

var _first := true
var _goal := {}                             ## Ziel aus PowerStationLook.params()
var _now := {}                              ## Regler, wie sie gerade stehen
var _fresh := {}                            ## Bauabschnitt → 0 alt bis 1 neu
var _mat: ShaderMaterial
var _pool: ShaderMaterial
var _glass: ShaderMaterial
var _glass_old: ShaderMaterial
var _steam: Array[ShaderMaterial] = []
var _jets: ShaderMaterial
var _flare: ShaderMaterial
var _model: Node3D
var _outside: Node3D
var _inside: Node3D
var _signs: PowerStationSigns
var _sound: PowerStationSound
var _parts := {}                            ## Name → GeometryInstance3D
var _stage_of := {}                         ## Name → Bauabschnitt
var _bays: Array[Dictionary] = []
var _bay_key := -1
var _parts_key := -1
var _panels: Array[Dictionary] = []
var _wheels: Array[Node3D] = []
var _open: Array[float] = [0.0, 0.0, 0.0, 0.0]
var _open_shown: Array[float] = [0.0, 0.0, 0.0, 0.0]
var _needles: Array[Node3D] = []
var _needle_rest: Array[Transform3D] = []
var _flows: Array[Node3D] = []
var _flow_rest: Array[Transform3D] = []
var _dials := {}
var _own_dials := false                     ## set_dials() wurde benutzt, die Anzeigen folgen nur noch dem Spiel
var _dial_shown := {}
var _lights: Array[Dictionary] = []         ## {"light", "energy", "kind"}
var _alarms: Array[OmniLight3D] = []
var _shapes := {}                           ## when → Array[CollisionShape3D]
var _time := 0.0
var _poll := 0.0
var _night := 0.0
var _in_sight := true
var _close := true
var _brand := 0


func _init() -> void:
	name = "Kraftwerk"


func _ready() -> void:
	_model = (load("res://assets/models/" + PowerStationPlan.FILE) as PackedScene).instantiate() as Node3D
	_make_materials()
	_outside = _group("Aussen")
	_inside = _group("Innen")
	_build_outside()
	_build_inside()
	_build_many()
	_build_steam()
	_build_lights()
	_build_collision()
	_model.free()
	_signs = PowerStationSigns.new()
	add_child(_signs)
	for plate in _signs.plates:                 # die Schildtafeln altern mit dem Hof
		plate.mesh = _coded(plate.mesh, plate.get_meta("code"))
		plate.material_override = _mat
		_parts[plate] = plate
		_stage_of[plate] = &"yard"
	_signs.label_dials(_needle_rest)
	_sound = PowerStationSound.new()
	add_child(_sound)
	show_state(state, amount)


# --- Schnittstelle ------------------------------------------------------------------------------------

## Zustand zeigen. Beim ersten Mal sofort (Laden, später Beitritt), danach mit weichen Übergängen.
func show_state(new_state: StringName, new_amount: float) -> void:
	if not STATES.has(new_state):
		push_error("Kraftwerk: unbekannter Zustand %s" % new_state)
		return
	state = new_state
	amount = clampf(new_amount, 0.0, 1.0)
	if _mat == null:
		return                                  # noch nicht im Baum, _ready() ruft noch einmal
	_goal = PowerStationLook.params(state, amount)
	if _first:
		_first = false
		_fresh = (_goal.fresh as Dictionary).duplicate()
		for key: String in PowerStationLook.RATES:
			_now[key] = _goal[key]
		for m in _steam:
			_vent(m, _goal.steam > 0.02, true)
		_vent(_jets, _goal.jets > 0.02, true)
	else:
		for m in _steam:
			_vent(m, _goal.steam > 0.02, false)
		_vent(_jets, _goal.jets > 0.02, false)
	if not _own_dials:
		_dials = PowerStationLook.dials(state, amount)
	_switch_parts()
	_apply()


## Handrad index drehen, open 0 zu bis 1 ganz offen; das Manometer darüber folgt.
func turn_valve(index: int, open: float) -> void:
	if index >= 0 and index < _open.size():
		_open[index] = clampf(open, 0.0, 1.0)


## Zeiger am Pult stellen, Schlüssel aus DIALS, Werte 0–1 (grün ist die Mitte). Fehlende bleiben stehen.
func set_dials(values: Dictionary) -> void:
	_own_dials = true
	for key: StringName in DIALS:
		if values.has(key):
			_dials[key] = clampf(float(values[key]), 0.0, 1.0)


# --- Aufbau -------------------------------------------------------------------------------------------

func _group(id: String) -> Node3D:
	var n := Node3D.new()
	n.name = id
	add_child(n)
	return n


func _make_materials() -> void:
	_mat = ShaderMaterial.new()
	_mat.shader = load("res://world/power_station.gdshader")
	_paint_brand()
	_pool = ShaderMaterial.new()
	_pool.shader = load("res://world/power_station_pool.gdshader")
	_glass = ShaderMaterial.new()
	_glass.shader = load("res://world/power_station_glass.gdshader")
	_glass_old = _glass.duplicate() as ShaderMaterial
	_glass_old.set_shader_parameter("tint", Color("5f6a55"))
	_glass_old.set_shader_parameter("haze", 0.42)
	_flare = ShaderMaterial.new()
	_flare.shader = load("res://world/power_station_flare.gdshader")


## Firmenfarben in die Farbtabelle (Streifen am Reaktor, Kugeltank, Becken)
func _paint_brand() -> void:
	var b: Brand = Game.sim.brand if Game.sim != null else Brand.new()
	var sign := hash([b.primary_color(), b.secondary_color()]) | 1
	if sign == _brand:
		return
	_brand = sign
	var t := PowerStationLook.tables(b.primary_color(), b.secondary_color())
	for key: String in t:
		_mat.set_shader_parameter(key, t[key])


## Bauteil aus dem Modell übernehmen, mit seinem Ursprung aus Blender.
func _take(id: StringName, to: Node3D, stage := &"", rise := Vector2(0, 12), shadow := true) -> MeshInstance3D:
	var src := _model.find_child(id, true, false) as MeshInstance3D
	var mi := MeshInstance3D.new()
	mi.name = id
	mi.mesh = src.mesh
	mi.position = src.position
	if src.has_meta("extras"):
		mi.set_meta("extras", src.get_meta("extras"))
	mi.material_override = _mat
	if not shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.set_instance_shader_parameter("rise", rise)
	to.add_child(mi)
	_parts[id] = mi
	if stage != &"":
		_stage_of[id] = stage
	return mi


func _build_outside() -> void:
	for i in 2:
		var t := _take(&"Tower", _outside, &"towers", Vector2(0, 42))
		_parts.erase(&"Tower")
		_stage_of.erase(&"Tower")
		t.name = "Tower%d" % i
		t.position = PowerStationPlan.TOWERS[i]
		t.set_instance_shader_parameter("seed", 1.0 + i)
		_parts[StringName(t.name)] = t
		_stage_of[StringName(t.name)] = &"towers"
	_take(&"Hall", _outside, &"hall", Vector2(0, 15))
	_take(&"HallPatch", _outside, &"hall", NEW)
	_take(&"Reactor", _outside, &"reactor", Vector2(0, 29))
	_take(&"DomePatch", _outside, &"reactor", NEW)
	_take(&"Stack", _outside, &"stack", Vector2(0, 52))
	_take(&"Bridge", _outside, &"yard", Vector2(0, 7))
	_take(&"Yard", _outside, &"yard", Vector2(0, 9))
	_take(&"Gate", _outside, &"yard", Vector2(0, 7))
	_take(&"Barrier", _outside, &"yard", Vector2(0, 2), false).position = PowerStationPlan.BARRIER
	_take(&"LinesNew", _outside, &"", NEW, false)
	_take(&"LinesOld", _outside, &"", OLD, false)
	_take(&"Boards", _outside, &"", OLD)
	_take(&"Paint", _outside, &"", Vector2(0, 26), false).set_instance_shader_parameter("peel", 1.0)
	_take(&"RuinOut", _outside, &"", OLD)
	_take(&"SiteOut", _outside, &"", NEW)
	_take(&"CraneMast", _outside, &"", NEW)
	_take(&"CraneJib", _outside, &"", NEW, false).position = PowerStationPlan.CRANE
	var hook := _take(&"CraneHook", _outside, &"", NEW, false)
	hook.reparent(_parts[&"CraneJib"], false)
	hook.position = Vector3(17.0, 0.75, 0.0)
	for id: StringName in [&"GlassNew", &"GlassOld"]:
		_take(id, _outside, &"", Vector2.ZERO, false).material_override = _glass if id == &"GlassNew" else _glass_old
	for id: StringName in [&"Tower0", &"Tower1", &"Reactor", &"DomePatch", &"Stack"]:
		(_parts[id] as GeometryInstance3D).set_instance_shader_parameter("flood_share", 1.0 if id != &"Stack" else 0.6)
	for id: StringName in [&"RuinOut", &"SiteOut", &"Yard", &"Gate", &"Barrier", &"Boards", &"LinesOld", &"LinesNew"]:
		(_parts[id] as GeometryInstance3D).visibility_range_end = DETAIL if id != &"RuinOut" else 420.0


func _build_inside() -> void:
	_take(&"HallIn", _inside, &"hall", Vector2(0, 10))
	_take(&"Control", _inside, &"hall", Vector2(0, 8), false)
	_take(&"ReactorIn", _inside, &"reactor", Vector2(0, 12), false)
	_take(&"Rotor", _inside, &"hall", Vector2(0, 5), false).position = PowerStationPlan.ROTOR
	_take(&"Rods", _inside, &"reactor", NEW, false).position = PowerStationPlan.RODS
	_take(&"RuinIn", _inside, &"", OLD)
	_take(&"SiteIn", _inside, &"", NEW, false)
	var water := _take(&"Water", _inside, &"", Vector2.ZERO, false)
	water.position = PowerStationPlan.POOL
	water.material_override = _pool
	_take(&"Duck", _inside, &"", Vector2.ZERO, false)
	var button := _take(&"Button", _inside, &"", Vector2.ZERO, false)
	button.position = PowerStationPlan.BUTTON
	for i in VALVES.size():
		var wheel := _copy(&"Wheel", _inside, VALVES[i])
		wheel.name = "Rad%d" % i
		_wheels.append(wheel)
	var spots: Array = (_parts[&"HallIn"].get_meta("extras", {}) as Dictionary).get("gauges", [])
	for s: Array in spots:
		_flow_rest.append(_dial_place(s))
		_flows.append(_copy(&"ValveNeedle", _inside, _flow_rest[-1]))
	spots = (_parts[&"Control"].get_meta("extras", {}) as Dictionary).get("dials", [])
	for s: Array in spots:
		_needle_rest.append(_dial_place(s))
		_needles.append(_copy(&"Needle", _inside, _needle_rest[-1]))
	# von links nach rechts, wie man sie vom Platz aus sieht (Blick nach +Z: links ist +X)
	var order := range(_needles.size())
	order.sort_custom(func(a: int, b: int) -> bool: return _needle_rest[a].origin.x > _needle_rest[b].origin.x)
	_needles.assign(order.map(func(i: int) -> Node3D: return _needles[i]))
	_needle_rest.assign(order.map(func(i: int) -> Transform3D: return _needle_rest[i]))


## Fertiges Netz ganz in einer Farbe des Kraftwerks (Farbnummer im UV)
func _coded(mesh: Mesh, code: String) -> ArrayMesh:
	var at := Vector2((PowerStationLook.names().find(code) + 0.5) / PowerStationLook.CODES, 0.5)
	var out := ArrayMesh.new()
	for s in mesh.get_surface_count():
		var arrays := MeshSource.read(mesh, s).duplicate()
		var uv := PackedVector2Array()
		uv.resize((arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size())
		uv.fill(at)
		arrays[Mesh.ARRAY_TEX_UV] = uv
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return out


func _dial_place(s: Array) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, s[3]) * Basis(Vector3.RIGHT, s[4]), Vector3(s[0], s[1], s[2]))


func _copy(id: StringName, to: Node3D, at: Transform3D) -> MeshInstance3D:
	var mi := _take(id, to, &"", Vector2.ZERO, false)
	_parts.erase(id)
	mi.transform = at
	mi.visibility_range_end = NEAR
	return mi


func _many(id: StringName, count: int, sight: float) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = (_model.find_child(id, true, false) as MeshInstance3D).mesh
	mm.instance_count = count
	var mi := MultiMeshInstance3D.new()
	mi.name = id
	mi.multimesh = mm
	mi.material_override = _mat
	mi.visibility_range_end = sight
	_outside.add_child(mi)
	_parts[id] = mi
	return mi


## Zaun und Gerüst: viele gleiche Teile in je einem Zeichenaufruf.
func _build_many() -> void:
	_panels = PowerStationPlan.fence()
	_many(&"FencePanel", _panels.size(), DETAIL).set_instance_shader_parameter("rise", Vector2(0, 2.3))
	var posts := PowerStationPlan.posts()
	var mi := _many(&"FencePost", posts.size(), DETAIL)
	mi.set_instance_shader_parameter("rise", Vector2(0, 2.3))
	for i in posts.size():
		mi.multimesh.set_instance_transform(i, posts[i])
	_stage_of[&"FencePanel"] = &"yard"
	_stage_of[&"FencePost"] = &"yard"
	_bays = PowerStationPlan.scaffold()
	_many(&"Scaffold", _bays.size(), 420.0).multimesh.visible_instance_count = 0
	var nets := _many(&"ScaffoldNet", _bays.size(), 420.0)
	nets.multimesh.visible_instance_count = 0
	nets.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var cloth := ShaderMaterial.new()
	cloth.shader = load("res://world/power_station_net.gdshader")
	nets.material_override = cloth


func _build_steam() -> void:
	for i in 2:
		_steam.append(_puffs(PowerStationPlan.TOWERS[i] + Vector3.UP * (PowerStationPlan.TOWER_H - 2.0), PUFFS, i, 900.0))
	_jets = _puffs(PowerStationPlan.VENTS[1], 20, 7, 40.0)
	for key: Array in [["life", 3.4], ["size", Vector2(0.6, 3.2)], ["climb", 13.0], ["drift", 6.0], ["opacity", 0.55]]:
		_jets.set_shader_parameter(key[0], key[1])


func _puffs(at: Vector3, count: int, salt: int, reach: float) -> ShaderMaterial:
	var ball := SphereMesh.new()
	ball.radius = 1.0
	ball.height = 2.0
	ball.radial_segments = 18
	ball.rings = 10
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = ball
	mm.instance_count = count
	var rng := RandomNumberGenerator.new()
	rng.seed = 40 + salt
	for i in count:
		# Die Düsen auf dem Hallendach teilen sich eine Quelle: jede vierte Wolke gehört zum selben Lüfter
		var shift := PowerStationPlan.VENTS[i % 4] - PowerStationPlan.VENTS[1] if salt == 7 else Vector3.ZERO
		mm.set_instance_transform(i, Transform3D(Basis(), shift))
		mm.set_instance_custom_data(i, Color(float(i) / count, rng.randf(), rng.randf(), 0.0))
	var mi := MultiMeshInstance3D.new()
	mi.name = "Dampf%d" % salt
	mi.multimesh = mm
	mi.position = at
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3(-30, -10, -30) if reach > 100.0 else Vector3(-20, -2, -8), Vector3(200, 160, 160) if reach > 100.0 else Vector3(48, 24, 24))
	var m := ShaderMaterial.new()
	m.shader = load("res://world/power_station_steam.gdshader")
	mi.material_override = m
	add_child(mi)
	return m


## Ventil einer Dampfquelle: Zeitpunkte, zwischen denen neue Wolken entstehen.
func _vent(m: ShaderMaterial, on: bool, at_once: bool) -> void:
	var is_on: bool = m.get_meta("on", false)
	if on == is_on and m.has_meta("on") and not at_once:
		return
	m.set_meta("on", on)
	if on:
		m.set_shader_parameter("on_at", -1e6 if at_once else _time)
		m.set_shader_parameter("off_at", 1e9)
	elif at_once or not m.has_meta("ran"):
		m.set_shader_parameter("on_at", 1e9)
	else:
		m.set_shader_parameter("off_at", _time)
	if on:
		m.set_meta("ran", true)


# --- Licht --------------------------------------------------------------------------------------------

func _build_lights() -> void:
	RoomLight.add(_inside, Vector3(39.4, 13.4, 19.4), Vector3(2, 6.7, 30), 0.42)
	RoomLight.add(_inside, Vector3(14.6, 3.6, 9.9), Vector3(-0.5, 5.4, 15.1), 0.40)
	RoomLight.add(_inside, Vector3(14.6, 3.2, 10.2), Vector3(-0.5, 1.6, 15.2), 0.30)
	RoomLight.add(_inside, Vector3(22.8, 27.0, 22.8), Vector3(-32, 13.4, 30), 0.34)
	for at: Array in [[Vector3(-11, 7.6, 27), 4.0, 15.0], [Vector3(2, 7.6, 25.5), 4.0, 15.0], [Vector3(15, 7.6, 27), 4.0, 15.0], [Vector3(-3, 7.6, 36), 3.2, 13.0]]:
		_lamp(_inside, at[0], at[1], at[2], &"lamps")
	_lamp(_inside, Vector3(-0.5, 6.5, 15.5), 1.7, 8.0, &"lamps")
	_lamp(_inside, Vector3(-0.5, 2.7, 14.8), 1.5, 7.5, &"lamps")
	_lamp(_inside, Vector3(-27, 6.0, 25), 1.8, 13.0, &"lamps")
	_lamp(_inside, Vector3(-37, 6.0, 35), 1.8, 13.0, &"lamps")
	_lamp(_inside, Vector3(-32, 2.0, 30), 5.5, 14.0, &"glow", Color(0.22, 0.62, 1.0))
	for at: Vector3 in [Vector3(26, 7.0, 18.5), Vector3(41, 7.0, 9.5), Vector3(20, 7.0, -4), Vector3(-8, 7.0, -1), Vector3(-25, 7.0, -2)]:
		_lamp(_outside, at, 9.0, 19.0, &"night")
	_lamp(_outside, Vector3(43.0, 6.2, 20.0), 5.0, 12.0, &"night")
	_lamp(_outside, Vector3(24.0, 4.6, 30.0), 5.0, 11.0, &"night")
	_lamp(_outside, Vector3(38.6, 2.5, 28.0), 0.9, 4.0, &"night")
	for at: Vector3 in [Vector3(-12, 5.0, 25), Vector3(16, 5.0, 26), Vector3(3.5, 6.4, 18), Vector3(-24, 5.0, 30), Vector3(25, 5.5, 30)]:
		var l := _lamp(_inside if at.x < 22.0 else _outside, at, 0.0, 16.0, &"alarm", Color(1.0, 0.10, 0.05))
		_alarms.append(l)
	for i in 2:
		for k in 3:
			var a := TAU * (k * 2) / 6.0
			_dot(PowerStationPlan.TOWERS[i] + Vector3(cos(a) * 9.4, 42.4, -sin(a) * 9.4))
	for at in DOTS:
		_dot(at)


func _lamp(to: Node3D, at: Vector3, energy: float, reach: float, kind: StringName, color := Color("ffdcae")) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = at
	l.light_color = color
	l.light_energy = 0.0
	l.omni_range = reach
	l.omni_attenuation = 1.0
	l.light_specular = 0.25
	l.shadow_enabled = false
	l.distance_fade_enabled = true
	l.distance_fade_begin = INSIDE - 25.0
	l.distance_fade_length = 20.0
	l.visible = false
	to.add_child(l)
	if kind != &"alarm":
		_lights.append({"light": l, "energy": energy, "kind": kind})
	return l


func _dot(at: Vector3) -> void:
	var quad := QuadMesh.new()
	var mi := MeshInstance3D.new()
	mi.mesh = quad
	mi.material_override = _flare
	mi.position = at
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3.ONE * -8.0, Vector3.ONE * 16.0)
	_outside.add_child(mi)


# --- Kollision ----------------------------------------------------------------------------------------

func _build_collision() -> void:
	var body := StaticBody3D.new()
	body.name = "Kollision"
	body.collision_layer = 1
	body.collision_mask = 0
	add_child(body)
	for s in PowerStationPlan.solids():
		var col := CollisionShape3D.new()
		if s["round"]:
			var c := CylinderShape3D.new()
			c.radius = s.size.x
			c.height = s.size.y
			col.shape = c
		else:
			var b := BoxShape3D.new()
			b.size = s.size
			col.shape = b
		col.transform = s.xf
		body.add_child(col)
		if s.when != &"":
			(_shapes.get_or_add(s.when, []) as Array).append(col)


func _set_solids(when: StringName, on: bool) -> void:
	for col: CollisionShape3D in _shapes.get(when, []):
		if col.disabled == on:
			col.set_deferred("disabled", not on)


# --- Zustand zeigen -----------------------------------------------------------------------------------

## Was ganz da ist oder ganz fehlt: Flicken, Scheiben, Baustelle, Schilder, Kollision.
## Läuft nur, wenn sich davon etwas ändert; show_state() darf also oft kommen.
func _switch_parts() -> void:
	var wild: bool = _goal.ruin > 0.0
	var site: bool = _goal.site
	var key := hash([state, wild, _goal.ruin > 0.5, site, _goal.roofed, _goal.domed, _goal.glazed, _goal.wired, _goal.build < 0.9])
	if key == _parts_key:
		return
	_parts_key = key
	var shown := {
		&"HallPatch": _goal.roofed, &"DomePatch": _goal.domed, &"GlassNew": _goal.glazed, &"GlassOld": not _goal.glazed,
		&"Boards": not _goal.glazed, &"LinesNew": _goal.wired, &"LinesOld": wild, &"RuinOut": wild, &"RuinIn": wild,
		&"SiteOut": site, &"SiteIn": site, &"CraneMast": site, &"CraneJib": site,
		&"Paint": state == RUIN or state == BUILDING and _goal.build < 0.9,
	}
	for id: StringName in shown:
		(_parts[id] as Node3D).visible = shown[id]
	_set_solids(&"ruin", _goal.ruin > 0.5)
	_set_solids(&"site", site)
	_set_solids(&"mended", not wild)
	var mm: MultiMesh = _parts[&"FencePanel"].multimesh
	for p in _panels:
		var xf: Transform3D = p.xf
		if wild and p.index in PowerStationPlan.HOLES:
			xf = Transform3D(xf.basis * Basis(Vector3.RIGHT, 1.5), xf.origin + xf.basis.z * 0.9 + Vector3.UP * 0.12)
		elif wild and PowerStationPlan.LEANING.has(p.index):
			xf.basis = xf.basis * Basis(Vector3.RIGHT, PowerStationPlan.LEANING[p.index])
		mm.set_instance_transform(p.index, xf)
	_signs.show_state(state, amount)
	_sound.show_state(state, amount)


## Alle Regler auf Netze, Material und Lichter übertragen.
func _apply() -> void:
	for id: Variant in _stage_of:
		(_parts[id] as GeometryInstance3D).set_instance_shader_parameter("fresh", _fresh[_stage_of[id]])
	var spread := (float(_fresh[&"hall"]) + float(_fresh[&"towers"])) * 0.5
	_parts[&"Paint"].set_instance_shader_parameter("fresh", spread if state == BUILDING else 0.0)
	var wild: float = _now.ruin
	for id: StringName in [&"RuinOut", &"RuinIn"]:
		(_parts[id] as Node3D).scale = Vector3(1.0, maxf(wild, 0.02), 1.0)            # sinkt in sich zusammen
	_parts[&"Barrier"].rotation.x = float(_now.barrier) * 1.35
	_parts[&"Rods"].position.y = PowerStationPlan.RODS.y + float(_now.rods) * 3.2
	_pool.set_shader_parameter("glow", _now.glow)
	_pool.set_shader_parameter("murk", _now.murk)
	_pool.set_shader_parameter("rods", _now.rods)
	_pool.set_shader_parameter("lamps", _now.lamps)
	for m in _steam:
		if float(_now.steam) > 0.02:
			m.set_shader_parameter("level", clampf(float(_now.steam), 0.35, 1.0))
	_raise_scaffold()


func _raise_scaffold() -> void:
	var key := hash([roundi(float(_fresh[&"hall"]) * 60.0), roundi(float(_fresh[&"reactor"]) * 60.0), roundi(float(_fresh[&"towers"]) * 60.0), _goal.site])
	if key == _bay_key:
		return
	_bay_key = key
	var bars: MultiMesh = _parts[&"Scaffold"].multimesh
	var nets: MultiMesh = _parts[&"ScaffoldNet"].multimesh
	var n := 0
	var m := 0
	for i in _bays.size() if _goal.site else 0:
		var bay := _bays[i]
		if PowerStationPlan.bay_stands(bay, _fresh[bay.stage]):
			bars.set_instance_transform(n, bay.xf)
			n += 1
			if bay.xf.origin.y > 1.0 and hash(i * 7919) % 5 > 0:
				nets.set_instance_transform(m, bay.xf)
				m += 1
	bars.visible_instance_count = n
	nets.visible_instance_count = m


func _process(delta: float) -> void:
	_time += delta
	_poll -= delta
	if _poll <= 0.0:
		_poll = POLL
		_look_around()
	if _glide(delta):
		_apply()
	for m in _steam:
		m.set_shader_parameter("now", _time)
	_jets.set_shader_parameter("now", _time)
	_blink()
	if (_parts[&"CraneJib"] as Node3D).visible:
		_swing()
	if _in_sight:
		_parts[&"Rotor"].rotation.x = fposmod(_parts[&"Rotor"].rotation.x + delta * SPIN_SPEED * float(_now.spin), TAU)
	if _close:
		_play_small(delta)
	_sound.mix(float(_now.spin), float(_now.steam), float(_now.alarm))


## Regler ein Stück zum Ziel schieben; false, wenn alles angekommen ist.
func _glide(delta: float) -> bool:
	var moved := false
	for key: String in PowerStationLook.RATES:
		var rate: Vector2 = PowerStationLook.RATES[key]
		var from: float = _now[key]
		var to: float = _goal[key]
		if not is_equal_approx(from, to):
			_now[key] = move_toward(from, to, delta * (rate.x if to > from else rate.y))
			moved = true
	for id: StringName in _fresh:
		var to: float = _goal.fresh[id]
		if not is_equal_approx(_fresh[id], to):
			_fresh[id] = move_toward(_fresh[id], to, delta * PowerStationLook.FRESH_RATE)
			moved = true
	return moved


## Lampenkanäle, Warnleuchten und Alarm: hängen an der Zeit, deshalb jedes Bild.
func _blink() -> void:
	var alarm: float = _now.alarm
	var beat := smoothstep(-0.15, 0.75, sin(_time * 5.2))
	var beacon: float = _now.beacon
	var slow := smoothstep(0.55, 0.9, sin(_time * (2.1 if beacon <= 1.0 else 6.5))) * minf(beacon, 1.0)
	var lamps: float = _now.lamps
	var screens: float = _now.screens
	if state == RUIN:                              # der Getränkeautomat hat eine eigene Sicherung
		screens = 0.32 + 0.25 * float(sin(_time * 23.0) * sin(_time * 7.1) > -0.35)
	var work := screens * (0.8 + 0.2 * sin(_time * 3.0))
	_mat.set_shader_parameter("lamp_energy", PackedFloat32Array([0.0, lamps * 1.7, maxf(alarm * beat * 4.0, 0.25 * screens), work * (1.0 - 0.8 * alarm),
			work * (1.0 + alarm * beat), screens * (0.4 + float(_now.glow) * 1.8), screens * 0.9, maxf(_night, 0.25) * lamps * 1.6, slow * 5.0]))
	_mat.set_shader_parameter("flood", Vector3(1.0, 0.78, 0.52) * 0.55 * _night * float(_now.flood) + Vector3(1.0, 0.07, 0.03) * 1.5 * alarm * beat * maxf(_night, 0.12))
	_flare.set_shader_parameter("energy", slow * (0.35 + 0.65 * _night))
	_pool.set_shader_parameter("red", alarm * beat)
	for l in _alarms:
		l.visible = alarm > 0.01 and (_in_sight or l.get_parent() == _outside)
		l.light_energy = 5.0 * alarm * beat
	var under := Vector3(1.0, 0.72, 0.45) * 0.10 * _night * float(_now.flood) + Vector3(1.0, 0.1, 0.04) * 0.35 * alarm * beat * maxf(_night, 0.15)
	for m in _steam:
		m.set_shader_parameter("underglow", under)
		m.set_shader_parameter("daylight", 1.0 - _night)
	_jets.set_shader_parameter("underglow", under)
	_jets.set_shader_parameter("daylight", 1.0 - _night)


## Der Kran schwenkt zwischen Hof, Halle und Türmen, die Katze fährt mit.
func _swing() -> void:
	_parts[&"CraneJib"].rotation.y = 0.9 + sin(_time * 0.11) * 1.5
	_parts[&"CraneHook"].position.x = 14.0 + sin(_time * 0.17 + 1.0) * 7.0


## Zeiger, Handräder und Ente; nur, wenn jemand sie sehen kann.
func _play_small(delta: float) -> void:
	var soft := 1.0 - exp(-4.0 * delta)
	for i in _needles.size():
		var goal: float = _dials.get(DIALS[i], 0.0)
		if goal > 0.01:
			goal += 0.006 * sin(_time * (5.0 + i) + i * 2.0)
		_dial_shown[i] = lerpf(_dial_shown.get(i, goal), goal, soft)
		_needles[i].transform = _needle_rest[i] * Transform3D(Basis(Vector3.BACK, lerpf(DIAL_SWEEP, -DIAL_SWEEP, _dial_shown[i])), Vector3.ZERO)
	for i in _wheels.size():
		_open_shown[i] = lerpf(_open_shown[i], _open[i], soft)
		_wheels[i].transform = VALVES[i] * Transform3D(Basis(Vector3.BACK, _open_shown[i] * TAU * WHEEL_TURNS), Vector3.ZERO)
		if i < _flows.size():
			_flows[i].transform = _flow_rest[i] * Transform3D(Basis(Vector3.BACK, lerpf(DIAL_SWEEP, -DIAL_SWEEP, _open_shown[i])), Vector3.ZERO)
	var a := _time * 0.07
	var duck: Node3D = _parts[&"Duck"]
	duck.position = PowerStationPlan.POOL + Vector3(cos(a) * 3.7, -0.03 + 0.02 * sin(_time * 1.7), sin(a) * 3.7)
	duck.rotation = Vector3(0.05 * sin(_time * 1.3), -a + PI + 0.3 * sin(_time * 0.31), 0.06 * sin(_time * 1.9))


## Viermal je Sekunde: Entfernung, Tageszeit, Firmenfarben.
func _look_around() -> void:
	var cam := get_viewport().get_camera_3d()
	var d := 0.0
	if cam:
		var at := to_local(cam.global_position)
		var box := Vector3(clampf(at.x, -44.0, 22.0), clampf(at.y, 0.0, 14.0), clampf(at.z, 10.0, 42.0))
		d = at.distance_to(box)
	_in_sight = d < INSIDE
	_close = d < NEAR
	_inside.visible = _in_sight
	var hours: float = Game.sim.clock.hours if Game.sim != null else 12.0
	_night = maxf(smoothstep(19.4, 20.8, hours), 1.0 - smoothstep(5.2, 6.6, hours))
	for l in _lights:
		var level: float = {&"lamps": _now.lamps, &"glow": _now.glow, &"night": float(_now.lamps) * _night}[l.kind]
		(l.light as OmniLight3D).light_energy = l.energy * level
		(l.light as OmniLight3D).visible = level > 0.01
	for m: ShaderMaterial in [_glass, _glass_old]:
		m.set_shader_parameter("solid", 0.0 if _in_sight else 1.0)
		m.set_shader_parameter("lit", _night * float(_now.lamps) * 0.9)
	_paint_brand()
