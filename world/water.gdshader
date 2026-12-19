// Wasser im Stil „Soft Toy Tech“: pastelliges Türkis, je tiefer desto kräftiger, weicher
// Schaumrand am Ufer, sanfte Wellen und zwei langsam laufende Normal-Maps für das Glitzern.
shader_type spatial;
render_mode blend_mix, depth_draw_always, cull_disabled, diffuse_lambert_wrap, specular_schlick_ggx;

uniform vec4 shallow : source_color = vec4(0.62, 0.87, 0.86, 1.0);
uniform vec4 deep : source_color = vec4(0.36, 0.64, 0.80, 1.0);
uniform vec4 foam : source_color = vec4(0.98, 0.98, 0.96, 1.0);
uniform float depth_range = 5.0;
uniform float foam_width = 0.7;
uniform float wave_height = 0.06;
uniform sampler2D ripples : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D depth_tex : hint_depth_texture, filter_linear_mipmap;

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.y += (sin(world_pos.x * 0.09 + TIME * 0.7) + cos(world_pos.z * 0.075 + TIME * 0.55)) * wave_height;
}

void fragment() {
	// Abstand zum Grund entlang des Blicks (aus dem Tiefenpuffer)
	float d = texture(depth_tex, SCREEN_UV).r;
	vec4 ground = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, d, 1.0);
	ground.xyz /= ground.w;
	float depth = max(VERTEX.z - ground.z, 0.0);
	float t = clamp(depth / depth_range, 0.0, 1.0);
	vec3 col = mix(shallow.rgb, deep.rgb, t);
	// Schaum: Band am Ufer, leicht wellig
	float wobble = sin(world_pos.x * 0.6 + TIME * 1.3) * 0.15 + sin(world_pos.z * 0.5 - TIME) * 0.15;
	float f = 1.0 - smoothstep(0.0, foam_width + wobble, depth);
	col = mix(col, foam.rgb, f * 0.85);
	ALBEDO = col;
	ALPHA = clamp(mix(0.6, 0.94, t) + f, 0.0, 1.0);
	vec2 uv = world_pos.xz * 0.035;
	vec3 n1 = texture(ripples, uv + vec2(TIME * 0.012, TIME * 0.008)).rgb;
	vec3 n2 = texture(ripples, uv * 1.7 - vec2(TIME * 0.009, TIME * 0.014)).rgb;
	NORMAL_MAP = normalize(mix(n1, n2, 0.5));
	NORMAL_MAP_DEPTH = 0.35;
	ROUGHNESS = 0.12;
	SPECULAR = 0.55;
	RIM = 0.25;
	RIM_TINT = 0.6;
}
