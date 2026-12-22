shader_type spatial;
// Fensterscheiben des Kraftwerks. Aus der Ferne ist das Innere ausgeblendet: Dann werden sie dicht und
// leuchten nachts selbst.
render_mode cull_disabled, depth_draw_never;

uniform float solid = 0.0;
uniform float lit = 0.0;
uniform vec3 tint : source_color = vec3(0.55, 0.72, 0.74);
uniform float haze = 0.16;

void fragment() {
	ALBEDO = mix(tint * 0.6, vec3(0.10, 0.16, 0.18), solid);
	ALPHA = mix(haze + 0.35 * pow(1.0 - abs(dot(NORMAL, VIEW)), 3.0), 0.96, solid);
	EMISSION = vec3(1.0, 0.72, 0.36) * lit * solid;
	ROUGHNESS = 0.08;
	SPECULAR = 0.6;
}
