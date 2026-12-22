// Zimmer hinter einer Fensterscheibe. Das Bild eines Zimmers (assets/rooms, build_rooms.py) wird so
// verschoben, dass es wie ein echter Raum mit Tiefe wirkt; davor stehen als Ebenen Bewohner,
// Fensterbank und Vorhang. Licht, Fernseher und Vorhänge folgen der Spieluhr nach den Zeiten in
// window_table (StoryPlan), deshalb kostet kein Fenster Rechenzeit im Skript.
shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx;

#include "life.gdshaderinc"
#include "res://world/power/grid.gdshaderinc"

uniform sampler2D rooms_day : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D rooms_lit : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D rooms_cast : source_color, filter_linear_mipmap, repeat_disable;

const vec2 TILES = vec2(5.0, 4.0);
const vec2 TILE_PX = vec2(560.0, 504.0);
const vec2 CAST = vec2(8.0, 3.0);
const vec3 ROOM = vec3(3.0, 2.7, 3.0);  // Breite, Höhe, Tiefe
const float EYE = 4.0;                  // Abstand der Kamera, mit der die Zimmer aufgenommen sind
const float LIVING = 0.0;               // Zimmer mit dem Fernseher
const vec4 TV = vec4(0.12, 0.58, 1.12, 1.14);
const float SILL = 0.10;                // Tiefe der Ebenen hinter der Scheibe
const float CURTAIN = 0.045;
const float PERSON = 0.95;

varying vec3 at;                        // Punkt auf der Scheibe im System des Wandteils
varying vec3 ray;                       // Blickrichtung dort
varying flat vec4 room;                 // Zimmer, gespiegelt, Fußboden, Maßstab
varying flat vec4 pane;                 // Scheibe: links, unten, rechts, oben
varying flat vec4 cloth;                // Art des Vorhangs, zu wie weit, Ding auf der Fensterbank, Ort
varying flat vec4 cloth_color;          // Farbe, Zufallszahl
varying flat vec4 lights;               // Lampe, Fernseher, Bewohner da, Kachel des Bewohners
varying flat vec4 skin;                 // Farbe, Ort im Zimmer
varying flat vec4 hat;                  // Farbe, Blickrichtung
varying flat vec3 flicker;

