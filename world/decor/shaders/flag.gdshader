shader_type spatial;
render_mode cull_disabled;

#include "res://world/look/shaders/look.gdshaderinc"
// Fahne im Wind. Tuch in der x-y-Ebene, x = 0 am Mast, 2,1 × 1,3 m; Streifen und Zeichen entstehen hier.

uniform vec3 cloth : source_color = vec3(0.3, 0.5, 0.7);
uniform vec3 paper : source_color = vec3(0.93, 0.92, 0.89);
uniform float phase = 0.0;
uniform int emblem = 0;
varying vec2 at;

float wave(vec2 p) {
	float t = TIME * 3.4 + phase;
	return (sin(p.x * 3.3 - t) * 0.13 + sin(p.x * 5.9 - t * 1.6 + p.y * 1.4) * 0.05) * smoothstep(0.0, 0.7, p.x);
}

void vertex() {
	LOOK_VERTEX(VERTEX)
	at = VERTEX.xy;
	float w = wave(at);
	float dx = (wave(at + vec2(0.05, 0.0)) - w) / 0.05;
	VERTEX.z += w;
	VERTEX.y -= at.x * at.x * 0.045;
	VERTEX.x *= 0.965;
	NORMAL = normalize(vec3(-dx, 0.0, 1.0));
}

float box(vec2 p, vec2 half_size) {
	vec2 d = abs(p) - half_size;
	return max(d.x, d.y);
}

void fragment() {
	vec2 p = at - vec2(1.05, -0.65);
	float mark = 1.0;
	if (emblem == 0) {                       // Wolke
		mark = min(min(length(p - vec2(0.02, 0.06)) - 0.24, length(p - vec2(-0.25, -0.06)) - 0.15), min(length(p - vec2(0.27, -0.05)) - 0.16, box(p - vec2(0.01, -0.13), vec2(0.27, 0.08))));
	} else if (emblem == 1) {                // Server
		mark = min(min(box(p - vec2(0.0, 0.22), vec2(0.34, 0.075)), box(p, vec2(0.34, 0.075))), box(p + vec2(0.0, 0.22), vec2(0.34, 0.075)));
		for (int i = -1; i <= 1; i++) {
			mark = max(mark, 0.026 - length(p - vec2(0.26, float(i) * 0.22)));
		}
	} else {                                 // Haken: läuft wieder
		float a = box(mat2(vec2(0.707, -0.707), vec2(0.707, 0.707)) * (p - vec2(0.08, 0.03)), vec2(0.34, 0.055));
		float b = box(mat2(vec2(0.707, 0.707), vec2(-0.707, 0.707)) * (p - vec2(-0.20, -0.09)), vec2(0.15, 0.055));
		mark = min(a, b);
	}
	float edge = fwidth(mark) + 0.002;
	float hem = step(-0.10, at.y) + step(at.y, -1.20);
	ALBEDO = mix(cloth, paper, max(1.0 - smoothstep(0.0, edge, mark), clamp(hem, 0.0, 1.0)));
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	ROUGHNESS = 0.9;
	LOOK_FRAGMENT(LOOK_SOLID)
}

LOOK_LIGHT
