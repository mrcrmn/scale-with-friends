// Gemeinsames für Fenster, Lampen, Türen und Putz der Kulisse. Jede Instanz trägt in INSTANCE_CUSTOM:
// x = Nummer des Fensters in window_table (0 = Standardfenster), y = Farbe von Tür und Läden,
// z = zweite Wandfarbe, w = Art der Wand (ganzzahlig) und Verlauf (Nachkomma).

const float TABLE_WIDTH = 1024.0;
const float TABLE_ROWS = 8.0;

uniform sampler2D window_table : filter_nearest, repeat_disable;
uniform float hours = 12.0;             // Spieluhr, läuft weich
uniform float daylight = 1.0;           // 0 Nacht bis 1 Tag
uniform float stage = 0.0;              // Nachbarschaftsstufe der Garage

vec4 table(float index, int row) {
	ivec2 at = ivec2(int(mod(index, TABLE_WIDTH)), int(floor(index / TABLE_WIDTH) * TABLE_ROWS) + row);
	return texelFetch(window_table, at, 0);
}

vec3 linear(vec3 c) {
	return mix(pow((c + vec3(0.055)) / 1.055, vec3(2.4)), c / 12.92, lessThan(c, vec3(0.04045)));
}

// Farbe aus einer ganzen Zahl (8 Bit je Kanal, sRGB)
vec3 unpack(float v) {
	float r = floor(v / 65536.0);
	float g = floor((v - r * 65536.0) / 256.0);
	return linear(vec3(r, g, v - r * 65536.0 - g * 256.0) / 255.0);
}

// 1 zwischen den Uhrzeiten a und b (auch über Mitternacht), mit weicher Flanke; a == b heißt nie
float between(float h, float a, float b, float ramp) {
	if (b - a >= 24.0) {
		return 1.0;
	}
	if (a == b) {
		return 0.0;
	}
	float span = mod(b - a, 24.0);
	float t = mod(h - a, 24.0);
	return t < span ? smoothstep(0.0, ramp, t) : 1.0 - smoothstep(span, span + ramp, t);
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}
