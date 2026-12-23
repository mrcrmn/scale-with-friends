class_name RayMesh
extends RefCounted
## Ein Netz auf der Grafikkarte für das Raytracing: je Fläche die Orte (daraus die BLAS) und ein Stück
## der gemeinsamen Speicher für Normalen, Farben, UV und Indizes. Kopiert wird direkt aus den Speichern
## der Engine; nur die Grenzen gequetschter Flächen müssen einmal zurückgelesen werden.

const NO_INDEX := 0xffffffff
const SHORT := 0x80000000            ## Index mit 16 Bit (oberstes Bit in first_index)

var mesh: Mesh
var blas: RID
var surfaces: Array[int] = []        ## Nummern der Flächen in der BLAS
var parts: Array[Vector2i] = []      ## je Fläche: erste Ecke, erster Index (NO_INDEX ohne)
var own := false                     ## gehört genau einem Knoten und verformt sich (RaySkin, RayCable)
var marks := false                   ## Markierungen: UV und UV2 halb so genau in denselben Platz packen
var skip := 0                         ## Flächen, die wegbleiben (Bitmaske)
var used := 0                        ## Bild, in dem es zuletzt gebraucht wurde
var stale := false                   ## das Netz hat sich geändert, neu einlesen
var blocks: Array[Array] = []        ## belegte Stücke der gemeinsamen Speicher: [Speicher, Anfang, Länge]
var _rids: Array[RID] = []


func _init(m: Mesh) -> void:
	mesh = m
	m.changed.connect(_on_changed)


func _on_changed() -> void:
	stale = true


## Alles auf der Grafikkarte anlegen. false, wenn nichts Brauchbares dabei ist oder der Platz fehlt.
func load_from(scene: RayScene) -> bool:
	var geometry: Array[RDAccelerationStructureGeometry] = []
	for i in mesh.get_surface_count():
		if skip & (1 << i):
			continue
		var info := _info(i)
		if info.primitive != Mesh.PRIMITIVE_TRIANGLES or info.vertices < 3:
			continue
		var g := _surface(scene, i, info)
		if g == null:
			return false
		geometry.append(g)
		surfaces.append(i)
	if geometry.is_empty():
		return false
	blas = scene.kit.rd.blas_create(geometry, RenderingDevice.ACCELERATION_STRUCTURE_PREFER_FAST_TRACE_BIT)
	return blas.is_valid() and scene.kit.rd.blas_build(blas) == OK


func close(rd: RenderingDevice) -> void:
	if mesh.changed.is_connected(_on_changed):
		mesh.changed.disconnect(_on_changed)
	if blas.is_valid():
		rd.free_rid(blas)
	for rid in _rids:
		rd.free_rid(rid)
	_rids.clear()


## Neues Bild: verformen und BLAS neu bauen, true, wenn sich etwas geändert hat.
func rebuild(_scene: RayScene) -> bool:
	return false


## Maße einer Fläche. Bei ArrayMesh ohne Rücklesen, wo es geht.
func _info(i: int) -> Dictionary:
	var out := {"primitive": Mesh.PRIMITIVE_TRIANGLES, "low": Vector3.ZERO, "span": Vector3.ONE, "uv": Vector4.ZERO}
	var a := mesh as ArrayMesh
	if a:
		out.primitive = a.surface_get_primitive_type(i)
		out.format = a.surface_get_format(i)
		out.vertices = a.surface_get_array_len(i)
		out.indices = a.surface_get_array_index_len(i)
		if not (out.format & Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES):
			return out
		if a.get_surface_count() == 1 and not (out.format & Mesh.ARRAY_FORMAT_TEX_UV) and a.custom_aabb.size == Vector3.ZERO:
			out.low = a.get_aabb().position
			out.span = a.get_aabb().size
			return out
	var d := RenderingServer.mesh_get_surface(mesh.get_rid(), i)
	out.primitive = d.primitive
	out.format = d.format
	out.vertices = d.vertex_count
	out.indices = d.get("index_count", 0)
	out.low = (d.aabb as AABB).position
	out.span = (d.aabb as AABB).size
	out.uv = d.get("uv_scale", Vector4.ZERO)
	return out


