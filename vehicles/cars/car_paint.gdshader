shader_type spatial;
// Lack und Anbauteile der Verkehrsautos in einem Material. Die u-Koordinate nennt den Platz der
// Farbe (Liste SLOTS in car_paint.gd, gleiche Reihenfolge wie in tools/blender/car_kit.py),
// v die Zone: 1–4 Türen und Klappen, die eine fremde Farbe tragen können, ab 8 Zubehör, das nicht
// jedes Auto hat. Muster, Schmutz und Beulen entstehen aus der Lage am Fahrzeug
// (Meter, -Z vorn), ihre Kanten sind deshalb aus jeder Entfernung sauber.
render_mode diffuse_lambert_wrap, specular_schlick_ggx;

#include "res://vehicles/damage/dents.gdshaderinc"

const int PAINT = 0;
const int PAINT2 = 1;
const int RIM_SLOT = 2;
const int ACCENT = 3;
const int LIGHT_SLOT = 4;
const int REAR = 5;
const int BLINK = 6;
const int SIGN = 7;
const int LED = 20;
const int BEACON = 28;
const int EXTRA = 8;                        // erste Zone des Zubehörs

uniform vec4 slots[32] : source_color;
/// Bausatz (CarModel): jedes Teil hat ein eigenes Material, dieser Platz gilt dann überall
uniform int slot_fixed = -1;

instance uniform vec4 color_a : source_color = vec4(0.55, 0.77, 0.9, 1.0);
instance uniform vec4 color_b : source_color = vec4(0.96, 0.94, 0.9, 1.0);
instance uniform vec4 color_c : source_color = vec4(0.23, 0.23, 0.29, 1.0);
instance uniform vec4 rim_color : source_color = vec4(0.93, 0.92, 0.9, 1.0);
/// Höhen am Fahrzeug: Dachlinie, Trennlinie der unteren Hälfte, Mitte und halbe Höhe des Seitenbands
instance uniform vec4 zones = vec4(1.5, 0.7, 0.75, 0.1);
/// Muster, Glanz (0 matt – 1 glänzend), Zubehör (ein Bit je Teil), halbe Länge des Autos
instance uniform vec4 style = vec4(0.0, 0.3, 0.0, 2.0);
/// Scheinwerfer (+2: Rundumleuchte), Bremslicht, Blinker links, Blinker rechts
instance uniform vec4 lamps = vec4(0.0);
/// Ursprung des Teils im Fahrzeug und seine Zone (nur Bausatz)
instance uniform vec4 part = vec4(0.0);
/// Schmutz, Beulen, Zone in fremder Farbe, Zufallszahl für deren Lage
instance uniform vec4 wear = vec4(0.0);
instance uniform vec4 odd_color : source_color = vec4(0.5, 0.5, 0.5, 1.0);
uniform vec4 mud : source_color = vec4(0.45, 0.37, 0.28, 1.0);

varying flat int slot;
varying flat int zone;
varying vec3 pos;
varying vec3 facing;                        // Normale am Fahrzeug

float edge(float d) {
	float w = max(fwidth(d), 0.0005);
	return smoothstep(-w, w, d);
}

float hash(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1130, 0.0973));
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

float noise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	vec4 a = vec4(hash(i), hash(i + vec3(1.0, 0.0, 0.0)), hash(i + vec3(0.0, 1.0, 0.0)), hash(i + vec3(1.0, 1.0, 0.0)));
	vec4 b = vec4(hash(i + vec3(0.0, 0.0, 1.0)), hash(i + vec3(1.0, 0.0, 1.0)), hash(i + vec3(0.0, 1.0, 1.0)), hash(i + vec3(1.0)));
	vec4 m = mix(a, b, f.z);
	return mix(mix(m.x, m.y, f.x), mix(m.z, m.w, f.x), f.y);
}

