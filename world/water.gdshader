// Wasser im Stil „Soft Toy Tech“: pastelliges Türkis, je tiefer desto kräftiger. Am Ufer ein
// klarer Schaumsaum, davor wandern einzelne Schaumringe auf das Land zu. Wellen laufen mit dem Wind
// (waves.gdshaderinc, dieselben wie für die Boote), dazu zwei langsam laufende Normal-Maps für das
// Glitzern und helle Tupfer. Rund um die Kamera zeichnet ein feines Netz die Wellen als echte Höhen
// (part = 2), das grobe lässt dort seine Zellen weg (part = 1), Teich und Stausee haben nur part = 0.
shader_type spatial;
render_mode blend_mix, depth_draw_always, cull_disabled, diffuse_lambert_wrap, specular_schlick_ggx;

#include "res://world/weather/wet.gdshaderinc"
#include "res://world/boats/waves.gdshaderinc"

uniform vec4 shallow : source_color = vec4(0.53, 0.87, 0.83, 1.0);
uniform vec4 deep : source_color = vec4(0.33, 0.64, 0.82, 1.0);
uniform vec4 foam : source_color = vec4(0.98, 0.98, 0.96, 1.0);
uniform float depth_range = 2.6;         // ab dieser Wassertiefe volle Farbe
uniform float seam = 0.55;               // Breite des Schaumsaums am Ufer (m)
uniform float ring_reach = 5.0;          // so weit vor dem Ufer entstehen die Schaumringe (m)
uniform float wave_height = 0.045;       // Dünung auf Teich und Stausee
uniform int part = 0;
uniform vec4 near_at;                    // feines Netz: Mitte (x, z), halbe Breite, an
uniform vec2 eye;                        // Kamera (x, z)
uniform vec4 grid;                       // Zellen des groben Netzes: Ecke (x, z), Breite einer Zelle
uniform sampler2D cells : filter_nearest, repeat_disable;       // 1 = hier steht Wasser
uniform sampler2D rim : filter_linear, repeat_disable;          // je Zellecke: voll (0-1), Absenkung am Rand (m)
uniform sampler2D ripples : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;

varying vec3 world_pos;
varying float full;                      // 0 am Rand über tiefer liegendem Land (Water.fullness)

// Kurze Wellen enden, bevor das Netz für sie zu grob wird; ganz außen ist das Wasser flach wie das grobe Netz
float swell(vec2 p) {
	float d = distance(p, eye);
	float longer = 1.0 - smoothstep(105.0, 145.0, d);
	float middle = 1.0 - smoothstep(48.0, 74.0, d);
	float shorter = 1.0 - smoothstep(24.0, 37.0, d);
	return sea_wave(p, { longer, longer, middle, shorter, shorter }).z;
}

void vertex() {
	full = COLOR.r;
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float wave = 0.0;
	if (part == 2) {
		vec2 edge = textureLod(rim, ((world_pos.xz - grid.xy) / grid.z + 0.5) / vec2(textureSize(rim, 0)), 0.0).rg;
		full = edge.x;
		// Ecken am Rand eines feineren Rings liegen genau zwischen denen des gröberen: So bleibt keine Lücke
		wave = dot(UV2, UV2) > 0.0 ? 0.5 * (swell(world_pos.xz - UV2) + swell(world_pos.xz + UV2)) : swell(world_pos.xz);
		wave = wave * full + edge.y;
	} else if (part == 0) {
		wave = (sin(world_pos.x * 0.09 + TIME * 0.7) + cos(world_pos.z * 0.075 + TIME * 0.55)) * wave_height;
	}
	VERTEX.y += wave;
	world_pos.y += wave;
}

// Ein Schaumring, der in einer Runde auf das Ufer zuläuft und dabei schmaler wird.
float ring(float shore, float phase) {
	float at = mix(ring_reach, seam, phase);
	float width = 0.1 + 0.05 * at;
	return (1.0 - smoothstep(width * 0.6, width, abs(shore - at))) * sin(phase * PI);
}

