shader_type spatial;
// Bild der Röhre: 0 = Pong gegen sich selbst (Fernseher), 1 = Tensor Invaders (Spielautomat).
// Rechnet nur aus UV und Zeit, in groben Pixeln und Schritten wie damals.
render_mode shadows_disabled;

#include "res://world/look/shaders/look.gdshaderinc"

uniform int game = 0;
uniform float power : hint_range(0.0, 1.0) = 1.0;
uniform vec3 ink : source_color = vec3(0.62, 0.95, 0.80);
uniform vec3 back : source_color = vec3(0.05, 0.09, 0.13);

const vec2 GRID = vec2(64.0, 48.0);

float box(vec2 p, vec2 at, vec2 size) {
	vec2 d = step(at, p) * step(p, at + size - 0.5);
	return d.x * d.y;
}

// Dreieckswelle 0…1…0
float bounce(float t) {
	return abs(fract(t) * 2.0 - 1.0);
}

float pong(vec2 p, float t) {
	vec2 ball = floor(vec2(5.0 + 52.0 * bounce(t * 0.31), 3.0 + 41.0 * bounce(t * 0.47 + 0.2)));
	float left = floor(clamp(mix(20.0, ball.y - 4.0, 0.85), 2.0, 37.0));
	float right = floor(clamp(mix(20.0, ball.y - 4.0, 0.78), 2.0, 37.0));
	float c = box(p, ball, vec2(2.0));
	c += box(p, vec2(2.0, left), vec2(2.0, 9.0)) + box(p, vec2(60.0, right), vec2(2.0, 9.0));
	c += 0.45 * step(31.5, p.x) * step(p.x, 32.5) * step(mod(p.y, 4.0), 1.5);
	return c;
}

// Ein Invader, 8 × 6 Punkte, gespiegelt aus vier Spalten
float invader(vec2 q, float pose) {
	if (q.x < 0.0 || q.y < 0.0 || q.x > 7.5 || q.y > 5.5) {
		return 0.0;
	}
	int x = int(min(q.x, 7.0 - q.x));
	int rows[6] = int[6](4, 14, 11, 15, 2, pose > 0.5 ? 5 : 8);
	return float((rows[int(q.y)] >> (3 - x)) & 1);
}

vec3 invaders(vec2 p, float t) {
	float beat = floor(t * 1.6);
	vec2 shift = vec2(3.0 + 10.0 * floor(bounce(beat / 22.0) * 11.0) / 11.0, 5.0);
	vec3 c = vec3(0.0);
	for (int r = 0; r < 3; r++) {
		vec2 q = p - shift - vec2(0.0, float(r) * 9.0);
		float cell = floor(q.x / 12.0);
		if (cell >= 0.0 && cell < 4.0) {
			vec3 col = r == 0 ? vec3(1.0, 0.45, 0.55) : (r == 1 ? vec3(1.0, 0.82, 0.40) : ink);
			c += col * invader(vec2(q.x - cell * 12.0, q.y), mod(beat, 2.0));
		}
	}
	float ship = floor(8.0 + 44.0 * bounce(t * 0.07 + 0.3));
	c += vec3(0.55, 0.85, 1.0) * (box(p, vec2(ship, 43.0), vec2(7.0, 2.0)) + box(p, vec2(ship + 3.0, 41.0), vec2(1.0, 2.0)));
	float shot = 40.0 - floor(fract(t * 0.8) * 38.0);
	c += vec3(1.0) * box(p, vec2(floor(8.0 + 44.0 * bounce(floor(t * 0.8) / 0.8 * 0.07 + 0.3)) + 3.0, shot), vec2(1.0, 3.0));
	return c;
}

void vertex() {
	LOOK_VERTEX(VERTEX)
}

void fragment() {
	// Leicht gewölbtes Bild
	vec2 uv = UV * 2.0 - 1.0;
	uv *= 1.0 + 0.05 * dot(uv.yx, uv.yx);
	vec2 p = floor((uv * 0.5 + 0.5) * GRID);
	float t = mod(TIME, 600.0);
	vec3 c = back + (game == 0 ? ink * pong(p, t) : invaders(p, t));
	float line = 0.86 + 0.14 * step(0.5, fract((uv.y * 0.5 + 0.5) * GRID.y));
	float edge = smoothstep(1.06, 0.86, abs(uv.x)) * smoothstep(1.06, 0.86, abs(uv.y));
	float roll = 1.0 + 0.10 * smoothstep(0.12, 0.0, abs(fract(UV.y - t * 0.09) - 0.5));
	ALBEDO = vec3(0.012, 0.014, 0.02);
	ROUGHNESS = 0.55;
	SPECULAR = 0.15;
	EMISSION = c * line * edge * roll * power * 1.5;
	LOOK_FRAGMENT(LOOK_CALM)
}

LOOK_LIGHT
