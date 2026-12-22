// Abgasfahne der Gasturbine: dichte Folge weicher Wölkchen, unten schnell und schmal, oben breit und
// vom Wind mitgenommen. UV2.x = Nummer des Wölkchens (0–1). Unten glüht sie bei Nacht leicht nach.
shader_type spatial;
render_mode depth_draw_never, shadows_disabled;

uniform float power = 0.0;              // 0 aus, 0,5 Leerlauf, 1 Volllast
uniform float seed = 0.0;
uniform vec3 wind = vec3(1.0, 0.0, 0.4);
uniform vec3 smoke : source_color = vec3(0.40, 0.39, 0.40);

varying float fade;
varying float heat;

void vertex() {
	float t = fract(TIME * mix(0.20, 0.30, power) + UV2.x + seed);
	float a = (UV2.x + seed) * 47.0;
	float up = 1.0 - pow(1.0 - t, 1.6);              // schießt heraus und wird langsamer
	vec3 way = vec3(0.0, mix(3.0, 7.5, power) * up, 0.0) + wind * (4.2 * t * t);
	way += vec3(sin(a + t * 7.0), 0.3 * sin(a * 2.1 + t * 5.0), cos(a * 1.4 + t * 6.0)) * 0.34 * t;
	float size = mix(0.20, 1.35, pow(t, 0.8)) * smoothstep(0.0, 0.3, power) * mix(0.75, 1.0, power);
	fade = mix(0.22, 0.44, power) * smoothstep(0.0, 0.05, t) * (1.0 - smoothstep(0.25, 1.0, t)) * smoothstep(0.0, 0.2, power);
	heat = (1.0 - smoothstep(0.0, 0.16, t)) * power;
	VERTEX = VERTEX * size * vec3(1.0, mix(2.4, 0.95, smoothstep(0.0, 0.5, t)), 1.0) + way;   // unten lang gezogen: ein Strahl, keine Kugeln
}

void fragment() {
	ALBEDO = smoke;
	ALPHA = fade * smoothstep(0.02, 0.8, dot(NORMAL, VIEW));
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	EMISSION = vec3(1.0, 0.34, 0.08) * heat * 0.30;
	BACKLIGHT = vec3(0.25);
}
