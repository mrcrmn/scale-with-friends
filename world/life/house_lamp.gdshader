// Lampenglas an Türen, Toren und Schildern: leuchtet, wenn die Bewohner das Außenlicht anhaben.
shader_type spatial;

#include "res://world/look/shaders/look.gdshaderinc"
#include "life.gdshaderinc"

varying flat float on;

void vertex() {
	LOOK_VERTEX(VERTEX)
	vec4 t = table(INSTANCE_CUSTOM.x, 7);
	on = between(hours, t.x, t.y, 0.012);
}

void fragment() {
	ALBEDO = vec3(0.72, 0.62, 0.42);
	EMISSION = vec3(1.0, 0.68, 0.32) * on * 2.4;
	ROUGHNESS = 0.4;
	LOOK_FRAGMENT(LOOK_SOLID)
}

LOOK_LIGHT
