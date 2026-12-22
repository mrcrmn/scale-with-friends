shader_type spatial;
// Scheibe mit Sprüngen: gibt mit dem Blech nach und reißt in Strahlen und Ringen um den Treffer.

#include "res://vehicles/damage/dents.gdshaderinc"

uniform vec4 albedo : source_color = vec4(0.7, 0.85, 0.95, 0.35);
uniform float roughness = 0.1;
uniform float specular = 0.35;
uniform float rim = 0.1;
uniform float rim_tint = 0.8;
instance uniform vec4 place : instance_index(10) = vec4(0.0);

varying vec3 pos;
varying vec3 facing;

void vertex() {
	pos = VERTEX + place.xyz;
	facing = NORMAL;
	if (hit_count > 0) {
		VERTEX += dent_push(pos) * 0.7;
	}
}

/// Risse der Scheibe um den Treffer i: Strahlen, die nach außen dünner werden, und ein paar Ringe.
float cracks(int i, vec3 p, vec3 n) {
	float power = hit_at[i].w;
	float reach = dent_radius(power) * 1.45;
	vec3 d = p - hit_at[i].xyz;
	d -= n * dot(d, n);
	float away = length(d) / reach;
	if (power < 0.10 || away >= 1.0) {
		return 0.0;
	}
	vec3 side = normalize(cross(n, vec3(0.13, 0.98, 0.11)));
	vec3 up = cross(side, n);
	float turn = atan(dot(d, up), dot(d, side));
	float jag = dent_noise(vec3(away * 9.0, floor(turn * 3.0), hit_dir[i].w * 50.0)) - 0.5;
	float rays = mix(7.0, 13.0, power);
	float spread = abs(fract((turn / TAU) * floor(rays) + jag * 0.35 * away + hit_dir[i].w) - 0.5) / floor(rays) * TAU * away * reach;
	float ray = 1.0 - smoothstep(0.0012, 0.0045, spread);
	float ring_at = fract(away * 4.0 + 0.35 * dent_noise(vec3(floor(turn / TAU * floor(rays)) * 3.7, floor(away * 4.0), 3.0)));
	float ring = (1.0 - smoothstep(0.010, 0.032, abs(ring_at - 0.5))) * step(away, 0.72) * step(0.35, dent_noise(vec3(turn * 2.2, floor(away * 4.0) * 5.1, 9.0)));
	float dust = smoothstep(0.30, 0.0, away) * (0.35 + 0.5 * dent_noise(p * 60.0));
	return clamp((ray * step(0.03, away) + ring * 0.7) * (1.0 - away * 0.75) + dust, 0.0, 1.0) * smoothstep(0.08, 0.30, power);
}

void fragment() {
	vec4 col = albedo;
	float rough = roughness;
	if (hit_count > 0) {
		vec3 n = normalize(facing);
		vec3 tilted;
		dent_look(pos, n, tilted);
		NORMAL = normalize((VIEW_MATRIX * vec4(MODEL_NORMAL_MATRIX * tilted, 0.0)).xyz);
		float c = 0.0;
		for (int i = 0; i < min(hit_count, MAX_HITS); i++) {
			c = max(c, cracks(i, pos, n));
		}
		col = mix(col, vec4(0.86, 0.90, 0.92, 0.92), c * 0.85);
		rough = mix(rough, 0.6, c);
	}
	ALBEDO = col.rgb;
	ALPHA = col.a;
	ROUGHNESS = rough;
	SPECULAR = specular;
	RIM = rim;
	RIM_TINT = rim_tint;
}
