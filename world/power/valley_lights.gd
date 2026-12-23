class_name ValleyLights
extends Node
## Das Stromnetz des Tals in der Welt: Bei Engpass flackern Laternen, Fenster und Lampen, bei Überlast
## ist ein Viertel dunkel und fährt danach stotternd wieder hoch. Liest nur Game.sim.valley, das Gäste
## gespiegelt bekommen.
## Fenster und Lampengläser dimmt der Shader (grid.gdshaderinc). Die Lichtkegel gehören vielen
## verschiedenen Nodes, die sie selbst schalten: Hier wird nur ihre Helligkeit mit dem Strom an ihrem
## Ort malgenommen und danach wiederhergestellt. Leuchtende Teile mit gemeinsamem Material bekommen im
## dunklen Viertel einen Zwilling ohne Leuchten. Eine Notabschaltung im Kraftwerk macht mit black_out()
## das ganze Tal kurz dunkel; das ist nur zu sehen, in der Firma fällt nichts aus.

const NOWHERE := Vector4(1.0e6, 1.0e6, 1.0e6, 1.0e6)
const EVERYWHERE := &"all"
const RETURN_S := 4.0                ## so lange stottert das Licht nach einem Blackout zurück

var world: Node
var _busy := false
var _lights: Array[Light3D] = []
var _areas: Array[StringName] = []
var _base: PackedFloat32Array = []  ## Helligkeit, die der Besitzer des Lichts will
var _last: PackedFloat32Array = []  ## was wir zuletzt gesetzt haben
var _unlit := {}                    ## Material → Zwilling ohne Leuchten
var _swapped: Array[Array] = []     ## [Netz, Fläche, vorheriges Übersteuern]
var _dark := &""

var blackout := 0.0                 ## s, die das ganze Tal noch dunkel ist


func _init(game_world: Node) -> void:
	world = game_world
	name = "ValleyLights"


func _ready() -> void:
	_send(&"", 1.0, &"", 1.0, 1.0)
	Game.sim_event.connect(_on_event)
	get_tree().node_added.connect(_on_added)
	process_priority = 10            # nach den Nodes, die ihre Lampen selbst schalten


func _exit_tree() -> void:
	_calm()


## Notabschaltung im Kraftwerk: das ganze Tal auf einen Schlag dunkel. Jeder Rechner zählt für sich.
func black_out(seconds: float) -> void:
	blackout = maxf(blackout, seconds)
	for b: Variant in [world.garage, world.hall]:
		if b:
			b.flicker(1.6)


## Strom außerhalb des dunklen Viertels: unruhig bei Engpass, beim Blackout weg und dann stotternd zurück
func _rest(v: ValleyGrid) -> float:
	var calm := GridGlow.flicker(v.strain(), Game.sim.time_h)
	if blackout <= 0.0:
		return calm
	if blackout > RETURN_S:
		return 0.0
	var up := 1.0 - blackout / RETURN_S
	return calm * lerpf(0.25, 1.0, up) * GridGlow.flicker(1.0 - up * 0.6, Game.sim.time_h)


## Strom je Viertel und überall sonst; so rechnet auch, wer nur einen Ort wissen will.
func power_at(at: Vector2) -> float:
	var v := Game.sim.valley if Game.sim else null
	if v == null or GridGlow.is_own(at):
		return 1.0
	return _power_of(GridGlow.area_of(at), v, _rest(v))


func _power_of(id: StringName, v: ValleyGrid, rest: float) -> float:
	if id == &"" or (id != v.dark and id != v.back):
		return rest
	if id == v.dark:
		return 0.0
	# Hochfahren: anfangs mehr Stottern als Licht
	var up := v.level(id)
	return minf(rest, lerpf(0.25, 1.0, up) * GridGlow.flicker(1.0 - up * 0.6, Game.sim.time_h))


## Hat dieser Ort überhaupt Strom? Flackern und Hochfahren zählen als ja: für alles, was nur an oder aus sein kann.
static func has_power(at: Vector2, v: ValleyGrid, black_s: float) -> bool:
	if GridGlow.is_own(at):
		return true
	return black_s <= RETURN_S and (v == null or v.dark == &"" or GridGlow.area_of(at) != v.dark)


## Ampeln haben eine Steuerung: Sie flackern nicht mit, sondern fallen aus und starten neu.
func _switch_signals(v: ValleyGrid) -> void:
	var signals: SignalPlan = world.town.signals
	for ji: int in signals.programs:
		signals.set_power(ji, has_power((signals.programs[ji] as SignalPlan.Program).node.pos, v, blackout))


func _process(delta: float) -> void:
	blackout = maxf(blackout - delta, 0.0)
	_switch_signals(Game.sim.valley if Game.sim else null)
	var v := Game.sim.valley if Game.sim else null
	if v == null or (blackout <= 0.0 and v.state == ValleyGrid.OK and v.dark == &"" and v.back == &""):
		if _busy:
			_calm()
		return
	if not _busy:
		_busy = true
		for l: Light3D in _under(&"Light3D"):
			_watch(l)
	var rest := _rest(v)
	_send(v.dark, 0.0, v.back, _power_of(v.back, v, rest), rest)
	var dark := EVERYWHERE if blackout > RETURN_S else v.dark
	if dark != _dark:
		_dark = dark
		_swap()
	for i in _lights.size():
		var l := _lights[i]
		if not is_instance_valid(l) or not l.visible:
			continue
		if not is_equal_approx(l.light_energy, _last[i]):
			_base[i] = l.light_energy          # der Besitzer hat umgeschaltet
		var energy := _base[i] * _power_of(_areas[i], v, rest)
		if not is_equal_approx(energy, _last[i]):
			l.light_energy = energy
			_last[i] = l.light_energy


