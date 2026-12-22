// Bauteile aus nature.glb und street.glb, matt wie Palette.mat, alle Farben in einem Draw Call:
// Eingefärbte Flächen nehmen die Farbe der Instanz, der Rest eine feste (Nummer im UV, siehe
// Instances.FIXED). Kronen wiegen sich leicht im Wind; Gras und Blumen (Meadow) schrumpfen am
// Rand des Sichtkreises in den Boden; Laternen leuchten nachts (glow).
shader_type spatial;
render_mode diffuse_lambert_wrap, specular_schlick_ggx;

#include "res://world/look/shaders/look.gdshaderinc"

const int GLASS = 11;                   // Nummer von „light“ in Instances.FIXED

uniform vec3 fixed_colors[16] : source_color;
uniform float sway = 0.0;               // Ausschlag je Meter über calm
uniform float calm = 0.0;               // bis zu dieser Höhe steht die Pflanze still
uniform float fade_begin = 1.0e6;
uniform float fade_end = 2.0e6;
uniform float upright = 0.0;            // 1 = Licht wie der Boden darunter, ohne Glanz
uniform float glow = 0.0;               // Leuchtkraft der Lampengläser

varying flat vec4 fixed_color;
varying flat float shine;

void vertex() {
	LOOK_VERTEX(VERTEX)
	if (sway > 0.0) {
		vec3 root = MODEL_MATRIX[3].xyz;
		mat3 turn = mat3(MODEL_MATRIX);
		float gust = sin(TIME * 1.3 + root.x * 0.21 + root.z * 0.17) + 0.4 * sin(TIME * 2.9 + root.x * 0.7 + VERTEX.y);
		vec3 push = vec3(0.8, 0.0, 0.45) * gust * sway * max(VERTEX.y - calm, 0.0);
		VERTEX += (push * turn) / sqrt(dot(turn[0], turn[0]));
		VERTEX *= 1.0 - smoothstep(fade_begin, fade_end, distance(root.xz, CAMERA_POSITION_WORLD.xz));
	}
	NORMAL = normalize(mix(NORMAL, vec3(0.0, 1.0, 0.0), upright));
	int code = int(UV.x * 16.0);
	fixed_color = vec4(fixed_colors[code], code == 0 ? 0.0 : 1.0);
	shine = code == GLASS ? glow : 0.0;
	COLOR.rgb = pow(COLOR.rgb, vec3(2.2));      // Palettenfarben sind sRGB
}

void fragment() {
	ALBEDO = mix(COLOR.rgb, fixed_color.rgb, fixed_color.a);
	EMISSION = fixed_color.rgb * shine;
	ROUGHNESS = 0.8;
	SPECULAR = 0.35 * (1.0 - upright);
	RIM = 0.1 * (1.0 - upright);
	RIM_TINT = 0.8;
	LOOK_FRAGMENT(sway > 0.0 || upright > 0.0 ? LOOK_LEAF : LOOK_SOLID)
}

LOOK_LIGHT
