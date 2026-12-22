// Rauch aus runden Wölkchen: Jedes steigt aus dem Schornstein, wächst, treibt mit dem Wind und
// löst sich auf. Ein Zeichenaufruf für alle Schornsteine; UV2.x = Nummer des Wölkchens (0–1),
// INSTANCE_CUSTOM.x = Zufall, .y = 1: raucht immer (Räucherofen), sonst nur bei Kühle.
shader_type spatial;
render_mode depth_draw_never, shadows_disabled;

#include "res://world/look/shaders/look.gdshaderinc"

uniform float cool = 0.0;               // 0 warm, niemand heizt; 1 kühl
uniform float daylight = 1.0;

varying float fade;

void vertex() {
	LOOK_VERTEX(VERTEX)
	float seed = INSTANCE_CUSTOM.x;
	float t = fract(TIME * 0.11 + UV2.x + seed);
	float on = max(step(0.5, INSTANCE_CUSTOM.y), smoothstep(seed * 0.6, seed * 0.6 + 0.4, cool));
	float size = on * (0.10 + 0.55 * t) * smoothstep(0.0, 0.12, t);
	float a = (UV2.x + seed) * 40.0;
	vec3 way = vec3(0.15 + 1.5 * t * t + 0.14 * sin(a + t * 5.0), 0.1 + 2.7 * t, 0.5 * t * t + 0.14 * cos(a * 1.3 + t * 4.0));
	fade = 0.62 * smoothstep(0.0, 0.1, t) * (1.0 - smoothstep(0.35, 1.0, t));
	VERTEX = VERTEX * size + way;
}

void fragment() {
	ALBEDO = vec3(0.60, 0.59, 0.58);
	ALPHA = fade * smoothstep(0.05, 0.75, dot(NORMAL, VIEW));          // weicher Rand
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	BACKLIGHT = vec3(0.25) * daylight;
	LOOK_FRAGMENT(LOOK_GLASS)
}

LOOK_LIGHT
