shader_type spatial;
// Alle deckenden Teile des Kraftwerks in einem Material: UV.x ist die Farbnummer, die Tabellen kommen aus
// world/power_station_look.gd. „fresh“ restauriert ein Bauteil von unten nach oben: unter der Linie neu,
// darüber alt mit Schlieren, Moos, Rost und Rissen. Leuchten gehen über die Kanäle in „lamp_energy“.

uniform vec3 fresh_color[64];
uniform vec3 old_color[64];
uniform vec4 surface[64];               // Rauheit, Metall, Lampenkanal, Alterung * 10 + Muster
uniform float lamp_energy[9];
uniform vec3 flood = vec3(0.0);         // Anstrahlung bei Nacht, rot bei Alarm (für Bauteile mit flood_share)

instance uniform float fresh = 1.0;
instance uniform vec2 rise = vec2(0.0, 12.0);   // Höhe, über die sich die Restaurierung zieht
instance uniform float seed = 0.0;
instance uniform float peel = 0.0;      // 1: Wandmalerei, verschwindet unter der neuen Farbe
instance uniform float flood_share = 0.0;

varying flat vec3 new_tone;
varying flat vec3 old_tone;
varying flat vec4 look;
varying vec3 spot;
varying vec3 face;

float line_height() {
	return mix(rise.x - 2.5, rise.y + 2.5, fresh);
}

void vertex() {
	int code = clamp(int(UV.x * 64.0), 0, 63);
	new_tone = fresh_color[code];
	old_tone = old_color[code];
	look = surface[code];
	spot = VERTEX;
	face = NORMAL;
	VERTEX -= NORMAL * 0.25 * peel * smoothstep(-0.5, 0.5, line_height() - VERTEX.y);
}

float hash(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.zyx + 31.32);
	return fract((p.x + p.y) * p.z);
}

float noise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1.0, 0.0, 0.0)), f.x), mix(hash(i + vec3(0.0, 1.0, 0.0)), hash(i + vec3(1.0, 1.0, 0.0)), f.x), f.y),
			mix(mix(hash(i + vec3(0.0, 0.0, 1.0)), hash(i + vec3(1.0, 0.0, 1.0)), f.x), mix(hash(i + vec3(0.0, 1.0, 1.0)), hash(i + vec3(1.0, 1.0, 1.0)), f.x), f.y), f.z);
}

// Fuge: 1 auf der Linie, weich ausgeblendet, wenn sie kleiner als ein Bildpunkt wird
float joint(float x, float width) {
	float w = fwidth(x);
	float d = abs(fract(x - 0.5) - 0.5);
	return (1.0 - smoothstep(width, width + w * 1.5, d)) * (1.0 - smoothstep(0.15, 0.6, w));
}

void fragment() {
	int kind = int(look.w / 10.0 + 0.01);
	int pattern = int(mod(look.w + 0.01, 10.0));
	vec3 p = spot + vec3(seed * 37.0, 0.0, seed * 19.0);
	vec3 n = normalize(face);
	float side = abs(n.x) > abs(n.z) ? spot.z : spot.x;
	float upright = 1.0 - smoothstep(0.5, 0.8, abs(n.y));
	float broad = noise(p * 0.55);
	float age = smoothstep(-0.6, 0.6, spot.y + (broad - 0.5) * 3.0 - line_height());

	vec3 tone = new_tone * (0.95 + 0.1 * broad);
	float rough = look.x;
	float metal = look.y;
	if (age > 0.003 && look.z < 0.5) {
		vec3 worn = old_tone * (0.82 + 0.36 * broad);
		float fine = noise(p * 3.1 + 7.0);
		float streak = noise(vec3(p.x * 2.3, p.y * 0.16, p.z * 2.3));
		if (kind == 1) {
			worn *= 1.0 - 0.38 * smoothstep(0.42, 0.85, streak) * upright;                       // Regenschlieren
			worn = mix(worn, vec3(0.115, 0.15, 0.045), 0.8 * smoothstep(0.60, 0.74, broad * 0.75 + fine * 0.3 - 0.018 * spot.y + 0.10 * n.y));   // Moos
			float crack = abs(noise(p * 0.42 + 21.0 + fine * 0.12) - 0.5);
			worn *= 1.0 - 0.5 * (1.0 - smoothstep(0.002, 0.007 + fwidth(crack), crack)) * smoothstep(0.50, 0.66, broad);
		} else if (kind == 2) {
			float edge = noise(p * 13.0);
			float rust = smoothstep(0.54, 0.68, fine * 0.46 + broad * 0.36 + streak * 0.26 + (edge - 0.5) * 0.20);
			worn *= 0.86 + 0.22 * edge;
			worn = mix(worn, mix(vec3(0.13, 0.060, 0.034), vec3(0.29, 0.125, 0.055), streak * 0.6 + edge * 0.4), rust);
			metal *= 1.0 - 0.8 * age;
			rough = mix(rough, 0.92, age);
		} else if (kind == 3) {
			worn *= 0.86 + 0.2 * fine;
		}
		tone = mix(tone, worn, age);
		rough = mix(rough, max(rough, 0.8), age);
	}

	float dark = 0.0;
	if (pattern == 1 && upright > 0.5) {
		float row = spot.y / 0.24;
		float shift = 0.5 * mod(floor(row), 2.0);
		dark = max(joint(row, 0.05), joint(side / 0.52 + shift, 0.025)) * 0.32;
		tone *= 0.9 + 0.2 * hash(vec3(floor(side / 0.52 + shift), floor(row), 3.0));
	} else if (pattern == 2) {
		vec2 at = abs(n.y) > 0.6 ? spot.xz : vec2(side, spot.y);
		dark = max(joint(at.x / 0.42, 0.018), joint(at.y / 0.42, 0.018)) * 0.22;
	} else if (pattern == 3 && n.y > 0.5) {
		dark = max(joint(spot.x / 3.0, 0.006), joint(spot.z / 3.0, 0.006)) * 0.35;
		tone *= 0.93 + 0.12 * noise(p * 1.7);
	} else if (pattern == 4) {
		dark = joint(spot.x / 0.55, 0.05) * 0.3 * smoothstep(0.1, 0.4, abs(n.y) + abs(n.z));
	} else if (pattern == 5) {
		dark = joint(spot.y / 1.9, 0.008) * 0.16 * upright;
	} else if (pattern == 6) {
		dark = 0.16 * noise(vec3(p.x * 1.2, p.y * 9.0, p.z * 9.0));
	}
	tone *= 1.0 - dark;

	int lamp = int(look.z + 0.5);
	vec3 glow = vec3(0.0);
	if (lamp > 0) {
		float on = lamp_energy[lamp];
		tone = mix(old_tone, new_tone, clamp(on + 0.35 * (1.0 - age), 0.0, 1.0));
		glow = new_tone * on;
	}
	// Strahler am Boden: warm, nach oben schwächer
	glow += tone * flood * flood_share * exp(-max(spot.y - 5.0, 0.0) * 0.045) * smoothstep(0.0, 5.0, spot.y) * upright;

	ALBEDO = tone;
	EMISSION = glow;
	METALLIC = metal;
	ROUGHNESS = rough;
	SPECULAR = mix(0.35, 0.5, step(0.01, metal));
	RIM = 0.1;
	RIM_TINT = 0.8;
}
