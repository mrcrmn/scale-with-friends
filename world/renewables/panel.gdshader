// Glas der Solarpaneele, viele Tische in einem Aufruf. Je Tisch kommt in INSTANCE_CUSTOM: x Staub 0–1,
// y wie weit der Wischer schon ist (0–1 von links nach rechts), z Zufall. Rechts davon liegt noch Sand.
shader_type spatial;
render_mode diffuse_lambert_wrap, specular_schlick_ggx;

uniform vec3 cell : source_color = vec3(0.09, 0.13, 0.28);
uniform vec3 rim : source_color = vec3(0.62, 0.66, 0.74);
uniform vec3 sand : source_color = vec3(0.76, 0.62, 0.42);

const float SLOPE = 0.8829;            // cos(28°)
const vec2 CELLS = vec2(0.3066, 0.35); // Größe einer Zelle in m

varying vec2 at;                       // m auf dem Tisch, Mitte 0
varying flat vec3 wash;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.55);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	at = vec2(VERTEX.x, VERTEX.z / SLOPE);
	wash = INSTANCE_CUSTOM.xyz;
}

void fragment() {
	vec2 w = fwidth(at);
	vec2 near = abs(fract(at / CELLS + 0.5) - 0.5) * CELLS;
	vec2 line = 1.0 - smoothstep(vec2(0.0), max(w * 1.2, vec2(0.007)), near);
	// In der Ferne werden die Linien zu einem gleichmäßig etwas helleren Blau statt zu flimmern
	float fine = clamp(0.02 / max(w.x, w.y), 0.0, 1.0);
	float grid = mix(0.12, max(line.x, line.y), fine);
	vec3 glass = mix(cell * (0.92 + 0.16 * hash(floor(at / CELLS + 0.5) + wash.z * 17.0)), rim, grid * 0.32);

	float across = at.x / 6.0 + 0.5;
	float ragged = (noise(vec2(at.y * 7.0, wash.z * 50.0)) - 0.5) * 0.07;
	float dust = wash.x * (wash.y > 0.0 ? step(wash.y, across + ragged) : 1.0);
	vec2 p = at + wash.z * 90.0;
	float grain = noise(p * 1.7) * 0.55 + noise(p * 5.3) * 0.3 + noise(p * 19.0) * 0.15;
	float low = smoothstep(-1.4, 1.4, at.y);                    // Sand rutscht zur Unterkante
	float cover = smoothstep(0.0, 0.42, dust * (1.15 + 0.5 * low) - grain * 0.75) * min(dust * 2.2, 1.0);
	cover = max(cover, dust * 0.35);
	// Nasse, blanke Kante gleich hinter dem Wischer
	float wet = wash.y > 0.0 && wash.y < 1.0 ? smoothstep(0.09, 0.0, abs(across + ragged - wash.y + 0.04)) : 0.0;

	ALBEDO = mix(mix(glass, sand * (0.86 + 0.2 * grain), cover), vec3(0.85, 0.93, 1.0), wet * 0.6);
	ROUGHNESS = mix(0.16, 0.95, cover);
	SPECULAR = mix(0.65, 0.15, cover);
	EMISSION = vec3(0.5, 0.7, 0.9) * wet * 0.25;
}