void vertex() {
	float index = INSTANCE_CUSTOM.x;
	mat3 turn = mat3(MODEL_MATRIX);
	at = VERTEX;
	ray = VERTEX - (CAMERA_POSITION_WORLD - MODEL_MATRIX[3].xyz) * turn;
	room = table(index, 0);
	pane = table(index, 1);
	vec4 a = table(index, 2);
	vec4 when = table(index, 3);
	vec4 screen = table(index, 4);
	vec4 who = table(index, 5);
	vec4 seen = table(index, 6);
	vec4 extra = table(index, 7);
	float seed = extra.z;
	float upset = extra.w * step(1.5, stage);
	float late = between(hours, 22.0 + seed, 5.0 + seed, 0.02) * upset;       // das Brummen hält sie wach
	lights.x = max(max(between(hours, when.x, when.y, 0.012), between(hours, when.z, when.w, 0.012)), late);
	lights.y = between(hours, screen.x, screen.y, 0.012);
	float power = grid_at(MODEL_MATRIX[3].xz);
	if (power < 0.999) {                                                       // Stromnetz knapp oder Viertel dunkel
		float candle = power < 0.05 && fract(seed * 11.0) < 0.45 ? lights.x * (0.13 + 0.03 * sin(TIME * 7.0 + seed * 40.0) * sin(TIME * 3.1)) : 0.0;
		lights.x = max(lights.x * power, candle);                              // manche zünden eine Kerze an
		lights.y *= step(0.5, power);
	}
	cloth = vec4(a.x, 0.0, a.z, a.w);
	cloth.y = between(hours, screen.z, screen.w, a.x == 9.0 ? 0.09 : 0.02);
	if (a.z >= 3.0 && a.z <= 5.0) {                                            // die Katze ist nicht immer da
		cloth.z = between(hours, seen.z, seen.w, 0.001) > 0.5 ? a.z : -1.0;
	}
	if (upset > 0.5 && a.x < 8.0 && fract(seed * 7.0) < 0.6) {
		cloth.x = 11.0;                                                        // Kissen gegen den Lärm
		cloth.y = 1.0;
	}
	cloth_color = vec4(unpack(a.y), seed);
	// Bewohner: mode 0 steht am Fenster, 1 geht auf und ab, 2 wippt im Takt
	float mode = floor(who.w);
	float tile = who.x;
	float sec = hours * 50.0;                                                  // 20 Echtminuten je Tag
	lights.z = max(between(hours, seen.x, seen.y, 0.004), late * step(0.0, tile));
	float place = (fract(who.w) * 2.0 - 1.0) * 0.55;
	float face = fract(who.w * 13.0) < 0.5 ? 1.0 : -1.0;
	if (late > 0.5) {
		tile = tile == 7.0 ? 7.0 : 5.0;
	} else if (mode == 1.0) {
		float lap = 26.0 + 14.0 * seed;                                        // Sekunden je Hin- und Rückweg
		float t = mod(sec + seed * 100.0, lap) / lap * 2.0;
		face = t < 1.0 ? 1.0 : -1.0;
		float go = t < 1.0 ? t : 2.0 - t;
		place = mix(-6.0, 6.0, go);
		tile = mod(floor(sec * 3.2), 2.0);
	} else if (mode == 2.0) {
		place += 0.06 * sin(sec * 5.0);
	}
	lights.w = tile;
	skin = vec4(unpack(who.y), place);
	hat = vec4(unpack(who.z), face);
	// Fernsehbild: springt alle paar Sekunden, dazwischen leises Flackern
	float cut = floor(sec * 0.55 + seed * 9.0);
	float tone = hash(vec2(cut, seed));
	flicker = mix(vec3(0.35, 0.55, 1.0), mix(vec3(1.0, 0.8, 0.6), vec3(0.5, 0.9, 0.75), hash(vec2(seed, cut))), step(0.6, tone))
			* (0.45 + 0.55 * hash(vec2(cut, 3.0))) * (0.9 + 0.1 * sin(sec * 9.0 + seed));
}

// Bildpunkt des Zimmers zu einem Ort im Raum (d = Tiefe hinter der Scheibe)
vec2 place_on_tile(vec2 p, float d, vec2 margin) {
	float s = EYE / (EYE + d);
	vec2 uv = vec2(p.x * s / ROOM.x + 0.5, 0.5 - (p.y - ROOM.y * 0.5) * s / ROOM.y);
	uv = clamp(uv, margin, 1.0 - margin);
	return (uv + vec2(mod(room.x, TILES.x), floor(room.x / TILES.x))) / TILES;
}

vec4 sprite(float tile, vec2 uv, float lod) {
	if (tile < 0.0 || any(lessThan(uv, vec2(0.004))) || any(greaterThan(uv, vec2(0.996)))) {
		return vec4(0.0);
	}
	uv.y = 1.0 - uv.y;
	return textureLod(rooms_cast, (uv + vec2(mod(tile, CAST.x), floor(tile / CAST.x))) / CAST, lod);
}

