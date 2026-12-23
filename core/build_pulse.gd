class_name BuildPulse
extends RefCounted
## Hält das Fenster lebendig, während die Welt in einem einzigen Bild entsteht: Mitten im Aufbau zeichnet
## es alle EVERY Millisekunden den Ladebildschirm neu und holt die Meldungen des Systems ab, sonst gilt das
## Spiel nach fünf Sekunden als „reagiert nicht“. Gelegenheit dazu gibt jeder neue Knoten und jedes
## beat() in langen Rechnungen. Ohne Ladebildschirm (Direktstart, Tests, headless) passiert nichts.

const EVERY := 40                              ## Millisekunden zwischen zwei Bildern

static var _tree: SceneTree
static var _paint := Callable()                ## func(sekunden_seit_dem_letzten_bild)
static var _last := 0
static var _asleep: Array[SubViewport] = []    ## unfertige Bildschirme der Welt


## Vor dem Aufbau. Eingaben kommen erst danach wieder an, denn die halbe Welt kann nichts damit anfangen.
static func start(tree: SceneTree, paint: Callable) -> void:
	if running() or DisplayServer.get_name() == "headless":
		return
	_tree = tree
	_paint = paint
	_last = Time.get_ticks_msec()
	tree.root.gui_disable_input = true
	tree.root.disable_3d = true
	tree.node_added.connect(_on_node)


static func stop() -> void:
	if not running():
		return
	_tree.node_added.disconnect(_on_node)
	_tree.root.gui_disable_input = false
	_tree.root.disable_3d = false
	for v in _asleep:
		if is_instance_valid(v) and v.is_inside_tree():
			RenderingServer.viewport_set_active(v.get_viewport_rid(), true)
	_asleep.clear()
	_paint = Callable()
	_tree = null


static func running() -> bool:
	return _tree != null


static func beat() -> void:
	if _tree == null or OS.get_thread_caller_id() != OS.get_main_thread_id():
		return
	var now := Time.get_ticks_msec()
	if now - _last < EVERY:
		return
	var step := (now - _last) / 1000.0
	_last = now
	_paint.call(step)
	RenderingServer.force_draw(true, step)
	DisplayServer.process_events()


## Bildschirme, die nur einmal gemalt werden, wären sonst leer gemalt, bevor ihr Inhalt da ist.
static func _on_node(n: Node) -> void:
	if n is SubViewport:
		RenderingServer.viewport_set_active((n as SubViewport).get_viewport_rid(), false)
		_asleep.append(n)
	beat()
