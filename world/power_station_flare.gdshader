shader_type spatial;
// Lichtpunkte der Warnleuchten: Sie bleiben auch aus der Ferne einige Bildpunkte groß.
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;

uniform float energy = 0.0;
varying float off;

void vertex() {
	vec3 at = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float far = length(at - CAMERA_POSITION_WORLD);
	float size = energy * clamp(0.5 + far * 0.009, 0.7, 7.0);
	vec3 pull = normalize(CAMERA_POSITION_WORLD - at) * 0.7;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(at + pull + (INV_VIEW_MATRIX * vec4(VERTEX.xy * size, 0.0, 0.0)).xyz, 1.0)).xyz;
	off = 1.0 - smoothstep(1100.0, 1900.0, far);
}

void fragment() {
	float d = length(UV - 0.5) * 2.0;
	ALBEDO = vec3(1.0, 0.13, 0.07) * (pow(max(1.0 - d, 0.0), 2.5) + 1.4 * smoothstep(0.22, 0.1, d)) * energy * off;
}
