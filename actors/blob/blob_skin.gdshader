shader_type spatial;
// Haut der Blobs: matter Vinyl-Look mit weichem Verlauf. Am Körper malt der Shader dazu
// Bauchfleck und rote Wangen, so sind ihre Kanten aus jeder Entfernung sauber.
// Die Maße gehören zu tools/blender/build_blob.py.
render_mode diffuse_lambert_wrap, specular_schlick_ggx;

#include "res://world/look/shaders/look.gdshaderinc"

uniform vec4 base : source_color = vec4(1.0, 0.6, 0.63, 1.0);
uniform vec4 tummy : source_color = vec4(1.0, 0.8, 0.82, 1.0);
uniform vec4 blush : source_color = vec4(1.0, 0.45, 0.52, 1.0);
/// xyz: Ursprung des Teils im Körperraum (für den Verlauf), w: 1 = Körper mit Bauchfleck und Wangen
instance uniform vec4 part = vec4(0.0, 0.6, 0.0, 0.0);

varying vec3 pos;

void vertex() {
	LOOK_VERTEX(VERTEX)
	pos = VERTEX + part.xyz;
}

void fragment() {
	vec3 col = base.rgb * mix(0.86, 1.06, smoothstep(0.0, 1.0, pos.y / 1.224));
	if (part.w > 0.5 && pos.z < 0.0) {
		float d = length(vec2(pos.x / 0.238, (pos.y - 0.365) / 0.262));
		float edge = max(fwidth(d), 0.012);
		col = mix(col, tummy.rgb * mix(0.93, 1.0, smoothstep(0.1, 0.5, pos.y)), 1.0 - smoothstep(1.0 - edge, 1.0 + edge, d));
		vec2 c = vec2((abs(pos.x) - 0.245) / 0.066, (pos.y - 0.728) / 0.046);
		col = mix(col, blush.rgb, 0.8 * exp(-dot(c, c)));
	}
	ALBEDO = col;
	ROUGHNESS = 0.62;
	SPECULAR = 0.35;
	RIM = 0.18;
	RIM_TINT = 0.6;
	LOOK_FRAGMENT(LOOK_SKIN)
}

LOOK_LIGHT
