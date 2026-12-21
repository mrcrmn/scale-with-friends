shader_type canvas_item;
render_mode unshaded;
// Lachgas auf dem eigenen Bildschirm: Atemnebel in der Maske, bunte wabernde Ränder mit
// Bläschen während der Wirkung, ein Ring beim Aufblasen und Flattern beim Ablassen.
// Die Bildmitte bleibt immer klar, damit man beim Rennen und Tragen gut sieht.

uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear;
uniform float level = 0.0;     // 0..1 wie prall der Blob ist
uniform float mask = 0.0;      // 0..1 Maske am Gesicht
uniform float burst = 1.0;     // 0..1 Ring läuft nach außen, 1 = vorbei
uniform float leak = 0.0;      // 0..1 Luft pfeift heraus
uniform float beat = 0.0;      // 0..1 kurz vor Schluss pulsierend
uniform float aspect = 1.78;
uniform float clock = 0.0;

vec3 candy(float t) {
	// Türkis, Rosa und Gelb im Wechsel
	return 0.62 + 0.38 * cos(TAU * (t + vec3(0.0, 0.36, 0.62)));
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5);
}

// Bläschen: je Spalte und Zeile eines, steigen verschieden schnell und schaukeln dabei
vec2 bubbles(vec2 p, float scale, float speed) {
	vec2 q = vec2(p.x * scale, p.y * scale + clock * speed);
	vec2 cell = floor(q);
	float r = hash(cell);
	if (r < 0.45) {
		return vec2(0.0);
	}
	vec2 c = vec2(0.5 + 0.22 * sin(clock * (1.0 + r) + r * 40.0), 0.3 + 0.4 * hash(cell + 7.0));
	float size = mix(0.07, 0.2, fract(r * 17.0));
	vec2 d = fract(q) - c;
	float len = length(d);
	float ring = smoothstep(size, size * 0.86, len) * smoothstep(size * 0.55, size * 0.95, len);
	float glint = smoothstep(size * 0.26, 0.0, length(d + size * vec2(0.36, 0.36)));
	return vec2(ring, glint);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 mid = (uv - 0.5) * vec2(aspect, 1.0);
	float dist = length(mid) / length(vec2(aspect, 1.0) * 0.5);
	float edge = smoothstep(0.52, 1.0, dist);
	vec2 dir = mid / max(length(mid), 0.001);

	// Wabern: nur am Rand, in der Mitte steht das Bild still
	float wave = sin(uv.y * 19.0 + clock * 3.1) + sin(uv.x * 23.0 - clock * 2.6);
	float flutter = sin(clock * 58.0) * leak;
	vec2 shift = vec2(wave, sin(uv.x * 17.0 + clock * 2.9)) * 0.0022 * level * edge;
	shift += dir * vec2(1.0 / aspect, 1.0) * flutter * 0.0045 * edge;
	float at = burst * 1.25;
	float ring = exp(-pow((dist - at) * 9.0, 2.0)) * (1.0 - burst);
	shift -= dir * vec2(1.0 / aspect, 1.0) * ring * 0.02;

	// Farben laufen am Rand etwas auseinander
	vec2 split = dir * vec2(1.0 / aspect, 1.0) * (0.0032 * level * edge + 0.006 * ring);
	vec3 col = vec3(
		texture(screen, uv + shift + split).r,
		texture(screen, uv + shift).g,
		texture(screen, uv + shift - split).b);

	// Bunter Rand
	float angle = atan(mid.y, mid.x) / TAU;
	vec3 tint = candy(angle * 2.0 + clock * 0.06 + wave * 0.03);
	float glow = edge * edge * level * (0.42 + 0.06 * sin(clock * 2.2)) * mix(1.0, 0.35 + 0.65 * abs(sin(clock * 6.0)), beat);
	col = mix(col, tint, glow);
	col += tint * ring * 0.35;

	// Bläschen links und rechts
	float side = smoothstep(0.52, 0.95, abs(uv.x - 0.5) * 2.0) * level;
	if (side > 0.01) {
		vec2 p = vec2(uv.x * aspect, uv.y);
		vec2 b = bubbles(p, 7.0, 0.9) + bubbles(p + 3.7, 12.0, 1.7) * 0.7;
		col = mix(col, mix(tint, vec3(1.0), 0.55), clamp(b.x, 0.0, 1.0) * side * 0.5);
		col = mix(col, vec3(1.0), clamp(b.y, 0.0, 1.0) * side * 0.75);
	}

	// Atemnebel in der Maske: von unten und vom Rand her
	float puff = 0.75 + 0.25 * sin(clock * 5.0);
	float fog = smoothstep(0.45, 1.1, dist + (uv.y - 0.5) * 0.45) * mask * puff;
	col = mix(col, vec3(0.8, 0.93, 0.94), fog * 0.55);

	COLOR = vec4(col, 1.0);
}
