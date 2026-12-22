// Look „Ink Pop“: Comic-Heft. Licht in zwei klaren Stufen, dazwischen ein Punktraster, das an der
// Fläche haftet und auf dem Bildschirm überall gleich groß ist; Schatten violett statt grau.
#include "res://world/look/shaders/look_tools.gdshaderinc"
#include "res://world/look/shaders/look_raster.gdshaderinc"

varying float look_kind;
varying vec2 look_dot;                   // Rang dieses Bildpunkts im Raster (0 Mitte eines Punkts … 1 dazwischen), Weichheit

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
	if (lk_kind == LOOK_CALM) { \
		DIFFUSE_LIGHT += LIGHT_COLOR * clamp(lk_facing, 0.0, 1.0) * ATTENUATION / PI; \
	} else { \
		float lk_shine = 1.0 - ROUGHNESS; \
		float lk_glint = pow(max(dot(NORMAL, normalize(VIEW + LIGHT)), 0.0), mix(24.0, 420.0, lk_shine)); \
		float lk_hit = 0.0; \
		if (LIGHT_IS_DIRECTIONAL) { \
			float lk_tone = smoothstep(-0.08, 0.30, lk_facing) * smoothstep(0.08, 0.92, ATTENUATION); \
			float lk_lit = lk_kind == LOOK_LEAF ? smoothstep(0.42, 0.58, lk_tone) : smoothstep(look_dot.x - look_dot.y, look_dot.x + look_dot.y, lk_tone * 1.9 - 0.08); \
			lk_lit *= smoothstep(0.02, 0.14, lk_tone); \
			float lk_full = smoothstep(0.66, 0.70, lk_facing) * 0.16; \
			DIFFUSE_LIGHT += LIGHT_COLOR * mix(vec3(0.10, 0.08, 0.19), vec3(0.70 + lk_full), lk_lit) / PI; \
			SPECULAR_LIGHT += LIGHT_COLOR * (1.0 - lk_lit) * vec3(0.003, 0.001, 0.008) / PI; \
			lk_hit = lk_lit; \
		} else { \
			lk_hit = ATTENUATION * smoothstep(-0.12, 0.16, lk_facing); \
			DIFFUSE_LIGHT += LIGHT_COLOR * lk_hit * 0.62 / PI; \
		} \
		SPECULAR_LIGHT += LIGHT_COLOR * lk_hit * smoothstep(0.45, 0.55, lk_glint) * lk_shine * 0.5 * step(ROUGHNESS, 0.7) / PI; \
	} \
}
