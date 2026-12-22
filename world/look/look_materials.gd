class_name LookMaterials
extends RefCounted
## Gibt den Materialien der Welt den Shader des Looks und später ihren eigenen zurück. Die Materialien
## selbst bleiben unberührt: Farbe, Rauheit und alle Werte gehen weiter durch ihre Eigenschaften, nur
## im RenderingServer hängt ein anderer Shader daran. Die Shader von „Classic“ fasst niemand an.
##
## ShaderMaterial: der eigene Shader noch einmal, mit dem Look statt des leeren look.gdshaderinc.
## StandardMaterial3D: ein Nachbau mit denselben Werten (LookSurface). Terrain3D: genauso über
## sein get_material_rid().

## Je Bild so viele Knoten nach neuen Materialien und so viele Materialien nach geänderten Schaltern absuchen
const NODES_PER_FRAME := 40
const CHECKS_PER_FRAME := 8

var surface := ""           ## .gdshaderinc des Looks, leer = Classic
var _variants := {}         ## surface → { Schlüssel → Shader oder null }
var _dressed := {}          ## Material → Schlüssel: Text von LookSurface oder der eigene Shader
var _terrains := {}         ## Terrain3D → sein eigener Shader
var _nodes := []
var _checks: Array = []


## Look wechseln: alles unter root sofort umziehen.
func change(to: String, root: Node) -> void:
	surface = to
	if surface == "":
		_undress(root.get_tree())
		return
	for m: Material in _dressed:
		_put_on(m)
	for t: Terrain3D in _terrains:
		if is_instance_valid(t):
			_put_on_terrain(t)
	dress(root)


func dress(root: Node) -> void:
	var list: Array[Node] = [root]
	while not list.is_empty():
		var n: Node = list.pop_back()
		_visit(n)
		list.append_array(n.get_children(true))


## Ein Stück weiter durch den Baum: findet, was seit dem Umschalten entstanden ist, Materialien, deren
## Schalter sich geändert haben (dann baut Godot seinen Shader wieder ein), und vergisst unbenutzte.
func walk(root: Node) -> void:
	if _nodes.is_empty():
		_nodes.append(root)
	for i in NODES_PER_FRAME:
		if _nodes.is_empty():
			break
		var n: Variant = _nodes.pop_back()   # kann inzwischen freigegeben sein
		if is_instance_valid(n):
			_visit(n)
			_nodes.append_array(n.get_children(true))
	if _checks.is_empty():
		_checks = _dressed.keys()
	for i in CHECKS_PER_FRAME:
		if _checks.is_empty():
			break
		var m: Material = _checks.pop_back()
		if m.get_reference_count() <= 2:   # nur noch hier in Gebrauch (Eintrag, Variable)
			_dressed.erase(m)
		elif not is_same(_dressed.get(m), _key(m)):
			_put_on(m)


func count() -> int:
	return _dressed.size()


func _undress(tree: SceneTree) -> void:
	var toys: Array[BaseMaterial3D] = []
	for m: Material in _dressed:
		if m is ShaderMaterial:
			if (m as ShaderMaterial).shader:
				RenderingServer.material_set_shader(m.get_rid(), (m as ShaderMaterial).shader.get_rid())
		elif _dressed[m] != "":
			toys.append(m)
	for t: Terrain3D in _terrains:
		if is_instance_valid(t):
			RenderingServer.material_set_shader(t.material.get_material_rid(), _terrains[t].get_rid())
	_dressed.clear()
	_terrains.clear()
	_nodes.clear()
	_checks.clear()
	# StandardMaterial3D baut seinen Shader nur neu ein, wenn sich ein Schalter ändert.
	# billboard_keep_scale wirkt ohne Billboard nicht und kippt deshalb einmal hin und her.
	for m in toys:
		m.billboard_keep_scale = not m.billboard_keep_scale
	await tree.process_frame
	await tree.process_frame
	for m in toys:
		m.billboard_keep_scale = not m.billboard_keep_scale
	await tree.process_frame
	await tree.process_frame
	for m in toys:   # inzwischen schon wieder ein anderer Look?
		if _dressed.has(m):
			_put_on(m)


func _visit(n: Node) -> void:
	if n is Terrain3D:
		_take_terrain(n)
		return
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
		if not _dressed.has(m):
			_put_on(m)
		m = m.next_pass


## Nur im RenderingServer umhängen: Der Setter shader_override von Terrain3D schreibt jedes Mal auch
## seinen eigenen Shader neu, und das meldet Fehler, solange die Engine noch Pipelines dafür baut.
func _take_terrain(t: Terrain3D) -> void:
	if not _terrains.has(t) and t.material and t.material.shader_override_enabled and t.material.shader_override:
		_terrains[t] = t.material.shader_override
		_put_on_terrain(t)


func _put_on_terrain(t: Terrain3D) -> void:
	var s := _shader_for(_terrains[t])
	if s:
		RenderingServer.material_set_shader(t.material.get_material_rid(), s.get_rid())


func _key(m: Material) -> Variant:
	if m is BaseMaterial3D:
		return LookSurface.key(m as BaseMaterial3D)
	return (m as ShaderMaterial).shader if m is ShaderMaterial else null


func _put_on(m: Material) -> void:
	var k: Variant = _key(m)
	_dressed[m] = k
	var s := _shader_for(k)
	if s:
		RenderingServer.material_set_shader(m.get_rid(), s.get_rid())


## Der Shader des Looks zu einem Schlüssel; null = bleibt, wie er ist.
func _shader_for(k: Variant) -> Shader:
	var known: Dictionary = _variants.get_or_add(surface, {})
	if known.has(k):
		return known[k]
	var code := ""
	if k is String:
		code = LookSurface.code(k, surface) if k != "" else ""
	elif k is Shader:
		code = LookSurface.with_look((k as Shader).code, (k as Shader).resource_path, surface)
	var s: Shader = null
	if code != "":
		s = Shader.new()
		s.code = code
	known[k] = s
	return s
