// Dasselbe Bild wie Kit.material("tint") (Farbe an den Ecken, matt), aber die Pflanzen im Netz gehen mit
// dem Wind: UV2 trägt Ausschlag und Zittern je Ecke (PlantWind.weights). Ohne UV2 steht die Ecke still.
// Für Pflanzen, die in einem Gebäudemodell stecken, sagen stattdessen sway, calm und flutter, was sich bewegt.
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

#include "res://world/wind.gdshaderinc"

uniform vec4 albedo : source_color = vec4(1.0);
uniform float sway = 0.0;               // Ausschlag je Meter über calm, siehe PlantWind.lift()
uniform float calm = 0.0;
uniform float flutter = 0.0;

void vertex() {
	float high = max(VERTEX.y - calm, 0.0);
	vec2 weight = UV2 + vec2(sway * high * high / (high + 0.5), flutter * smoothstep(0.0, 0.3, high));
	if (weight.y > 0.0 || weight.x != 0.0) {
		vec3 at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
		weight.y *= wind_near(at, MAIN_CAM_INV_VIEW_MATRIX[3].xyz);
		if (weight.x < 0.0) {
			VERTEX += wind_climb(at, weight.x, weight.y);
		} else {
			mat3 turn = mat3(MODEL_MATRIX);
			VERTEX += (wind_push(at, weight.x, weight.y) * turn) / sqrt(dot(turn[0], turn[0]));
		}
	}
	COLOR.rgb = mix(pow((COLOR.rgb + vec3(0.055)) * (1.0 / 1.055), vec3(2.4)), COLOR.rgb / 12.92, lessThan(COLOR.rgb, vec3(0.04045)));
}

void fragment() {
	ALBEDO = albedo.rgb * COLOR.rgb;
	ROUGHNESS = 0.8;
	SPECULAR = 0.35;
	RIM = 0.1;
	RIM_TINT = 0.8;
}
