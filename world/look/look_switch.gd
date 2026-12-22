class_name LookSwitch
extends Node
## Schaltet den Grafik-Look der Welt um: F9 reihum, Auswahl im F10-Fenster, --look beim Start.
##
## Ein Look besteht aus drei Teilen (LookData):
## 1. surface: das Licht auf den Flächen. Alle eigenen Shader binden look.gdshaderinc ein; dessen Text
##    wird hier ausgetauscht. StandardMaterial3D bekommt über LookMaterials einen Nachbau-Shader.
## 2. screen: ein Durchgang über das Bild (Linien, Kanten, Ferne), als Fläche vor der Kamera, die nach
##    allem Festen und vor allem Durchsichtigen gezeichnet wird.
## 3. Faktoren für Sonne, Himmel und Bildstimmung, die DayNight anwendet.
## „Classic“ hat nichts davon: kein Durchgang, kein getauschter Shader, keine Kosten.

const IDS: Array[StringName] = [&"classic", &"comic", &"clay", &"gouache"]
const SLOT := "res://world/look/shaders/look.gdshaderinc"

static var _slot: ShaderInclude       ## Steckplatz, muss geladen bleiben
static var _empty := ""               ## seine Fassung für „Classic“

var data := LookData.new()
var world: Node
var _materials := LookMaterials.new()
var _screen: MeshInstance3D
var _fresh: Array[Node] = []          ## eben dazugekommen, wird im nächsten Bild umgezogen
var _dressed := false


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
	if data.id != &"classic" and not Args.is_headless():
		_plug("")
		_undress()


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key and key.pressed and not key.is_echo() and key.physical_keycode == KEY_F9:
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
		_plug(data.surface)
		_show_screen(data.screen)
		if world.day_night:
			world.day_night.use_look(data)
		if data.surface == "":
			_undress()
		elif not _dressed:
			_dress()
	if toast and world.hud:
		world.hud.toast(tr("Look: %s") % tr(data.display_name))


## Text des Looks in den Steckplatz legen (leer = Classic). Godot übersetzt danach alle Shader neu,
## die ihn einbinden.
static func _plug(path: String) -> void:
	if _slot == null:
		_slot = load(SLOT) as ShaderInclude
		_empty = _slot.code
	var code := _empty
	if path != "":
		code = (load(path) as ShaderInclude).code
	if _slot.code != code:
		_slot.code = code


func _show_screen(path: String) -> void:
	if path == "":
		if _screen:
			_screen.queue_free()
			_screen = null
		return
	if _screen == null:
		_screen = MeshInstance3D.new()
		_screen.name = "LookScreen"
		var quad := QuadMesh.new()
		quad.size = Vector2(2.0, 2.0)
		_screen.mesh = quad
		_screen.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_screen.custom_aabb = AABB(Vector3.ONE * -1.0e5, Vector3.ONE * 2.0e5)   # immer im Bild
		_screen.ignore_occlusion_culling = true
		var m := ShaderMaterial.new()
		m.render_priority = Material.RENDER_PRIORITY_MIN
		_screen.material_override = m
		add_child(_screen)
	(_screen.material_override as ShaderMaterial).shader = load(path) as Shader


func _dress() -> void:
	_dressed = true
	set_process(true)
	get_tree().node_added.connect(_on_node_added)
	_materials.dress(get_tree().root)


func _undress() -> void:
	if not _dressed:
		return
	_dressed = false
	set_process(false)
	get_tree().node_added.disconnect(_on_node_added)
	_fresh.clear()
	_materials.undress(get_tree())


func _on_node_added(n: Node) -> void:
	if n is GeometryInstance3D:
		_fresh.append(n)


func _process(_delta: float) -> void:
	for n in _fresh:
		if is_instance_valid(n):
			_materials.dress(n)
	_fresh.clear()
	_materials.walk(get_tree().root)
