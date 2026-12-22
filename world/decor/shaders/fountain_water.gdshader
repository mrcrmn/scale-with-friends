shader_type spatial;
render_mode cull_disabled, shadows_disabled;

#include "res://world/look/shaders/look.gdshaderinc"
// Wasser im Brunnenbecken: Ringe, wo der Regen auftrifft, dazu ein heller Saum am Rand.

uniform vec3 deep : source_color = vec3(0.24, 0.50, 0.62);
uniform vec3 shine : source_color = vec3(0.72, 0.88, 0.92);
uniform float radius = 2.45;
varying vec2 at;

vec2 hash(vec2 p) {
	return fract(sin(vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)))) * 43758.5453);
}

// Höhe der Wellenringe aus zufälligen Tropfen im Raster
float rings(vec2 p, float t) {
	float h = 0.0;
	vec2 cell = floor(p);
	for (int x = -1; x <= 1; x++) {
		for (int y = -1; y <= 1; y++) {
			vec2 c = cell + vec2(float(x), float(y));
			vec2 r = hash(c);
			float age = fract(t * 0.8 + r.x);
			float d = distance(p, c + 0.2 + 0.6 * hash(c + floor(t * 0.8 + r.x)));
			float ring = 1.0 - smoothstep(0.0, 0.16, abs(d - age * 1.1));
			h += ring * (1.0 - age);
		}
	}
	return h;
}

void vertex() {
	LOOK_VERTEX(VERTEX)
	at = VERTEX.xz;
}

void fragment() {
	float under_cloud = 1.0 - smoothstep(0.7, 1.15, length(at / vec2(1.75, 1.0)));
	float ripple = rings(at * 2.6, TIME) * mix(0.18, 1.0, under_cloud);
	float rim = smoothstep(radius - 0.22, radius, length(at));
	float slow = 0.5 + 0.5 * sin(at.x * 3.1 + TIME * 0.9 + sin(at.y * 2.7 - TIME * 0.7) * 1.4);
	ALBEDO = mix(deep, shine, clamp(ripple * 0.75 + rim * 0.35 + slow * 0.10, 0.0, 1.0));
	ALPHA = 0.80;
	ROUGHNESS = 0.12;
	SPECULAR = 0.5;
	LOOK_FRAGMENT(LOOK_WATER)
}

LOOK_LIGHT