func _surface(scene: RayScene, i: int, info: Dictionary) -> RDAccelerationStructureGeometry:
	var rd := scene.kit.rd
	var n: int = info.vertices
	var first := scene.take(self, &"_vertex_end", n)
	if first < 0:
		return null
	var spots := rd.vertex_buffer_create(n * 12, PackedByteArray(),
			RenderingDevice.BUFFER_CREATION_AS_STORAGE_BIT | RenderingDevice.BUFFER_CREATION_ACCELERATION_STRUCTURE_BUILD_INPUT_READ_ONLY_BIT)
	_rids.append(spots)
	var g := RDAccelerationStructureGeometry.new()
	g.flags = RenderingDevice.ACCELERATION_STRUCTURE_GEOMETRY_OPAQUE_BIT
	g.vertex_buffer = spots
	g.vertex_format = RenderingDevice.DATA_FORMAT_R32G32B32_SFLOAT
	g.vertex_stride = 12
	g.vertex_count = n
	_unpack(scene, i, info, spots, first)
	var at := NO_INDEX
	var count: int = info.indices
	if count > 0:
		var ib := RenderingServer.mesh_surface_get_index_buffer_rd_rid(mesh.get_rid(), i)
		var small := n <= 65536
		var bytes := count * (2 if small else 4)
		var word := scene.take(self, &"_index_end", ceili(bytes / 4.0))
		if word < 0 or rd.buffer_copy(ib, scene.index, 0, word * 4, bytes) != OK:
			return null
		at = (word * 2) | SHORT if small else word
		g.index_buffer = ib
		g.index_count = count
	parts.append(Vector2i(first, at))
	return g


## Ecken der Engine in einen Zwischenspeicher kopieren und auf der Grafikkarte auspacken.
func _unpack(scene: RayScene, i: int, info: Dictionary, spots: RID, first: int) -> void:
	var rd := scene.kit.rd
	var rs := RenderingServer
	var n: int = info.vertices
	var f: int = info.format
	var rid := mesh.get_rid()
	var tight := bool(f & Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
	var normal_step := rs.mesh_surface_get_format_normal_tangent_stride(f, n) if f & Mesh.ARRAY_FORMAT_NORMAL else 0
	var vertex_bytes := n * (8 if tight else 12) + n * normal_step
	var attribute_step := rs.mesh_surface_get_format_attribute_stride(f, n)
	var raw := rd.storage_buffer_create(vertex_bytes + n * attribute_step)
	rd.buffer_copy(rs.mesh_surface_get_vertex_buffer_rd_rid(rid, i), raw, 0, 0, vertex_bytes)
	if attribute_step > 0:
		rd.buffer_copy(rs.mesh_surface_get_attribute_buffer_rd_rid(rid, i), raw, 0, vertex_bytes, n * attribute_step)
	var uniform_set := scene.kit.uniforms(scene.unpack_shader, [
		[RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER, raw], [RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER, spots],
		[RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER, scene.geo]])
	var push := StreamPeerBuffer.new()
	for v: float in [info.low.x, info.low.y, info.low.z]:
		push.put_float(v)
	push.put_u32(n)
	for v: float in [info.span.x, info.span.y, info.span.z]:
		push.put_float(v)
	push.put_u32(1 if tight else 0)
	for k in 4:
		push.put_float(info.uv[k])
	@warning_ignore_start("integer_division")
	push.put_u32(rs.mesh_surface_get_format_offset(f, n, Mesh.ARRAY_NORMAL) / 4 if normal_step > 0 else 0)
	push.put_u32(normal_step / 4)
	push.put_u32(vertex_bytes / 4)
	push.put_u32(attribute_step / 4)
	push.put_32(rs.mesh_surface_get_format_offset(f, n, Mesh.ARRAY_COLOR) / 4 if f & Mesh.ARRAY_FORMAT_COLOR else -1)
	push.put_32(rs.mesh_surface_get_format_offset(f, n, Mesh.ARRAY_TEX_UV) / 4 if f & Mesh.ARRAY_FORMAT_TEX_UV else -1)
	var twin := rs.mesh_surface_get_format_offset(f, n, Mesh.ARRAY_TEX_UV2) / 4 if marks and f & Mesh.ARRAY_FORMAT_TEX_UV2 else -1
	@warning_ignore_restore("integer_division")
	push.put_u32(first)
	push.put_32(twin)
	scene.kit.dispatch(scene.unpack_pipeline, uniform_set, push.data_array, ceili(n / 64.0))
	rd.free_rid(uniform_set)
	rd.free_rid(raw)
