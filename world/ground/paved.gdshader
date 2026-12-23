// Alles, was gebaut ist: Fahrbahn, Bordstein, Gehweg, Auffahrten, Wege, Streifen an Hauswänden.
// Ein Material für alle Beläge (Tabellen aus Surfaces.upload). Am Rand franst der Belag aus und geht
// über Erde in dieselbe Wiese über, die auch das Gelände zeichnet.
//
// Ecken (GroundMesh): UV Meter quer und längs, UV2 Abstand zum seitlichen Rand und zum Ende (innen
// positiv), COLOR (Belag, Alter, Art des Rands, Mitte der Fahrspur), TANGENT Querrichtung.
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

#include "res://world/ground/ground.gdshaderinc"
#include "res://world/weather/wet.gdshaderinc"

const int KINDS = 16;
uniform vec4 s_color[KINDS];                        // Farbe, Rauheit
uniform vec4 s_accent[KINDS];                       // zweiter Ton, Relief
uniform vec4 s_aged[KINDS];                         // gealtert, Risse
uniform vec4 s_joint[KINDS];                        // Fugen, Bewuchs
uniform vec4 s_cell[KINDS];                         // Stein quer, längs, Versatz, Fugenbreite
uniform vec4 s_wear[KINDS];                         // Ausfransen, Muster

const float RIM_HARD = 0.0;                         // Bordstein, Kante auf anderem Belag
const float RIM_GRASS = 1.0;                        // läuft ins Gras aus
const float RIM_SHOULDER = 2.0;                     // Schotterbankett, dann Gras
const float RIM_GUTTER = 3.0;                       // Rinnstein: Schmutz sammelt sich
const float SHOULDER = 0.85;

varying vec3 v_world;
varying vec3 v_across;
varying float v_age;
varying flat float v_rim;
varying float v_lane;
varying flat int v_kind;

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_across = TANGENT;
	v_kind = int(COLOR.r * 32.0);
	v_age = COLOR.g;
	v_rim = floor(COLOR.b * 8.0);
	v_lane = COLOR.a * 8.0;
}

Look asphalt(vec2 uv, vec2 p, Noise n, float age, float near) {
	vec4 base = s_color[v_kind];
	vec4 accent = s_accent[v_kind];
	vec4 aged = s_aged[v_kind];
	Look o;
	float old = clamp(age + (n.wide.r - 0.5) * 0.8 + (n.near.a - 0.5) * 0.25, 0.0, 1.0);
	vec3 c = mix(base.rgb, aged.rgb, old * 0.8);
	// Körnung: feines Rauschen, bei altem Asphalt schauen helle Steinchen heraus
	float grain = texture(noise_tex, p * 0.83).g - 0.5;
	c *= 1.0 + grain * (0.14 + 0.16 * age);
	vec4 st = texture(stone_tex, p * 1.15);
	c = mix(c, mix(accent.rgb, aged.rgb * 1.35, step(0.5, fract(st.a * 5.7))), st.b * step(1.0 - 0.32 * (0.3 + age), st.a) * 0.55 * near);
	c *= 0.94 + 0.12 * n.wide.a;
	o.rough = base.a - 0.05 * grain;
	o.lean = (st.rg - 0.5) * 0.25 * near * age;
	// Wo gefahren wird: glatte, dunklere Radspuren, dazwischen ein Streifen Öl und Ruß
	if (v_lane > 0.0) {
		float lane = abs(abs(uv.x) - v_lane);
		float wheel = exp(-pow((lane - 0.76) / 0.3, 2.0));
		float drip = exp(-pow(lane / 0.32, 2.0));
		float along = 0.55 + 0.9 * texture(noise_tex, vec2(uv.x * 0.12, uv.y * 0.011)).r;
		c *= 1.0 - (0.13 * wheel + 0.09 * drip) * along * smoothstep(0.0, 0.3, age);
		o.rough -= 0.1 * wheel * along;
	}
	// Netzrisse, wo der Belag müde ist; in den breitesten wächst Gras
	float tired = smoothstep(0.52, 0.76, n.wide.a + (age - 0.7) * 0.4) * aged.a * smoothstep(0.35, 0.8, age);
	if (tired > 0.01) {
		float gap = texture(noise_tex, p * 0.29).b;
		float wide = 0.02 + 0.09 * n.near.r * n.near.r;
		float crack = (1.0 - smoothstep(0.0, wide, gap)) * tired;
		c = mix(c, s_joint[v_kind].rgb * 0.7, crack * 0.85);
		c *= 1.0 - 0.1 * tired * smoothstep(0.35, 0.0, gap);
		float weed = crack * smoothstep(0.66, 0.8, n.near.a) * s_joint[v_kind].a * 1.6;
		c = mix(c, vec3(0.085, 0.12, 0.035), clamp(weed, 0.0, 0.85));
	}
	o.albedo = c;
	return o;
}

