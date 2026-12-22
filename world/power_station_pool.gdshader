shader_type spatial;
// Wasser im Reaktorbecken: Die Scheibe zeigt per Strahlverfolgung ein sieben Meter tiefes, gekacheltes
// Becken mit Brennelementen und Stäben. „glow“ ist das blaue Leuchten, „murk“ das veralgte Wasser der Ruine.

uniform float glow = 0.0;
uniform float murk = 0.0;
uniform float rods = 0.0;               // 0 eingefahren, 1 oben
uniform float lamps = 1.0;
uniform float red = 0.0;
const float R = 5.6;
const float DEEP = 7.0;
const float CORE_R = 1.75;
const float CORE_TOP = -4.4;

varying vec3 at;
varying vec3 eye;

void vertex() {
	at = VERTEX;
	eye = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
}

float wave(vec2 p) {
	return sin(p.x * 2.1 + TIME * 1.1) + sin(p.y * 2.7 - TIME * 0.9) + sin((p.x + p.y) * 3.3 + TIME * 1.7) * 0.6;
}

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

// Strahl gegen einen stehenden Zylinder von außen; -1, wenn er vorbeigeht
float pillar(vec3 ro, vec3 rd, vec2 c, float r) {
	vec2 o = ro.xz - c;
	float a = dot(rd.xz, rd.xz);
	float b = dot(o, rd.xz);
	float q = b * b - a * (dot(o, o) - r * r);
	return q < 0.0 ? -1.0 : (-b - sqrt(q)) / max(a, 1e-5);
}

float lines(vec2 p) {
	vec2 w = fwidth(p);
	vec2 d = abs(fract(p - 0.5) - 0.5);
	vec2 l = 1.0 - smoothstep(vec2(0.02), vec2(0.02) + w * 1.5, d);
	return max(l.x, l.y) * (1.0 - smoothstep(0.2, 0.7, max(w.x, w.y)));
}

void fragment() {
	float e = 0.05;
	vec2 slope = vec2(wave(at.xz + vec2(e, 0.0)) - wave(at.xz - vec2(e, 0.0)), wave(at.xz + vec2(0.0, e)) - wave(at.xz - vec2(0.0, e))) * 0.10;
	vec3 up = normalize(vec3(-slope.x, 1.0, -slope.y));
	vec3 rd = refract(normalize(at - eye), up, 0.75);
	rd.y = min(rd.y, -0.05);

	// Wand oder Boden
	float a = dot(rd.xz, rd.xz);
	float b = dot(at.xz, rd.xz);
	float wall = (-b + sqrt(max(b * b - a * (dot(at.xz, at.xz) - R * R), 0.0))) / max(a, 1e-5);
	float ground = DEEP / -rd.y;
	float t = min(wall, ground);
	vec3 hit = at + rd * t;
	vec2 grid = ground < wall ? hit.xz / 0.5 : vec2(atan(hit.z, hit.x) * R, hit.y) / 0.5;
	vec3 tone = vec3(0.42, 0.62, 0.60) * (1.0 - 0.4 * lines(grid));

	// Brennelemente: ein Bündel in der Mitte, oben leuchtende Zellen
	float block = pillar(at, rd, vec2(0.0), CORE_R);
	float top = CORE_TOP / rd.y;
	vec3 cap = at + rd * top;
	bool on_top = length(cap.xz) < CORE_R;
	float core = on_top ? top : ((block > 0.0 && (at + rd * block).y < CORE_TOP) ? block : -1.0);
	vec3 shine = vec3(0.0);
	if (core > 0.0 && core < t) {
		t = core;
		hit = at + rd * t;
		vec2 cell = on_top ? hit.xz / 0.32 : vec2(atan(hit.z, hit.x) * CORE_R, hit.y * 0.25) / 0.32;
		float gap = lines(cell);
		tone = mix(vec3(0.20, 0.25, 0.30), vec3(0.06), gap);
		shine = vec3(0.25, 0.7, 1.0) * glow * mix(0.5, 2.6, gap);
	}
	// Steuerstäbe bis zum Kern
	for (int i = 0; i < 7; i++) {
		float w = float(i) * TAU / 6.0;
		vec2 c = i < 6 ? vec2(cos(w), -sin(w)) * 1.05 : vec2(0.0);
		float s = pillar(at, rd, c, 0.15);
		if (s > 0.0 && s < t && (at + rd * s).y > CORE_TOP - 0.1 + rods * 3.2) {
			t = s;
			hit = at + rd * s;
			tone = vec3(0.34, 0.37, 0.40);
			shine = vec3(0.0);
		}
	}
	float near = 1.0 / (1.0 + 0.16 * dot(hit - vec3(0.0, CORE_TOP - 0.8, 0.0), hit - vec3(0.0, CORE_TOP - 0.8, 0.0)));
	vec3 light = vec3(0.05, 0.07, 0.07) + vec3(0.36, 0.34, 0.28) * lamps * exp(hit.y * 0.22) + vec3(0.06, 0.42, 1.0) * glow * near * 5.0;
	vec3 seen = tone * light + shine;
	seen += vec3(0.02, 0.26, 0.85) * glow * (1.0 - exp(-t * 0.16)) * (0.35 + near);                // leuchtendes Wasser
	seen = mix(seen, vec3(0.03, 0.10, 0.11) * (0.4 + lamps), 1.0 - exp(-t * 0.05));
	seen = mix(seen, vec3(0.035, 0.05, 0.012), murk * (1.0 - exp(-t * 1.4)));
	seen += vec3(0.5, 0.02, 0.0) * red * 0.12;

	// Entengrütze der Ruine
	float weed = murk * smoothstep(0.52, 0.60, noise(at.xz * 0.8 + vec2(TIME * 0.015, 0.0)) * 0.7 + noise(at.xz * 3.4) * 0.3);
	ALBEDO = mix(vec3(0.02, 0.05, 0.06), vec3(0.16, 0.25, 0.045) * (0.7 + 0.6 * noise(at.xz * 9.0)), weed);
	EMISSION = seen * (1.0 - weed);
	ROUGHNESS = mix(0.06 + 0.3 * murk, 0.95, weed);
	SPECULAR = 0.5 - 0.35 * murk;
	NORMAL = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(mix(up, vec3(0.0, 1.0, 0.0), 0.6 + 0.4 * weed), 0.0)).xyz);
}
