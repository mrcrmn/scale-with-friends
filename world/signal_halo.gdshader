shader_type spatial;
// Lichtschein um jede leuchtende Ampel: ein Quad je Lampe, dreht sich zur Kamera. UV2 = Nummer und Größe,
// UV = Lage auf dem Quad, der Punkt selbst liegt in der Mitte der Lampe.
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;

uniform vec4 lamps[96] : source_color;
uniform float strength = 0.5;

varying flat vec4 tint;

void vertex() {
	vec4 c = lamps[int(UV2.x + 0.5)];
	tint = c;
	vec3 mid = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 front = normalize((MODELVIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	// Von hinten und von der Seite sieht man keinen Schein; weit weg wächst er etwas mit
	float seen = smoothstep(0.05, 0.45, dot(front, normalize(-mid))) * step(0.5, c.a);
	float size = UV2.y * (1.0 + clamp(-mid.z / 90.0, 0.0, 1.6)) * seen;
	mid += normalize(-mid) * 0.22;
	mid.xy += (UV - 0.5) * 2.0 * size;
	POSITION = PROJECTION_MATRIX * vec4(mid, 1.0);
}

void fragment() {
	float d = length(UV - 0.5) * 2.0;
	float glow = pow(max(0.0, 1.0 - d), 2.6);
	ALBEDO = tint.rgb * glow * strength;
	ALPHA = 1.0;
}
