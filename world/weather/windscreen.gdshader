// Tropfen auf den Scheiben des Vans: zweiter Durchgang über dem Glas. Kleine Perlen kommen und gehen,
// große laufen nach unten. Auf der Frontscheibe räumen die Wischer ihre beiden Bögen frei; dahinter
// kommen bis zum nächsten Wisch nur wenige Tropfen wieder. Koordinaten: Ruhelage des Vans in Metern.
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, unshaded, shadows_disabled;

#include "res://world/weather/wet.gdshaderinc"

uniform float wet = 0.0;
uniform float clock = 0.0;
uniform float night = 0.0;
uniform bool wiped = false;
uniform float wipe = -1.0;            // Stand der Wischer 0-TAU, -1 = aus
uniform float sweep = 1.75;
uniform vec2 pivot_0 = vec2(0.0);     // Achsen auf der Scheibe (x, Höhe entlang der Scheibe)
uniform vec2 pivot_1 = vec2(0.0);

const vec3 SLOPE = vec3(0.0, 0.8072, 0.5903);
const float REACH = 0.46;             // Länge der Wischer
const float REST = 0.333;             // Neigung in Ruhelage (rad)

varying vec3 at;
varying vec3 face;

void vertex() {
	at = VERTEX;
	face = NORMAL;
}

// Zeit seit dem letzten Wisch in Umläufen, 1 = nie
float since(vec2 p, vec2 pivot) {
	vec2 d = p - pivot;
	float a = atan(d.y, d.x) - REST;
	float r = length(d);
	if (r > REACH || r < 0.07 || a < 0.0 || a > sweep) {
		return 1.0;
	}
	float up = acos(1.0 - 2.0 * a / sweep);
	return min(mod(wipe - up, TAU), mod(wipe + up, TAU)) / TAU;
}

// Perlen: xy Neigung wie bei einer kleinen Linse, z Deckung
vec3 beads(vec2 p, float cells, float amount, float seed) {
	vec2 q = p * cells;
	vec2 cell = floor(q);
	float r0 = drop_hash(cell + seed);
	float beat = clock * (0.12 + 0.2 * r0) + r0 * 9.0;
	vec2 pick = cell + seed + floor(beat) * 13.0;
	float size = mix(0.12, 0.34, drop_hash(pick + 4.0));
	vec2 d = fract(q) - 0.5 - (vec2(drop_hash(pick), drop_hash(pick + 8.0)) - 0.5) * 0.3;
	d.y *= 0.85;
	float grown = smoothstep(0.0, 0.08, fract(beat)) * (1.0 - smoothstep(0.85, 1.0, fract(beat)));
	size *= grown * step(drop_hash(pick + 2.0), amount);
	float far = length(d);
	return vec3(d / max(size, 0.01), (1.0 - smoothstep(size * 0.75, size, far)) * step(0.02, size));
}

// Läufer: große Tropfen, die ruckweise nach unten rutschen und eine dünne Spur lassen
vec3 runners(vec2 p, float amount) {
	float lane = floor(p.x * 9.0);
	float r = drop_hash(vec2(lane, 5.0));
	float speed = 0.22 + 0.3 * r;
	float y = p.y * 1.6 + clock * speed + 0.05 * sin(clock * 2.3 + r * 20.0) + r * 7.0;
	float turn = floor(y);
	if (drop_hash(vec2(lane, turn)) > amount * 0.55) {
		return vec3(0.0);
	}
	float x = (fract(p.x * 9.0) - 0.5 - 0.11 * sin(p.y * 17.0 + r * 30.0)) / 9.0;
	float ahead = (fract(y) - 0.2) / 1.6;
	vec2 d = vec2(x, ahead * 0.7);
	float head = 1.0 - smoothstep(0.009, 0.012, length(d));
	float tail = step(0.0, ahead) * (1.0 - smoothstep(0.0, 0.32, ahead)) * (1.0 - smoothstep(0.002, 0.005, abs(x))) * 0.35;
	return vec3(d / 0.012, max(head, tail));
}

void fragment() {
	vec2 p = abs(face.x) > 0.6 ? vec2(at.z, at.y) : vec2(at.x, dot(at, wiped ? SLOPE : vec3(0.0, 1.0, 0.0)));
	float amount = wet;
	if (wiped && wipe >= 0.0) {
		float ago = min(since(p, pivot_0), since(p, pivot_1));
		amount *= ago < 1.0 ? 0.03 + 0.5 * smoothstep(0.08, 1.0, ago) : 1.0;
	}
	float px = length(fwidth(p));
	vec3 a = beads(p, 38.0, amount * 0.6, 0.0);
	vec3 b = beads(p + 0.37, 85.0, amount * 0.75, 31.0);
	vec3 c = runners(p, amount);
	vec3 best = a.z > b.z ? a : b;
	best = c.z > best.z ? c : best;
	// Eine Linse stellt die Welt auf den Kopf: oben dunkel, unten hell
	float lift = clamp(0.5 - best.y * 0.55, 0.0, 1.0);
	vec3 dark = mix(vec3(0.33, 0.42, 0.5), vec3(0.03, 0.04, 0.07), night);
	vec3 light = mix(vec3(0.93, 0.97, 1.0), vec3(0.22, 0.27, 0.38), night);
	ALBEDO = mix(dark, light, lift);
	float rim = smoothstep(0.35, 1.0, length(best.xy));
	ALPHA = best.z * mix(0.28, 0.62, max(rim, lift * 0.7)) * clamp(0.02 / px, 0.0, 1.0);
}
