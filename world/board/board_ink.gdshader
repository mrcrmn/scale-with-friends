shader_type canvas_item;
// Zeichnet die Dreiecke aus BoardInk in die Leinwand: Filzstift oder Schwamm in einem Material.
// Die Leinwand ist weiß wie das Board: Der Stift legt Farbe darüber, der Schwamm wieder Weiß. So
// bleibt die Reihenfolge der Dreiecke die Reihenfolge der Striche.
// COLOR.a sagt, was es ist: 1 Stift, 0 Schwamm, 0.25 Aufsetzen des Schwamms, 0.5 ganze Fläche weiß.
render_mode blend_premul_alpha, unshaded;

varying vec4 ink;

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	ink = COLOR;
}

void fragment() {
	float across = abs(UV.x);
	float px = max(fwidth(UV.x), 0.0001);
	if (ink.a > 0.4 && ink.a < 0.6) {
		COLOR = vec4(1.0);
	} else if (ink.a > 0.6) {
		// Filz zieht feine Streifen, am Rand sammelt sich die Tinte
		float grain = noise(vec2(UV.x * 3.0, UV.y * 0.035)) * 0.6 + noise(vec2(UV.x * 7.0, UV.y * 0.012)) * 0.4;
		float body = mix(0.78, 0.95, grain) + 0.07 * smoothstep(0.5, 0.95, across);
		float a = clamp((1.0 - across) / px + 0.5, 0.0, 1.0) * min(body, 0.97);
		COLOR = vec4(ink.rgb * a, a);
	} else {
		// Schwamm: ein paar Fasern lassen beim ersten Zug etwas stehen, der Rand drückt weniger
		float fibre = noise(vec2(UV.x * 21.0, UV.y * 0.004)) * 0.65 + noise(vec2(UV.x * 57.0, UV.y * 0.011)) * 0.35;
		float left = 0.015 + 0.34 * pow(smoothstep(0.48, 0.95, fibre), 1.6) * step(ink.a, 0.1) + 0.10 * smoothstep(0.75, 1.0, across);
		float a = smoothstep(1.0, 0.95, across) * (1.0 - left);
		COLOR = vec4(a);
	}
}
