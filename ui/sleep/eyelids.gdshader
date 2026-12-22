shader_type canvas_item;
render_mode unshaded;
// Augenlider: lids 0 offen, 1 zu. Der Rand ist weich und gewölbt; kurz vor dem Zufallen legt sich ein
// warmer Schleier über das Bild. flash blitzt rot, wenn der Wecker klingelt.

uniform float lids = 0.0;
uniform float aspect = 1.78;
uniform float flash = 0.0;

void fragment() {
	vec2 mid = (UV - 0.5) * vec2(aspect, 1.0);
	float curve = 0.13 * (mid.x * mid.x) / (aspect * aspect * 0.25);
	float open = mix(0.74, -0.16, lids) - curve;
	float soft = mix(0.12, 0.05, lids);
	float lid = smoothstep(open - soft, open + soft, abs(UV.y - 0.5));
	float veil = lids * lids * 0.45;
	float rim = smoothstep(0.30, 0.95, length(mid) / length(vec2(aspect, 1.0) * 0.5));
	vec3 col = mix(vec3(0.05, 0.035, 0.06), vec3(1.0, 0.22, 0.16), flash * (1.0 - lid));
	COLOR = vec4(col, max(max(lid, veil), flash * rim * 0.55));
}