void fragment() {
	if (part == 1 && near_at.w > 0.5 && max(abs(world_pos.x - near_at.x), abs(world_pos.z - near_at.y)) < near_at.z) {
		discard;
	}
	if (part == 2 && texelFetch(cells, ivec2(floor((world_pos.xz - grid.xy) / grid.z)), 0).r < 0.5) {
		discard;
	}
	// Grund unter diesem Bildpunkt aus dem Tiefenpuffer; Tiefe senkrecht gemessen, damit Schaum
	// und Farbe bei flachem Blick nicht über den halben See laufen
	vec4 ground = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, texture(depth_tex, SCREEN_UV).r, 1.0);
	float ground_y = (INV_VIEW_MATRIX * vec4(ground.xyz / ground.w, 1.0)).y;
	float depth = max(world_pos.y - ground_y, 0.0);
	// Abstand zum Ufer aus Tiefe und Gefälle des Grunds: So ist der Saum am flachen Strand
	// genauso schmal wie an der Böschung
	vec2 px = dFdx(world_pos.xz);
	vec2 py = dFdy(world_pos.xz);
	float area = px.x * py.y - px.y * py.x;
	vec2 slope = vec2(dFdx(depth) * py.y - dFdy(depth) * px.y, dFdy(depth) * px.x - dFdx(depth) * py.x)
			/ (abs(area) < 1e-9 ? 1e-9 : area);
	float fall = length(slope);
	float shore = depth / clamp(fall, 0.03, 1.2);

	vec2 uv = world_pos.xz * 0.035;
	vec3 n1 = texture(ripples, uv + vec2(TIME * 0.012, TIME * 0.008)).rgb;
	vec3 n2 = texture(ripples, uv * 1.7 - vec2(TIME * 0.009, TIME * 0.014)).rgb;
	float wobble = n1.x + n2.y - 1.0;       // etwa -0,5 bis 0,5

	float t = smoothstep(0.0, 1.0, clamp(depth / depth_range, 0.0, 1.0));
	vec3 col = mix(shallow.rgb, deep.rgb, t);
	float near = 1.0 - smoothstep(60.0, 180.0, -VERTEX.z);
	col = mix(col, foam.rgb, 0.22 * near * smoothstep(0.16, 0.24, wobble));

	// Wellen: Neigung je Bildpunkt; was kürzer ist als ein paar Bildpunkte, fällt weg
	vec2 lean = vec2(0.0);
	float crest = 0.0;
	if (part > 0) {
		float pixel = length(fwidth(world_pos.xz));
		float keep[5] = { 1.0 - smoothstep(3.4, 9.0, pixel), 1.0 - smoothstep(2.3, 6.0, pixel), 1.0 - smoothstep(1.5, 4.0, pixel),
				1.0 - smoothstep(1.0, 2.7, pixel), 1.0 - smoothstep(0.7, 1.9, pixel) };
		vec3 sea = sea_wave(world_pos.xz, keep);
		lean = sea.xy * full;
		crest = sea.z;
		// Kämme fangen Licht, Täler sind dunkler; bei Sturm brechen die höchsten
		col *= 1.0 + clamp(crest * 0.42, -0.14, 0.16);
		float white = smoothstep(0.28, 0.5, crest + wobble * 0.16) * smoothstep(-0.02, 0.1, wobble);
		col = mix(col, foam.rgb, 0.8 * white * (1.0 - smoothstep(120.0, 260.0, -VERTEX.z)));
	}

	float d = shore * (1.0 + wobble * 0.7);
	float f = 1.0 - smoothstep(seam * 0.75, seam, d);
	float lap = TIME * 0.07 + sin(world_pos.x * 0.05) * 0.15 + sin(world_pos.z * 0.06) * 0.15;
	float rings = max(ring(d, fract(lap)), ring(d, fract(lap + 0.5)));
	f = max(f, rings * 0.75 * near * smoothstep(-0.3, 0.0, wobble)) * (1.0 - smoothstep(0.5, 1.2, depth));
	// Auf fast ebenem Grund läuft das Wasser ohne Schaum als dünner Film aus, in der Ferne auch
	f *= smoothstep(0.02, 0.06, fall) * (1.0 - smoothstep(140.0, 320.0, -VERTEX.z));

	ALBEDO = mix(col, foam.rgb, f);
	float film = smoothstep(0.0, 0.07, depth);
	ALPHA = clamp(film * mix(0.6, 0.95, smoothstep(0.0, 0.4, t)) + f, 0.0, 1.0) * smoothstep(0.0, 1.0, full);
	if (part > 0) {
		NORMAL = normalize((VIEW_MATRIX * vec4(-lean.x, 1.0, -lean.y, 0.0)).xyz);
		TANGENT = normalize((VIEW_MATRIX * vec4(1.0, lean.x, 0.0, 0.0)).xyz);
		BINORMAL = normalize((VIEW_MATRIX * vec4(0.0, -lean.y, -1.0, 0.0)).xyz);
	}
	NORMAL_MAP = normalize(mix(n1, n2, 0.5));
	NORMAL_MAP_DEPTH = 0.35 * (1.0 - f);
	ROUGHNESS = mix(0.14, 0.7, f);
	// Unter einer Wolkendecke wird das Wasser grau und schwer statt türkis
	ALBEDO = mix(ALBEDO, vec3(dot(ALBEDO, vec3(0.3, 0.59, 0.11))) * vec3(0.36, 0.46, 0.5) + ALBEDO * 0.16, weather_ground.w * 0.75);
	if (weather_ground.z > 0.0) {
		// Regen: Ringe auf dem Wasser, in der Ferne wird es stumpf
		float px = length(fwidth(world_pos.xz));
		vec2 rings = rain_rings(world_pos.xz, 1.5, px) * open_sky(world_pos);
		NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(rings.x, 0.0, rings.y, 0.0)).xyz * 0.45);
		ALBEDO = mix(ALBEDO, foam.rgb, clamp(dot(rings, vec2(0.7)) * 0.5, 0.0, 0.35));
		ROUGHNESS = mix(ROUGHNESS, 0.38, weather_ground.z * smoothstep(0.02, 0.2, px));
	}
	SPECULAR = 0.5;
	RIM = 0.25;
	RIM_TINT = 0.6;
}
