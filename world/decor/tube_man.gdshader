shader_type spatial;
// Schlauchmann über dem Gebläse: Der Stoffschlauch schwingt, knickt ab und zu ein und wedelt mit den
// Armen. Maße wie TUBE_H, TUBE_R und TUBE_ARM in tools/blender/shops_store.py.
render_mode cull_disabled;

#include "res://world/look/shaders/look.gdshaderinc"

uniform vec3 color : source_color = vec3(1.0);
uniform float phase = 0.0;

const float FOOT = 0.72;
const float LENGTH = 4.18;
const float RADIUS = 0.27;
const float ARM = 3.45;

vec3 spine(float t, float time) {
	float a = t * t;
	float fold = pow(max(0.0, sin(time * 0.83)), 6.0);              // geht ihm kurz die Luft aus?
	float up = smoothstep(0.42, 1.1, t);
	float x = sin(time * 2.3 - t * 2.6) * 0.75 * a + sin(time * 5.1 - t * 5.0) * 0.14 * t;
	float z = cos(time * 1.7 - t * 2.2) * 0.55 * a;
	x += fold * 1.35 * up * sin(time * 0.4 + 0.6);
	float y = t - 0.07 * a * (0.5 + 0.5 * sin(time * 2.9)) - fold * 0.40 * up;
	return vec3(x, FOOT + y * LENGTH, z);
}

void vertex() {
	LOOK_VERTEX(VERTEX)
	float time = TIME + phase;
	// Der erste Ring der Arme steckt im Schlauch: Er liegt näher an der Achse als dessen Haut
	bool arm = VERTEX.y < 4.4 && abs(VERTEX.y - ARM) < 0.6 && (abs(VERTEX.x) > RADIUS * 1.05
			|| (abs(VERTEX.x) > RADIUS * 0.75 && length(VERTEX.xz) < RADIUS * 0.95));
	float t = (arm ? ARM : VERTEX.y) - FOOT;
	t /= LENGTH;
	vec3 at = spine(t, time);
	vec3 along = normalize(spine(t + 0.03, time) - spine(t - 0.03, time));
	vec3 side = normalize(cross(along, vec3(0.0, 0.0, 1.0)));
	vec3 deep = cross(side, along);
	vec3 n = NORMAL;
	if (arm) {
		float s = sign(VERTEX.x);
		float l = abs(VERTEX.x) - RADIUS * 0.8;
		float lift = sin(time * 3.1 + s * 1.3 - l * 1.9) * 0.95 + 0.30;
		vec3 dir = side * s * cos(lift) + along * sin(lift);
		vec3 over = along * cos(lift) - side * s * sin(lift);
		VERTEX = at + side * s * RADIUS * 0.8 + dir * l + over * (VERTEX.y - ARM) + deep * VERTEX.z;
		NORMAL = normalize(dir * n.x * s + over * n.y + deep * n.z);
	} else {
		VERTEX = at + side * VERTEX.x + deep * VERTEX.z;
		NORMAL = normalize(side * n.x + along * n.y + deep * n.z);
	}
}

void fragment() {
	ALBEDO = color;
	ROUGHNESS = 0.8;
	SPECULAR = 0.3;
	BACKLIGHT = color * 0.2;
	LOOK_FRAGMENT(LOOK_SOLID)
}

LOOK_LIGHT
