// Außenwand der Kulisse, matt wie Palette.mat: glatter Putz, Holzschalung oder Klinker, ein wenig
// Wetter unter Fensterbänken und am Sockel, auf Wunsch halb überstrichen (zweite Farbe).
// INSTANCE_CUSTOM.w: 0 Putz, 1 Schalung, 2 Klinker, 3 Schindeln; Nachkomma = Kante des neuen Anstrichs
// in diesem Wandteil (0 = keiner, sonst bis hierhin von links).
shader_type spatial;
render_mode specular_schlick_ggx;

#include "res://world/look/shaders/look.gdshaderinc"
#include "life.gdshaderinc"

varying vec3 at;
varying flat vec4 look;                 // Art, Kante, Zufall, Höhe des Wandteils über dem Boden
varying flat vec3 fresh;
varying vec2 run;                       // Meter die Wand entlang und hoch, über Wandteile hinweg

uniform sampler2D plaster : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float plaster_lift = 0.0;       // Ausgleich der Helligkeit; 0 = ohne gemalten Putz
const float PLASTER_TILE = 5.0;

void vertex() {
	LOOK_VERTEX(VERTEX)
	at = VERTEX;
	vec4 custom = INSTANCE_CUSTOM;
	look = vec4(floor(custom.w), fract(custom.w), fract(MODEL_MATRIX[3].x * 0.137 + MODEL_MATRIX[3].z * 0.291), 0.0);
	fresh = unpack(custom.z);
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	run = vec2(dot(world, normalize(MODEL_MATRIX[0].xyz)), world.y);
	COLOR.rgb = linear(COLOR.rgb);
}

void fragment() {
	vec3 c = COLOR.rgb;
	float px = max(fwidth(at.y), fwidth(at.x));
	float fine = 1.0 - smoothstep(0.02, 0.07, px);                             // Muster blendet in der Ferne aus
	float shade = 1.0;
	vec3 bump = vec3(0.0);
	float flat_side = step(abs(at.z), 0.004);                                  // nur die Außenfläche, nicht die Laibung
	if (look.x == 1.0) {                                                       // Schalung: 20 cm breite Bretter
		float b = fract(at.y * 5.0);
		shade = mix(1.0, 0.72, (1.0 - smoothstep(0.0, 0.10 + px * 4.0, b)) * fine);
		shade *= 0.97 + 0.05 * hash(vec2(floor(at.y * 5.0), look.z)) * fine;
		bump.y = -0.22 * fine * smoothstep(0.1, 0.3, b);
	} else if (look.x == 2.0) {                                                // Klinker 25 x 8 cm
		vec2 g = vec2(at.x * 4.0, at.y * 12.5);
		float row = floor(g.y);
		g.x += 0.5 * mod(row, 2.0);
		vec2 e = min(fract(g), 1.0 - fract(g)) / vec2(4.0, 12.5);
		float joint = 1.0 - smoothstep(0.003, 0.007 + px, min(e.x, e.y));
		c *= mix(1.0, 0.84 + 0.3 * hash(vec2(floor(g.x), row)), fine);
		c = mix(c, mix(c, vec3(0.34, 0.30, 0.25), 0.55) * 1.05, joint * fine);
	} else if (look.x == 3.0) {                                                // Schindeln
		vec2 g = vec2(at.x * 5.0, at.y * 5.0);
		float row = floor(g.y);
		g.x += 0.5 * mod(row, 2.0);
		float gap = 1.0 - smoothstep(0.0, 0.05 + px * 5.0, min(fract(g.x), 1.0 - fract(g.x)));
		float lip = 1.0 - smoothstep(0.0, 0.13 + px * 5.0, fract(g.y));
		c *= mix(1.0, 0.9 + 0.18 * hash(vec2(floor(g.x), row)), fine);
		shade = 1.0 - 0.3 * max(gap * 0.7, lip) * fine;
	}
	// Neuer Anstrich mit der Rolle: ausgefranste Kante, die letzten Bahnen decken noch nicht ganz
	if (look.y > 0.001) {
		float edge = look.y * 3.0 - 1.5 + 0.10 * (noise(vec2(at.y * 2.2, look.z * 9.0)) - 0.5) + 0.05 * sin(floor(at.y * 3.7) * 2.4);
		float strip = smoothstep(0.02, -0.02, at.x - edge) * (0.88 + 0.12 * noise(at.xy * vec2(9.0, 1.5)));
		c = mix(c, fresh, strip);
	}
	if (look.x == 0.0 && plaster_lift > 0.0) {
		c *= mix(vec3(1.0), texture(plaster, run / PLASTER_TILE).rgb * plaster_lift, flat_side);
	}
	// Wetter: Schleier am Boden und lange Läufer
	float streak = noise(vec2(at.x * 7.0 + look.z * 31.0, at.y * 0.7)) * noise(vec2(at.x * 2.0 + look.z * 11.0, 4.0));
	shade *= 1.0 - 0.16 * smoothstep(0.3, 0.7, streak) * flat_side;
	ALBEDO = c * shade;
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(bump, 0.0)).xyz * flat_side);
	ROUGHNESS = 0.8;
	SPECULAR = 0.35;
	RIM = 0.1;
	RIM_TINT = 0.8;
	LOOK_FRAGMENT(LOOK_SOLID)
}

LOOK_LIGHT
