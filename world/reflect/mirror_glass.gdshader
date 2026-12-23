// Spiegelglas: zeigt das Bild aus Reflections (gleich, ob zweite Kamera oder Raytracing) und sonst das
// ruhige, hellblaue Glas. Das Bild füllt genau die Fläche, deshalb reicht der Ort auf dem Glas als UV.
shader_type spatial;

uniform sampler2D view_tex : filter_linear, repeat_disable, hint_default_black;     // linear, vor der Belichtung
uniform float view_strength = 0.0;
uniform vec4 glass = vec4(0.0, 0.0, 1.0, 1.0);          // Mitte und Maße des Glases im Modell (x, y); Breite negativ, wenn es nach +Z zeigt
uniform vec4 calm : source_color = vec4(0.76, 0.85, 0.89, 1.0);
uniform vec3 glow : source_color = vec3(0.75, 0.88, 0.95);
uniform float stripe = 0.0;                             // 1 = gemalter Glanzstreifen auf dem Glas

varying vec2 at;                        // Ort auf dem Glas, -0,5 bis 0,5, vom Betrachter aus nach rechts und oben

void vertex() {
	at = (VERTEX.xy - glass.xy) / glass.zw * vec2(-1.0, 1.0);
}

void fragment() {
	vec3 seen = texture(view_tex, vec2(0.5 - at.x, 0.5 - at.y)).rgb;
	// Echtes Glas schluckt etwas Rot, zum Rahmen hin liegt ein Hauch Staub darauf
	vec2 edge = 0.5 - abs(at);
	float dust = 0.10 * (1.0 - smoothstep(0.0, 0.07, min(edge.x, edge.y * glass.w / abs(glass.z)))) + 0.025;
	seen = mix(seen * vec3(0.9, 0.945, 0.94), vec3(0.35, 0.33, 0.3), dust * 0.35);
	seen += stripe * 0.035;
	ALBEDO = calm.rgb * (1.0 - view_strength);
	EMISSION = mix(glow * 0.25 * (1.0 - stripe), seen, view_strength);
	METALLIC = 0.35 * (1.0 - view_strength) * (1.0 - stripe);
	ROUGHNESS = mix(0.08, 0.8, stripe);
	SPECULAR = 0.5 * (1.0 - view_strength);
}
