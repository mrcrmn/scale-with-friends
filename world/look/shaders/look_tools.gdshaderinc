// Gemeinsames Werkzeug der Looks: Lage und Seite der Fläche im Objekt, Rauschen, Raster.

const int LOOK_SOLID = 0;
const int LOOK_LEAF = 1;
const int LOOK_GROUND = 2;
const int LOOK_SKIN = 3;
const int LOOK_WATER = 4;
const int LOOK_GLASS = 5;
const int LOOK_CALM = 6;

// Kennungen in der Rauheit, die der Linien-Durchgang (Normalen-Puffer) wieder ausliest
const float LOOK_ROUGH_MAX = 0.90;       // gewöhnliche Flächen höchstens so rau
const float LOOK_ROUGH_LEAF = 0.955;     // Laub: nur der Umriss bekommt eine Linie
// 1,0: Finger weg (Bildschirme, Unbeleuchtetes)

varying vec3 look_at;                    // Lage im Objekt (Meter): Muster haften an der Fläche
varying vec3 look_side;                  // Normale im Objekt
varying flat float look_seed;            // Zufallszahl je Objekt

#define LOOK_VERTEX(p) \
	look_at = (p) * vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz)); \
	look_side = NORMAL; \
	look_seed = fract(dot(NODE_POSITION_WORLD, vec3(0.317, 0.731, 0.193)));
#define LOOK_VERTEX_WORLD(p, n) \
	look_at = (p); \
	look_side = (n); \
	look_seed = 0.0;

float look_hash(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1130, 0.0973));
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

float look_noise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	vec4 a = vec4(look_hash(i), look_hash(i + vec3(1.0, 0.0, 0.0)), look_hash(i + vec3(0.0, 1.0, 0.0)), look_hash(i + vec3(1.0, 1.0, 0.0)));
	vec4 b = vec4(look_hash(i + vec3(0.0, 0.0, 1.0)), look_hash(i + vec3(1.0, 0.0, 1.0)), look_hash(i + vec3(0.0, 1.0, 1.0)), look_hash(i + vec3(1.0)));
	vec4 m = mix(a, b, f.z);
	return mix(mix(m.x, m.y, f.x), mix(m.z, m.w, f.x), f.y);
}

// Meter je Bildpunkt auf der Fläche
float look_pixel(vec3 p) {
	return max(max(length(dFdx(p)), length(dFdy(p))), 1.0e-5);
}

// Lage auf der Fläche als 2D-Koordinate: die Ebene, der die Fläche am nächsten liegt
vec2 look_plane(vec3 p, vec3 n) {
	vec3 a = abs(n);
	return a.y > max(a.x, a.z) ? p.xz : (a.x > a.z ? p.zy : p.xy);
}

vec3 look_hsv(vec3 c) {
	vec4 k = vec4(0.0, -1.0 / 3.0, 2.0 / 3.0, -1.0);
	vec4 p = mix(vec4(c.bg, k.wz), vec4(c.gb, k.xy), step(c.b, c.g));
	vec4 q = mix(vec4(p.xyw, c.r), vec4(c.r, p.yzx), step(p.x, c.r));
	float d = q.x - min(q.w, q.y);
	return vec3(abs(q.z + (q.w - q.y) / (6.0 * d + 1.0e-6)), d / (q.x + 1.0e-6), q.x);
}

vec3 look_rgb(vec3 c) {
	vec3 p = abs(fract(c.xxx + vec3(1.0, 2.0 / 3.0, 1.0 / 3.0)) * 6.0 - 3.0);
	return c.z * mix(vec3(1.0), clamp(p - 1.0, 0.0, 1.0), c.y);
}
