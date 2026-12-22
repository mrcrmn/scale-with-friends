shader_type spatial;
render_mode cull_back, shadows_disabled;

#include "res://world/look/shaders/look.gdshaderinc"
// Blick in die Baugrube: Das Gelände bleibt heil, diese Fläche zeichnet Wände, Boden und Rohre
// eines Lochs darunter (Schnitt des Sehstrahls mit einem Kasten im Raum des Modells).

uniform vec2 opening = vec2(1.35, 0.75);     // halbe Maße
uniform float depth = 1.35;
uniform vec3 turf : source_color = vec3(0.36, 0.27, 0.20);
uniform vec3 clay : source_color = vec3(0.55, 0.38, 0.26);
uniform vec3 gravel : source_color = vec3(0.60, 0.55, 0.48);
uniform vec3 pipe_a : source_color = vec3(0.90, 0.55, 0.25);
uniform vec3 pipe_b : source_color = vec3(0.30, 0.60, 0.46);
uniform vec3 puddle : source_color = vec3(0.42, 0.55, 0.62);
varying vec3 eye;
varying vec3 at;

void vertex() {
	LOOK_VERTEX(VERTEX)
	at = VERTEX;
	eye = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = smoothstep(0.0, 1.0, fract(p));
	vec4 h = fract(sin(vec4(dot(i, vec2(12.9, 78.2)), dot(i + vec2(1, 0), vec2(12.9, 78.2)), dot(i + vec2(0, 1), vec2(12.9, 78.2)), dot(i + vec2(1, 1), vec2(12.9, 78.2)))) * 43758.5);
	return mix(mix(h.x, h.y, f.x), mix(h.z, h.w, f.x), f.y);
}

// Abstand entlang des Strahls zu einem liegenden Rohr längs X (Achse bei y, z), sonst -1
float pipe(vec3 o, vec3 d, vec2 axis, float r) {
	vec2 p = o.yz - axis;
	float a = dot(d.yz, d.yz);
	float b = dot(p, d.yz);
	float disc = b * b - a * (dot(p, p) - r * r);
	return disc < 0.0 ? -1.0 : (-b - sqrt(disc)) / a;
}

void fragment() {
	vec3 d = normalize(at - eye);
	vec3 wall = vec3((sign(d.x) * opening.x - at.x) / d.x, (-depth - at.y) / d.y, (sign(d.z) * opening.y - at.z) / d.z);
	float t = min(wall.x, min(wall.y, wall.z));
	vec3 hit = at + d * t;
	vec3 n;
	vec3 color;
	if (t == wall.y) {
		n = vec3(0.0, 1.0, 0.0);
		float wet = smoothstep(0.50, 0.56, noise(hit.xz * 2.1 + 4.0));
		color = mix(clay * (0.75 + 0.25 * noise(hit.xz * 9.0)), puddle, wet);
	} else {
		n = t == wall.x ? vec3(-sign(d.x), 0.0, 0.0) : vec3(0.0, 0.0, -sign(d.z));
		float along = t == wall.x ? hit.z : hit.x;
		float y = hit.y + (noise(vec2(along * 3.0, 1.0)) - 0.5) * 0.14;
		color = mix(clay, turf, smoothstep(-0.30, -0.26, y));
		color = mix(gravel, color, smoothstep(-0.92, -0.88, y));
		float stones = smoothstep(0.66, 0.72, noise(vec2(along, hit.y) * vec2(7.0, 9.0)));
		color = mix(color, gravel * 1.05, stones * 0.7);
	}
	// Zwei Leerrohre queren die Grube, gleich lang vergessen
	float ta = pipe(at, d, vec2(-0.78, 0.36), 0.075);
	float tb = pipe(at, d, vec2(-0.95, 0.12), 0.055);
	if (ta > 0.0 && ta < t) {
		t = ta;
		hit = at + d * t;
		n = normalize(vec3(0.0, hit.yz - vec2(-0.78, 0.36)));
		color = pipe_a * (0.86 + 0.14 * step(0.5, fract(hit.x * 14.0)));
	}
	if (tb > 0.0 && tb < t) {
		t = tb;
		hit = at + d * t;
		n = normalize(vec3(0.0, hit.yz - vec2(-0.95, 0.12)));
		color = pipe_b * (0.86 + 0.14 * step(0.5, fract(hit.x * 16.0)));
	}
	float shade = mix(1.0, 0.42, clamp(-hit.y / depth, 0.0, 1.0));
	ALBEDO = color * shade * (0.72 + 0.28 * max(n.y, 0.0) + 0.12 * n.x);
	NORMAL = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	ROUGHNESS = 1.0;
	SPECULAR = 0.1;
	LOOK_FRAGMENT(LOOK_SOLID)
}

LOOK_LIGHT
