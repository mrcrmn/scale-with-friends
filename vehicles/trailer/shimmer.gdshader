// Flimmernde Luft über dem Auspuff: eine zur Kamera gedrehte Fläche, die das Bild dahinter verzieht.
shader_type spatial;
render_mode unshaded, skip_vertex_transform, depth_draw_never, shadows_disabled, cull_disabled, fog_disabled;

uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear;
uniform sampler2D depth : hint_depth_texture, repeat_disable, filter_nearest;
uniform float power = 0.0;

void vertex() {
	// Um die Hochachse zur Kamera drehen
	vec3 to = CAMERA_POSITION_WORLD - MODEL_MATRIX[3].xyz;
	to.y = 0.0;
	to = normalize(to + vec3(0.0001, 0.0, 0.0));
	vec3 side = normalize(cross(vec3(0.0, 1.0, 0.0), to));
	vec3 world = MODEL_MATRIX[3].xyz + side * VERTEX.x + vec3(0.0, VERTEX.y, 0.0);
	VERTEX = (VIEW_MATRIX * vec4(world, 1.0)).xyz;
	POSITION = PROJECTION_MATRIX * vec4(VERTEX, 1.0);
}

float wave(vec2 p) {
	return sin(p.x * 17.0 + p.y * 9.0) * 0.5 + sin(p.x * 31.0 - p.y * 14.0 + 1.7) * 0.3 + sin(p.y * 23.0 + p.x * 5.0) * 0.4;
}

void fragment() {
	vec2 q = vec2(UV.x * 2.0 - 1.0, 1.0 - UV.y);                 // q.y = 0 unten
	float edge = (1.0 - smoothstep(0.25, 1.0, abs(q.x) / mix(0.45, 1.0, q.y))) * smoothstep(0.0, 0.08, q.y) * (1.0 - smoothstep(0.45, 1.0, q.y));
	vec2 p = vec2(q.x, q.y * 2.0 - TIME * 2.4);
	vec2 off = vec2(wave(p), wave(p.yx + 3.1)) * 0.0042 * edge * power;
	off *= clamp(9.0 / -VERTEX.z, 0.15, 1.6);
	vec2 at = SCREEN_UV + off;
	// Nur verziehen, was hinter der heißen Luft liegt, sonst schmiert der Vordergrund hinein
	float d = texture(depth, at).r;
	vec4 v = INV_PROJECTION_MATRIX * vec4(at * 2.0 - 1.0, d, 1.0);
	if (v.z / v.w > VERTEX.z) {
		at = SCREEN_UV;
	}
	ALBEDO = textureLod(screen, at, 0.0).rgb;
	ALPHA = smoothstep(0.0, 0.1, edge * power);
}
