// Wasser im Planschbecken: flach, klar und nie ganz still. Zeigt das Spiegelbild aus Reflections, nach
// Blickwinkel gemischt wie echtes Wasser (von oben sieht man den Grund, flach den Himmel). Ohne
// Spiegelbild spiegelt es wie jedes glatte Material nur den Himmel der Engine.
shader_type spatial;

uniform sampler2D view_tex : filter_linear, repeat_disable, hint_default_black;     // linear, vor der Belichtung
uniform float view_strength = 0.0;
uniform vec4 water : source_color = vec4(0.373, 0.69, 0.812, 1.0);
uniform float radius = 0.715;

varying vec2 at;                        // -1 bis 1 über die Scheibe

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

// Neigung des Wassers: fünf kleine Wellen quer durcheinander. Glatte Wellen statt Rauschen, sonst
// faltet sich das Spiegelbild und bekommt ausgefranste Kanten.
vec2 ripple(vec2 p, vec2 way, float dense, float steep, float speed) {
	return way * steep * cos(dot(p, way) * dense + TIME * speed);
}

vec2 lean(vec2 p) {
	return ripple(p, vec2(0.94, 0.34), 11.0, 0.012, 1.1) + ripple(p, vec2(-0.42, 0.91), 17.0, 0.010, 1.5)
			+ ripple(p, vec2(0.63, -0.78), 24.0, 0.007, 1.9) + ripple(p, vec2(-0.87, -0.49), 33.0, 0.005, 2.4)
			+ ripple(p, vec2(0.17, 0.98), 41.0, 0.004, 2.8);
}

void vertex() {
	at = VERTEX.xz / radius;
}

void fragment() {
	vec2 p = at * radius;
	vec2 slope = lean(p);
	float calm = 1.0 - smoothstep(0.9, 1.0, length(at)) * 0.6;        // am Rand steht das Wasser
	slope *= calm;
	NORMAL = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(-slope.x, 1.0, -slope.y, 0.0)).xyz);
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	// Echtes Wasser gäbe von oben nur 2 % zurück; im Spiel darf man sich ruhig darin erkennen
	float mirror = 0.2 + 0.8 * pow(1.0 - facing, 3.0);
	vec3 seen = texture(view_tex, vec2(0.5) + (at * 0.5 + slope * 1.6) * vec2(-1.0, 1.0)).rgb;
	// Grund des Beckens: zur Mitte tiefer und satter, helle Lichtkringel
	float deep = 1.0 - smoothstep(0.2, 1.0, length(at));
	vec3 ground = water.rgb * mix(1.05, 0.72, deep);
	const mat2 TURN = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8));
	vec2 q = TURN * p * 5.0 + slope * 8.0;
	float ring = noise(q + TIME * 0.13) + noise(TURN * q * 1.3 - TIME * 0.1);
	ground *= 1.0 + 0.2 * smoothstep(0.88, 1.0, 1.0 - abs(ring - 1.0) * 1.6);
	ALBEDO = ground * (1.0 - mirror * view_strength);
	EMISSION = seen * mirror * view_strength;
	ROUGHNESS = 0.06;
	SPECULAR = 0.5 * (1.0 - view_strength);
}
