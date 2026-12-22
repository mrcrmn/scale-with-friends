// Lampenglas an Türen, Toren und Schildern: leuchtet, wenn die Bewohner das Außenlicht anhaben.
shader_type spatial;

#include "life.gdshaderinc"

varying flat float on;

void vertex() {
	vec4 t = table(INSTANCE_CUSTOM.x, 7);
	on = between(hours, t.x, t.y, 0.012);
}

void fragment() {
	ALBEDO = vec3(0.72, 0.62, 0.42);
	EMISSION = vec3(1.0, 0.68, 0.32) * on * 2.4;
	ROUGHNESS = 0.4;
}