// Stoff oder Laden vor dem Zimmer: Farbe und Deckkraft
vec4 drape(vec2 q, out float shine) {
	float style = cloth.x;
	float shut = cloth.y;
	vec2 half_size = (pane.zw - pane.xy) * 0.5;
	vec2 n = (q - pane.xy - half_size) / half_size;                            // -1 bis 1
	float up = n.y * 0.5 + 0.5;
	float soft = fwidth(q.x) * 1.5 + 0.001;
	float near = 1.0 - smoothstep(0.004, 0.016, fwidth(q.x));
	vec3 c = cloth_color.rgb;
	shine = 0.55;
	if (style == 1.0) {                                                        // Vorhang links und rechts
		float edge = mix(0.64 + 0.07 * sin(up * 4.0 + cloth_color.a * 9.0), -0.02, shut);
		float fold = 0.5 + 0.5 * sin(q.x * mix(85.0, 48.0, shut) + sin(up * 5.0) * 0.6);
		return vec4(c * mix(0.62, 1.0, mix(0.5, fold, near)), smoothstep(edge - soft * 2.0, edge + soft * 2.0, abs(n.x)));
	}
	if (style == 2.0) {                                                        // Scheibengardine und Schabracke
		float hem = 0.5 + 0.012 * sin(q.x * 40.0);
		float fold = 0.5 + 0.5 * sin(q.x * 60.0);
		float a = max(1.0 - smoothstep(hem - 0.01, hem + 0.01, up), smoothstep(0.85, 0.87, up + 0.02 * abs(sin(q.x * 14.0))));
		return vec4(c * mix(0.75, 1.0, mix(0.5, fold, near)), a * mix(0.92, 1.0, shut));
	}
	if (style == 3.0) {                                                        // Spitze
		vec2 g = fract(q * 14.0 + vec2(0.5 * mod(floor(q.y * 14.0), 2.0), 0.0)) - 0.5;
		float dots = mix(0.5, smoothstep(0.3, 0.22, length(g)), near);
		return vec4(c, mix(0.34 + 0.3 * dots, 0.93, shut) * smoothstep(0.0, 0.03, up - 0.04 * abs(sin(q.x * 17.0))));
	}
	if (style == 4.0) {                                                        // Rollo
		float hem = mix(0.78 - 0.25 * cloth_color.a, 0.02, shut);
		float bar = smoothstep(hem + 0.035, hem + 0.03, up);
		return vec4(c * mix(1.0, 0.7, bar), smoothstep(hem - 0.004, hem + 0.004, up));
	}
	if (style == 5.0) {                                                        // Jalousie
		float slat = fract(q.y * 20.0);
		float line = mix(0.5, smoothstep(0.0, 0.12, slat) * (1.0 - smoothstep(0.86, 1.0, slat)), near);
		float open = smoothstep(0.42, 0.5, slat) * (1.0 - smoothstep(0.9, 1.0, slat));
		return vec4(c * (0.7 + 0.3 * line), mix(1.0 - 0.9 * mix(0.45, open, near), 1.0, shut));
	}
	if (style == 6.0) {                                                        // Alufolie, zerknittert
		float crumple = noise(q * 17.0 + cloth_color.a * 40.0) * 0.6 + noise(q * 41.0) * 0.4;
		shine = 0.0;
		return vec4(vec3(0.5 + 0.42 * smoothstep(0.35, 0.7, crumple)), smoothstep(1.01, 0.97, max(abs(n.x), abs(n.y)) + 0.05 * noise(q * 6.0)));
	}
	if (style == 7.0) {                                                        // Folie mit Klebeband
		float tape = max(step(0.86, abs(n.x)) * step(abs(abs(n.y) - 0.45), 0.09), step(0.9, abs(n.y)) * step(abs(abs(n.x) - 0.4), 0.16));
		float wrinkle = noise(vec2(q.x * 5.0 + q.y * 9.0, q.y * 3.0));
		shine = 0.9;
		return vec4(mix(vec3(0.62, 0.66, 0.68) * (0.75 + 0.4 * wrinkle), c, tape), max(tape, 0.42 + 0.25 * wrinkle));
	}
	if (style == 8.0) {                                                        // Bretter
		shine = 0.0;
		vec2 r = vec2(q.x - pane.x - half_size.x, q.y - pane.y - half_size.y);
		float a = 0.0;
		vec3 wood = c;
		for (int i = 0; i < 3; i++) {
			float k = float(i) - 1.0;
			float y = r.y + k * 0.36 + r.x * (0.12 * k + 0.05);
			float plank = smoothstep(0.125, 0.12, abs(y));
			wood = mix(wood, c * (0.8 + 0.12 * k + 0.14 * noise(vec2(r.x * 3.0, y * 40.0 + k * 9.0))), plank);
			a = max(a, plank);
		}
		return vec4(wood, a);
	}
	if (style == 9.0) {                                                        // Rollladen, fährt von oben herab
		float hem = 1.0 - shut * 1.02;
		float slat = fract((q.y - pane.y - hem * half_size.y * 2.0) * 18.0);
		shine = 0.0;
		return vec4(c * mix(0.86, 0.7 + 0.3 * smoothstep(0.0, 0.25, slat), near), smoothstep(hem - 0.004, hem + 0.004, up));
	}
	if (style == 10.0) {                                                       // Kinderbilder an der Scheibe
		float a = 0.0;
		vec3 paper = vec3(0.0);
		shine = 0.8;
		for (int i = 0; i < 3; i++) {
			float k = float(i);
			vec2 o = q - pane.xy - half_size * (vec2(0.42 + 0.58 * k, 0.5 + 0.75 * fract(cloth_color.a * 5.0 + k * 0.63)));
			o = mat2(vec2(0.98, 0.17 * (k - 1.0)), vec2(-0.17 * (k - 1.0), 0.98)) * o;
			float sheet = step(abs(o.x), 0.13) * step(abs(o.y), 0.1);
			vec3 ink = 0.5 + 0.5 * cos(6.28 * (vec3(0.0, 0.33, 0.67) + k * 0.31 + cloth_color.a));
			float sun = smoothstep(0.036, 0.03, length(o - vec2(-0.06, 0.03)));
			float house = step(abs(o.x - 0.045), 0.042) * step(abs(o.y + 0.03), 0.034);
			float ground = step(o.y, -0.07);
			paper = mix(paper, mix(mix(mix(vec3(0.86, 0.84, 0.78), vec3(0.9, 0.6, 0.05), sun), ink * 0.7, house), vec3(0.15, 0.42, 0.1), ground), sheet);
			a = max(a, sheet);
		}
		return vec4(paper, a);
	}
	if (style == 11.0) {                                                       // Kissen und Matratzen gegen den Lärm
		vec2 g = vec2(q.x * 2.4, q.y * 3.1);
		float row = floor(g.y);
		g.x += 0.5 * mod(row, 2.0);
		vec2 h = abs(fract(g) - 0.5) * 2.0;
		float puff = (1.0 - pow(h.x, 5.0)) * (1.0 - pow(h.y, 4.0));
		float pick = hash(vec2(floor(g.x), row) + cloth_color.a);
		shine = 0.1;
		return vec4(mix(mix(c, vec3(0.75, 0.72, 0.66), step(0.4, pick)), vec3(0.25, 0.34, 0.5), step(0.75, pick)) * (0.25 + 0.75 * puff), 1.0);
	}
	return vec4(0.0);
}

