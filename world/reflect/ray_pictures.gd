class_name RayPictures
extends RefCounted
## Bilder für das Raytracing (Holz, Putz, Poster, Bildschirme): alle verkleinert in einem Stapel, weil
## ein Strahl jedes davon treffen kann. Gemalt wird auf der Grafikkarte (ray_stamp.glsl).

const SIDE := 256
const LAYERS := 64

var kit: RayKit
var stack: RID
var _pipeline: RID
var _shader: RID
var _sampler: RID
var _layers := {}               ## Texture2D → Ebene


func _init(k: RayKit) -> void:
	kit = k
	stack = kit.texture(SIDE, SIDE, RenderingDevice.DATA_FORMAT_R8G8B8A8_UNORM,
			RenderingDevice.TEXTURE_USAGE_STORAGE_BIT | RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT, LAYERS)
	_shader = kit.shader("ray_stamp")
	_pipeline = kit.keep(kit.rd.compute_pipeline_create(_shader))
	_sampler = kit.sampler(false)


## Ebene dieses Bilds; malt es beim ersten Mal. -1, wenn kein Platz mehr ist oder es (noch) keins gibt.
func layer(tex: Texture2D) -> int:
	if _layers.has(tex):
		return _layers[tex]
	if _layers.size() >= LAYERS or not _stamp(tex, _layers.size()):
		return -1
	_layers[tex] = _layers.size()
	return _layers[tex]


func _stamp(tex: Texture2D, to: int) -> bool:
	var src := RenderingServer.texture_get_rd_texture(tex.get_rid(), true)
	if not src.is_valid() or not kit.rd.texture_is_valid(src):
		return false
	var uniform_set := kit.uniforms(_shader, [
		[RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE, _sampler, src],
		[RenderingDevice.UNIFORM_TYPE_IMAGE, stack]])
	if not uniform_set.is_valid():
		return false
	@warning_ignore("integer_division")
	kit.dispatch(_pipeline, uniform_set, PackedInt32Array([to, SIDE, 0, 0]).to_byte_array(), SIDE / 8, SIDE / 8)
	kit.rd.free_rid(uniform_set)
	return true


## Alle Ebenen wieder vergeben; danach liest jedes Material sein Bild neu ein.
func clear() -> void:
	_layers.clear()
