// Regen rings um die Kamera: Jeder Tropfen ist ein weicher kurzer Strich in einem Kasten, der mit der
// Kamera mitläuft; die Punkte bleiben dabei in der Welt stehen. Unter Dächern und im Van fällt nichts.
// Ecken (Rain.mesh): VERTEX Platz im Kasten 0-1, UV Ecke des Strichs, UV2.x Rang (Regenstärke), y Größe.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, skip_vertex_transform, shadows_disabled;

#include "res://world/weather/wet.gdshaderinc"

uniform vec3 box = vec3(16.0, 12.0, 16.0);
uniform vec3 fallen = vec3(0.0);            // zurückgelegter Weg, rechnet Rain mit
uniform vec3 streak = vec3(0.0, -0.4, 0.0); // Strich in der Welt (m), folgt Wind und Fahrt
uniform float width = 0.012;
uniform float near_fade = 0.9;
uniform vec4 tint : source_color = vec4(0.86, 0.93, 1.0, 0.5);
uniform mat4 cabin_inverse;                 // Van: Welt in Fahrzeugkoordinaten
uniform vec3 cabin_min = vec3(1.0);
uniform vec3 cabin_max = vec3(-1.0);

varying float strength;

// Höchstes Dach der vier Felder ringsum: lieber einen halben Meter früher trocken als Regen in der Wand
float roof_over(vec2 at) {
	// Umlauf in Kommazahlen: Der Rest negativer Ganzzahlen ist je Treiber anders (D3D12 regnete so ins Haus)
	float cells = float(textureSize(weather_roof, 0).x);
	vec2 c = floor(at / weather_roof_at.z * cells - 0.5);
	float top = -1000.0;
	for (int i = 0; i < 4; i++) {
		vec2 s = c + vec2(float(i & 1), float(i >> 1));
		s -= floor(s / cells) * cells;
		top = max(top, texelFetch(weather_roof, ivec2(s + 0.5), 0).r);
	}
	return top;
}

void vertex() {
	vec3 eye = CAMERA_POSITION_WORLD;
	vec3 p = mod(VERTEX * box + fallen - eye + box * 0.5, box) + eye - box * 0.5;
	vec3 off = (p - eye) / (box * 0.5);
	float gone = length(p - eye);
	strength = step(UV2.x, weather_ground.z) * smoothstep(near_fade * 0.4, near_fade, gone) * (1.0 - smoothstep(0.75, 1.0, length(off.xz)));
	if (strength > 0.0) {
		if (weather_roof_at.z > 0.0 && p.y < roof_over(p.xz) - 0.05) {
			strength = 0.0;
		}
		vec3 local = (cabin_inverse * vec4(p, 1.0)).xyz;
		if (all(greaterThan(local, cabin_min)) && all(lessThan(local, cabin_max))) {
			strength = 0.0;
		}
	}
	vec3 side = normalize(cross(streak, p - eye) + vec3(1e-5));
	vec3 at = p + streak * (UV.y - 0.5) * UV2.y + side * (UV.x - 0.5) * width * UV2.y * step(0.001, strength);
	VERTEX = strength > 0.0 ? (VIEW_MATRIX * vec4(at, 1.0)).xyz : vec3(0.0, 0.0, 10.0);
	NORMAL = vec3(0.0, 0.0, 1.0);
}

void fragment() {
	float across = 1.0 - abs(UV.x - 0.5) * 2.0;
	float along = 1.0 - pow(abs(UV.y - 0.5) * 2.0, 3.0);
	ALBEDO = tint.rgb;
	ALPHA = tint.a * strength * smoothstep(0.0, 0.7, across) * along;
}
