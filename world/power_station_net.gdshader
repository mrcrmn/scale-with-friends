shader_type spatial;
// Staubnetz vor dem Gerüst: durchscheinend, mit Falten, Saum und je Feld eigenem Ton.
render_mode cull_disabled, shadows_disabled;

uniform vec3 tone : source_color = vec3(0.42, 0.56, 0.50);

varying vec3 spot;
varying flat float dice;

void vertex() {
	spot = VERTEX;
	dice = fract(sin(float(INSTANCE_ID) * 12.9898) * 43758.5453);
}

void fragment() {
	float bend = spot.x * 6.5 + dice * 6.3 + sin(spot.y * 2.2 + dice * 9.0) * 0.8;
	float fold = 0.5 + 0.5 * sin(bend);
	float hem = 1.0 - smoothstep(0.03, 0.07, min(spot.y, 2.0 - spot.y));
	float seam = 1.0 - smoothstep(0.02, 0.05, 1.25 - abs(spot.x));
	ALBEDO = tone * (0.72 + 0.30 * fold + 0.16 * (dice - 0.5)) * (1.0 - 0.35 * max(hem, seam));
	ALPHA = mix(0.66 + 0.16 * (1.0 - fold), 0.96, max(hem, seam));
	NORMAL = normalize(NORMAL + vec3(cos(bend) * 0.22, 0.0, 0.0));
	ROUGHNESS = 0.95;
	SPECULAR = 0.1;
	BACKLIGHT = tone * 0.35;
}
