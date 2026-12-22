// Look „Gouache“: ein gemaltes Bilderbuch. Zwei Töne je Farbe mit ausgefranstem Pinselrand, kühle
// violette Schatten, kein Glanz; jede Fläche besteht aus Strichen mit leicht verschiedenem Farbton.
#include "res://world/look/shaders/look_tools.gdshaderinc"

global uniform sampler2D look_pattern : repeat_enable, filter_linear_mipmap;   // brush.png

varying float look_kind;
varying vec3 look_stroke;                // Strich dieses Bildpunkts: Borsten, Ton, Papierkorn (0–1)

vec3 look_brush_tile(vec3 p, vec3 w, float tile, float lod) {
	p /= tile;
	vec3 s = vec3(0.0);
	if (w.x > 0.03) { s += textureLod(look_pattern, p.zy, lod).rgb * w.x; }
	if (w.y > 0.03) { s += textureLod(look_pattern, p.xz + 0.37, lod).rgb * w.y; }
	if (w.z > 0.03) { s += textureLod(look_pattern, p.xy + 0.71, lod).rgb * w.z; }
	return s;
}

// Striche haften an der Fläche und sind auf dem Bildschirm überall ähnlich groß: Mit der Entfernung
// blenden zwei Größen weich ineinander, deshalb wandert und flimmert nichts.
vec3 look_brush(vec3 p, vec3 n, float seed, float want) {
	vec3 w = pow(abs(n), vec3(8.0));
	w /= w.x + w.y + w.z + 1.0e-4;
	float pixel = look_pixel(p);
	float level = log2(max(want * pixel, 0.35));
	float tile = exp2(floor(level));
	float f = smoothstep(0.15, 0.85, fract(level));
	float lod = log2(max(pixel * 512.0 / tile, 1.0));
	p += seed * 7.0;
	vec3 s = mix(look_brush_tile(p, w, tile, lod), look_brush_tile(p, w, tile * 2.0, max(lod - 1.0, 0.0)), f);
	// Überblenden und Weichzeichnen nehmen Kontrast: wieder strecken
	return clamp((s - 0.5) * vec3(1.35, 1.35, 1.2) + 0.5, 0.0, 1.0);
}

vec3 look_paint(vec3 c, vec3 s, float strength) {
	vec3 h = look_hsv(c);
	h.x = fract(h.x + (s.g - 0.5) * 0.045 * strength + 1.0);
	h.y = clamp(h.y * (1.06 + (0.5 - s.r) * 0.22 * strength), 0.0, 0.88);
	h.z = 0.03 + pow(h.z, 0.92) * 0.96;
	h.z *= 1.0 + ((s.r - 0.5) * 0.12 + (s.g - 0.5) * 0.07 + (s.b - 0.5) * 0.08) * strength;
	return look_rgb(h);
}

#define LOOK_FRAGMENT(kind) \
	look_kind = float(kind); \
	look_stroke = vec3(0.5); \
	if ((kind) == LOOK_CALM) { \
		ROUGHNESS = 1.0; \
	} else { \
		look_stroke = look_brush(look_at, normalize(look_side), look_seed, (kind) == LOOK_GROUND ? 520.0 : ((kind) == LOOK_SKIN ? 300.0 : 400.0)); \
		look_stroke = mix(vec3(0.5), look_stroke, (kind) == LOOK_SKIN ? 0.45 : ((kind) == LOOK_GROUND ? 0.7 : 0.8)); \
		ALBEDO = look_paint(ALBEDO, look_stroke, (kind) == LOOK_WATER || (kind) == LOOK_GLASS ? 0.5 : 1.0); \
		METALLIC *= 0.15; \
		SPECULAR *= 0.25; \
		ROUGHNESS = (kind) == LOOK_LEAF ? LOOK_ROUGH_LEAF : ((kind) == LOOK_WATER || (kind) == LOOK_GLASS ? ROUGHNESS : 0.88); \
	}

#define LOOK_LIGHT \
void light() { \
	int lk_kind = int(look_kind + 0.5); \
	float lk_facing = dot(NORMAL, LIGHT); \
	if (lk_kind == LOOK_CALM) { \
		DIFFUSE_LIGHT += LIGHT_COLOR * clamp(lk_facing, 0.0, 1.0) * ATTENUATION / PI; \
	} else { \
		float lk_rag = look_stroke.r - 0.5; \
		if (LIGHT_IS_DIRECTIONAL) { \
			float lk_half = smoothstep(-0.10, 0.03, lk_facing - 0.08 + lk_rag * 0.24); \
			float lk_full = smoothstep(0.50, 0.62, lk_facing + lk_rag * 0.30); \
			float lk_cast = smoothstep(0.36, 0.64, ATTENUATION + lk_rag * 0.55); \
			float lk_lit = lk_half * lk_cast; \
			vec3 lk_tone = mix(vec3(0.115, 0.115, 0.205), mix(vec3(0.60, 0.555, 0.56), vec3(0.86, 0.835, 0.77), lk_full), lk_lit); \
			DIFFUSE_LIGHT += LIGHT_COLOR * lk_tone / PI; \
			SPECULAR_LIGHT += LIGHT_COLOR * (1.0 - lk_lit) * vec3(0.003, 0.003, 0.010) / PI; \
		} else { \
			float lk_hit = smoothstep(-0.10, 0.22, lk_facing + lk_rag * 0.16) * ATTENUATION * (1.0 + lk_rag * 0.22); \
			DIFFUSE_LIGHT += LIGHT_COLOR * lk_hit * 0.66 / PI; \
		} \
		if (lk_kind == LOOK_WATER) { \
			float lk_glint = pow(max(dot(NORMAL, normalize(VIEW + LIGHT)), 0.0), 90.0); \
			SPECULAR_LIGHT += LIGHT_COLOR * smoothstep(0.35, 0.5, lk_glint + lk_rag * 0.2) * ATTENUATION * 0.4 / PI; \
		} \
	} \
}
