// Kielwasser: Schaumband hinter dem Boot. Es liegt auf denselben Wellen wie das Wasser (waves.gdshaderinc).
// UV.x −1 bis 1 quer, UV.y Weg entlang der Spur (m); UV2 halbe Breite und Alter (s); COLOR.r Stärke der
// Bugwellen, COLOR.g Schraubenwasser, COLOR.b Breite des Schraubenwassers als Anteil.
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, diffuse_lambert_wrap, specular_disabled, shadows_disabled;

#include "res://world/boats/waves.gdshaderinc"

uniform sampler2D ripples : hint_normal, filter_linear_mipmap, repeat_enable;
uniform vec4 foam : source_color = vec4(0.98, 0.98, 0.96, 1.0);

varying vec2 spot;

void vertex() {
	vec3 p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	spot = p.xz;
	VERTEX.y += sea_wave(p.xz, { 1.0, 1.0, 1.0, 1.0, 1.0 }).z + 0.03;
	NORMAL = vec3(0.0, 1.0, 0.0);
}

void fragment() {
	float x = abs(UV.x);
	float age = UV2.y;
	// Zerrissener Schaum: erst dicht, dann löst er sich in Flecken auf
	vec2 a = texture(ripples, spot * 0.19 + vec2(TIME * 0.012, 0.0)).rg - 0.5;
	vec2 b = texture(ripples, spot * 0.53 - vec2(0.0, TIME * 0.02)).rg - 0.5;
	float torn = 0.5 + (a.x + a.y) * 0.9 + (b.x - b.y) * 0.8;
	float gone = clamp(age / 9.0, 0.0, 1.0);
	float wash = (1.0 - smoothstep(COLOR.b * 0.55, COLOR.b, x)) * COLOR.g * (1.0 - gone);
	float arm = smoothstep(0.70, 0.86, x) * (1.0 - smoothstep(0.90, 1.0, x)) * COLOR.r * (1.0 - smoothstep(0.0, 4.5, age));
	float body = max(wash, arm);
	float cover = smoothstep(1.0 - body, 1.25 - body, torn + 0.18);
	// Glattes, helles Wasser zwischen den Bugwellen
	float slick = (1.0 - smoothstep(0.55, 0.85, x)) * COLOR.g * 0.10 * (1.0 - gone);
	ALBEDO = foam.rgb;
	ROUGHNESS = 0.9;
	ALPHA = clamp(cover * min(body * 1.6, 0.92) + slick, 0.0, 0.92);
}
