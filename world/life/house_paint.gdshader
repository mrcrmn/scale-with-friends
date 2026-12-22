// Türen und Klappläden in der Farbe des Hauses.
shader_type spatial;
render_mode specular_schlick_ggx;

#include "life.gdshaderinc"

uniform vec3 fallback : source_color = vec3(0.46, 0.53, 0.68);

varying flat vec3 tone;

void vertex() {
	tone = INSTANCE_CUSTOM.y > 0.5 ? unpack(INSTANCE_CUSTOM.y) : fallback;
}

void fragment() {
	ALBEDO = tone;
	ROUGHNESS = 0.6;
	SPECULAR = 0.4;
	RIM = 0.1;
	RIM_TINT = 0.8;
}
