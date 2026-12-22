shader_type canvas_item;
render_mode unshaded;
// Rausch auf dem eigenen Bildschirm. power 0..3 folgt der Stufe: erst rosige Wärme, dann Wabern und
// Doppelbilder, zuletzt Unschärfe und Lider, die immer wieder zufallen. lids 1 = Filmriss.

uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform float power = 0.0;     // 0..3
uniform float lids = 0.0;      // 0 offen, 1 zu
uniform float aspect = 1.78;
uniform float clock = 0.0;

// Zwei Bilder übereinander, je Bild etwas weicher zum Rand hin
vec3 look(vec2 uv, float blur) {
	return textureLod(screen, clamp(uv, 0.001, 0.999), blur).rgb;
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 mid = (uv - 0.5) * vec2(aspect, 1.0);
	float dist = length(mid) / length(vec2(aspect, 1.0) * 0.5);
	float buzz = clamp(power, 0.0, 1.0);
	float tipsy = clamp(power - 1.0, 0.0, 1.0);
	float wasted = clamp(power - 2.0, 0.0, 1.0);

	// Langes, weiches Wabern wie unter Wasser
	float amp = 0.0012 * buzz + 0.0050 * tipsy + 0.0085 * wasted;
	vec2 wave = vec2(
		sin(uv.y * 5.3 + clock * 0.9) + 0.5 * sin(uv.y * 9.7 - clock * 1.3),
		sin(uv.x * 4.6 - clock * 0.8) + 0.5 * sin(uv.x * 8.9 + clock * 1.1)) * amp;
	uv += wave;

	// Doppelbild: Beide Augen finden sich, verlieren sich wieder
	float drift = 0.55 + 0.45 * sin(clock * 0.7);
	vec2 apart = vec2(0.0105 * tipsy + 0.0190 * wasted, 0.0025 * tipsy + 0.0060 * wasted) * vec2(drift, sin(clock * 0.47));
	float blur = (0.5 * tipsy + 1.6 * wasted) * smoothstep(0.2, 1.0, dist) + 0.9 * wasted * (0.5 + 0.5 * sin(clock * 0.61));
	vec3 left = look(uv - apart, blur);
	vec3 right = look(uv + apart, blur);
	vec3 col = mix(left, right, 0.42);

	// Rosige Wärme und kräftigere Farben
	float grey = dot(col, vec3(0.299, 0.587, 0.114));
	col = mix(vec3(grey), col, 1.0 + 0.22 * buzz);
	float edge = smoothstep(0.45, 1.05, dist);
	col = mix(col, col * vec3(1.10, 0.96, 0.84) + vec3(0.055, 0.018, 0.0), 0.55 * buzz);
	col = mix(col, vec3(0.95, 0.52, 0.40), edge * edge * (0.16 * buzz + 0.12 * tipsy));
	col *= 1.0 - edge * (0.15 * tipsy + 0.35 * wasted);

	// Schwere Lider: alle paar Sekunden sinken sie ein Stück, beim Filmriss ganz
	float nod = pow(max(sin(clock * 0.83) * 0.6 + sin(clock * 0.31 + 1.0) * 0.4, 0.0), 6.0) * wasted * 0.55;
	float shut = max(nod, lids);
	if (shut > 0.0) {
		float curve = 0.10 * (mid.x * mid.x) / (aspect * aspect * 0.25);
		float open = mix(0.62, -0.12, shut) - curve;
		float lid = smoothstep(open - 0.07, open + 0.05, abs(SCREEN_UV.y - 0.5));
		col = mix(col, vec3(0.055, 0.03, 0.04), lid);
	}
	COLOR = vec4(col, 1.0);
}
