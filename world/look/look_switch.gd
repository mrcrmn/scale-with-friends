class_name LookSwitch
extends Node
## Schaltet den Grafik-Look der Welt um: F9 reihum, Auswahl im F10-Fenster, --look beim Start.
##
## Ein Look besteht aus drei Teilen (LookData):
## 1. surface: das Licht auf den Flächen. LookMaterials gibt jedem Material der Welt eine Fassung seines
##    Shaders mit diesem Licht.
## 2. screen: ein Durchgang über das Bild (Linien, Kanten, Ferne), als Fläche vor der Kamera, die nach
##    allem Festen und vor allem Durchsichtigen gezeichnet wird.
## 3. Faktoren für Sonne, Himmel und Bildstimmung, die DayNight anwendet.
## „Classic“ hat nichts davon: kein Durchgang, kein getauschter Shader, keine Kosten.

const IDS: Array[StringName] = [&"classic", &"comic", &"clay", &"gouache"]

var data := LookData.new()
var world: Node
var _materials := LookMaterials.new()
var _screen: MeshInstance3D
var _screens := {}                    ## .gdshader → ShaderMaterial
var _fresh := []                      ## eben dazugekommen, wird im nächsten Bild umgezogen


func _init(game_world: Node) -> void:
	world = game_world
	name = "LookSwitch"
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	set_process(false)
	if Args.is_headless():
		set_process_unhandled_key_input(false)
		return
	var id := Args.look if Args.look != &"" else FxSettings.shared().look
	if not IDS.has(id):
		push_warning("--look %s: gibt es nicht (%s)" % [id, ", ".join(IDS)])
		return
	use(id, false)


func _exit_tree() -> void:
	if data.surface != "":
		data = LookData.new()
		_dress()


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed("look"):
		choose(next(data.id))
		get_viewport().set_input_as_handled()


static func load_data(id: StringName) -> LookData:
	return load("res://data/looks/%s.tres" % id) as LookData


static func next(id: StringName) -> StringName:
	return IDS[posmod(IDS.find(id) + 1, IDS.size())]


## Auswahl der spielenden Person: umschalten und merken.
func choose(id: StringName) -> void:
	use(id)
	FxSettings.shared().look = id
	FxSettings.shared().write()


## Umschalten, ohne die Wahl zu speichern.
func use(id: StringName, toast := true) -> void:
	if Args.is_headless() or not IDS.has(id):
		return
	if id != data.id:
		data = load_data(id)
		RenderingServer.global_shader_parameter_set(&"look_pattern", load(data.pattern) if data.pattern != "" else null)
		_dress()
		_show_screen(data.screen)
		if world.day_night:
			world.day_night.use_look(data)
	if toast and world.hud:
		world.hud.toast(tr("Look: %s") % tr(data.display_name))


func _show_screen(path: String) -> void:
	if _screen == null:
		if path == "":
			return
		_screen = MeshInstance3D.new()
		_screen.name = "LookScreen"
		var quad := QuadMesh.new()
		quad.size = Vector2(2.0, 2.0)
		_screen.mesh = quad
		_screen.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_screen.custom_aabb = AABB(Vector3.ONE * -1.0e5, Vector3.ONE * 2.0e5)   # immer im Bild
		_screen.ignore_occlusion_culling = true
		add_child(_screen)
	_screen.visible = path != ""
	if path != "":
		_screen.material_override = _screen_material(path)


## Bleibt für den nächsten Wechsel liegen, dann ist er sofort da.
func _screen_material(path: String) -> ShaderMaterial:
	if not _screens.has(path):
		var m := ShaderMaterial.new()
		m.render_priority = Material.RENDER_PRIORITY_MIN
		m.shader = load(path) as Shader
		_screens[path] = m
	return _screens[path]


func _dress() -> void:
	var on := data.surface != ""
	if on != is_processing():
		set_process(on)
		if on:
			get_tree().node_added.connect(_on_node_added)
		else:
			get_tree().node_added.disconnect(_on_node_added)
			_fresh.clear()
	_materials.change(data.surface, get_tree().root)


func _on_node_added(n: Node) -> void:
	if n is GeometryInstance3D:
		_fresh.append(n)


func _process(_delta: float) -> void:
	for n in _fresh:
		if is_instance_valid(n):
			_materials.dress(n)
	_fresh.clear()
	_materials.walk(get_tree().root)