## Alles wieder wie immer
func _calm() -> void:
	_busy = false
	for i in _lights.size():
		if is_instance_valid(_lights[i]) and is_equal_approx(_lights[i].light_energy, _last[i]):
			_lights[i].light_energy = _base[i]
	_lights.clear()
	_areas.clear()
	_base.clear()
	_last.clear()
	_dark = &""
	_swap()
	_send(&"", 1.0, &"", 1.0, 1.0)


func _send(dark: StringName, dark_power: float, back: StringName, back_power: float, rest: float) -> void:
	RenderingServer.global_shader_parameter_set(&"grid_dark", _box(dark))
	RenderingServer.global_shader_parameter_set(&"grid_back", _box(back))
	RenderingServer.global_shader_parameter_set(&"grid_power", Vector4(dark_power, back_power, rest, 0.0))


static func _box(id: StringName) -> Vector4:
	if not GridGlow.AREAS.has(id):
		return NOWHERE
	var r: Rect2 = GridGlow.AREAS[id]
	return Vector4(r.position.x, r.position.y, r.end.x, r.end.y)


# --- Lichter und leuchtende Teile finden -------------------------------------------------

func _watch(l: Light3D) -> void:
	if l is DirectionalLight3D or _lights.has(l):
		return
	var at := Vector2(l.global_position.x, l.global_position.z)
	if GridGlow.is_own(at):
		return
	_lights.append(l)
	_areas.append(GridGlow.area_of(at))
	_base.append(l.light_energy)
	_last.append(l.light_energy)


## Welt und Deko bauen manches erst später auf; dann kommt das Licht hier dazu.
func _on_added(n: Node) -> void:
	if _busy and n is Light3D:
		_add_later.call_deferred(n)


func _add_later(l: Light3D) -> void:
	if not _busy or not is_instance_valid(l) or not l.is_inside_tree():
		return
	var up: Node = l
	while up != null and up != world:
		if _off_grid(up):
			return
		up = up.get_parent()
	if up == world:
		_watch(l)


## Hängt nicht am Netz: Fahrzeuge, Figuren, Gegenstände, eigene Gebäude, Lagerfeuer und Wetter
static func _off_grid(n: Node) -> bool:
	return n is PhysicsBody3D and not n is StaticBody3D or n is Traffic or n is CourierService or n is Garage or n is Hall \
		or n is Casino or n is PowerStation or n is OutdoorDecor or n is CountryLife or n is WeatherView or n is CanvasLayer


## Alle Nodes dieser Klasse in der festen Welt
func _under(type: StringName) -> Array[Node]:
	var out: Array[Node] = []
	var open: Array[Node] = [world]
	while not open.is_empty():
		var n: Node = open.pop_back()
		for c in n.get_children():
			if _off_grid(c):
				continue
			if c.is_class(type):
				out.append(c)
			open.append(c)
	return out


## Leuchtende Teile im dunklen Viertel aus-, im vorigen wieder anschalten.
func _swap() -> void:
	for s in _swapped:
		if is_instance_valid(s[0]):
			(s[0] as MeshInstance3D).set_surface_override_material(s[1], s[2])
	_swapped.clear()
	if _dark != EVERYWHERE and not GridGlow.AREAS.has(_dark):
		return
	for n in _under(&"MeshInstance3D"):
		var mi := n as MeshInstance3D
		if mi.mesh == null or mi.material_override != null:
			continue
		var c := mi.global_transform * mi.get_aabb().get_center()
		var at := Vector2(c.x, c.z)
		if (_dark != EVERYWHERE and GridGlow.area_of(at) != _dark) or GridGlow.is_own(at):
			continue
		for i in mi.mesh.get_surface_count():
			var m := mi.get_active_material(i) as BaseMaterial3D
			if m != null and m.emission_enabled:
				_swapped.append([mi, i, mi.get_surface_override_material(i)])
				mi.set_surface_override_material(i, _twin(m))


func _twin(m: BaseMaterial3D) -> BaseMaterial3D:
	if not _unlit.has(m):
		var t := m.duplicate() as BaseMaterial3D
		t.emission_enabled = false
		_unlit[m] = t
	return _unlit[m]


# --- Klang -------------------------------------------------------------------------------

func _on_event(e: Dictionary) -> void:
	match e.get("type", &""):
		&"grid_overload":
			Sfx.play("power_down", null, -4.0 if _here(e.get("district", &"")) else -15.0)
		&"grid_restored":
			Sfx.play("power_up", null, -6.0 if _here(e.get("district", &"")) else -17.0)


## Ist der eigene Blob gerade in diesem Viertel?
func _here(id: StringName) -> bool:
	var cam := get_viewport().get_camera_3d()
	return cam != null and GridGlow.area_of(Vector2(cam.global_position.x, cam.global_position.z)) == id
