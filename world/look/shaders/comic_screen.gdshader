// Look „Ink Pop“: Tuschelinien aus Tiefe und Normalen, der Himmel in flachen Farbstufen mit Raster.
shader_type spatial;
render_mode unshaded, fog_disabled, depth_test_disabled, depth_draw_never, cull_disabled, shadows_disabled;

#include "res://world/look/shaders/look_raster.gdshaderinc"

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
uniform sampler2D normal_tex : hint_normal_roughness_texture, filter_nearest, repeat_disable;
uniform vec3 ink : source_color = vec3(0.17, 0.11, 0.30);
uniform float line_near = 2.4;           // Bildpunkte bei 1000 Zeilen
uniform float line_far = 1.0;

const vec2 DIR[4] = vec2[4](vec2(1.0, 0.0), vec2(0.0, 1.0), vec2(0.707, 0.707), vec2(0.707, -0.707));

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

// Himmel: Helligkeit in Stufen, der Übergang dazwischen als Punkte
vec3 sky_steps(vec3 c, vec3 dir) {
	float light = max(dot(c, vec3(0.3, 0.55, 0.15)), 1.0e-4);
	float level = log2(light) * 2.2;
	vec3 a = abs(dir);
	vec2 uv = a.y > max(a.x, a.z) ? dir.xz / a.y : (a.x > a.z ? dir.zy / a.x : dir.xy / a.z);
	float pixel = max(length(dFdx(dir)), length(dFdy(dir)));
	vec2 dots = look_raster(uv, pixel, 11.0);
	float f = smoothstep(0.30, 0.70, fract(level)) * 1.8 - 0.05;
	float up = smoothstep(dots.x - dots.y, dots.x + dots.y, f);
	float want = exp2((floor(level) + up + 0.35) / 2.2);
	return c * want / light;
}

void fragment() {
	vec2 px = 1.0 / VIEWPORT_SIZE;
	// Der Kehrwert der Entfernung ist auf ebenen Flächen linear: Knicke darin sind echte Kanten
	float a = INV_PROJECTION_MATRIX[2][3];
	float b = INV_PROJECTION_MATRIX[3][3];
	float depth = texture(depth_tex, SCREEN_UV).r;
	float here = depth * a + b;
	vec4 nh = texture(normal_tex, SCREEN_UV);
	vec4 ray = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, 0.5, 1.0);
	vec3 view_dir = ray.xyz / ray.w;
	view_dir /= -view_dir.z;                                        // je Meter Tiefe
	vec3 dir = normalize(mat3(INV_VIEW_MATRIX) * view_dir);
	bool is_sky = depth <= 0.0;

	float scale = VIEWPORT_SIZE.y / 1000.0;
	float outline = 0.0;
	float crease = 0.0;
	float turns[4];
	float bends[4];
	float quiet = is_sky ? 0.0 : step(0.97, nh.a);
	float nearest = here;
	for (int ring = 0; ring < 2; ring++) {
		float r = (ring == 0 ? line_far : line_near) * scale;
		for (int k = 0; k < 4; k++) {
			vec2 o = DIR[k] * r * px;
			float d1 = texture(depth_tex, SCREEN_UV + o).r * a + b;
			float d2 = texture(depth_tex, SCREEN_UV - o).r * a + b;
			float close = max(d1, d2);
			nearest = max(nearest, close);
			float w = 1.0 / close;                                 // Entfernung des näheren Gegenstands
			float bend = (d1 + d2 - 2.0 * here) * w * w;           // Knick in Metern
			float need = 0.05 + w * 0.012;
			if (ring == 0) {
				bends[k] = bend;
			} else {
				// Die Kantenglättung mittelt die Tiefe: Halb bedeckte Bildpunkte zeigen nur den halben
				// Sprung. Ist die Kante weiter außen sicher, reicht innen weniger, sonst wird sie gestrichelt.
				outline += smoothstep(need * 0.35, need * 0.9, bends[k]) * smoothstep(need, need * 2.2, max(bends[k], bend));
				outline += smoothstep(need, need * 2.2, bend) * (1.0 - smoothstep(9.0, 32.0, w));
			}
			vec4 n1 = texture(normal_tex, SCREEN_UV + o);
			vec4 n2 = texture(normal_tex, SCREEN_UV - o);
			float turn = 1.0 - dot(normalize(n1.xyz * 2.0 - 1.0), normalize(n2.xyz * 2.0 - 1.0));
			if (ring == 0) {
				float soft = max(max(n1.a, n2.a), nh.a);           // Laub und Bildschirme ohne Innenlinien
				turns[k] = smoothstep(0.25, 0.6, turn) * (1.0 - step(0.94, soft));
			} else {
				// Echte Kante: auch weiter außen verschieden. Schmale Fugen trifft das Bildraster aus
				// der Ferne nur ab und zu, ihre Linie zerfiele in wandernde Striche: nur nah zeichnen.
				crease += turns[k] * mix(1.0 - smoothstep(2.5, 6.0, w), 1.0, smoothstep(0.15, 0.45, turn));
			}
		}
	}
	float w = 1.0 / nearest;
	outline = clamp(outline / 3.0, 0.0, 1.0) * (1.0 - smoothstep(60.0, 170.0, w));
	// Fugen in flach gesehenen Böden wären nur noch gestrichelt zu sehen: dort lieber keine Linie
	float facing = abs(dot(normalize(nh.xyz * 2.0 - 1.0), normalize(view_dir)));
	crease = clamp(crease / 2.5, 0.0, 1.0) * (1.0 - smoothstep(12.0, 45.0, w)) * smoothstep(0.08, 0.34, facing) * 0.75;
	float line = max(outline, crease) * (1.0 - quiet);

	vec3 c = is_sky ? sky_steps(textureLod(screen_tex, SCREEN_UV, 1.0).rgb, dir) : texture(screen_tex, SCREEN_UV).rgb;
	ALBEDO = c * mix(vec3(1.0), ink, line * 0.94);
}
