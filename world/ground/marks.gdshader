// Was auf der Fahrbahn liegt: Linien, Flicken, Risse, Vergussfugen, Öl, Bremsspuren, feuchte Mulden,
// Gullys und Schlaglöcher. Alles in einem Netz je Straße, in der Reihenfolge, in der es entstanden
// ist, weich über den Belag geblendet.
//
// Ecken (GroundMesh.mark): UV Lage im Rechteck in Metern (quer, längs), UV2 dessen halbe Maße,
// COLOR (Art, Stärke, Zufall, Abnutzung), TANGENT Richtung der lokalen x-Achse.
shader_type spatial;
render_mode blend_mix, depth_draw_never, diffuse_burley, specular_schlick_ggx;

#include "res://world/ground/ground.gdshaderinc"
#include "res://world/weather/wet.gdshaderinc"

uniform vec3 paint_color = vec3(0.7, 0.68, 0.62);
uniform vec3 yellow_color = vec3(0.7, 0.45, 0.05);
uniform vec3 tar_color = vec3(0.03, 0.03, 0.035);
uniform vec3 patch_color = vec3(0.09, 0.09, 0.1);
uniform vec3 stone_color = vec3(0.3, 0.28, 0.26);
uniform vec3 gravel_color = vec3(0.6, 0.52, 0.4);
uniform vec3 gravel_accent = vec3(0.45, 0.38, 0.29);
uniform vec3 gravel_joint = vec3(0.27, 0.22, 0.15);
uniform float gravel_relief = 0.8;

const int PATCH = 0;
const int CRACK = 1;
const int POTHOLE = 2;
const int OIL = 3;
const int SKID = 4;
const int DAMP = 5;
const int TAR = 6;
const int SEAM = 7;
const int GRATE = 8;
const int GHOST = 9;
const int MANHOLE = 10;
const int PAINT = 11;
const int PAINT_YELLOW = 12;
const int SPILL = 13;
const float SPILL_BACK = 0.9;                       // wie in RoadBuilder

varying vec3 v_world;
varying vec3 v_right;
varying flat int v_kind;
varying flat vec3 v_look;                           // Stärke, Zufall, Abnutzung

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_right = TANGENT;
	v_kind = int(COLOR.r * 32.0);
	v_look = COLOR.gba;
}

// Verlauf eines Risses: Abweichung von der Mittellinie nach x Metern
float wander(float x, float seed) {
	vec4 a = texture(noise_tex, vec2(x * 0.09 + seed * 3.7, seed * 11.3));
	vec4 b = texture(noise_tex, vec2(x * 0.41 + seed * 5.1, seed * 7.9));
	return (a.r - 0.5) * 0.62 + (b.r - 0.5) * 0.06;
}

// Tiefe des Lochs (0 bis 1) an einer Stelle; der Rand ist ausgebrochen, nicht rund.
float bowl(vec2 q, vec2 half_size, float seed) {
	vec2 d = q / half_size;
	float wobble = texture(noise_tex, q * 0.31 + seed).r * 0.5 + texture(noise_tex, q * 0.9 + seed * 3.0).r * 0.22;
	return 1.0 - smoothstep(0.42, 0.62, length(d) * 0.72 + wobble * 0.55 - 0.18);
}

