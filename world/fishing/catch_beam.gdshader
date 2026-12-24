// Lichtsäule über einem Epic- oder Legendary-Fang: unten hell, nach oben verblassend, mit wandernden Schlieren.
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec3 tint : source_color = vec3(1.0, 0.75, 0.2);
uniform float high = 20.0;
uniform float power = 1.0;

varying float up;

void vertex() {
	VERTEX.y += high * 0.5;          // der Fuß steht im Ursprung
	up = VERTEX.y / high;
}

void fragment() {
	float edge = pow(abs(dot(normalize(NORMAL), normalize(VIEW))), 1.6);
	float streak = 0.72 + 0.28 * sin(UV.x * 44.0 + TIME * 1.7) * sin(UV.x * 17.0 - TIME * 2.3 + up * 5.0);
	float a = pow(1.0 - up, 1.8) * edge * streak * power;
	ALBEDO = tint * a * 0.85;
	ALPHA = clamp(a, 0.0, 1.0);
}
