shader_type spatial;
// Kabel: Ein vorgefertigtes Rohr folgt den Punkten aus einer kleinen Textur.
// Zeile 0 ist der vorige, Zeile 1 der aktuelle Physikschritt; `between` liegt dazwischen.
render_mode cull_back;

#include "res://world/look/shaders/look.gdshaderinc"

uniform sampler2D points : filter_nearest, repeat_disable;
uniform int count = 2;
uniform float between = 1.0;
uniform float radius = 0.009;
uniform vec3 color : source_color = vec3(0.2);
// Das letzte Stück folgt der Hand, die den Stecker hält (nur im Bild)
uniform vec3 tug = vec3(0.0);
const float TUG_POINTS = 8.0;
// Anhebung über den gerechneten Punkten; an festen Enden läuft sie aus
uniform float lift = 0.0;
uniform float sunk_end = 0.0;

vec3 at(int i) {
	i = clamp(i, 0, count - 1);
	vec3 p = mix(texelFetch(points, ivec2(i, 0), 0).xyz, texelFetch(points, ivec2(i, 1), 0).xyz, between);
	p.y += lift * smoothstep(0.0, 2.0, float(i)) * mix(1.0, smoothstep(0.0, 2.0, float(count - 1 - i)), sunk_end);
	return p + tug * smoothstep(float(count - 1) - TUG_POINTS, float(count - 1), float(i));
}

void vertex() {
	LOOK_VERTEX(VERTEX)
	// VERTEX.x: Stelle entlang der Punkte, VERTEX.yz: Richtung im Querschnitt
	float s = clamp(VERTEX.x, 0.0, float(count - 1));
	int i = min(int(s), count - 2);
	float t = s - float(i);
	vec3 b = at(i);
	vec3 c = at(i + 1);
	vec3 a = i > 0 ? at(i - 1) : b * 2.0 - c;
	vec3 d = i < count - 2 ? at(i + 2) : c * 2.0 - b;
	// Catmull-Rom: läuft durch alle Punkte und rundet die Knicke
	vec3 p = 0.5 * (2.0 * b + (c - a) * t + (2.0 * a - 5.0 * b + 4.0 * c - d) * t * t
			+ (3.0 * b - a - 3.0 * c + d) * t * t * t);
	vec3 along = 0.5 * ((c - a) + 2.0 * (2.0 * a - 5.0 * b + 4.0 * c - d) * t
			+ 3.0 * (3.0 * b - a - 3.0 * c + d) * t * t);
	along = length(along) > 1e-6 ? normalize(along) : vec3(1.0, 0.0, 0.0);
	// Schräge Bezugsachse: Genau in diese Richtung läuft fast nie ein Kabel
	vec3 side = normalize(cross(along, vec3(0.443, 0.826, 0.348)));
	vec3 up = cross(side, along);
	NORMAL = side * VERTEX.y + up * VERTEX.z;
	VERTEX = p + NORMAL * radius;
}

void fragment() {
	ALBEDO = color;
	ROUGHNESS = 0.55;
	SPECULAR = 0.35;
	LOOK_FRAGMENT(LOOK_SOLID)
}

LOOK_LIGHT