/// Anteil der zweiten (x) und dritten Farbe (y) an dieser Stelle
vec2 pattern(int kind, vec3 p, bool box) {
	float side = p.z / style.w;             // -1 Bug … 1 Heck
	float upright = 1.0 - smoothstep(0.55, 0.75, abs(facing.y));   // Bänder nicht auf der Haube
	if (kind == 1) {                        // Dach
		return vec2(edge(p.y - zones.x), 0.0);
	}
	if (kind == 2) {                        // untere Hälfte, feine Linie dazwischen
		return vec2(edge(zones.y - p.y), edge(0.018 - abs(p.y - zones.y)));
	}
	if (kind == 3) {                        // zwei Rennstreifen
		float d = abs(abs(p.x) - 0.16);
		return vec2(edge(0.085 - d), 0.0);
	}
	if (kind == 4) {                        // Streifenband wie in den Siebzigern
		float y = (p.y - zones.z) / zones.w;
		return vec2(edge(0.62 - abs(y - 0.35)), edge(0.28 - abs(y + 0.62))) * upright;
	}
	if (kind == 5) {                        // Taxi: Karoband
		float y = (p.y - zones.z) / (zones.w * 0.8);
		float in_band = edge(1.0 - abs(y)) * upright;
		vec2 cell = vec2((abs(facing.x) > abs(facing.z) ? p.z : p.x) / (zones.w * 0.8), y);
		float k = sin(PI * cell.x) * sin(PI * cell.y);
		return vec2(in_band, in_band * edge(k * 0.2));
	}
	if (kind == 6) {                        // Schwung: steigt nach hinten an, schmale Linie darüber
		float lo = box ? 1.0 : zones.y - 0.12;
		float y = lo + (box ? 0.95 : 0.75) * smoothstep(-0.9, 1.0, side) * (0.72 + 0.28 * sin(side * 2.4));
		float gap = box ? 0.10 : 0.05;
		return vec2(edge(y - p.y), edge(gap * 0.5 - abs(p.y - y - gap * 1.4)));
	}
	if (kind == 7) {                        // Tupfen
		vec2 q = abs(facing.y) > 0.62 ? p.xz : (abs(facing.x) > abs(facing.z) ? p.zy : p.xy);
		q /= box ? 0.62 : 0.34;
		q.x += 0.5 * mod(floor(q.y), 2.0);
		return vec2(edge(0.25 - length(fract(q) - 0.5)), 0.0);
	}
	if (kind == 8) {                        // Holzflanken mit Rahmen
		float y0 = zones.y - 0.12;
		float y1 = zones.z + zones.w * 1.2;
		float in_z = edge(0.80 - abs(side - 0.18));
		float body = edge(min(p.y - y0, y1 - p.y)) * in_z * step(abs(p.z) * 0.36, abs(p.x));
		float frame = 1.0 - edge(min(min(p.y - y0, y1 - p.y), (0.80 - abs(side - 0.18)) * style.w) - 0.035);
		return vec2(body, body * frame);
	}
	if (kind == 9) {                        // Kuhflecken
		float n = noise(p * (box ? 1.5 : 2.3) + wear.w * 40.0) + 0.25 * noise(p * 5.0);
		return vec2(edge(n - 0.74), 0.0);
	}
	if (kind == 10) {                       // Farbverlauf vom Bug zum Heck
		return vec2(smoothstep(-0.75, 0.85, side + 0.25 * (p.y - zones.y)), 0.0);
	}
	if (kind == 11) {                       // Flammen vom Bug her
		float row = (abs(facing.y) > 0.62 ? abs(p.x) * 5.0 : p.y * 6.5) + 0.35 * sin(p.z * 3.0);
		float tongue = 0.5 - 0.5 * cos(row * TAU * 0.5);
		float reach = -0.62 + 0.62 * tongue * tongue + 0.22 * noise(vec3(floor(row * 0.5 + 0.25) * 7.3, 1.0, 2.0));
		return vec2(edge(reach - 0.045 - side), edge(reach - side) * edge(side - reach + 0.045));
	}
	if (kind == 12) {                       // Warnschraffur: Heck und ein Band an der Seite
		float rear = step(0.6, facing.z) * step(0.0, p.z);
		float band = edge(zones.w - abs(p.y - zones.z)) * upright * (1.0 - step(0.6, abs(facing.z)));
		float k = sin((p.y + (rear > 0.5 ? abs(p.x) : -p.z)) * PI / (box ? 0.24 : 0.16));
		float in_area = max(rear, band);
		return vec2(in_area * edge(k * 0.05), in_area * (1.0 - edge(k * 0.05)));
	}
	if (kind == 13) {                       // Pixel: löst sich zum Heck hin auf
		float cell = box ? 0.22 : 0.115;
		vec3 c = floor(p / cell + 0.5);
		float side_c = c.z * cell / style.w;
		float r = hash(c + floor(wear.w * 90.0));
		return vec2(step(r, smoothstep(-0.7, 0.9, side_c)), step(0.93, r) * step(-0.5, side_c));
	}
	return vec2(0.0);
}

void vertex() {
	slot = slot_fixed >= 0 ? slot_fixed : int(UV.x * 32.0);
	zone = slot_fixed >= 0 ? int(part.w + 0.5) : int(UV.y * 16.0);
	pos = VERTEX + part.xyz;
	facing = NORMAL;
	if (zone >= EXTRA && ((int(style.z + 0.5) >> (zone - EXTRA)) & 1) == 0) {
		VERTEX = vec3(0.0, 0.6, 0.0);       // Zubehör ausblenden: Fläche schrumpft zu einem Punkt
	} else if (hit_count > 0) {
		VERTEX += dent_push(pos);
	}
}

/// Beule: Mitte (y, z) und Seite kommen aus der Zufallszahl. Liefert die Neigung der Fläche und in w den Abrieb.
vec4 dent(vec3 p, float seed, float which) {
	float r = fract(seed * 91.7 + which * 0.37);
	float wall = fract(seed * 53.3 + which * 0.61) < 0.5 ? -1.0 : 1.0;
	vec2 at = vec2(zones.y + 0.02 + 0.16 * fract(seed * 17.9 + which * 0.23), mix(-0.72, 0.80, r) * style.w);
	vec2 d = (p.yz - at) / vec2(0.17, 0.27);
	float k = exp(-dot(d, d) * 1.6) * step(0.0, p.x * wall) * step(0.45, abs(facing.x));
	return vec4(0.0, d.x * -2.6, d.y * -1.7, 1.0) * k;
}