// Platten, Pflaster (Raster) und unregelmäßige Steine (jeder etwas anders groß, runde Ecken)
Look stones(vec2 uv, vec2 p, Noise n, float age, bool wild, out float open) {
	vec4 base = s_color[v_kind];
	vec4 accent = s_accent[v_kind];
	vec4 joint = s_joint[v_kind];
	vec4 cell = s_cell[v_kind];
	vec2 q = uv / cell.xy;
	float row = floor(q.y);
	q.x += cell.z * mod(row, 2.0) + (wild ? hash12(vec2(row, 7.0)) : 0.0);
	vec2 id = vec2(floor(q.x), row);
	vec2 f = fract(q);
	float tone = hash12(id + float(v_kind) * 17.0);
	vec2 half_size = cell.xy * 0.5;
	if (wild) {
		half_size *= 0.86 + 0.14 * vec2(tone, fract(tone * 7.1));
	}
	vec2 d = (f - 0.5) * cell.xy;
	vec2 inside = half_size - cell.w * 0.5 - abs(d);
	float round_r = wild ? min(cell.x, cell.y) * 0.3 : 0.012;
	vec2 corner = max(round_r - inside, 0.0);
	float edge = min(min(inside.x, inside.y), round_r - length(corner));
	edge += (n.near.g - 0.5) * (wild ? 0.03 : 0.012) * (0.4 + age);
	float px = fwidth(uv.x) + fwidth(uv.y);
	float stone = smoothstep(-px * 0.5 - 0.002, px * 0.5 + 0.004, edge);
	// Ferne: Fugen werden dünner als ein Bildpunkt und mitteln sich zur Fläche
	float fine = clamp(min(cell.x, cell.y) / (px * 2.5) - 0.4, 0.0, 1.0);
	float cover = (1.0 - cell.w / cell.x) * (1.0 - cell.w / cell.y);
	stone = mix(cover, stone, fine);

	Look o;
	float old = clamp(age + (n.wide.r - 0.5) * 0.7 + (n.near.a - 0.5) * 0.5, 0.0, 1.0);
	vec3 c = mix(base.rgb, accent.rgb, mix(0.5, tone * tone, fine));
	c = mix(c, s_aged[v_kind].rgb, old * 0.65);
	c *= 1.0 + (texture(noise_tex, p * 0.77).g - 0.5) * 0.16;
	c *= mix(1.0, 0.93 + 0.14 * fract(tone * 13.7), fine);
	// einzelne Platten sind gesprungen
	if (!wild && cell.x > 0.5) {
		float broken = step(1.0 - 0.09 * age, fract(tone * 31.3));
		float gap = texture(noise_tex, p * 0.21 + tone).b;
		c *= 1.0 - 0.55 * broken * (1.0 - smoothstep(0.0, 0.05, gap));
	}
	float grown = joint.a * clamp(age * 0.7 + (n.wide.a - 0.35) * 1.3, 0.0, 1.0);
	open = (1.0 - stone) * smoothstep(0.35, 0.65, grown + (n.near.r - 0.5) * 0.6);
	c = mix(joint.rgb * (0.75 + 0.4 * n.near.g), c, stone);
	o.albedo = c;
	o.rough = base.a;
	float bevel = smoothstep(wild ? cell.x * 0.4 : 0.014, 0.0, edge) * fine;
	vec2 dir = wild ? d / half_size : sign(d) * step(inside.yx, inside.xy + 0.01);
	// Zwischen einzelnen Steinen liegt flacher Boden: Dort kippte die Neigung sonst an jeder Zellgrenze um
	o.lean = dir * bevel * accent.a * (wild ? 0.4 * stone : 0.22);
	return o;
}

