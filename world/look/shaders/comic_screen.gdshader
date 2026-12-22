// Look „Ink Pop“: Tuschelinien aus Tiefe und Normalen. Malt nur dunkler (blend_mul), dadurch bleibt
// die Kantenglättung des Bilds erhalten und Linien tragen die Farbe des Gegenstands.
shader_type spatial;
render_mode unshaded, fog_disabled, depth_test_disabled, depth_draw_never, cull_disabled, shadows_disabled, blend_mul;

uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
uniform sampler2D normal_tex : hint_normal_roughness_texture, filter_nearest, repeat_disable;
uniform vec3 ink : source_color = vec3(0.20, 0.13, 0.32);

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

void fragment() {
	vec2 px = 1.0 / VIEWPORT_SIZE;
	// Kehrwert der Entfernung ist auf ebenen Flächen linear: Knicke darin sind echte Kanten
	float a = INV_PROJECTION_MATRIX[2][3];
	float b = INV_PROJECTION_MATRIX[3][3];
	float here = texture(depth_tex, SCREEN_UV).r * a + b;
	vec4 nh = texture(normal_tex, SCREEN_UV);
	vec3 n = normalize(nh.xyz * 2.0 - 1.0);
	float far = 1.0 / max(here, 1.0e-5);
	float scale = VIEWPORT_SIZE.y / 1000.0;
	float outline = 0.0;
	float crease = 0.0;
	float quiet = step(0.97, nh.a);
	float leaf = step(0.94, nh.a) * (1.0 - quiet);
	float nearest = here;
	const vec2 DIR[4] = vec2[4](vec2(1.0, 0.0), vec2(0.0, 1.0), vec2(0.707, 0.707), vec2(0.707, -0.707));
	for (int ring = 1; ring <= 2; ring++) {
		float r = float(ring) * 0.95 * scale;
		for (int k = 0; k < 4; k++) {
			vec2 o = DIR[k] * r * px;
			float d1 = texture(depth_tex, SCREEN_UV + o).r * a + b;
			float d2 = texture(depth_tex, SCREEN_UV - o).r * a + b;
			float close = max(d1, d2);
			nearest = max(nearest, close);
			float w = 1.0 / close;                                 // Entfernung des näheren Gegenstands
			float bend = (d1 + d2 - 2.0 * here) * w * w;           // Knick in Metern
			float need = 0.05 + w * 0.012;
			float reach = ring == 2 ? 1.0 - smoothstep(14.0, 40.0, w) : 1.0;
			outline += smoothstep(need, need * 2.2, bend) * reach * (1.0 - smoothstep(60.0, 170.0, w));
			if (ring == 1) {
				vec4 n1 = texture(normal_tex, SCREEN_UV + o);
				vec4 n2 = texture(normal_tex, SCREEN_UV - o);
				float turn = 1.0 - dot(normalize(n1.xyz * 2.0 - 1.0), normalize(n2.xyz * 2.0 - 1.0));
				float still = max(step(0.97, n1.a), step(0.97, n2.a));
				float green = max(step(0.94, n1.a), step(0.94, n2.a));
				crease += smoothstep(0.25, 0.6, turn) * (1.0 - max(still, green));
			}
		}
	}
	float w = 1.0 / nearest;
	outline = clamp(outline / 3.0, 0.0, 1.0);
	crease = clamp(crease / 2.5, 0.0, 1.0) * (1.0 - smoothstep(12.0, 45.0, w)) * 0.7;
	float line = max(outline, crease) * (1.0 - quiet);
	ALBEDO = mix(vec3(1.0), ink, line * 0.92);
}
