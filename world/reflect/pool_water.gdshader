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

float waves(vec2 p) {
	return noise(p * 5.0 + vec2(TIME * 0.35, TIME * 0.21)) + 0.5 * noise(p * 11.0 - vec2(TIME * 0.5, -TIME * 0.4));
}

void vertex() {
	at = VERTEX.xz / radius;
}

void fragment() {
	vec2 p = at * radius;
	const float D = 0.02;
	float h = waves(p);
	vec2 slope = vec2(waves(p + vec2(D, 0.0)) - h, waves(p + vec2(0.0, D)) - h) / D * 0.0042;
	float calm = 1.0 - smoothstep(0.9, 1.0, length(at)) * 0.6;        // am Rand steht das Wasser
	slope *= calm;
	NORMAL = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(-slope.x, 1.0, -slope.y, 0.0)).xyz);
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float mirror = 0.05 + 0.95 * pow(1.0 - facing, 4.0);
	vec3 seen = texture(view_tex, vec2(0.5) + (at * 0.5 + slope * 1.6) * vec2(-1.0, 1.0)).rgb;
	// Grund des Beckens: zur Mitte tiefer und satter, helle Lichtkringel
	float deep = 1.0 - smoothstep(0.2, 1.0, length(at));
	vec3 ground = water.rgb * mix(1.05, 0.72, deep);
	float ring = 1.0 - abs(noise(p * 7.0 + slope * 9.0 + TIME * 0.12) * 2.0 - 1.0);
	ground *= 1.0 + 0.22 * smoothstep(0.86, 1.0, ring);
	ALBEDO = ground * (1.0 - mirror * view_strength);
	EMISSION = seen * mirror * view_strength;
	ROUGHNESS = 0.06;
	SPECULAR = 0.5 * (1.0 - view_strength);
}
