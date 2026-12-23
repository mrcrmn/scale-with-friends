class_name RayCable
extends RayMesh
## Kabel (world/cable/): Sein Rohr folgt erst im Shader den Punkten aus einer Textur. Für Strahlen biegt
## ray_cable.glsl es genauso und baut die BLAS neu, solange sich das Kabel bewegt. Gehört zu einem Knoten.

var node: MeshInstance3D
var _sets: Array[RID] = []
var _heads: Array[Vector2i] = []       ## je Fläche: Zahl der Ecken, erste Ecke im gemeinsamen Speicher
var _spots: Array[RID] = []
var _raws: Array[RID] = []
var _points: RID                       ## Textur der Punkte, zu der die Sets gehören
var _settled := false


func _init(mi: MeshInstance3D) -> void:
	super(mi.mesh)
	node = mi
	own = true


func close(rd: RenderingDevice) -> void:
	_drop_sets(rd)
	super(rd)


func _drop_sets(rd: RenderingDevice) -> void:
	for s in _sets:
		if rd.uniform_set_is_valid(s):
			rd.free_rid(s)
	_sets.clear()


## Statt auszupacken: je Ecke die Stelle am Kabel und die Richtung im Querschnitt hochladen (einmal).
func _unpack(scene: RayScene, i: int, info: Dictionary, spots: RID, first: int) -> void:
	var rd := scene.kit.rd
	var arrays := mesh.surface_get_arrays(i)
	var bytes := rest(arrays[Mesh.ARRAY_NORMAL], arrays[Mesh.ARRAY_TEX_UV]).to_byte_array()
	var raw := rd.storage_buffer_create(bytes.size(), bytes)
	_rids.append(raw)
	_raws.append(raw)
	_spots.append(spots)
	_heads.append(Vector2i(info.vertices, first))
	pose(scene)


## Je Ecke: Richtung im Querschnitt (2), Stelle am Kabel, frei.
static func rest(normals: PackedVector3Array, along: PackedVector2Array) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for k in normals.size():
		out.append_array([normals[k].y, normals[k].z, along[k].x, 0.0])
	return out


## Werte des Kabel-Shaders in der Reihenfolge von ray_cable.glsl.
static func values(m: ShaderMaterial, vertices: int, first: int) -> PackedByteArray:
	var tug: Variant = m.get_shader_parameter(&"tug")
	var pull: Vector3 = tug if tug is Vector3 else Vector3.ZERO
	var out := PackedFloat32Array([pull.x, pull.y, pull.z, _value(m, &"between", 1.0), _value(m, &"radius", 0.009), _value(m, &"lift", 0.0),
			_value(m, &"sunk_end", 0.0), 0.0]).to_byte_array()
	out.append_array(PackedInt32Array([vertices, first, int(_value(m, &"count", 2.0)), 0]).to_byte_array())
	return out


static func _value(m: ShaderMaterial, key: StringName, fallback: float) -> float:
	var v: Variant = m.get_shader_parameter(key)
	return fallback if v == null else float(v)


## Punkte dieses Bilds anwenden. false, wenn es noch keine gibt.
func pose(scene: RayScene) -> bool:
	var m := node.get_active_material(0) as ShaderMaterial
	var tex := m.get_shader_parameter(&"points") as Texture2D if m else null
	if tex == null:
		return false
	var rd := scene.kit.rd
	var source := RenderingServer.texture_get_rd_texture(tex.get_rid())
	if not source.is_valid() or not rd.texture_is_valid(source):
		return false
	if source != _points or _sets.size() != _raws.size():
		_points = source
		_drop_sets(rd)
		for k in _raws.size():
			_sets.append(scene.kit.uniforms(scene.cable_shader, [
				[RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER, _raws[k]], [RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE, scene.pictures.sampler, source],
				[RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER, _spots[k]], [RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER, scene.geo]]))
	for k in _sets.size():
		scene.kit.dispatch(scene.cable_pipeline, _sets[k], values(m, _heads[k].x, _heads[k].y), ceili(_heads[k].x / 64.0))
	return true


## Ein ruhendes Kabel bleibt liegen, wie es ist.
func rebuild(scene: RayScene) -> bool:
	var cable := node.get_parent() as Cable
	var still := cable != null and cable.lies_still()
	if (still and _settled) or not pose(scene):
		return false
	_settled = still
	scene.kit.rd.blas_build(blas)
	return true
