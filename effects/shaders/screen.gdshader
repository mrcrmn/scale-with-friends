shader_type canvas_item;
render_mode unshaded;
// Bildschirmrand der Effekte: Tempolinien beim Rennen und farbiges Aufleuchten.
// Die Bildmitte bleibt immer frei.

uniform float rush : hint_range(0.0, 1.0) = 0.0;
uniform vec4 glow : source_color = vec4(0.0);
uniform float aspect = 1.777;
uniform float clock = 0.0;

float hash(float n) {
	return fract(sin(n * 91.7) * 4375.85);
}

void fragment() {
	vec2 p = (UV - 0.5) * vec2(aspect, 1.0) * 2.0;
	float r = length(p) / length(vec2(aspect, 1.0));   // 0 Mitte, 1 Ecke
	float edge = smoothstep(0.5, 1.0, r);
	float lines = 0.0;
	if (rush > 0.0) {
		float a = atan(p.y, p.x) / 6.28318531 + 0.5;
		// Zwei Lagen dünner Striche, die von innen nach außen laufen
		for (int i = 0; i < 2; i++) {
			float n = i == 0 ? 74.0 : 47.0;
			float slot = floor(a * n);
			float h = hash(slot + float(i) * 53.0);
			float run = fract(clock * (1.5 + h * 1.4) + h * 7.0);
			float head = mix(0.55, 1.35, run);
			float along = smoothstep(head - 0.3, head, r) * (1.0 - smoothstep(head, head + 0.03, r));
			float across = 1.0 - abs(fract(a * n) - 0.5) * 2.0;
			lines += step(0.45, h) * along * smoothstep(0.45, 1.0, across);
		}
		lines *= rush * smoothstep(0.55, 0.8, r) * 0.5;
	}
	float rim = glow.a * edge * edge;
	// Striche immer hell, der Rand in der Farbe des Leuchtens
	vec3 c = mix(glow.rgb, vec3(1.0, 0.98, 0.93), lines / max(lines + rim, 0.0001));
	COLOR = vec4(c, clamp(lines + rim, 0.0, 0.8));
}