void fragment() {
	vec3 v = normalize(ray);
	vec2 slope = v.xy / max(-v.z, 0.04);                                       // seitlicher Weg je Meter Tiefe
	float side = room.y > 0.5 ? -1.0 : 1.0;
	float scale = room.w;
	vec2 p = vec2(at.x * side, at.y - room.z) / scale;
	vec2 go = vec2(slope.x * side, slope.y);
	float pixel = max(length(dFdx(at.xy)), length(dFdy(at.xy)));               // Meter je Bildpunkt
	float lod = clamp(log2(pixel / scale * TILE_PX.x / ROOM.x), 0.0, 6.0);
	vec2 margin = exp2(lod) * 0.75 / TILE_PX;

	// Bis zur Wand, dann das Relief der Möbel absuchen
	vec2 wall = (vec2(go.x > 0.0 ? ROOM.x * 0.5 : -ROOM.x * 0.5, go.y > 0.0 ? ROOM.y : 0.0) - p) / (abs(go) + 1.0e-4) * sign(go);
	float far = min(min(abs(wall.x), abs(wall.y)), ROOM.z);
	float d = far;
	if (lod < 4.0) {
		const int STEPS = 9;
		float before = 0.0;
		float above = 0.0;
		for (int i = 1; i <= STEPS; i++) {
			float t = far * float(i) / float(STEPS);
			float gap = t - textureLod(rooms_day, place_on_tile(p + go * t, t, margin), lod).a * ROOM.z;
			if (gap > 0.0) {
				d = mix(before, t, above / max(above + gap, 1.0e-3));
				break;
			}
			before = t;
			above = -gap;
		}
	}
	vec2 spot = p + go * d;
	vec2 uv = place_on_tile(spot, d, margin);
	vec3 plain = textureLod(rooms_day, uv, lod).rgb;
	float on = lights.x;
	float sun = 0.010 + 0.30 * daylight;
	vec3 inside = plain * sun + textureLod(rooms_lit, uv, lod).rgb * on * 1.15;
	vec3 lamp = vec3(1.0, 0.76, 0.5) * on * 0.5 + vec3(sun);

	// Fernseher: Bild an der Wand, Schein im Zimmer
	if (lights.y > 0.0) {
		vec3 beam = flicker * lights.y;
		if (room.x == LIVING) {
			inside += plain * beam * 0.55 / (0.5 + 0.5 * dot(spot - vec2(0.62, 0.86), spot - vec2(0.62, 0.86)));
			float face = step(TV.x, spot.x) * step(TV.y, spot.y) * step(spot.x, TV.z) * step(spot.y, TV.w) * step(2.55, d);
			float bars = 0.6 + 0.4 * step(0.5, fract(spot.x * 2.3 + floor(hours * 25.0) * 0.37)) * step(spot.y, 0.95);
			inside = mix(inside, beam * bars * 1.6, face);
		} else {
			inside += plain * beam * 0.4;
		}
		lamp += beam * 0.4;
	}

	// Bewohner
	float person = 0.0;
	if (lights.z > 0.0) {
		vec2 q = p + go * PERSON;
		vec2 uv2 = vec2((q.x - skin.a * side) * side * hat.a * 0.5 + 0.5, q.y * 0.5);
		if (PERSON < far + 0.02) {
			vec4 s = sprite(lights.w, uv2, max(lod - 1.0, 0.0));
			vec3 body = vec3(s.g) + max(s.r - s.g, 0.0) * skin.rgb + max(s.b - s.g, 0.0) * hat.rgb;
			person = s.a * lights.z;
			inside = mix(inside, body * lamp * 1.25, person);
		}
	}

	// Fensterbank: Dinge und Katze stehen im Tageslicht und vor dem hellen Zimmer
	vec3 surface = vec3(0.008);
	vec2 low = at.xy + slope * SILL;
	vec4 thing = sprite(cloth.z < 0.0 ? -1.0 : cloth.z + 8.0, vec2((low.x - cloth.a) / 0.6 + 0.5, (low.y - pane.y) / 0.6), max(lod - 1.5, 0.0));
	inside = mix(inside, thing.rgb * (lamp * 0.55), thing.a);
	surface = mix(surface, thing.rgb * 0.55, thing.a);

	// Vorhang; abends scheint das Zimmer hindurch, und wer dahinter steht, wirft einen Schatten
	float through;
	float outside = step(5.5, cloth.x) * step(cloth.x, 9.5) * (1.0 - step(6.5, cloth.x) * step(cloth.x, 7.5));
	vec4 c = drape(at.xy + slope * CURTAIN * (1.0 - outside), through);
	vec3 glow = c.rgb * (vec3(1.0, 0.74, 0.46) * on * 0.62 + flicker * lights.y * 0.3 + vec3(sun * 0.22)) * through * (1.0 - 0.72 * person);
	inside = mix(inside, glow, c.a);
	surface = mix(surface, c.rgb * 0.8, c.a);

	float hard = c.a * outside;                                                // Läden, Folie und Bretter spiegeln nicht wie Glas
	ALBEDO = surface;
	EMISSION = inside;
	ROUGHNESS = mix(0.07, cloth.x == 6.0 ? 0.3 : 0.75, hard);
	METALLIC = cloth.x == 6.0 ? hard * 0.7 : 0.0;
	SPECULAR = mix(0.5, 0.35, hard);
}
