shader_type spatial;
render_mode cull_disabled, shadows_disabled, depth_draw_never;

#include "res://world/look/shaders/look.gdshaderinc"
// Regen aus der Wolke: Tropfen laufen an festen Fäden hinunter. UV.y = Höhe in Metern, COLOR.r = Zufall.

uniform vec3 tint : source_color = vec3(0.70, 0.86, 0.93);
varying float seed;

void vertex() {
	LOOK_VERTEX(VERTEX)
	seed = COLOR.r;
}

void fragment() {
	float speed = 2.4 + seed * 0.9;
	float run = fract(UV.y * 1.35 + TIME * speed + seed * 17.0);
	float drop = smoothstep(0.0, 0.08, run) * (1.0 - smoothstep(0.18, 0.52, run));
	float round = 1.0 - smoothstep(0.35, 1.0, abs(UV.x * 2.0 - 1.0));
	ALBEDO = tint;
	ALPHA = drop * round * 0.85;
	ROUGHNESS = 0.2;
	LOOK_FRAGMENT(LOOK_WATER)
}

LOOK_LIGHT