void fragment() {
	vec2 p = v_world.xz;
	Noise n = sample_noise(p);
	float px = length(fwidth(p));
	float near = clamp(0.03 / px, 0.0, 1.0);
	int pattern = int(s_wear[v_kind].y);
	float fray = s_wear[v_kind].x;
	float rough_edge = (n.near.r - 0.5) * 2.0 * fray + (n.near.g - 0.5) * 0.5 * fray + (n.wide.a - 0.5) * fray;
	float e = min(UV2.x, UV2.y);
	float inside = e + (v_rim == RIM_GRASS || v_rim == RIM_SHOULDER ? rough_edge : 0.0);
	// Loses verläuft weich in die Wiese, Gebautes hat eine Kante
	float soft = pattern == 3 ? 0.09 : 0.012;
	float built = smoothstep(-soft - px, soft + px, inside);
	if (v_rim == RIM_HARD || v_rim == RIM_GUTTER) {
		built = 1.0;
	}

	Look o;
	float open = 0.0;                               // Fugen, in denen Gras steht
	if (built > 0.0) {
		vec2 lean_uv;
		if (pattern == 0) {
			o = asphalt(UV, p, n, v_age, near);
		} else if (pattern == 3) {
			o = loose(p, n, mix(s_joint[v_kind].rgb, s_color[v_kind].rgb, 0.45), s_color[v_kind].rgb, s_accent[v_kind].rgb, v_kind == 11 ? 0.2 : 0.72, s_accent[v_kind].a);
			if (v_lane > 0.0) {                     // festgefahrene Spuren
				float lane = abs(abs(UV.x) - v_lane);
				float wheel = exp(-pow((lane - 0.74) / 0.3, 2.0)) * (0.6 + 0.6 * n.wide.r);
				o.albedo = mix(o.albedo, s_aged[v_kind].rgb * (0.8 + 0.25 * n.near.g), 0.6 * wheel);
				o.lean *= 1.0 - 0.7 * wheel;
			}
		} else {
			o = stones(UV, p, n, v_age, pattern == 2, open);
			o.lean = vec2(o.lean.x * v_across.x - o.lean.y * v_across.z, o.lean.x * v_across.z + o.lean.y * v_across.x);
		}
	}
	if (v_rim == RIM_GUTTER) {
		// Rinnstein: Staub und Laub sammeln sich an der Kante
		float dirt = 1.0 - smoothstep(0.02, 0.4, UV2.x + (n.near.r - 0.5) * 0.45);
		o.albedo = mix(o.albedo, soil * 0.9 + o.albedo * 0.4, dirt * (0.18 + 0.32 * v_age));
	} else if (v_rim == RIM_HARD) {
		float seam = 1.0 - smoothstep(0.0, 0.025 + px, e);
		o.albedo *= 1.0 - 0.35 * seam;
	}

	if (built < 1.0 || open > 0.0) {
		Look g = natural(p, n);
		vec3 ground = g.albedo;
		vec2 lean = g.lean;
		float out_e = -inside;
		if (v_rim == RIM_SHOULDER) {
			// Bankett: Schotter, der sich nach außen im Gras verliert
			Look s = loose(p, n, mix(s_joint[10].rgb, soil, 0.35), s_color[10].rgb, s_accent[10].rgb, 0.6, 0.7);
			float strip = 1.0 - smoothstep(SHOULDER - 0.45, SHOULDER + 0.25, out_e + (n.near.r - 0.5) * 0.9 + (n.wide.r - 0.5) * 0.9);
			ground = mix(ground, s.albedo, strip);
			lean = mix(lean, s.lean, strip);
		}
		// Schattige Erdkante direkt am Belag, stellenweise breiter; anderswo wächst das Gras bis heran
		float width = 0.03 + 0.2 * smoothstep(0.4, 0.75, n.wide.a);
		float rim = (1.0 - smoothstep(0.0, width, out_e)) * smoothstep(-0.02, 0.0, out_e);
		ground = mix(ground, soil * (0.7 + 0.5 * n.near.g), rim * 0.75);
		float cover = max(1.0 - built, open);
		o.albedo = mix(o.albedo, mix(ground, g.albedo * 0.85, open * built), cover);
		o.rough = mix(o.rough, 0.95, cover);
		o.lean = mix(o.lean, lean, cover);
	}

	vec3 up = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	float gloss = clamp(o.rough, 0.3, 1.0);
	// In den Radspuren sammelt sich das Wasser zuerst
	float rut = v_lane > 0.0 ? 0.13 * exp(-pow((abs(abs(UV.x) - v_lane) - 0.76) / 0.34, 2.0)) : 0.0;
	vec2 water;
	float wet = soak(o.albedo, gloss, o.lean, v_world, n.wide.r * 0.75 + n.near.a * 0.25 + rut, max(1.0 - built, pattern == 3 ? 0.55 : 0.0), up.y, px, water);
	ALBEDO = o.albedo;
	ROUGHNESS = gloss;
	SPECULAR = max(shine(o.rough) * step(wet, 0.0), wet);
	RADIANCE = water_image(water, o.lean, v_world, CAMERA_POSITION_WORLD, VIEW_MATRIX, PROJECTION_MATRIX);
	up = normalize(up + vec3(o.lean.x, 0.0, o.lean.y) * near);
	NORMAL = normalize((VIEW_MATRIX * vec4(up, 0.0)).xyz);
}
