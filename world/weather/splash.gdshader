// Aufprall am Boden: ein kleiner Ring und fünf Tröpfchen, die kurz hochspringen. Höhe des Bodens aus der
// Dachkarte. Ecken (Rain.mesh): VERTEX Zufallszahlen, UV Ecke, UV2.x Rang (Regenstärke), y Größe.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, skip_vertex_transform, shadows_disabled;

#include "res://world/weather/wet.gdshaderinc"

uniform float reach = 18.0;                 // Kantenlänge des Felds um die Kamera
uniform float clock = 0.0;                  // läuft mit 1 je Lebensdauer eines Krönchens
uniform float size = 0.1;
uniform vec4 tint : source_color = vec4(0.9, 0.95, 1.0, 0.7);
uniform mat4 cabin_inverse;
uniform vec3 cabin_min = vec3(1.0);
uniform vec3 cabin_max = vec3(-1.0);

varying float age;
varying float strength;
varying flat float v_seed;

float ground(vec2 at) {
	return textureLod(weather_roof, at / weather_roof_at.z, 0.0).r;
}

void vertex() {
	vec3 eye = CAMERA_POSITION_WORLD;
	float beat = clock + VERTEX.y * 7.0;
	age = fract(beat);
	v_seed = fract(VERTEX.x * 91.7) * 64.0;
	vec2 spot = vec2(drop_hash(vec2(VERTEX.x * 731.0, floor(beat))), drop_hash(vec2(floor(beat) + 3.7, VERTEX.z * 517.0))) * reach;
	vec2 at = mod(spot - eye.xz + reach * 0.5, reach) + eye.xz - reach * 0.5;
	strength = step(UV2.x, weather_ground.z) * step(0.1, weather_roof_at.z) * (1.0 - smoothstep(0.7, 1.0, length(at - eye.xz) / reach * 2.0));
	vec3 p = vec3(at.x, ground(at), at.y);
	// Dachkanten: Dazwischen liegt kein Boden
	float jump = max(abs(ground(at + vec2(0.4, 0.0)) - ground(at - vec2(0.4, 0.0))), abs(ground(at + vec2(0.0, 0.4)) - ground(at - vec2(0.0, 0.4))));
	strength *= step(jump, 0.6);
	vec3 local = (cabin_inverse * vec4(p + vec3(0.0, 1.0, 0.0), 1.0)).xyz;
	if (all(greaterThan(local, cabin_min)) && all(lessThan(local, cabin_max))) {
		strength = 0.0;
	}
	vec3 v = (VIEW_MATRIX * vec4(p, 1.0)).xyz;
	v += vec3((UV.x - 0.5) * 1.6, UV.y, 0.0) * size * UV2.y;
	VERTEX = strength > 0.0 ? v : vec3(0.0, 0.0, 10.0);
	NORMAL = vec3(0.0, 0.0, 1.0);
}

void fragment() {
	// Krone: ein flacher Ring am Boden, darüber fünf Tröpfchen auf Wurfbahnen
	vec2 q = vec2((UV.x - 0.5) * 1.6, UV.y);
	float left = 1.0 - age;
	float ring = length(vec2(q.x, (q.y - 0.12) * 2.6)) - 0.12 - 0.55 * age;
	float shape = (1.0 - smoothstep(0.02, 0.09, abs(ring))) * 0.55 * left;
	for (int i = 0; i < 5; i++) {
		float side = (float(i) - 2.0) * 0.5;
		float high = 0.5 + 0.45 * drop_hash(vec2(float(i), v_seed));
		vec2 c = vec2(side * (0.1 + 0.62 * age), 0.12 + age * (1.0 - age) * 4.0 * high * 0.8);
		shape = max(shape, (1.0 - smoothstep(0.025, 0.06, length(q - c))) * (0.4 + 0.6 * left));
	}
	ALBEDO = tint.rgb;
	ALPHA = tint.a * strength * shape * smoothstep(0.0, 0.08, age) * left;
}
