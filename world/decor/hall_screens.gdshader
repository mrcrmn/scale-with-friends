shader_type spatial;
// Bilder der Bildschirme in der Halle. UV2.x = Bild (ganze Zahl) + Zufall (Rest), UV2.y = Seitenverhältnis.
// 0 Code, 1 Hockeyschläger-Kurve, 2 Balken, 3 Chat, 4 Videocall, 5 springendes Logo, 6 „99 %“, 7 Kaffee
render_mode shadows_disabled;

#include "res://world/look/shaders/look.gdshaderinc"

uniform float glow = 0.85;

varying flat float v_kind;
varying flat float v_seed;
varying flat float v_aspect;

void vertex() {
	LOOK_VERTEX(VERTEX)
	v_kind = floor(UV2.x);
	v_seed = fract(UV2.x);
	v_aspect = UV2.y;
}

float hash(float n) {
	return fract(sin(n * 127.1 + 3.7) * 43758.5453);
}

// gefülltes Rechteck, weich um eine Bildpunktbreite
float rect(vec2 p, vec2 c, vec2 h, float aa) {
	vec2 d = abs(p - c) - h;
	return 1.0 - smoothstep(-aa, aa, max(d.x, d.y));
}

float disc(vec2 p, vec2 c, vec2 r, float aa) {
	return 1.0 - smoothstep(-aa, aa, (length((p - c) / r) - 1.0) * min(r.x, r.y));
}

vec3 pal(float n) {
	int i = int(mod(n, 5.0));
	if (i == 0) return vec3(0.38, 0.80, 0.74);
	if (i == 1) return vec3(0.96, 0.70, 0.33);
	if (i == 2) return vec3(0.92, 0.47, 0.50);
	if (i == 3) return vec3(0.62, 0.68, 0.95);
	return vec3(0.75, 0.82, 0.55);
}

vec3 code(vec2 p, float aa, float t) {
	vec3 col = vec3(0.09, 0.11, 0.16);
	float rows = 13.0;
	float s = t * 0.55;
	float y = p.y * rows + floor(s) + smoothstep(0.0, 0.18, fract(s));
	float r = floor(y);
	float f = fract(y);
	float line = 1.0 - smoothstep(0.24, 0.24 + aa * rows, abs(f - 0.5));
	float x = 0.12 + floor(hash(r) * 3.0) * 0.09;
	col = mix(col, vec3(0.26, 0.29, 0.38), rect(p, vec2(0.06, p.y), vec2(0.018, 1.0), aa) * line);
	for (int i = 0; i < 3; i++) {
		float w = 0.06 + 0.24 * hash(r * 3.1 + float(i));
		if (hash(r * 1.7 + float(i) * 5.0) > 0.25) {
			col = mix(col, pal(floor(hash(r + float(i) * 9.0) * 5.0)), rect(p, vec2(x + w * 0.5, p.y), vec2(w * 0.5, 1.0), aa) * line);
		}
		x += w + 0.035;
	}
	return col;
}

vec3 hockey(vec2 p, float asp, float aa, float t) {
	vec3 col = vec3(0.11, 0.15, 0.27);
	vec2 q = (p - vec2(0.09 * asp, 0.1)) / vec2(0.84 * asp, 0.74);
	q.y = 1.0 - q.y;
	float inside = step(0.0, q.x) * step(q.x, 1.0) * step(-0.02, q.y) * step(q.y, 1.02);
	float grid = 1.0 - smoothstep(0.0, aa * 6.0, abs(fract(q.y * 4.0 + 0.5) - 0.5));
	col = mix(col, vec3(0.2, 0.26, 0.42), grid * inside);
	float to = min(1.0, fract(t * 0.07) * 1.35);
	float x = clamp(q.x, 0.0, to);
	float y = 0.14 + 0.05 * sin(x * 9.0) - 0.05 * x + 0.86 * pow(x, 5.0);
	col = mix(col, vec3(0.20, 0.45, 0.50), step(q.y, y) * inside * step(q.x, to));
	col = mix(col, vec3(0.45, 0.93, 0.80), disc(vec2(q.x * asp, q.y), vec2(x * asp, y), vec2(0.02), aa * 1.4));
	float slope = sqrt(1.0 + pow((0.45 * cos(x * 9.0) + 4.3 * pow(x, 4.0)) / asp, 2.0));
	col = mix(col, vec3(0.45, 0.93, 0.80), (1.0 - smoothstep(0.014, 0.014 + aa * 1.6, abs(q.y - y) / slope)) * step(q.x, to) * inside);
	col = mix(col, vec3(0.98, 0.45, 0.42), disc(vec2(q.x * asp, q.y), vec2(to * asp, 0.14 + 0.05 * sin(to * 9.0) - 0.05 * to + 0.86 * pow(to, 5.0)), vec2(0.035), aa * 1.4));
	return col;
}

