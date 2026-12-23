class_name RaySkin
extends RayMesh
## Netz mit Knochen (Arme der Blobs): Die Ruhelage liegt fest auf der Grafikkarte, jedes Bild biegt
## ray_skin.glsl es nach den Knochen und die BLAS wird neu gebaut. Gehört zu genau einem Knoten.

var node: MeshInstance3D
var _bones: RID
var _sets: Array[RID] = []
var _pushes: Array[PackedByteArray] = []
var _groups: Array[int] = []
var _binds: Array[Transform3D] = []
var _ids := PackedInt32Array()


func _init(mi: MeshInstance3D) -> void:
	super(mi.mesh)
	node = mi
	own = true
	var bones := skeleton()
	for j in mi.skin.get_bind_count():
		var id := mi.skin.get_bind_bone(j)
		_ids.append(id if id >= 0 else bones.find_bone(mi.skin.get_bind_name(j)))
		_binds.append(mi.skin.get_bind_pose(j))


func skeleton() -> Skeleton3D:
	return node.get_node_or_null(node.skeleton) as Skeleton3D


func load_from(scene: RayScene) -> bool:
	_bones = scene.kit.rd.storage_buffer_create(maxi(_ids.size(), 1) * 48)
	_rids.append(_bones)
	return super(scene)


func close(rd: RenderingDevice) -> void:
	for s in _sets:
		if rd.uniform_set_is_valid(s):
			rd.free_rid(s)
	_sets.clear()
	super(rd)


## Statt auszupacken: Ruhelage vom Prozessor hochladen (einmal, ein Arm hat wenige Ecken).
func _unpack(scene: RayScene, i: int, info: Dictionary, spots: RID, first: int) -> void:
	var rd := scene.kit.rd
	var arrays := mesh.surface_get_arrays(i)
	var at: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var ids: Variant = arrays[Mesh.ARRAY_BONES]
	var weights: Variant = arrays[Mesh.ARRAY_WEIGHTS]
	@warning_ignore("integer_division")
	var each: int = ids.size() / at.size()
	var rest := PackedFloat32Array()
	var blank := PackedInt32Array()
	for k in at.size():
		rest.append_array([at[k].x, at[k].y, at[k].z, 1.0, normals[k].x, normals[k].y, normals[k].z, 0.0])
		for j in 4:
			rest.append(float(ids[k * each + j]))
		for j in 4:
			rest.append(float(weights[k * each + j]))
		blank.append_array([0, -1, 0, 0])
	var bytes := rest.to_byte_array()
	var buffer := rd.storage_buffer_create(bytes.size(), bytes)
	_rids.append(buffer)
	rd.buffer_update(scene.geo, first * 16, blank.size() * 4, blank.to_byte_array())
	_sets.append(scene.kit.uniforms(scene.skin_shader, [
		[RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER, buffer], [RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER, _bones],
		[RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER, spots], [RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER, scene.geo]]))
	_pushes.append(PackedInt32Array([info.vertices, first, 0, 0]).to_byte_array())
	_groups.append(ceili(info.vertices / 64.0))
	pose(scene)


## Knochen dieses Bilds anwenden.
func pose(scene: RayScene) -> void:
	var bones := skeleton()
	if bones == null:
		return
	var rows := PackedFloat32Array()
	for j in _ids.size():
		var t := bones.get_bone_global_pose(_ids[j]) * _binds[j]
		var b := t.basis
		rows.append_array([b.x.x, b.y.x, b.z.x, t.origin.x, b.x.y, b.y.y, b.z.y, t.origin.y, b.x.z, b.y.z, b.z.z, t.origin.z])
	scene.kit.rd.buffer_update(_bones, 0, rows.size() * 4, rows.to_byte_array())
	for k in _sets.size():
		scene.kit.dispatch(scene.skin_pipeline, _sets[k], _pushes[k], _groups[k])


func rebuild(scene: RayScene) -> bool:
	pose(scene)
	return scene.kit.rd.blas_build(blas) == OK
