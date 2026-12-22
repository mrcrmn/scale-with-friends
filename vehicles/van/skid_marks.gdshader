shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

#include "res://world/look/shaders/look.gdshaderinc"
// Reifenspur: INSTANCE_CUSTOM.x = Entstehung (s), .y = Stärke. Am Rand weich, zwei dunklere Kanten.

uniform float now = 0.0;
uniform float life = 75.0;
varying flat vec2 v_mark;

void vertex() {
	LOOK_VERTEX(VERTEX)
	v_mark = INSTANCE_CUSTOM.xy;
}

void fragment() {
	float x = abs(UV.x - 0.5) * 2.0;
	float edge = 1.0 - smoothstep(0.72, 1.0, x);
	float ribs = 0.78 + 0.22 * smoothstep(0.25, 0.75, x);
	float age = (now - v_mark.x) / life;
	ALBEDO = vec3(0.022, 0.021, 0.024);
	ROUGHNESS = 0.92;
	SPECULAR = 0.2;
	ALPHA = edge * ribs * v_mark.y * 0.62 * (1.0 - smoothstep(0.55, 1.0, age));
	LOOK_FRAGMENT(LOOK_GROUND)
}

LOOK_LIGHT