vec3 bars(vec2 p, float asp, float aa, float t, float seed) {
	vec3 col = vec3(0.13, 0.16, 0.24);
	col = mix(col, vec3(0.19, 0.23, 0.34), rect(p, vec2(asp * 0.5, 0.24), vec2(asp * 0.46, 0.17), aa));
	float n = 11.0;
	float i = floor(p.x / asp * n);
	float x = fract(p.x / asp * n);
	float h = 0.08 + 0.16 * hash(i + seed * 20.0) + 0.2 * i / n + 0.03 * sin(t * (0.6 + hash(i)) + i * 2.0);
	float bar = step(0.5, i) * step(i, n - 1.5) * (1.0 - smoothstep(0.32, 0.32 + aa * n / asp, abs(x - 0.5)));
	col = mix(col, mix(vec3(0.96, 0.70, 0.33), vec3(0.38, 0.80, 0.74), i / n), bar * (1.0 - smoothstep(-aa, aa, 0.93 - h - p.y)) * step(p.y, 0.93));
	return col;
}

vec3 chat(vec2 p, float asp, float aa, float t) {
	vec3 col = vec3(0.90, 0.91, 0.93);
	float s = t * 0.22;
	float y = p.y * 4.0 + floor(s) + smoothstep(0.0, 0.08, fract(s));
	float r = floor(y);
	float f = fract(y) - 0.5;
	float me = step(0.55, hash(r * 2.3));
	float w = asp * (0.16 + 0.16 * hash(r * 4.1));
	float c = mix(asp * 0.32 + w, asp * 0.95 - w, me);
	col = mix(col, mix(vec3(1.0), vec3(0.33, 0.62, 0.60), me), rect(vec2(p.x, f), vec2(c, 0.0), vec2(w, 0.34), aa * 4.0));
	vec3 ink = mix(vec3(0.62, 0.65, 0.72), vec3(0.82, 0.93, 0.92), me);
	col = mix(col, ink, rect(vec2(p.x, f), vec2(c - w * 0.1, -0.12), vec2(w * 0.78, 0.055), aa * 4.0));
	col = mix(col, ink, rect(vec2(p.x, f), vec2(c - w * 0.35, 0.12), vec2(w * 0.53, 0.055), aa * 4.0));
	col = mix(col, vec3(0.22, 0.27, 0.40), rect(p, vec2(0.0, 0.5), vec2(asp * 0.24, 1.0), aa));
	float k = fract(p.y * 7.0) - 0.5;
	float id = floor(p.y * 7.0);
	col = mix(col, pal(id), disc(vec2(p.x * 7.0, k), vec2(0.42, 0.0), vec2(0.26), aa * 7.0));
	col = mix(col, vec3(0.45, 0.51, 0.66), rect(vec2(p.x, k), vec2(asp * 0.155, 0.0), vec2(asp * 0.06, 0.1), aa * 7.0));
	return col;
}

// Vier Kacheln mit Blobs, einer ist eingefroren
vec3 call(vec2 p, float asp, float aa, float t) {
	vec3 col = vec3(0.10, 0.11, 0.15);
	vec2 g = vec2(p.x / asp * 2.0, p.y / 0.86 * 2.0);
	vec2 id = floor(g);
	if (g.y < 2.0) {
		vec2 q = (fract(g) - 0.5) * vec2(asp * 0.5, 0.43);
		float n = id.x + id.y * 2.0;
		float m = aa;
		float tile = rect(q, vec2(0.0), vec2(asp * 0.25 - 0.015, 0.2), m);
		vec3 c = mix(vec3(0.24, 0.29, 0.40), pal(n + 1.0) * 0.55, 0.55);
		float live = step(0.5, abs(n - 2.0));
		float nod = 0.012 * sin(t * (1.6 + n * 0.5) + n * 2.0) * live;
		vec3 skin = pal(n * 2.0 + 3.0);
		c = mix(c, skin, disc(q, vec2(0.0, 0.13 + nod), vec2(0.12, 0.2), m));
		float lid = live * step(0.96, fract(t * 0.23 + n * 0.31));
		for (float s = -1.0; s < 2.0; s += 2.0) {
			c = mix(c, vec3(0.97), disc(q, vec2(s * 0.036, 0.03 + nod), vec2(0.026, mix(0.032, 0.004, lid)), m));
			c = mix(c, vec3(0.12), disc(q, vec2(s * 0.036 + 0.006 * sin(t * 0.7 + n), 0.033 + nod), vec2(0.013, mix(0.017, 0.004, lid)), m));
		}
		float talk = live * step(0.5, fract(t * 0.05 + n * 0.25)) * (0.5 + 0.5 * sin(t * 11.0 + n));
		c = mix(c, vec3(0.30, 0.12, 0.16), disc(q, vec2(0.0, 0.092 + nod), vec2(0.024, 0.005 + 0.013 * talk), m));
		col = mix(col, c, tile);
	} else {
		col = mix(col, vec3(0.86, 0.27, 0.27), rect(p, vec2(asp * 0.5, 0.93), vec2(0.075, 0.035), aa));
		col = mix(col, vec3(0.40, 0.43, 0.52), disc(p, vec2(asp * 0.5 - 0.15, 0.93), vec2(0.033), aa));
		col = mix(col, vec3(0.40, 0.43, 0.52), disc(p, vec2(asp * 0.5 + 0.15, 0.93), vec2(0.033), aa));
	}
	return col;
}

