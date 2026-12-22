// Nachthimmel im Garagenfenster während des Zeitraffers. Liegt als Scheibe gleich hinter dem Glas: Wo in
// der Tiefe nichts steht, malt sie Himmel, Sterne, Mond und ziehende Wolken, alles andere (Schuppen,
// Hügel, Windrad) taucht sie in die Farbe der Stunde und bleibt so ein Scherenschnitt davor.
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, shadows_disabled, depth_draw_never;

uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;
uniform float hour = 22.0;
uniform float aspect = 1.33;

// Stunden seit 18 Uhr: 0 Abend, 6 Mitternacht, 13 Morgen
float since_six(float h) {
	return h < 12.0 ? h + 6.0 : h - 18.0;
}

// Zufall je Rasterfeld. Mit ganzen Zahlen: Gebrochene runden je Aufrufstelle anders, das gäbe Kanten.
float hash(vec2 p) {
	uvec2 q = uvec2(ivec2(floor(p)) + 4096);
	uint n = (q.x * 1597334677u) ^ (q.y * 3812015801u);
	n = (n ^ (n >> 15u)) * 2246822519u;
	n = (n ^ (n >> 13u)) * 3266489917u;
	return float((n ^ (n >> 16u)) & 0xffffu) / 65535.0;
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

float cloud(vec2 p) {
	return noise(p) * 0.55 + noise(p * 2.1 + 7.3) * 0.28 + noise(p * 4.3 + 1.7) * 0.17;
}

// Sterne in einem Raster, einige heller, alle funkeln für sich
vec3 stars(vec2 p, float t) {
	vec3 sum = vec3(0.0);
	for (int k = 0; k < 2; k++) {
		vec2 q = p * (k == 0 ? 15.0 : 26.0) + float(k) * 31.7;
		vec2 id = floor(q);
		float r = hash(id + 3.1);
		if (r > (k == 0 ? 0.72 : 0.62)) {
			vec2 at = vec2(hash(id + 11.0), hash(id + 27.0)) * 0.6 + 0.2;
			float d = length(fract(q) - at);
			float size = mix(0.045, 0.12, pow(hash(id + 5.0), 4.0)) * (k == 0 ? 1.0 : 0.75);
			float spark = 0.65 + 0.35 * sin(t * (3.0 + 5.0 * r) + r * 40.0);
			vec3 tone = mix(vec3(1.0, 0.86, 0.62), vec3(0.72, 0.84, 1.0), hash(id + 8.0));
			sum += tone * smoothstep(size, size * 0.25, d) * spark;
		}
	}
	return sum;
}

void fragment() {
	float h = since_six(hour);
	float dark = smoothstep(2.6, 4.4, h) * (1.0 - smoothstep(9.6, 11.4, h));      // tiefe Nacht ca. 22:30–3:30
	float dusk = 1.0 - smoothstep(2.4, 4.6, h);
	float dawn = smoothstep(9.8, 11.3, h);
	float day = smoothstep(11.6, 13.0, h);
	vec2 p = vec2(UV.x * aspect, 1.0 - UV.y);                                     // y nach oben

	// Himmel: oben und am Horizont je Tageszeit
	vec3 top = vec3(0.004, 0.008, 0.035);
	vec3 low = vec3(0.018, 0.034, 0.105);
	top = mix(top, vec3(0.030, 0.042, 0.150), dusk);
	low = mix(low, vec3(0.560, 0.170, 0.085), dusk);
	top = mix(top, vec3(0.060, 0.090, 0.270), dawn);
	low = mix(low, vec3(0.950, 0.330, 0.130), dawn);
	top = mix(top, vec3(0.110, 0.280, 0.620), day);
	low = mix(low, vec3(0.900, 0.640, 0.380), day);
	float up = smoothstep(0.12, 0.85, p.y);
	vec3 col = mix(low, top, up);

	// Sterne drehen sich langsam um einen Punkt links über dem Fenster
	float turn = (h - 6.0) * 0.13;
	vec2 pole = vec2(0.2 * aspect, 1.35);
	vec2 s = p - pole;
	s = vec2(s.x * cos(turn) - s.y * sin(turn), s.x * sin(turn) + s.y * cos(turn));
	float clear = clamp(1.0 - dusk * 0.8 - dawn, 0.0, 1.0);
	col += stars(s + 9.0, TIME) * clear * smoothstep(0.1, 0.4, p.y) * 1.5;

	// Mond: steigt links auf und geht rechts unter, mit Hof
	float way = (h - 3.2) / 6.4;
	vec2 moon = vec2(mix(-0.12, 1.12, way) * aspect, 0.46 + 0.40 * sin(clamp(way, 0.0, 1.0) * PI));
	vec2 m = p - moon;
	float r = length(m);
	float disc = smoothstep(0.076, 0.070, r);
	float crater = 0.0;
	crater += smoothstep(0.020, 0.012, length(m - vec2(-0.022, 0.020)));
	crater += smoothstep(0.014, 0.008, length(m - vec2(0.024, -0.006)));
	crater += smoothstep(0.010, 0.005, length(m - vec2(-0.006, -0.036)));
	col = mix(col, vec3(1.25, 1.12, 0.82) * (1.0 - 0.22 * crater), disc);
	col += vec3(0.42, 0.50, 0.72) * (exp(-r * 9.0) * 0.35 + exp(-r * 30.0) * 0.4) * (1.0 - disc) * (1.0 - day);

	// Wolken jagen vorbei, vom Mond, vom Abend oder vom Morgen angeleuchtet
	float c = cloud(vec2(p.x * 1.6 + 60.0 - h * 1.55, p.y * 3.4 + 20.0 + h * 0.12));
	float cover = smoothstep(0.52, 0.74, c) * 0.85;
	vec3 lit = vec3(0.030, 0.042, 0.105) + vec3(0.20, 0.23, 0.32) * exp(-r * 5.0) * clear;
	lit = mix(lit, vec3(0.42, 0.12, 0.13), dusk);
	lit = mix(lit, vec3(1.05, 0.42, 0.30), dawn);
	lit = mix(lit, vec3(0.98, 0.90, 0.82), day);
	col = mix(col, lit, cover);

	// Davor steht etwas: nur einfärben, nachts dunkel
	float far = texture(depth_tex, SCREEN_UV).r;
	bool open_sky = far < 0.0000002;
	vec3 veil = mix(vec3(0.006, 0.012, 0.045), vec3(0.30, 0.11, 0.07), clamp(dusk * 0.6 + dawn * (1.0 - day), 0.0, 1.0));
	ALBEDO = open_sky ? col : veil;
	ALPHA = open_sky ? 1.0 : mix(mix(0.80, 0.35, max(dusk, dawn)), 0.0, day);
}
