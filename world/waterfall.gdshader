shader_type spatial;
// Fallendes Wasser am Überlauf der Staumauer: helle Streifen laufen nach unten, unten schäumt es.
render_mode cull_disabled, depth_draw_opaque;

#include "res://world/look/shaders/look.gdshaderinc"

uniform vec3 deep : source_color = vec3(0.50, 0.75, 0.88);
uniform vec3 foam : source_color = vec3(0.96, 0.98, 1.0);
uniform float speed = 0.9;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = smoothstep(0.0, 1.0, fract(p));
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	LOOK_VERTEX(VERTEX)
}

void fragment() {
	float fall = UV.y * UV.y * 0.6 + UV.y * 0.6;
	float streak = noise(vec2(UV.x * 16.0, fall * 9.0 - TIME * speed * 3.0));
	streak = streak * 0.6 + 0.4 * noise(vec2(UV.x * 41.0, fall * 16.0 - TIME * speed * 5.0));
	float white = smoothstep(0.42, 0.72, streak + UV.y * 0.28);
	ALBEDO = mix(deep, foam, white);
	ROUGHNESS = 0.35;
	SPECULAR = 0.4;
	LOOK_FRAGMENT(LOOK_WATER)
}

LOOK_LIGHT