float bounce(float x) {
	return abs(fract(x) * 2.0 - 1.0);
}

vec3 saver(vec2 p, float asp, float aa, float t) {
	vec2 h = vec2(0.15, 0.12);
	float tx = t * 0.061 + 0.2;
	float ty = t * 0.087;
	vec2 c = vec2(mix(h.x, asp - h.x, bounce(tx)), mix(h.y, 1.0 - h.y, bounce(ty)));
	vec3 tint = pal(floor(tx * 2.0) + floor(ty * 2.0));
	vec3 col = vec3(0.05, 0.05, 0.08);
	col = mix(col, tint, rect(p, c, h, aa));
	for (float i = -1.0; i < 2.0; i += 1.0) {                 // kleines Rack als Zeichen
		col = mix(col, vec3(0.07, 0.07, 0.11), rect(p, c + vec2(0.0, i * 0.062), vec2(0.105, 0.022), aa));
		col = mix(col, tint, disc(p, c + vec2(0.08, i * 0.062), vec2(0.01), aa));
	}
	return col;
}

vec3 stuck(vec2 p, float asp, float aa, float t) {
	vec3 col = vec3(0.20, 0.27, 0.42);
	vec2 c = vec2(asp * 0.5, 0.62);
	col = mix(col, vec3(0.33, 0.41, 0.58), rect(p, c, vec2(asp * 0.34, 0.05), aa));
	col = mix(col, vec3(0.55, 0.88, 0.70), rect(p, c - vec2(asp * 0.008, 0.0), vec2(asp * 0.322, 0.036), aa));
	for (float i = 0.0; i < 8.0; i += 1.0) {
		float a = i / 8.0 * TAU;
		float on = 1.0 - fract(t * 0.9 - i / 8.0);
		col = mix(col, mix(vec3(0.33, 0.41, 0.58), vec3(1.0), on), disc(p, vec2(asp * 0.5, 0.34) + vec2(sin(a), -cos(a)) * 0.12, vec2(0.026), aa));
	}
	return col;
}

vec3 coffee(vec2 p, float asp, float aa, float t) {
	vec3 col = vec3(0.16, 0.11, 0.09);
	vec2 c = vec2(asp * 0.24, 0.62);
	vec3 cream = vec3(0.98, 0.88, 0.70);
	col = mix(col, cream, rect(p, c, vec2(0.22, 0.16), aa));
	col = mix(col, cream, disc(p, c + vec2(0.24, -0.02), vec2(0.1), aa) * (1.0 - disc(p, c + vec2(0.24, -0.02), vec2(0.055), aa)));
	for (float i = -1.0; i < 2.0; i += 1.0) {
		float x = c.x + i * 0.12 + 0.025 * sin(p.y * 18.0 + t * 3.0 + i);
		col = mix(col, cream * 0.75, (1.0 - smoothstep(0.018, 0.018 + aa, abs(p.x - x))) * step(0.12, p.y) * step(p.y, 0.38));
	}
	float fill = fract(t * 0.09);
	col = mix(col, vec3(0.34, 0.25, 0.20), rect(p, vec2(asp * 0.70, 0.5), vec2(asp * 0.22, 0.13), aa));
	col = mix(col, vec3(0.93, 0.62, 0.26), rect(p, vec2(asp * 0.48 + asp * 0.22 * fill, 0.5), vec2(asp * 0.22 * fill, 0.13), aa));
	return col;
}

void fragment() {
	vec2 p = vec2(UV.x * v_aspect, UV.y);
	float aa = max(fwidth(UV.y), fwidth(UV.x) * v_aspect);
	float t = TIME + v_seed * 40.0;
	int k = int(v_kind + 0.5);
	vec3 col;
	if (k == 0) col = code(p, aa, t);
	else if (k == 1) col = hockey(p, v_aspect, aa, t);
	else if (k == 2) col = bars(p, v_aspect, aa, t, v_seed);
	else if (k == 3) col = chat(p, v_aspect, aa, t);
	else if (k == 4) col = call(p, v_aspect, aa, t);
	else if (k == 5) col = saver(p, v_aspect, aa, t);
	else if (k == 6) col = stuck(p, v_aspect, aa, t);
	else col = coffee(p, v_aspect, aa, t);
	col = pow(col, vec3(2.2));       // Farben oben sind sRGB
	ALBEDO = col * 0.25;
	EMISSION = col * glow;
	ROUGHNESS = 0.25;
	SPECULAR = 0.4;
	LOOK_FRAGMENT(LOOK_CALM)
}

LOOK_LIGHT
