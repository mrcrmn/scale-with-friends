shader_type spatial;
// Fahnentuch: weht vom Mast weg, am Mast (Kurve wie flag_pole in tools/blender/shops_store.py) fest.
render_mode cull_disabled;

#include "res://world/look/shaders/look.gdshaderinc"

uniform vec3 color : source_color = vec3(1.0);
uniform float phase = 0.0;

float wave(vec2 p, float t) {
	float bend = max(0.0, (p.y - 2.75) / 1.05);
	float free = max(0.0, p.x - 0.52 * pow(bend, 2.2));
	return (sin(t * 3.4 - free * 7.0 + p.y * 1.1) * 0.10 + sin(t * 5.3 - free * 11.0 - p.y * 2.3) * 0.035) * smoothstep(0.0, 0.7, free);
}

void vertex() {
	LOOK_VERTEX(VERTEX)
	float t = TIME + phase;
	vec2 p = VERTEX.xy;
	float w = wave(p, t);
	float dx = wave(p + vec2(0.03, 0.0), t) - w;
	float dy = wave(p + vec2(0.0, 0.03), t) - w;
	VERTEX.z += w + sign(VERTEX.z) * 0.016;                         // Aufdruck etwas vom Tuch abheben
	NORMAL = normalize(NORMAL - sign(NORMAL.z) * vec3(dx, dy, 0.0) / 0.03);
}

void fragment() {
	ALBEDO = color;
	ROUGHNESS = 0.85;
	SPECULAR = 0.25;
	BACKLIGHT = color * 0.25;
	LOOK_FRAGMENT(LOOK_SOLID)
}

LOOK_LIGHT
