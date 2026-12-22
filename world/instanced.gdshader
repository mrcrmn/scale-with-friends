// Bauteile aus nature.glb und street.glb, matt wie Palette.mat, alle Farben in einem Draw Call:
// Eingefärbte Flächen nehmen die Farbe der Instanz, der Rest eine feste (Nummer im UV, siehe
// Instances.FIXED). Was wächst, geht mit dem Wind (wind.gdshaderinc): als MultiMesh über sway, calm und
// flutter, in verschmolzenen Netzen über UV2 je Ecke; die Werte stehen in PlantWind. Gras und Blumen
// (Meadow) schrumpfen am Rand des Sichtkreises in den Boden; Laternen leuchten nachts (glow).
shader_type spatial;
render_mode diffuse_lambert_wrap, specular_schlick_ggx;

#include "res://world/power/grid.gdshaderinc"
#include "res://world/wind.gdshaderinc"

const int GLASS = 11;                   // Nummer von „light“ in Instances.FIXED

uniform vec3 fixed_colors[16] : source_color;
uniform float sway = 0.0;               // Ausschlag je Meter über calm, siehe PlantWind.lift()
uniform float calm = 0.0;               // bis zu dieser Höhe steht die Pflanze still
uniform float flutter = 0.0;            // Zittern des Laubs in Metern
uniform float shimmer = 0.0;            // so viel heller wird, was eine Böe umlegt
uniform float fade_begin = 1.0e6;
uniform float fade_end = 2.0e6;
uniform float upright = 0.0;            // 1 = Licht wie der Boden darunter, ohne Glanz
uniform float glow = 0.0;               // Leuchtkraft der Lampengläser

varying flat vec4 fixed_color;
varying flat float shine;

void vertex() {
	int code = int(UV.x * 16.0);
	mat3 turn = mat3(MODEL_MATRIX);
	vec3 at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 eye = MAIN_CAM_INV_VIEW_MATRIX[3].xyz;

	float high = max(VERTEX.y - calm, 0.0);
	bool trunk = code == 1 || code == 2 || code == 4 || code == 5;               // Rinde, Birke, Tinte, Holz
	vec2 weight = UV2 + vec2(sway * high * high / (high + 0.5), trunk ? 0.0 : flutter * smoothstep(0.0, 0.3, high));
	if (weight.x > 0.0 || weight.y > 0.0) {
		vec3 push = wind_push(at, weight.x, weight.y * wind_near(at, eye));
		VERTEX += (push * turn) / sqrt(dot(turn[0], turn[0]));
	}
	VERTEX *= 1.0 - smoothstep(fade_begin, fade_end, distance(MODEL_MATRIX[3].xz, eye.xz));

	NORMAL = normalize(mix(NORMAL, vec3(0.0, 1.0, 0.0), upright));
	fixed_color = vec4(fixed_colors[code], code == 0 ? 0.0 : 1.0);
	shine = code == GLASS ? glow * grid_at((MODEL_MATRIX * vec4(VERTEX, 1.0)).xz) : 0.0;
	COLOR.rgb = pow(COLOR.rgb, vec3(2.2));      // Palettenfarben sind sRGB
	if (shimmer > 0.0) {
		COLOR.rgb *= 1.0 + wind_sheen(at.xz, shimmer) * smoothstep(0.0, 0.3, high);
	}
}

void fragment() {
	ALBEDO = mix(COLOR.rgb, fixed_color.rgb, fixed_color.a);
	EMISSION = fixed_color.rgb * shine;
	ROUGHNESS = 0.8;
	SPECULAR = 0.35 * (1.0 - upright);
	RIM = 0.1 * (1.0 - upright);
	RIM_TINT = 0.8;
}
