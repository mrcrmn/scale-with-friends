// Aufprall am Boden: kleine Krönchen aus drei Tröpfchen, die kurz hochspringen. Höhe des Bodens aus der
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

float ground(vec2 at) {
	return textureLod(weather_roof, at / weather_roof_at.z, 0.0).r;
}

void vertex() {
	vec3 eye = CAMERA_POSITION_WORLD;
	float beat = clock + VERTEX.y * 7.0;
	age = fract(beat);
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
	vec2 q = vec2((UV.x - 0.5) * 1.6, UV.y);
	float hop = age * (1.0 - age) * 4.0;
	float shape = 0.0;
	for (int i = -1; i <= 1; i++) {
		vec2 c = vec2(float(i) * (0.12 + 0.5 * age), 0.12 + hop * (i == 0 ? 0.72 : 0.42));
		shape = max(shape, 1.0 - smoothstep(0.05, 0.11, length(q - c)));
	}
	ALBEDO = tint.rgb;
	ALPHA = tint.a * strength * shape * (1.0 - age * age);
}
