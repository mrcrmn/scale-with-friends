shader_type spatial;
// Bauteil des Vans mit Dellen: sieht unverbeult aus wie das Material aus Palette.mat(), dem es die
// Werte abnimmt (dent_skin.gd), samt gemalter Struktur von drei Seiten.

#include "res://vehicles/damage/dents.gdshaderinc"

uniform vec4 albedo : source_color = vec4(1.0);
uniform vec4 emission : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform float glow = 0.0;
uniform float roughness = 0.8;
uniform float specular = 0.35;
uniform float metallic = 0.0;
uniform float rim = 0.1;
uniform float rim_tint = 0.8;
/// 1 lackiertes Blech (Lack platzt ab), 0 Gummi, Kunststoff und Stoff (nur helle Schrammen)
uniform float painted = 1.0;
uniform bool grained = false;
uniform sampler2D grain : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 grain_scale = vec3(1.0);
/// Ursprung des Bauteils am Fahrzeug. Hinter den Werten von car_paint, das auf demselben Netz liegen kann
instance uniform vec4 place : instance_index(10) = vec4(0.0);

varying vec3 pos;
varying vec3 facing;
varying vec3 local;

void vertex() {
	local = VERTEX;
	pos = VERTEX + place.xyz;
	facing = NORMAL;
	if (hit_count > 0) {
		VERTEX += dent_push(pos);
	}
}

void fragment() {
	vec3 col = albedo.rgb;
	if (grained) {
		vec3 w = pow(abs(facing), vec3(6.0));
		w /= dot(w, vec3(1.0));
		vec3 t = local * grain_scale * vec3(1.0, -1.0, 1.0);
		col *= texture(grain, t.xy).rgb * w.z + texture(grain, t.xz).rgb * w.y + texture(grain, t.zy * vec2(-1.0, 1.0)).rgb * w.x;
	}
	float rough = roughness;
	float spec = specular;
	float metal = metallic;
	float lamp = glow;
	if (hit_count > 0) {
		vec3 tilted;
		vec4 hurt = dent_look(pos, normalize(facing), tilted);
		if (hurt.w > 0.0) {
			NORMAL = normalize((VIEW_MATRIX * vec4(MODEL_NORMAL_MATRIX * tilted, 0.0)).xyz);
			col *= 1.0 - 0.22 * hurt.w;
			vec3 worn = mix(col * 1.25 + 0.08, vec3(0.42, 0.41, 0.42), painted);
			col = mix(col, vec3(0.30, 0.27, 0.27), hurt.y * painted * 0.85);
			col = mix(col, worn, hurt.x * mix(0.35, 0.8, painted));
			col = mix(col, vec3(0.46, 0.46, 0.49), hurt.z * painted);
			rough = mix(rough, 0.42, hurt.z * painted);
			spec = mix(spec, 0.6, hurt.z * painted);
			metal = mix(metal, 0.45, hurt.z * painted);
			lamp *= 1.0 - smoothstep(0.30, 0.50, hurt.w);          // zerschlagene Leuchte
		}
	}
	ALBEDO = col;
	EMISSION = emission.rgb * lamp;
	ROUGHNESS = rough;
	SPECULAR = spec;
	METALLIC = metal;
	RIM = rim;
	RIM_TINT = rim_tint;
}
