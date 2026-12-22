// Look „Clay Set“: Kanten wie von Hand glattgestrichen (außen heller, in Fugen dunkler und wärmer),
// und wie bei einer Nahaufnahme verschwimmt nur die weite Ferne.
shader_type spatial;
render_mode unshaded, fog_disabled, depth_test_disabled, depth_draw_never, cull_disabled, shadows_disabled;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
uniform sampler2D normal_tex : hint_normal_roughness_texture, filter_nearest, repeat_disable;
uniform float sharp_until = 55.0;        // Meter
uniform float soft_from = 260.0;
uniform float blur = 5.0;                // Bildpunkte bei 1000 Zeilen
uniform float edge = 1.0;

const vec2 DISC[10] = vec2[10](vec2(0.32, 0.0), vec2(-0.29, 0.27), vec2(0.04, -0.55), vec2(0.40, 0.52), vec2(-0.70, -0.12),
	vec2(0.60, -0.45), vec2(-0.18, 0.82), vec2(-0.52, -0.70), vec2(0.93, 0.17), vec2(0.28, -0.94));

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

void fragment() {
	vec2 px = 1.0 / VIEWPORT_SIZE;
	float scale = VIEWPORT_SIZE.y / 1000.0;
	float a = INV_PROJECTION_MATRIX[2][3];
	float b = INV_PROJECTION_MATRIX[3][3];
	float here = texture(depth_tex, SCREEN_UV).r * a + b;           // Kehrwert der Entfernung
	float w = 1.0 / max(here, 1.0e-6);
	vec3 c = texture(screen_tex, SCREEN_UV).rgb;

	float far = smoothstep(sharp_until, soft_from, w);
	if (here <= 0.0) {
		// Himmel: gemalter Hintergrund im Studio, Wolken aus Watte
		vec3 soft = textureLod(screen_tex, SCREEN_UV, 3.0).rgb * 0.6 + textureLod(screen_tex, SCREEN_UV, 4.0).rgb * 0.4;
		float light = dot(soft, vec3(0.3, 0.55, 0.15));
		c = mix(vec3(light), soft, 0.80) * vec3(1.10, 1.06, 0.98) * 1.12;
	} else if (far > 0.02) {
		float r = far * blur * scale;
		float keep = 1.0 / sharp_until;
		vec3 sum = c;
		float n = 1.0;
		for (int i = 0; i < 10; i++) {
			vec2 at = SCREEN_UV + DISC[i] * r * px;
			float d = texture(depth_tex, at).r * a + b;
			float ok = 1.0 - smoothstep(keep * 0.7, keep, d);       // Nahes blutet nicht in die Ferne
			sum += textureLod(screen_tex, at, min(far * 1.5, 1.5)).rgb * ok;
			n += ok;
		}
		c = sum / n;
	}

	vec4 nh = texture(normal_tex, SCREEN_UV);
	float near = (1.0 - smoothstep(14.0, 50.0, w)) * (1.0 - step(0.97, nh.a));
	if (near > 0.01 && here > 0.0) {
		float r = clamp(14.0 / w, 1.2, 4.0) * scale;                // Fase von wenigen Zentimetern
		float bend = 0.0;
		float sure = 1.0;
		for (int k = 0; k < 2; k++) {
			vec2 o = (k == 0 ? vec2(1.0, 0.0) : vec2(0.0, 1.0)) * r;
			vec3 n1 = texture(normal_tex, SCREEN_UV + o * px).xyz * 2.0 - 1.0;
			vec3 n2 = texture(normal_tex, SCREEN_UV - o * px).xyz * 2.0 - 1.0;
			float d1 = texture(depth_tex, SCREEN_UV + o * px).r * a + b;
			float d2 = texture(depth_tex, SCREEN_UV - o * px).r * a + b;
			bend += k == 0 ? n1.x - n2.x : n2.y - n1.y;             // rechts minus links, oben minus unten
			float jump = max(abs(d1 - here), abs(d2 - here)) * w * w;
			sure *= 1.0 - smoothstep(0.10 + 0.02 * w, 0.3 + 0.05 * w, jump);
		}
		bend *= sure * near * edge;
		float ridge = smoothstep(0.12, 0.9, bend);
		float groove = smoothstep(0.12, 0.9, -bend);
		c *= 1.0 + 0.30 * ridge;
		c *= mix(vec3(1.0), vec3(0.66, 0.54, 0.52), groove);
	}
	ALBEDO = c;
}
