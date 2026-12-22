class_name RayKit
extends RefCounted
## Handgriffe am RenderingDevice für das Raytracing: übersetzte Shader laden, Speicher anlegen und am
## Ende alles wieder freigeben. Was hier angelegt wird, räumt close() auf.

var rd: RenderingDevice
var _own: Array[RID] = []


func _init(device: RenderingDevice) -> void:
	rd = device


## Merkt sich eine RID zum Aufräumen und gibt sie zurück.
func keep(rid: RID) -> RID:
	if rid.is_valid():
		_own.append(rid)
	return rid


## Vorzeitig freigeben (z. B. ein Netz, das es nicht mehr gibt).
func drop(rid: RID) -> void:
	var i := _own.find(rid)
	if i >= 0:
		_own.remove_at(i)
		rd.free_rid(rid)


## Zuletzt Angelegtes zuerst: Uniform-Sets und TLAS hängen an dem, was vorher entstand.
func close() -> void:
	for i in range(_own.size() - 1, -1, -1):
		rd.free_rid(_own[i])
	_own.clear()


func shader(id: String) -> RID:
	return keep(rd.shader_create_from_spirv((load("res://world/reflect/%s.glsl" % id) as RDShaderFile).get_spirv()))


func storage(bytes: int) -> RID:
	return keep(rd.storage_buffer_create(bytes))


## Uniform-Set aus Paaren [Art, RID oder Array von RIDs], Bindung = Stelle in der Liste.
func uniforms(to: RID, list: Array, bindings: Array = []) -> RID:
	var out: Array[RDUniform] = []
	for i in list.size():
		var u := RDUniform.new()
		u.uniform_type = list[i][0]
		u.binding = bindings[i] if i < bindings.size() else i
		for rid: RID in list[i].slice(1):
			u.add_id(rid)
		out.append(u)
	return rd.uniform_set_create(out, to, 0)


func dispatch(pipeline: RID, uniform_set: RID, push: PackedByteArray, x: int, y := 1) -> void:
	var list := rd.compute_list_begin()
	rd.compute_list_bind_compute_pipeline(list, pipeline)
	rd.compute_list_bind_uniform_set(list, uniform_set, 0)
	rd.compute_list_set_push_constant(list, push, push.size())
	rd.compute_list_dispatch(list, x, y, 1)
	rd.compute_list_end()


func texture(width: int, height: int, format: RenderingDevice.DataFormat, usage: int, layers := 0, data: Array[PackedByteArray] = []) -> RID:
	var f := RDTextureFormat.new()
	f.width = width
	f.height = height
	f.format = format
	f.usage_bits = usage
	if layers > 0:
		f.texture_type = RenderingDevice.TEXTURE_TYPE_2D_ARRAY
		f.array_layers = layers
	return keep(rd.texture_create(f, RDTextureView.new(), data))


func sampler(repeat: bool, sideways_only := false) -> RID:
	var s := RDSamplerState.new()
	s.mag_filter = RenderingDevice.SAMPLER_FILTER_LINEAR
	s.min_filter = RenderingDevice.SAMPLER_FILTER_LINEAR
	s.repeat_u = RenderingDevice.SAMPLER_REPEAT_MODE_REPEAT if repeat or sideways_only else RenderingDevice.SAMPLER_REPEAT_MODE_CLAMP_TO_EDGE
	s.repeat_v = RenderingDevice.SAMPLER_REPEAT_MODE_REPEAT if repeat else RenderingDevice.SAMPLER_REPEAT_MODE_CLAMP_TO_EDGE
	return keep(rd.sampler_create(s))
