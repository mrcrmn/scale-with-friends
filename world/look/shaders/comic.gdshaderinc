// Look „Ink Pop“: Comic-Heft. Licht in zwei klaren Stufen, dazwischen ein Punktraster, das an der
// Fläche haftet und auf dem Bildschirm überall gleich groß ist; Schatten violett statt grau.
#include "res://world/look/shaders/look_tools.gdshaderinc"

varying float look_kind;
varying vec2 look_dot;                   // Rang dieses Bildpunkts im Raster (0 Mitte eines Punkts … 1 dazwischen), Weichheit

// Punktraster mit fester Größe auf dem Bildschirm: Das Gitter verdoppelt seine Weite mit der
// Entfernung, dabei schrumpfen drei von vier Punkten weg und der vierte wächst. So wandert oder
// flimmert nichts, wenn sich Kamera oder Gegenstand bewegen.
vec2 look_raster(vec2 uv, float pixel, float want) {
	uv = mat2(vec2(0.866, 0.5), vec2(-0.5, 0.866)) * uv;
	float level = log2(want * pixel);
	float cell = exp2(floor(level));
	float f = fract(level);
	float big = 4.0 / (1.0 + 3.0 * (1.0 - f));
	float small = max(big * (1.0 - f), 1.0e-3);
	vec2 g = uv / cell;
	vec2 i = floor(g);
	vec2 r = g - i;
	float rank = 9.0;
	float steep = 1.0;
	for (int k = 0; k < 4; k++) {
		vec2 c = vec2(float(k & 1), float(k >> 1));
		vec2 odd = mod(i + c, 2.0);
		float w = odd.x + odd.y < 0.5 ? big : small;
		float d = length(r - c);
		float v = 3.1416 * d * d / w;
		if (v < rank) {
			rank = v;
			steep = 6.2832 * d / w;
		}
	}
	return vec2(rank, steep * pixel / cell);
}

vec3 look_paint(vec3 c, int kind) {
	vec3 h = look_hsv(c);
	h.y = clamp(h.y * 1.12 + 0.03 * step(0.08, h.y), 0.0, 0.94);
	h.z = pow(h.z, 0.86) * 1.04;
	return look_rgb(h);
}

#define LOOK_FRAGMENT(kind) \
	look_kind = float(kind); \
	look_dot = look_raster(look_plane(look_at, look_side), look_pixel(look_at), 9.0); \
	if ((kind) != LOOK_CALM) { ALBEDO = look_paint(ALBEDO, kind); } \
	ROUGHNESS = (kind) == LOOK_CALM ? 1.0 : ((kind) == LOOK_LEAF ? LOOK_ROUGH_LEAF : min(ROUGHNESS, LOOK_ROUGH_MAX));

#define LOOK_LIGHT \
void light() { \
	int lk_kind = int(look_kind + 0.5); \
	float lk_facing = dot(NORMAL, LIGHT); \
	vec3 lk_sum = vec3(0.0); \
	if (lk_kind == LOOK_CALM) { \
		lk_sum = LIGHT_COLOR * clamp(lk_facing, 0.0, 1.0) * ATTENUATION; \
	} else if (LIGHT_IS_DIRECTIONAL) { \
		float lk_tone = smoothstep(-0.06, 0.34, lk_facing) * smoothstep(0.1, 0.9, ATTENUATION); \
		float lk_lit = lk_kind == LOOK_LEAF ? smoothstep(0.42, 0.58, lk_tone) : smoothstep(look_dot.x - look_dot.y, look_dot.x + look_dot.y, lk_tone * 1.2 - 0.05); \
		float lk_full = smoothstep(0.62, 0.66, lk_facing) * 0.14; \
		lk_sum = LIGHT_COLOR * mix(vec3(0.10, 0.07, 0.22), vec3(0.66 + lk_full), lk_lit); \
	} else { \
		float lk_fall = ATTENUATION * smoothstep(-0.12, 0.16, lk_facing); \
		lk_sum = LIGHT_COLOR * lk_fall * 0.62; \
	} \
	DIFFUSE_LIGHT += lk_sum / PI; \
	vec3 lk_half_way = normalize(VIEW + LIGHT); \
	float lk_shine = 1.0 - ROUGHNESS; \
	float lk_glint = pow(max(dot(NORMAL, lk_half_way), 0.0), mix(24.0, 420.0, lk_shine)); \
	SPECULAR_LIGHT += LIGHT_COLOR * ATTENUATION * smoothstep(0.45, 0.55, lk_glint) * lk_shine * 0.5 * step(ROUGHNESS, 0.7) / PI; \
}
