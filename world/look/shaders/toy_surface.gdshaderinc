// Nachbau von StandardMaterial3D für die Looks: dieselben Namen der Uniforms, deshalb übernimmt er
// die Werte des Materials, dem LookMaterials ihn unterschiebt. Was gebraucht wird, sagen die
// Schalter (LookSurface.code).
#include "res://world/look/shaders/look.gdshaderinc"

uniform vec4 albedo : source_color;
uniform float roughness;
uniform float specular;
uniform float metallic;
#ifdef WITH_ALBEDO_TEX
uniform sampler2D texture_albedo : source_color, filter_linear_mipmap, repeat_enable;
#endif
#ifdef WITH_NORMAL_TEX
uniform sampler2D texture_normal : hint_roughness_normal, filter_linear_mipmap, repeat_enable;
uniform float normal_scale;
#endif
#ifdef WITH_RIM
uniform float rim;
uniform float rim_tint;
#endif
#ifdef WITH_EMISSION
uniform vec4 emission : source_color;
uniform float emission_energy;
#endif
uniform vec3 uv1_scale;
uniform vec3 uv1_offset;
#ifdef WITH_TRIPLANAR
uniform float uv1_blend_sharpness;
varying vec3 tri_weight;
varying vec3 tri_pos;

vec4 triplanar(sampler2D tex, vec3 weight, vec3 p) {
	return texture(tex, p.xy) * weight.z + texture(tex, p.xz) * weight.y + texture(tex, p.zy * vec2(-1.0, 1.0)) * weight.x;
}
#endif

void vertex() {
	LOOK_VERTEX(VERTEX)
#ifdef WITH_VERTEX_COLOR
	COLOR.rgb = mix(pow((COLOR.rgb + vec3(0.055)) * (1.0 / (1.0 + 0.055)), vec3(2.4)), COLOR.rgb * (1.0 / 12.92), lessThan(COLOR.rgb, vec3(0.04045)));
#endif
#ifdef WITH_TRIPLANAR
#ifdef WITH_WORLD_TRIPLANAR
	vec3 n = MODEL_NORMAL_MATRIX * NORMAL;
	tri_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz * uv1_scale + uv1_offset;
#else
	vec3 n = NORMAL;
	tri_pos = VERTEX * uv1_scale + uv1_offset;
#endif
	TANGENT = normalize(vec3(0.0, 0.0, -1.0) * abs(n.x) + vec3(1.0, 0.0, 0.0) * abs(n.y) + vec3(1.0, 0.0, 0.0) * abs(n.z));
	BINORMAL = normalize(vec3(0.0, 1.0, 0.0) * abs(n.x) + vec3(0.0, 0.0, -1.0) * abs(n.y) + vec3(0.0, 1.0, 0.0) * abs(n.z));
#ifdef WITH_WORLD_TRIPLANAR
	TANGENT = normalize(vec3(0.0, 0.0, -1.0) * abs(n.x) + vec3(1.0, 0.0, 0.0) * abs(n.y) + vec3(1.0, 0.0, 0.0) * abs(n.z)) * MODEL_NORMAL_MATRIX;
	BINORMAL = normalize(vec3(0.0, 1.0, 0.0) * abs(n.x) + vec3(0.0, 0.0, -1.0) * abs(n.y) + vec3(0.0, 1.0, 0.0) * abs(n.z)) * MODEL_NORMAL_MATRIX;
#endif
	tri_weight = pow(abs(n), vec3(uv1_blend_sharpness));
	tri_weight /= dot(tri_weight, vec3(1.0));
	tri_pos *= vec3(1.0, -1.0, 1.0);
#else
	UV = UV * uv1_scale.xy + uv1_offset.xy;
#endif
}

void fragment() {
	vec4 tint = albedo;
#ifdef WITH_VERTEX_COLOR
	tint *= COLOR;
#endif
#ifdef WITH_ALBEDO_TEX
#ifdef WITH_TRIPLANAR
	tint *= triplanar(texture_albedo, tri_weight, tri_pos);
#else
	tint *= texture(texture_albedo, UV);
#endif
#endif
	ALBEDO = tint.rgb;
	METALLIC = metallic;
	SPECULAR = specular;
	ROUGHNESS = roughness;
#ifdef WITH_NORMAL_TEX
#ifdef WITH_TRIPLANAR
	NORMAL_MAP = triplanar(texture_normal, tri_weight, tri_pos).rgb;
#else
	NORMAL_MAP = texture(texture_normal, UV).rgb;
#endif
	NORMAL_MAP_DEPTH = normal_scale;
#endif
#ifdef WITH_RIM
	RIM = rim;
	RIM_TINT = rim_tint;
#endif
#ifdef WITH_EMISSION
	EMISSION = emission.rgb * emission_energy;
#endif
#ifdef WITH_ALPHA
	ALPHA = tint.a;
	LOOK_FRAGMENT(LOOK_GLASS)
#else
	LOOK_FRAGMENT(LOOK_SOLID)
#endif
}

LOOK_LIGHT
