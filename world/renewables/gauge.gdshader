// Ladeanzeige der Batterien: leuchtende Balken, die man vom fahrenden Van aus abliest. Rot = fast leer,
// gelb, grün. Beim Laden läuft ein Licht zum vollen Ende, beim Liefern zurück.
shader_type spatial;
render_mode diffuse_lambert_wrap;

uniform float level = 0.0;             // 0–1
uniform float flow = 0.0;              // −1 liefert … 1 lädt
uniform float bars = 10.0;
uniform bool upright = false;          // füllt sich von unten nach oben statt von links nach rechts
uniform vec3 low : source_color = vec3(1.0, 0.25, 0.2);
uniform vec3 mid : source_color = vec3(1.0, 0.75, 0.2);
uniform vec3 high : source_color = vec3(0.25, 0.95, 0.5);
uniform vec3 off : source_color = vec3(0.1, 0.11, 0.15);
uniform float glow = 1.6;

void fragment() {
	float along = upright ? 1.0 - UV.y : UV.x;
	float side = upright ? UV.x : UV.y;
	float bar = floor(along * bars);
	vec2 d = abs(vec2(fract(along * bars), side) - 0.5);
	float inside = (1.0 - smoothstep(0.36, 0.40, d.x)) * (1.0 - smoothstep(0.40, 0.44, d.y));
	// Der angebrochene Balken leuchtet schwächer
	float lit = clamp(level * bars - bar, 0.0, 1.0);
	lit = lit > 0.02 ? max(lit, 0.25) : 0.0;
	vec3 color = level < 0.15 ? low : (level < 0.45 ? mid : high);
	float run = fract((flow > 0.0 ? along : 1.0 - along) - TIME * 0.55);
	float wave = flow == 0.0 ? 0.0 : smoothstep(0.72, 1.0, run) * min(abs(flow) + 0.35, 1.0);
	// Beim Laden sieht man das Licht auch über den noch leeren Balken
	float show = max(lit * (0.75 + 0.6 * wave), flow > 0.0 ? wave * 0.4 : 0.0);
	ALBEDO = mix(off * 0.5, off, inside);
	EMISSION = color * inside * show * glow;
	ROUGHNESS = 0.4;
}
