class_name ShadeNet
extends RefCounted
## Verschmilzt alles, was unter einem Knoten fest steht, zu einem unsichtbaren Netz, das an seiner Stelle Schatten wirft.
## Ein Möbelstück hat bis zu 40 Farbflächen, und eine Lampe malt ihre Schatten in sechs Richtungen, jedes Bild neu,
## sobald sich in ihrer Nähe ein Blob rührt. In der Garage waren das über 2000 Zeichenaufrufe je Bild; fürs Schattenbild
## sind Farben und Bauteile aber egal.
##
## Das Netz hängt unter root und verschwindet mit ihm. Was sich darin bewegt oder einzeln ausgeblendet wird, gehört in
## keep (Knoten samt Kindern), sonst bliebe sein Schatten stehen. Durchsichtiges wirft ohnehin keinen, eigene Shader
## (Pflanzen im Wind) bleiben, wie sie sind.

const NAME := "Schattennetz"
const LAYER := 1 << 26           ## hinter den Ebenen der Kameras: Schattennetze, siehe only_nets()


static func fuse(root: Node3D, keep: Array[Node] = []) -> MeshInstance3D:
	var parts: Array[MeshInstance3D] = []
	_collect(root, keep, parts)
	var flat := {}                   # CullMode → [Ecken, Reihenfolge]
	var fused: Array[MeshInstance3D] = []
	for mi in parts:
		var solid := _solid(mi)
		if solid.is_empty():
			continue
		var xf := _place(mi, root)
		for s in solid:
			_append(flat.get_or_add((mi.get_active_material(s) as Material).get(&"cull_mode"), [PackedVector3Array(), PackedInt32Array()]), MeshSource.read(mi.mesh, s), xf)
		fused.append(mi)
	if fused.is_empty():
		return null
	var mesh := ArrayMesh.new()
	for cull: Variant in flat:
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = flat[cull][0]
		arrays[Mesh.ARRAY_INDEX] = flat[cull][1]
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var mat := StandardMaterial3D.new()
		mat.cull_mode = cull if cull != null else BaseMaterial3D.CULL_BACK
		mesh.surface_set_material(mesh.get_surface_count() - 1, mat)
	for mi in fused:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var net := MeshInstance3D.new()
	net.name = NAME
	net.mesh = mesh
	net.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	net.layers = 1 | LAYER
	root.add_child(net)
	return net


## Solange niemand in den Raum sieht, werfen für seine Lampen nur die Schattennetze Schatten (Wände und Möbel, damit
## kein Licht nach draußen fällt). Ein Ventilator oder ein Mitspieler darin kostet dann fast nichts.
static func only_nets(lamps: Array, on: bool) -> void:
	var mask := LAYER if on else 0xffffffff
	for l: Light3D in lamps:
		if l.shadow_caster_mask != mask:
			l.shadow_caster_mask = mask


## Lage unter root, auch solange noch nichts davon im Baum hängt
static func _place(n: Node, root: Node3D) -> Transform3D:
	var xf := Transform3D()
	while n != root:
		if n is Node3D:
			xf = (n as Node3D).transform * xf
		n = n.get_parent()
	return xf


static func _collect(n: Node, keep: Array[Node], out: Array[MeshInstance3D]) -> void:
	if keep.has(n) or (n is Node3D and not (n as Node3D).visible):
		return
	var mi := n as MeshInstance3D
	if mi and mi.mesh and mi.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON and mi.layers == 1 \
			and mi.skin == null and mi.visibility_range_end == 0.0 and mi.visibility_range_begin == 0.0 and mi.material_override == null:
		out.append(mi)
	for c in n.get_children():
		_collect(c, keep, out)


## Flächen, die Schatten werfen; leer, wenn eine davon einen eigenen Shader hat (dann bleibt das Teil, wie es ist).
static func _solid(mi: MeshInstance3D) -> PackedInt32Array:
	var out := PackedInt32Array()
	for s in mi.mesh.get_surface_count():
		var m := mi.get_active_material(s)
		if m is BaseMaterial3D:
			if (m as BaseMaterial3D).transparency == BaseMaterial3D.TRANSPARENCY_DISABLED:
				out.append(s)
		elif m != BakedMesh.material():
			return PackedInt32Array()
	return out


static func _append(to: Array, arrays: Array, xf: Transform3D) -> void:
	var points: PackedVector3Array = to[0]
	var index: PackedInt32Array = to[1]
	var more: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var order: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(more.size()))
	var first := points.size()
	var flip := xf.basis.determinant() < 0.0          # gespiegelte Teile: sonst zeigten sie nach innen
	points.append_array(xf * more)
	for i in range(0, order.size(), 3):
		index.append(first + order[i])
		index.append(first + order[i + (2 if flip else 1)])
		index.append(first + order[i + (1 if flip else 2)])
	to[0] = points
	to[1] = index
