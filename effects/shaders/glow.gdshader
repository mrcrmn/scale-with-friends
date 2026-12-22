shader_type spatial;
render_mode skip_vertex_transform, unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// Leuchtendes: Funken (längs der Flugbahn gestreckt), Lichtpunkte, Ringe am Boden, Lichtkegel.

#include "flight.gdshaderinc"

uniform int kind = 0;             // 0 Funke, 1 Lichtpunkt, 2 Ring, 3 Lichtkegel
uniform float energy = 2.0;
uniform float cover : hint_range(0.0, 1.0) = 0.0;   // 0 = reines Licht, 1 = deckt auch vor hellen Wänden

varying flat vec3 tint;
varying flat float fade;
varying flat float open;
varying float side_on;   // Lichtkegel: 0 am Umriss, 1 von vorn gesehen

void vertex() {
	Flight f = fly(MODEL_MATRIX, 0.1);
	tint = COLOR.rgb;
	fade = 0.0;
	open = 0.0;
	side_on = 1.0;
	if (!f.live) {
		VERTEX = vec3(0.0);
		POSITION = vec4(2.0, 2.0, 2.0, 1.0);
	} else {
		open = 1.0 - pow(1.0 - f.part, 3.0);
		vec3 at = (VIEW_MATRIX * vec4(f.pos, 1.0)).xyz;
		if (kind == 0) {
			// Strich in Flugrichtung, zur Kamera gedreht
			vec3 along = (VIEW_MATRIX * vec4(f.vel, 0.0)).xyz;
			float pace = length(along);
			along = pace > 0.05 ? along / pace : vec3(0.0, 1.0, 0.0);
			vec3 side = normalize(cross(along, at) + vec3(0.0001, 0.0, 0.0));
			float len = f.size * (1.0 + min(pace, 9.0) * 0.55);
			fade = 1.0 - smoothstep(0.55, 1.0, f.part);
			VERTEX = at + side * VERTEX.x * f.size * fade + along * VERTEX.y * len * mix(0.4, 1.0, fade);
		} else if (kind == 1) {
			fade = pow(1.0 - f.part, 2.0) * smoothstep(0.0, 0.05, f.part);
			VERTEX = at + VERTEX * f.size * mix(0.6, 1.15, open);
		} else if (kind == 2) {
			// liegt auf dem Boden (Netz in der XZ-Ebene)
			fade = pow(1.0 - f.part, 1.6);
			VERTEX = (VIEW_MATRIX * vec4(f.pos + VERTEX * f.size * open, 1.0)).xyz;
		} else {
			fade = smoothstep(0.0, 0.12, f.part) * pow(1.0 - f.part, 1.3);
			vec3 out_dir = (VIEW_MATRIX * vec4(normalize(vec3(VERTEX.x, 0.0, VERTEX.z)), 0.0)).xyz;
			VERTEX = (VIEW_MATRIX * vec4(f.pos + VERTEX * f.size * vec3(0.7 + 0.3 * open, 1.0, 0.7 + 0.3 * open), 1.0)).xyz;
			side_on = abs(dot(out_dir, normalize(VERTEX)));
		}
		POSITION = PROJECTION_MATRIX * vec4(VERTEX, 1.0);
	}
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a;
	if (kind == 0) {
		// Tropfen: runder Kopf vorn, spitzer Schweif hinten
		float wide = mix(0.08, 0.9, smoothstep(1.0, -0.7, p.y));
		float head = length(vec2(p.x, max(-(p.y + 0.55) * 2.1, 0.0)));
		a = smoothstep(wide, wide * 0.45, abs(p.x)) * smoothstep(0.95, 0.6, head);
	} else if (kind == 1) {
		a = pow(max(1.0 - r, 0.0), 2.2);
	} else if (kind == 2) {
		// Welle: scharfer Rand außen, weicher Auslauf nach innen, wird mit der Zeit dünner
		float wide = mix(0.5, 0.14, open);
		a = smoothstep(1.0, 0.95, r) * smoothstep(1.0 - wide, 0.96, r);
		a *= a;
	} else {
		// Lichtkegel: läuft nach oben, zum Umriss und am Boden weich aus
		a = pow(max(1.0 - UV.y, 0.0), 1.8) * smoothstep(0.0, 0.05, UV.y) * pow(clamp(side_on, 0.0, 1.0), 2.2) * 0.55;
	}
	// Funken: heller Kern, kräftige Farbe am Rand
	vec3 hot = kind == 0 ? mix(tint, vec3(1.0, 0.93, 0.7), smoothstep(0.7, 1.0, a) * smoothstep(0.3, -0.5, p.y) * 0.65) : tint;
	ALBEDO = hot * energy * a * fade;
	ALPHA = a * fade * cover;
}