void fragment() {
	vec2 p = v_world.xz;
	vec2 q = UV;
	vec2 half_size = UV2;
	float strength = v_look.x;
	float seed = v_look.y;
	float worn = v_look.z;
	float px = length(fwidth(q)) * 0.7;
	Noise n = sample_noise(p);
	float grain = texture(noise_tex, p * 0.83).g;
	vec2 rim = half_size - abs(q);
	float e = min(rim.x, rim.y);
	vec3 c = vec3(0.0);
	float a = 0.0;
	float rough = 0.9;
	vec2 lean = vec2(0.0);

	if (v_kind == PAINT || v_kind == PAINT_YELLOW || v_kind == GHOST) {
		// Farbe blättert zuerst, wo gefahren wird: Körnung und Flecken fressen sich hinein
		float eaten = worn * 1.15 + (n.wide.r - 0.5) * 0.7 + (n.near.r - 0.5) * 0.55 * (0.4 + worn) + (grain - 0.5) * 0.7 * worn;
		a = 1.0 - smoothstep(0.62, 0.92, eaten);
		a *= smoothstep(-px, px + 0.008, e + (grain - 0.5) * 0.03 * worn);
		c = (v_kind == PAINT_YELLOW ? yellow_color : paint_color) * (0.86 + 0.2 * grain) * mix(1.0, 0.8, worn);
		if (v_kind == GHOST) {
			// alte Linie, dunkel überstrichen
			c = mix(patch_color * 1.1, paint_color * 0.5, 0.25 * n.near.a);
			a *= strength;
		} else {
			a *= mix(1.0, 0.82, worn);
		}
		rough = 0.75;
	} else if (v_kind == PATCH) {
		// Flicken: neuerer Asphalt, Kante mit Bitumen vergossen
		float r = 0.06;
		vec2 k = max(r - rim, 0.0);
		float d = min(e, r - length(k)) + (n.near.r - 0.5) * 0.05 + (grain - 0.5) * 0.02;
		a = smoothstep(-px, px + 0.006, d);
		vec3 fresh = mix(patch_color, stone_color * 0.62, seed * 0.7) * (0.84 + 0.32 * grain) * (0.92 + 0.16 * n.wide.a);
		float tar = (1.0 - smoothstep(0.02, 0.045 + px, d)) * step(0.35, seed);
		c = mix(fresh, tar_color, tar * 0.75);
		rough = mix(0.9, 0.78, tar);
		a *= mix(0.75, 1.0, strength);
	} else if (v_kind == CRACK || v_kind == TAR) {
		float ends = smoothstep(0.0, 0.5, half_size.x - abs(q.x));
		float d = abs(q.y - wander(q.x, seed) * (v_kind == TAR ? 0.6 : 1.0));
		if (v_kind == TAR) {
			// Vergossen wird in einem Zug: breiter, ruhiger, am Ende verschmiert
			float w = (0.03 + 0.03 * n.near.a) * smoothstep(0.0, 0.3, ends + 0.03);
			a = 1.0 - smoothstep(w - px, w + px + 0.006, d);
			c = tar_color * (0.9 + 0.8 * grain);
			rough = 0.62 + 0.3 * grain;
			a *= 0.88;
		} else {
			float w = (0.006 + 0.022 * n.near.a * strength) * ends;
			float line = 1.0 - smoothstep(w, w + px + 0.006, d);
			float dark = (1.0 - smoothstep(0.0, 0.1, d)) * 0.22 * ends;
			float weed = (1.0 - smoothstep(0.0, 0.05 + 0.06 * n.near.r, d)) * smoothstep(0.6, 0.74, n.wide.a) * ends * 0.8;
			c = mix(vec3(0.05, 0.045, 0.04), vec3(0.085, 0.13, 0.035) * (0.7 + 0.8 * grain), weed);
			a = max(max(line * 0.9, dark), weed);
		}
	} else if (v_kind == SEAM) {
		float d = abs(q.y - (n.near.r - 0.5) * 0.1);
		a = (1.0 - smoothstep(0.022, 0.034 + px, d)) * 0.85;
		c = tar_color * (0.9 + 0.7 * grain);
		rough = 0.75;
	} else if (v_kind == OIL) {
		float d = length(q / half_size) + (n.near.r - 0.5) * 0.7 + (grain - 0.5) * 0.12;
		float spot = 1.0 - smoothstep(0.35, 0.85, d);
		a = spot * 0.62 * strength;
		c = vec3(0.025, 0.024, 0.026);
		rough = 0.5;
	} else if (v_kind == SKID) {
		float fade = smoothstep(half_size.y, -half_size.y * 0.4, abs(q.y) * sign(q.y) + (n.wide.r - 0.5)) * smoothstep(0.0, 0.8, rim.y);
		float tread = 0.75 + 0.25 * step(0.35, abs(fract(q.x / half_size.x * 2.0) - 0.5) * 2.0);
		a = smoothstep(0.0, 0.04, rim.x) * fade * tread * strength * (0.4 + 0.5 * grain) * 0.75;
		c = vec3(0.02);
	} else if (v_kind == DAMP) {
		// Mulde: steht nach Regen lang nass, trocknet mit hellem Rand
		float d = length(q / half_size) + (n.near.r - 0.5) * 0.5 + (n.wide.a - 0.5) * 0.4;
		float wet = 1.0 - smoothstep(0.5, 0.8, d);
		float ring = smoothstep(0.62, 0.78, d) * (1.0 - smoothstep(0.8, 0.96, d));
		c = mix(vec3(0.055, 0.05, 0.045), vec3(0.4, 0.37, 0.32), ring * (1.0 - wet));
		a = max(wet * 0.5, ring * 0.22) * strength;
		rough = mix(0.9, 0.34, wet);
	} else if (v_kind == GRATE) {
		float d = e;
		// Schlitze quer zur langen Seite
		vec2 k = half_size.x > half_size.y ? q.yx : q;
		float slot = step(0.38, abs(fract(k.y / 0.074) - 0.5) * 2.0) * step(0.025, e) * step(0.012, abs(k.x));
		c = mix(vec3(0.13, 0.13, 0.145) * (0.8 + 0.4 * grain), vec3(0.006), slot * clamp(0.02 / px, 0.0, 1.0));
		a = smoothstep(-px, px, d);
		rough = 0.55;
	} else if (v_kind == MANHOLE) {
		// Kragen aus neuerem Asphalt um den Schachtdeckel
		float d = e + (n.near.r - 0.5) * 0.06;
		a = smoothstep(-px, px + 0.01, d);
		float tar = 1.0 - smoothstep(0.015, 0.04 + px, d);
		c = mix(patch_color * (0.95 + 0.3 * grain), tar_color, tar * 0.7);
	} else if (v_kind == SPILL) {
		// Schotter auf dem Asphalt: am Ende der losen Straße noch dicht, dann einzelne Steine und Staub.
		// Reifen ziehen ihn in den Fahrspuren am weitesten mit.
		float past = q.y + half_size.y - SPILL_BACK;    // Meter hinter der Kante
		float reach = 2.0 * half_size.y - SPILL_BACK;
		float lane = abs(abs(q.x) - worn * 8.0);
		float wheel = exp(-pow((lane - 0.74) / 0.42, 2.0));
		float thick = 0.35 + (n.wide.r - 0.5) * 1.5 + (n.near.r - 0.5) * 1.3 + (n.near.g - 0.5) * 0.4 + 0.7 * wheel;
		float heap = 1.0 - smoothstep(thick - 0.18, thick + 0.3, past);
		vec4 st = texture(stone_tex, p * 0.63);
		float thin = clamp(past / (reach * (0.55 + 0.4 * wheel)) + (n.near.a - 0.5) * 0.5, 0.0, 1.0);
		float crumbs = smoothstep(0.5 + 0.5 * thin, 0.62 + 0.5 * thin, st.a) * st.b * step(-0.5, past);
		float dust = (1.0 - smoothstep(0.0, 1.0, thin)) * (0.32 + 0.3 * n.near.g) * smoothstep(-0.2, 0.2, past);
		Look o = loose(p, n, mix(gravel_joint, gravel_color, 0.45), gravel_color, gravel_accent, 0.72, gravel_relief);
		c = mix(mix(gravel_joint, gravel_color, 0.5), o.albedo, max(heap, crumbs));
		a = max(max(heap, crumbs * 0.95), dust);
		a *= smoothstep(0.0, 0.6, q.y + half_size.y) * (1.0 - smoothstep(reach - 0.8, reach, past));
		a *= mix(1.0, smoothstep(0.0, 0.7, rim.x + (n.near.r - 0.5) * 0.5), smoothstep(0.0, 0.6, past));
		lean = o.lean * heap;
		rough = 0.96;
	} else if (v_kind == POTHOLE) {
		// Der Sehstrahl läuft in die Vertiefung hinein: Das Loch hat echte Tiefe, ohne Löcher im Netz
		vec3 ray = normalize(v_world - CAMERA_POSITION_WORLD);
		vec3 right = normalize(v_right);
		vec3 ahead = normalize(cross(vec3(0.0, 1.0, 0.0), right)) * -1.0;
		vec2 dir = vec2(dot(ray, right), dot(ray, ahead)) / max(-ray.y, 0.12);
		const int STEPS = 9;
		const float DEEP = 0.08;
		vec2 hit = q;
		float level = 0.0;
		for (int i = 0; i < STEPS; i++) {
			float t = float(i + 1) / float(STEPS) * DEEP;
			vec2 at = q + dir * t;
			if (bowl(at, half_size, seed) * DEEP < t) {
				break;
			}
			hit = at;
			level = t / DEEP;
		}
		float here = bowl(q, half_size, seed);
		float ground = bowl(hit, half_size, seed);
		vec2 step_x = vec2(0.02, 0.0);
		vec2 slope = vec2(bowl(hit + step_x.xy, half_size, seed) - ground, bowl(hit + step_x.yx, half_size, seed) - ground) / 0.02 * DEEP;
		vec2 at_world = p + right.xz * (hit.x - q.x) + ahead.xz * (hit.y - q.y);
		vec4 st = texture(stone_tex, at_world * 0.9);
		vec3 wall = stone_color * (0.45 + 0.8 * st.b) * mix(0.75, 1.25, st.a);
		vec3 floor_c = mix(soil * 0.95, stone_color * 0.7, step(0.55, st.a) * st.b);
		c = mix(wall, floor_c, smoothstep(0.55, 0.95, ground));
		c *= mix(1.0, 0.42, smoothstep(0.05, 1.0, level));            // unten kommt weniger Licht an
		float puddle = smoothstep(0.93, 0.99, ground) * step(0.5, seed);
		c = mix(c, vec3(0.05, 0.065, 0.08), puddle * 0.7);
		rough = mix(0.95, 0.12, puddle);
		lean = (right.xz * slope.x + ahead.xz * slope.y) * 1.2 * (1.0 - puddle);
		// Rand: abgeplatzte Kante, ringsum feine Risse und Krümel
		float lip = smoothstep(0.02, 0.12, here);
		float ring = 1.0 - smoothstep(0.75, 1.25, length(q / half_size) + (n.near.r - 0.5) * 0.4);
		float gap = 1.0 - smoothstep(0.0, 0.07, texture(noise_tex, p * 0.36).b);
		float crumbs = step(0.86, st.a) * st.b;
		vec3 around = mix(vec3(0.045), stone_color * 0.9, crumbs * (1.0 - gap));
		c = mix(around, c, lip);
		a = max(lip, ring * max(gap * 0.8, max(crumbs * 0.8, 0.18)));
	}

	vec3 flat_up = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
	float dry_shine = shine(rough);
	vec2 water;
	float wet = soak(c, rough, lean, v_world, n.wide.r * 0.75 + n.near.a * 0.25, 0.1, normalize(flat_up).y, length(fwidth(p)), water);
	ALBEDO = c;
	ALPHA = clamp(a, 0.0, 1.0);
	ROUGHNESS = rough;
	SPECULAR = max(dry_shine * step(wet, 0.0), wet);
	RADIANCE = water_image(water, lean, v_world, CAMERA_POSITION_WORLD, VIEW_MATRIX, PROJECTION_MATRIX);
	vec3 up = normalize(flat_up + vec3(lean.x, 0.0, lean.y));
	NORMAL = normalize((VIEW_MATRIX * vec4(up, 0.0)).xyz);
}
