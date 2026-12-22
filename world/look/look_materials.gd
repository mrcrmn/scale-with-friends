class_name LookMaterials
extends RefCounted
## Schiebt den StandardMaterial3D der Welt die Nachbau-Shader der Looks unter und nimmt sie wieder
## weg. Das Material selbst bleibt unberührt: Farbe, Rauheit und Leuchten gehen weiter durch seine
## Eigenschaften, nur im RenderingServer hängt ein anderer Shader daran.

## Knoten je Bild beim Nachsehen, ob neue Materialien dazugekommen sind
const PER_FRAME := 120

var _shaders := {}          ## Schlüssel (LookSurface) → Shader
var _dressed := {}          ## StandardMaterial3D → Schlüssel
var _todo: Array[Node] = []


## Alles unter root sofort umziehen.
func dress(root: Node) -> void:
	var list: Array[Node] = [root]
	while not list.is_empty():
		var n: Node = list.pop_back()
		_visit(n)
		list.append_array(n.get_children(true))


## Ein Stück weiter durch den Baum: findet, was seit dem Umschalten entstanden ist, und Materialien,
## deren Schalter sich geändert haben (dann baut Godot seinen eigenen Shader wieder ein).
func walk(root: Node) -> void:
	if _todo.is_empty():
		_todo.append(root)
		for m: BaseMaterial3D in _dressed.keys():
			if m.get_reference_count() <= 3:   # nur noch hier in Gebrauch (Eintrag, Liste, Schleife)
				_dressed.erase(m)
			else:
				_put_on(m, true)
	for i in PER_FRAME:
		if _todo.is_empty():
			return
		var n: Node = _todo.pop_back()
		if is_instance_valid(n):
			_visit(n)
			_todo.append_array(n.get_children(true))


## Alle Materialien zurück auf Godots eigenen Shader. Den baut BaseMaterial3D nur neu, wenn sich ein
## Schalter ändert; billboard_keep_scale wirkt ohne Billboard nicht und kippt deshalb zweimal.
func undress(tree: SceneTree) -> void:
	var list := _dressed.keys()
	_dressed.clear()
	_todo.clear()
	for m: BaseMaterial3D in list:
		m.billboard_keep_scale = not m.billboard_keep_scale
	await tree.process_frame
	await tree.process_frame
	for m: BaseMaterial3D in list:
		m.billboard_keep_scale = not m.billboard_keep_scale
	await tree.process_frame
	await tree.process_frame
	for m: BaseMaterial3D in list:   # inzwischen schon wieder ein anderer Look?
		if _dressed.has(m):
			_dressed.erase(m)
			_put_on(m)


func count() -> int:
	return _dressed.size()


func _visit(n: Node) -> void:
	var g := n as GeometryInstance3D
	if g == null:
		return
	_take(g.material_override)
	_take(g.material_overlay)
	var mesh: Mesh = null
	if g is MeshInstance3D:
		mesh = (g as MeshInstance3D).mesh
		for i in (g as MeshInstance3D).get_surface_override_material_count():
			_take((g as MeshInstance3D).get_surface_override_material(i))
	elif g is MultiMeshInstance3D and (g as MultiMeshInstance3D).multimesh:
		mesh = (g as MultiMeshInstance3D).multimesh.mesh
	elif g is GPUParticles3D:
		mesh = (g as GPUParticles3D).draw_pass_1
	if mesh:
		for i in mesh.get_surface_count():
			_take(mesh.surface_get_material(i))


func _take(m: Material) -> void:
	while m:
		if m is BaseMaterial3D and not _dressed.has(m):
			_put_on(m)
		m = m.next_pass


func _put_on(m: BaseMaterial3D, again := false) -> void:
	var k := LookSurface.key(m)
	if again and _dressed[m] == k:
		return
	_dressed[m] = k
	if k == "":
		return
	if not _shaders.has(k):
		var s := Shader.new()
		s.code = LookSurface.code(k)
		_shaders[k] = s
	RenderingServer.material_set_shader(m.get_rid(), (_shaders[k] as Shader).get_rid())
