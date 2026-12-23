shader_type spatial;
// Leuchten einer Ampelkreuzung: Ein Netz trägt alle Lampen, UV.x ist ihre Nummer. So kostet eine ganze
// Kreuzung einen Zeichenaufruf, und Umschalten heißt nur, ein paar Farben zu setzen (world/signals.gd).
render_mode unshaded, cull_disabled, shadows_disabled;

uniform vec4 lamps[96] : source_color;   // Farbe, a = an (0–1)
uniform float energy = 2.4;
uniform float glass = 1.0;               // Helligkeit des Glases, wenn die Lampe aus ist

varying flat int lamp;

void vertex() {
	lamp = int(UV.x + 0.5);
}

void fragment() {
	vec4 c = lamps[lamp];
	// Aus: dunkles Glas mit einem Rest der Farbe; an: heller Kern, satter Rand
	vec3 off = (c.rgb * 0.09 + 0.012) * glass;
	float rim = 1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	vec3 on = mix(c.rgb, vec3(1.0), 0.16 * (1.0 - rim)) * energy;
	ALBEDO = mix(off, on, c.a);
}
