class_name LookSurface
extends RefCounted
## Welcher Nachbau-Shader zu einem StandardMaterial3D passt (ohne Nodes): liest die Schalter des
## Materials und schreibt daraus den kurzen Kopf für toy_surface.gdshaderinc.

const BODY := "res://world/look/shaders/toy_surface.gdshaderinc"
const SLOT := "res://world/look/shaders/look.gdshaderinc"


## Schlüssel des Shaders, leer = Material so lassen: unbeleuchtet (Bildschirme, Schrift, Leuchten)
## oder mit etwas, das der Nachbau nicht kann.
static func key(m: BaseMaterial3D) -> String:
	if m.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED or m.blend_mode != BaseMaterial3D.BLEND_MODE_MIX:
		return ""
	if m.billboard_mode != BaseMaterial3D.BILLBOARD_DISABLED or m.no_depth_test or m.grow or m.shadow_to_opacity:
		return ""
	var parts: PackedStringArray = []
	match m.cull_mode:
		BaseMaterial3D.CULL_DISABLED:
			parts.append("cull_disabled")
		BaseMaterial3D.CULL_FRONT:
			parts.append("cull_front")
	match m.transparency:
		BaseMaterial3D.TRANSPARENCY_ALPHA:
			parts.append("ALPHA")
		BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS:
			parts.append("depth_prepass_alpha")
			parts.append("ALPHA")
		BaseMaterial3D.TRANSPARENCY_DISABLED:
			pass
		_:
			return ""
	if m.disable_receive_shadows:
		parts.append("shadows_disabled")
	if m.albedo_texture:
		parts.append("ALBEDO_TEX")
	if m.normal_enabled and m.normal_texture:
		parts.append("NORMAL_TEX")
	if m.rim_enabled:
		parts.append("RIM")
	if m.emission_enabled:
		if m.emission_texture:
			return ""
		parts.append("EMISSION")
	if m.vertex_color_use_as_albedo:
		if not m.vertex_color_is_srgb:
			return ""
		parts.append("VERTEX_COLOR")
	if m.uv1_triplanar:
		parts.append("TRIPLANAR")
		if m.uv1_world_triplanar:
			parts.append("WORLD_TRIPLANAR")
	return "|".join(parts) if not parts.is_empty() else "plain"


## Shader-Text zum Schlüssel mit dem Licht des Looks (surface): klein geschriebene Teile sind
## render_modes, große sind Schalter.
static func code(k: String, surface: String) -> String:
	var modes: PackedStringArray = ["blend_mix", "diffuse_burley", "specular_schlick_ggx"]
	var defines := ""
	for part in k.split("|", false):
		if part == "plain":
			continue
		if part == part.to_upper():
			defines += "#define WITH_%s\n" % part
		else:
			modes.append(part)
	return "shader_type spatial;\nrender_mode %s;\n%s#include \"%s\"\n#include \"%s\"\n" % [", ".join(modes), defines, surface, BODY]


## Ein eigener Shader noch einmal, mit dem Licht des Looks im Steckplatz; "" = er hat keinen. Die neue
## Fassung liegt in keinem Ordner, deshalb bekommen Includes ohne res:// den des Originals (path).
static func with_look(own: String, path: String, surface: String) -> String:
	if not own.contains(SLOT):
		return ""
	var text := own.replace(SLOT, surface)
	var parts := text.split("#include \"")
	for i in range(1, parts.size()):
		if not parts[i].begins_with("res://"):
			parts[i] = path.get_base_dir().path_join(parts[i])
	return "#include \"".join(parts)
