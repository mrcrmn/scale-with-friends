// Look „Gouache“: fasst das Bild zu Farbflecken zusammen (Kuwahara: der ruhigste Nachbarfleck
// gewinnt), lässt Kanten leicht ausfransen und malt Himmel und Wolken in flachen Tönen.
shader_type spatial;
render_mode unshaded, fog_disabled, depth_test_disabled, depth_draw_never, cull_disabled, shadows_disabled;

global uniform sampler2D look_pattern : repeat_enable, filter_linear_mipmap;   // brush.png

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
uniform sampler2D normal_tex : hint_normal_roughness_texture, filter_nearest, repeat_disable;
uniform float dab = 2.6;                 // Größe der Farbflecken in Bildpunkten bei 1000 Zeilen
uniform float fray = 2.2;                // wie weit Kanten ausfransen

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

vec3 dabs(vec2 uv, vec2 px, float r) {
	vec3 best = vec3(0.0);
	float total = 0.0;
	for (int q = 0; q < 4; q++) {
		vec2 s = vec2(q % 2 == 0 ? 1.0 : -1.0, q < 2 ? 1.0 : -1.0);
		vec3 mean = vec3(0.0);
		vec3 square = vec3(0.0);
		for (int i = 0; i < 4; i++) {
			vec2 o = (vec2(float(i % 2), float(i / 2)) * 0.62 + 0.19) * r * s;
			vec3 c = min(textureLod(screen_tex, uv + o * px, 0.0).rgb, vec3(8.0));
			mean += c;
			square += c * c;
		}
		mean *= 0.25;
		vec3 spread = abs(square * 0.25 - mean * mean);
		float light = dot(mean, vec3(0.3, 0.55, 0.15)) + 0.02;
		float k = 1.0 / (1.0e-4 + pow(dot(spread, vec3(1.0)) / (light * light) * 60.0, 3.0));
		best += mean * k;
		total += k;
	}
	return best / total;
}

void fragment() {
	vec2 px = 1.0 / VIEWPORT_SIZE;
	float scale = VIEWPORT_SIZE.y / 1000.0;
	float a = INV_PROJECTION_MATRIX[2][3];
	float b = INV_PROJECTION_MATRIX[3][3];
	float depth = texture(depth_tex, SCREEN_UV).r;
	float here = depth * a + b;
	float w = 1.0 / max(here, 1.0e-5);
	vec4 nh = texture(normal_tex, SCREEN_UV);
	bool is_sky = depth <= 0.0;
	bool calm = !is_sky && nh.a > 0.97;

	vec4 ray = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, 0.5, 1.0);
	vec3 dir = normalize(mat3(INV_VIEW_MATRIX) * (ray.xyz / ray.w));
	// Pinsel am Himmelsgewölbe: steht still, wenn sich die Kamera dreht
	vec2 dome = dir.xz / (0.35 + abs(dir.y));
	vec3 stroke = texture(look_pattern, dome * 0.55).rgb;

	vec3 c;
	if (calm) {
		c = texture(screen_tex, SCREEN_UV).rgb;
	} else if (is_sky) {
		vec2 off = (vec2(stroke.r, stroke.g) - 0.5) * 26.0 * scale;
		c = textureLod(screen_tex, SCREEN_UV + off * px, 3.0).rgb;
		float light = max(dot(c, vec3(0.3, 0.55, 0.15)), 1.0e-4);
		float level = log2(light) * 2.6 + (stroke.r - 0.5) * 0.7;
		float want = exp2((floor(level) + smoothstep(0.30, 0.70, fract(level)) + 0.1) / 2.6);
		c *= want / light * (0.97 + 0.08 * stroke.g);
	} else {
		vec2 off = (stroke.rg - 0.5) * fray * scale * smoothstep(0.5, 4.0, w);
		c = dabs(SCREEN_UV + off * px, px, dab * scale);
		// Dünnes (Masten, Speichen, Kabel) nicht wegmalen: wo beide Nachbarn weiter hinten liegen
		vec2 o = px * 2.2 * scale;
		float left = texture(depth_tex, SCREEN_UV - vec2(o.x, 0.0)).r * a + b;
		float right = texture(depth_tex, SCREEN_UV + vec2(o.x, 0.0)).r * a + b;
		float up = texture(depth_tex, SCREEN_UV - vec2(0.0, o.y)).r * a + b;
		float down = texture(depth_tex, SCREEN_UV + vec2(0.0, o.y)).r * a + b;
		float thin = max(min(here - left, here - right), min(here - up, here - down)) * w;
		c = mix(c, texture(screen_tex, SCREEN_UV).rgb, smoothstep(0.02, 0.08, thin) * 0.85);
	}
	ALBEDO = c;
}
