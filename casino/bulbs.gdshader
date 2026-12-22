shader_type spatial;

#include "res://world/look/shaders/look.gdshaderinc"
// Lampenketten im Casino: Kopfschild der Automaten, Vordach, Fassade. UV.x trägt die Nummer der
// Birne (tools/blender/casino_slot.py, number). Alles läuft über TIME, kostet also keine Skriptzeit.

uniform vec3 color : source_color = vec3(1.0, 0.86, 0.5);
uniform vec3 unlit : source_color = vec3(0.45, 0.33, 0.2);
uniform float energy = 1.5;
/// 0 ruhiges Wechseln, 1 Lauflicht, 2 alle blitzen
instance uniform float run = 0.0;

varying flat float level;

void vertex() {
	LOOK_VERTEX(VERTEX)
	float n = floor(UV.x + 0.5);
	float t = TIME;
	float calm = mix(0.45, 1.0, smoothstep(-0.4, 0.4, sin(t * 2.2 + n * PI)));
	float chase = mix(0.12, 1.0, smoothstep(0.35, 0.6, fract(n / 3.0 - t * 2.6)));
	float flash = mix(0.15, 1.0, step(0.5, fract(t * 5.0 + mod(n, 2.0) * 0.5)));
	level = run < 0.5 ? calm : (run < 1.5 ? chase : flash);
}

void fragment() {
	ALBEDO = mix(unlit, color, level);
	EMISSION = color * level * energy;
	ROUGHNESS = 0.4;
	SPECULAR = 0.3;
	LOOK_FRAGMENT(LOOK_SOLID)
}

LOOK_LIGHT
