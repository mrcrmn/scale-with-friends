// Fahne an Stegen und Booten: weht vom Mast weg (+Z im Modell), am Mast fest. Wind wie im Laub.
shader_type spatial;
render_mode cull_disabled;

uniform vec3 color : source_color = vec3(1.0);
uniform float root = 0.05;          // z, an dem das Tuch festgemacht ist
uniform float strength = 1.0;

float flap(vec3 p, float t) {
	float free = max(0.0, p.z - root);
	return (sin(t * 4.2 - free * 6.5 + p.y * 1.2) * 0.11 + sin(t * 7.1 - free * 11.0 - p.y * 2.0) * 0.035) * smoothstep(0.0, 0.8, free) * strength;
}

void vertex() {
	float w = flap(VERTEX, TIME);
	float d = flap(VERTEX + vec3(0.0, 0.0, 0.04), TIME) - w;
	VERTEX.x += w;
	VERTEX.y -= max(0.0, VERTEX.z - root) * 0.10;
	NORMAL = normalize(NORMAL - vec3(0.0, 0.0, sign(NORMAL.x) * d / 0.04));
}

void fragment() {
	ALBEDO = color;
	ROUGHNESS = 0.9;
	SPECULAR = 0.2;
	BACKLIGHT = color * 0.3;
}
