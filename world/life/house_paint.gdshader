// Türen und Klappläden in der Farbe des Hauses.
shader_type spatial;
render_mode specular_schlick_ggx;

#include "res://world/look/shaders/look.gdshaderinc"
#include "life.gdshaderinc"

uniform vec3 fallback : source_color = vec3(0.46, 0.53, 0.68);

varying flat vec3 tone;

void vertex() {
	LOOK_VERTEX(VERTEX)
	tone = INSTANCE_CUSTOM.y > 0.5 ? unpack(INSTANCE_CUSTOM.y) : fallback;
}

void fragment() {
	ALBEDO = tone;
	ROUGHNESS = 0.6;
	SPECULAR = 0.4;
	RIM = 0.1;
	RIM_TINT = 0.8;
	LOOK_FRAGMENT(LOOK_SOLID)
}

LOOK_LIGHT
