// Look „Clay Set“: alles aus Knete und Vinyl auf einem Basteltisch. Das Licht läuft weich um die
// Formen, der Schattenrand glüht warm, Kanten fangen Samtlicht, in der Fläche stecken Daumenabdrücke.
#include "res://world/look/shaders/look_tools.gdshaderinc"

global uniform sampler2D look_pattern : repeat_enable, filter_linear_mipmap;   // clay.png

varying float look_kind;
varying vec3 look_right;                 // Achsen des Objekts aus Sicht der Kamera
varying vec3 look_up;

#undef LOOK_VERTEX
#undef LOOK_VERTEX_WORLD
#define LOOK_VERTEX(p) \
	look_at = (p) * vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz)); \
	look_side = NORMAL; \
	look_seed = fract(dot(NODE_POSITION_WORLD, vec3(0.317, 0.731, 0.193))); \
	look_right = normalize((MODELVIEW_MATRIX * vec4(1.0, 0.0, 0.0, 0.0)).xyz); \
	look_up = normalize((MODELVIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
#define LOOK_VERTEX_WORLD(p, n) \
	look_at = (p); \
	look_side = (n); \
	look_seed = 0.0; \
	look_right = (VIEW_MATRIX * vec4(1.0, 0.0, 0.0, 0.0)).xyz; \
	look_up = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;

// Mulden und Daumenabdrücke: xyz = Neigung im Objekt, w = Höhe
vec4 look_press(vec3 p, vec3 n, float seed) {
	p = p * 0.72 + seed * 7.0;
	vec3 w = pow(abs(n), vec3(5.0));
	w /= w.x + w.y + w.z + 1.0e-4;
	vec3 x = texture(look_pattern, p.zy).rgb;
	vec3 y = texture(look_pattern, p.xz + 0.37).rgb;
	vec3 z = texture(look_pattern, p.xy + 0.71).rgb;
	vec3 tilt = vec3(0.0, x.g - 0.5, x.r - 0.5) * w.x + vec3(y.r - 0.5, 0.0, y.g - 0.5) * w.y + vec3(z.r - 0.5, z.g - 0.5, 0.0) * w.z;
	return vec4(tilt, dot(vec3(x.b, y.b, z.b), w));
}

vec3 look_paint(vec3 c, float height) {
	vec3 h = look_hsv(c);
	h.y = h.y * mix(1.22, 0.90, smoothstep(0.25, 0.85, h.y));
	h.z = 0.055 + pow(h.z, 0.84) * 0.95;                            // Knete kennt kein Schwarz
	c = look_rgb(h) * vec3(1.03, 1.0, 0.955);
	return c * (0.93 + 0.14 * height);
}

#define LOOK_FRAGMENT(kind) \
	look_kind = float(kind); \
	if ((kind) == LOOK_CALM) { \
		ROUGHNESS = 1.0; \
	} else { \
		float lk_deep = (kind) == LOOK_SOLID || (kind) == LOOK_SKIN ? 0.62 : ((kind) == LOOK_GROUND ? 0.42 : 0.0); \
		vec4 lk_press = vec4(0.0, 0.0, 0.0, 0.5); \
		if (lk_deep > 0.0) { \
			lk_press = look_press(look_at, normalize(look_side), look_seed); \
			vec3 lk_push = look_right * lk_press.x + look_up * lk_press.y + cross(look_right, look_up) * lk_press.z; \
			NORMAL = normalize(NORMAL - lk_push * lk_deep); \
		} \
		ALBEDO = look_paint(ALBEDO, lk_press.w); \
		METALLIC *= 0.25; \
		ROUGHNESS = (kind) == LOOK_LEAF ? LOOK_ROUGH_LEAF : ((kind) == LOOK_GROUND ? 0.88 : clamp(mix(ROUGHNESS, 0.62, 0.55), 0.38, 0.86)); \
	}

#define LOOK_LIGHT \
void light() { \
	int lk_kind = int(look_kind + 0.5); \
	float lk_facing = dot(NORMAL, LIGHT); \
	if (lk_kind == LOOK_CALM) { \
		DIFFUSE_LIGHT += LIGHT_COLOR * clamp(lk_facing, 0.0, 1.0) * ATTENUATION / PI; \
	} else { \
		float lk_wrap = lk_kind == LOOK_GROUND ? 0.12 : 0.42; \
		float lk_soft = clamp((lk_facing + lk_wrap) / (1.0 + lk_wrap), 0.0, 1.0); \
		lk_soft *= lk_soft * (1.6 - 0.6 * lk_soft); \
		float lk_hit = lk_soft * ATTENUATION; \
		float lk_edge = LIGHT_IS_DIRECTIONAL ? 4.0 * ATTENUATION * (1.0 - ATTENUATION) : 0.0; \
		float lk_glow = smoothstep(0.0, 0.22, lk_soft) * (1.0 - smoothstep(0.22, 0.62, lk_soft)) * ATTENUATION; \
		DIFFUSE_LIGHT += LIGHT_COLOR * (vec3(lk_hit) + vec3(0.17, 0.045, 0.015) * lk_glow + vec3(0.13, 0.045, 0.02) * lk_edge * lk_soft) / PI; \
		float lk_side = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0); \
		float lk_velvet = lk_side * lk_side * lk_side * (0.25 + 0.75 * lk_soft) * ATTENUATION; \
		vec3 lk_half = normalize(VIEW + LIGHT); \
		float lk_box = clamp(dot(NORMAL, lk_half), 0.0, 1.0); \
		float lk_shine = clamp(1.05 - ROUGHNESS, 0.0, 1.0); \
		float lk_gloss = smoothstep(0.955 - 0.03 * ROUGHNESS, 0.995, lk_box) * lk_shine * 0.42 + pow(lk_box, 14.0) * 0.05; \
		if (lk_kind == LOOK_GROUND) { lk_velvet *= 0.12; lk_gloss *= 0.15; } \
		SPECULAR_LIGHT += LIGHT_COLOR * (sqrt(ALBEDO) * lk_velvet * 0.42 + lk_gloss * ATTENUATION * smoothstep(0.0, 0.3, lk_soft)) / PI; \
	} \
}
