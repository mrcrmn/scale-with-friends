shader_type spatial;
render_mode skip_vertex_transform, cull_disabled, specular_schlick_ggx;

#include "res://world/look/shaders/look.gdshaderinc"
// Feste Teilchen: Konfetti, Münzen, Pappfetzen, Sterne. Sie blenden nicht aus, sie schrumpfen.

#include "flight.gdshaderinc"

uniform float spin = 9.0;          // rad/s
uniform float flutter = 0.0;       // seitliches Taumeln (m), Konfetti
uniform float flat_on_ground = 0.0; // legt sich am Boden flach hin
uniform float radius = 0.02;       // halbe Dicke, damit nichts im Boden steckt (Anteil der Größe)
uniform float metal = 0.0;
uniform float rough = 0.75;
uniform float glow = 0.0;

varying flat vec3 tint;

void vertex() {
	LOOK_VERTEX(VERTEX)
	Flight f = fly(MODEL_MATRIX, radius);
	tint = COLOR.rgb;
	if (!f.live) {
		VERTEX = vec3(0.0);
		POSITION = vec4(2.0, 2.0, 2.0, 1.0);
	} else {
		float grow = smoothstep(0.0, 0.05, f.age) * (1.0 - smoothstep(0.78, 1.0, f.part));
		vec3 axis = normalize(vec3(hash(f.seed + 0.3) - 0.5, hash(f.seed + 1.7) - 0.5, hash(f.seed + 3.1) - 0.5) + 0.001);
		mat3 turn = spin_matrix(axis, f.seed * TURN + spin * (0.5 + f.seed) * f.flying);
		float height = f.pos.y - MODEL_MATRIX[2].z;
		float lying = flat_on_ground * (1.0 - smoothstep(0.02, 0.14, height));
		mat3 down = spin_matrix(vec3(0.0, 1.0, 0.0), f.seed * TURN * 3.0);
		vec3 p = mix(turn * VERTEX, down * VERTEX, lying);
		vec3 n = normalize(mix(turn * NORMAL, down * NORMAL, lying));
		float sway = flutter * smoothstep(0.0, 0.5, f.age) * (1.0 - lying);
		f.pos.xz += sway * vec2(sin(f.age * 5.1 + f.seed * 40.0), cos(f.age * 4.3 + f.seed * 23.0));
		VERTEX = (VIEW_MATRIX * vec4(f.pos + p * f.size * grow, 1.0)).xyz;
		NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
		POSITION = PROJECTION_MATRIX * vec4(VERTEX, 1.0);
	}
}

void fragment() {
	ALBEDO = tint;
	METALLIC = metal;
	ROUGHNESS = rough;
	SPECULAR = 0.35;
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
	EMISSION = tint * glow;
	LOOK_FRAGMENT(LOOK_SOLID)
}

LOOK_LIGHT