void fragment() {
	vec3 col = slots[slot].rgb;
	float gloss = 0.0;
	float head = mod(lamps.x, 2.0);
	vec3 glow = vec3(0.0);
	if (slot == PAINT || slot == PAINT2) {
		bool box = slot == PAINT2;
		vec2 k = pattern(int(style.x + 0.5), pos, box);
		vec3 base = box ? color_b.rgb : color_a.rgb;
		vec3 second = box ? color_a.rgb : color_b.rgb;
		col = mix(mix(base, second, k.x), color_c.rgb, k.y);
		gloss = style.y;
		if (zone > 0 && zone == int(wear.z + 0.5)) {
			col = odd_color.rgb;
			gloss = 0.05;
		}
		if (wear.y > 0.0) {
			vec4 hit = dent(pos, wear.w, 0.0) + dent(pos, wear.w, 1.0);
			if (hit.w > 0.01) {
				NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(MODEL_NORMAL_MATRIX * hit.xyz, 0.0)).xyz * wear.y);
				col *= clamp(1.0 + 0.5 * hit.y * wear.y - 0.16 * hit.w, 0.45, 1.3);      // oben Schatten, unten Licht
				float scratch = smoothstep(0.55, 0.72, noise(vec3(pos.x, pos.y * 34.0, pos.z * 2.6))) * smoothstep(0.35, 0.8, hit.w);
				col = mix(col, vec3(0.34, 0.34, 0.36), scratch * wear.y * 0.9);
			}
		}
	} else if (slot == RIM_SLOT) {
		col = rim_color.rgb;
		gloss = 0.35;
	} else if (slot == ACCENT) {
		col = color_c.rgb;
	} else if (slot == LIGHT_SLOT) {
		glow = col * (0.35 + 2.6 * head);
	} else if (slot == REAR) {
		glow = col * (0.12 + 0.5 * head + 1.9 * lamps.y);
	} else if (slot == BLINK) {
		glow = col * 2.0 * (pos.x < 0.0 ? lamps.z : lamps.w);
	} else if (slot == SIGN) {
		glow = col * (0.25 + 1.2 * head);
	} else if (slot == LED) {
		glow = col * (0.45 + 1.0 * head);
	} else if (slot == BEACON) {            // die Leuchten einer Seite drehen gegen die der anderen
		float turn = max(0.0, cos(TIME * 7.5 + (pos.x < 0.0 ? 0.0 : PI) + pos.z));
		glow = col * (0.10 + 3.4 * step(1.5, lamps.x) * turn * turn * turn);
	}
	if (hit_count > 0) {                    // Unfallschäden (dents.gdshaderinc)
		vec3 tilted;
		vec4 hurt = dent_look(pos, normalize(facing), tilted);
		if (hurt.w > 0.0) {
			NORMAL = normalize((VIEW_MATRIX * vec4(MODEL_NORMAL_MATRIX * tilted, 0.0)).xyz);
			float painted = slot <= ACCENT ? 1.0 : 0.0;
			col *= 1.0 - 0.22 * hurt.w;
			col = mix(col, vec3(0.30, 0.27, 0.27), hurt.y * painted * 0.85);
			col = mix(col, mix(col * 1.25 + 0.08, vec3(0.42, 0.41, 0.42), painted), hurt.x * mix(0.35, 0.8, painted));
			col = mix(col, vec3(0.46, 0.46, 0.49), hurt.z * painted);
			gloss = mix(gloss, 0.6, hurt.z * painted);
			glow *= 1.0 - smoothstep(0.30, 0.50, hurt.w);           // zerschlagene Leuchte
		}
	}
	// Spritzer: unten dicht, nach oben fleckig. Räder zählen als ganz unten; weiter oben, wo nie etwas
	// hinkommt, wird gar nicht erst gerechnet.
	float up = max(max(pos.y - 0.18, 0.0) / max(zones.y - 0.18, 0.1), 0.12);
	if (wear.x > 0.01 && up * 0.95 < wear.x * 1.35 + 0.45 && slot != LIGHT_SLOT && slot != LED && slot != BEACON) {
		float n = noise(pos * vec3(3.0, 5.0, 3.0) + wear.w * 20.0) * 0.65 + noise(pos * 13.0) * 0.35;
		float film = clamp(wear.x * 1.35 - up * 0.95 + (n - 0.5) * 0.9, 0.0, 1.0) * 0.8 * smoothstep(0.0, 0.45, wear.x) + wear.x * 0.06;
		col = mix(col, mud.rgb, film);
		gloss *= 1.0 - film;
	}
	ALBEDO = col;
	EMISSION = glow;
	ROUGHNESS = mix(0.78, 0.24, gloss);
	SPECULAR = mix(0.3, 0.55, gloss);
	RIM = 0.35;
	RIM_TINT = 0.6;
}
