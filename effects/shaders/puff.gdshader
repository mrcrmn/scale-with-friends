shader_type spatial;
render_mode skip_vertex_transform, cull_back, depth_draw_never, shadows_disabled, specular_disabled;
// Weiche Wölkchen: Staub, Rauch, Dampf. Quillt schnell auf und wird dabei durchsichtig;
// der Rand läuft über den Blickwinkel aus, deshalb sieht man keine Kugelkanten.

#include "flight.gdshaderinc"

uniform float swell = 1.9;       // Endgröße im Verhältnis zur Startgröße
uniform float density = 0.55;

varying flat vec3 tint;
varying flat float body;

void vertex() {
	Flight f = fly(MODEL_MATRIX, 0.3);
	tint = COLOR.rgb;
	body = 0.0;
	if (!f.live) {
		VERTEX = vec3(0.0);
		POSITION = vec4(2.0, 2.0, 2.0, 1.0);
	} else {
		float open = 1.0 - pow(1.0 - f.part, 3.0);
		float s = f.size * mix(0.35, swell, open);
		// Knubbelige Form: jede Wolke ein anderes Kissen
		vec3 lump = VERTEX * (1.0 + 0.16 * sin(VERTEX.yzx * 9.0 + f.seed * 50.0));
		body = COLOR.a * density * smoothstep(0.0, 0.06, f.part) * pow(1.0 - f.part, 1.4);
		VERTEX = (VIEW_MATRIX * vec4(f.pos + lump * s, 1.0)).xyz;
		NORMAL = normalize((VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
		POSITION = PROJECTION_MATRIX * vec4(VERTEX, 1.0);
	}
}

void fragment() {
	ALBEDO = tint;
	ROUGHNESS = 1.0;
	float face = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	ALPHA = body * smoothstep(0.05, 0.85, face);
}

void light() {
	// Staub streut Licht: auch die Schattenseite bleibt hell genug
	float wrap = clamp(dot(NORMAL, LIGHT) * 0.5 + 0.5, 0.0, 1.0);
	DIFFUSE_LIGHT += wrap * ATTENUATION * LIGHT_COLOR / PI;
}
