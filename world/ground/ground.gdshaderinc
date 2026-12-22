// Gemeinsames für alles, was Boden ist (terrain, paved, marks): Rauschbilder, natürlicher Grund und
// Beläge. Gelände und Straßenmeshes rechnen die Wiese mit derselben Funktion; deshalb sieht man nicht,
// wo ein Band endet und das Gelände anfängt.

#include "res://world/wind.gdshaderinc"

uniform sampler2D noise_tex : filter_linear_mipmap_anisotropic, repeat_enable;    // siehe tools/build_ground_textures.gd
uniform sampler2D stone_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D litter_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D valley_color : source_color, filter_linear, repeat_disable;     // Farbkarte des Geländes
uniform sampler2D valley_mask : filter_linear, repeat_disable;                    // R Erde, G Laub, B gepflegter Rasen, 1 - A Hof
uniform vec3 soil = vec3(0.2, 0.12, 0.06);
uniform vec3 pebble = vec3(0.45, 0.4, 0.33);
uniform vec3 yard = vec3(0.4, 0.36, 0.28);          // Beton der Höfe
uniform vec3 plaza = vec3(0.55, 0.5, 0.42);         // Platten der Plätze

const float VALLEY = 2048.0;                        // Kantenlänge der Karte
const mat2 TILT = mat2(vec2(0.829, 0.559), vec2(-0.559, 0.829));

struct Noise {
	vec4 wide;                                      // Flecken von Metern
	vec4 near;                                      // Flecken von Dezimetern
};

struct Look {
	vec3 albedo;
	float rough;
	vec2 lean;                                      // Neigung der Oberfläche in x und z
};

float hash12(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

Noise sample_noise(vec2 p) {
	Noise n;
	n.wide = texture(noise_tex, p * 0.0273);
	n.near = texture(noise_tex, TILT * p * 0.193);
	return n;
}

// Glanz nach Rauheit: Wiese und Schotter spiegeln fast nichts, sonst liegt bei tiefer Sonne ein grauer
// Schleier darüber
float shine(float rough) {
	return mix(0.35, 0.03, smoothstep(0.6, 0.94, rough));
}

// Loser Grund aus Körnern: Schotter, Erde. amount = Anteil der Steine.
Look loose(vec2 p, Noise n, vec3 dirt, vec3 light, vec3 dark, float amount, float relief) {
	vec4 a = texture(stone_tex, p * 0.63);
	vec4 b = texture(stone_tex, TILT * p * 0.27 + 0.37);
	float big = step(0.72, b.a) * b.b;              // einzelne größere Steine
	vec4 st = mix(a, b, big);
	float here = smoothstep(1.0 - amount - 0.12, 1.0 - amount + 0.12, st.a * 0.7 + n.near.r * 0.5 - 0.1);
	Look o;
	vec3 grain = mix(dark, light, fract(st.a * 7.3));
	o.albedo = mix(dirt * (0.82 + 0.36 * n.near.g), grain, here * (0.35 + 0.65 * st.b));
	o.rough = 0.96;
	o.lean = (st.rg - 0.5) * relief * here * 1.6;
	return o;
}

// Betonierter Hof oder Platz mit Platten: große Felder mit Fugen, Flecken, Rissen und Grasnarben.
vec3 slabs(vec2 p, Noise n, vec3 ground, bool square, float px) {
	vec2 cell = square ? vec2(1.0, 0.7) : vec2(4.2, 4.2);
	vec2 q = (p + (n.near.ra - 0.5) * 0.02) / cell;
	float row = floor(q.y);
	q.x += square ? 0.5 * mod(row, 2.0) : 0.0;
	float tone = hash12(vec2(floor(q.x), row));
	vec2 d = (0.5 - abs(fract(q) - 0.5)) * cell;
	float gap = min(d.x, d.y);
	float fine = clamp(cell.y / (px * 4.0) - 0.4, 0.0, 1.0);
	// Von weitem deckt eine Fuge nur einen Teil des Bildpunkts, sonst läge aus der Luft ein Gitter im Hof
	float far = clamp(0.045 / (0.02 + px), 0.12, 1.0);
	float joint = (1.0 - smoothstep(0.012, 0.02 + px, gap)) * fine * far * mix(0.55, 1.0, smoothstep(0.35, 0.6, n.wide.g));
	vec3 c = (square ? plaza : yard) * (0.86 + 0.2 * tone * fine * mix(0.45, 1.0, far) + 0.24 * (n.wide.r - 0.5) + 0.16 * (n.near.g - 0.5));
	c *= 1.0 - 0.16 * smoothstep(0.5, 0.75, n.wide.a);      // alte Flecken
	float tired = smoothstep(0.5, 0.7, n.wide.a) * (square ? 0.0 : 1.0);
	float crack = (1.0 - smoothstep(0.0, 0.035 + px * 0.5, texture(noise_tex, p * 0.17).b)) * tired;
	vec3 weed = mix(soil, ground * 0.8, smoothstep(0.4, 0.62, n.near.a));
	return mix(c, mix(c * 0.5, weed, smoothstep(0.42, 0.6, n.wide.r)), max(joint, crack * 0.8) * 0.85);
}

// Wiese, Sand, Fels: die Farbkarte des Geländes, darüber Flecken, Grasstriche, Erde und Laub.
Look natural(vec2 p, Noise n) {
	vec2 at = p / VALLEY + 0.5;
	vec3 c = texture(valley_color, at).rgb;
	bool warm = c.b < c.r * 0.76;
	vec4 mask = texture(valley_mask, at + (n.near.ra - 0.5) * 0.0011 + (n.wide.ra - 0.5) * 0.0016);
	float px = length(fwidth(p));
	float firm = 1.0 - mask.a;
	mask *= mask.a;
	float green = clamp((c.g / max(c.r, 0.001) - 1.03) * 6.0, 0.0, 1.0);

	// Große Flecken in zwei Maßen, die sich nie gemeinsam wiederholen
	vec4 far = texture(noise_tex, TILT * p * 0.00317);
	float dry = far.r * 0.5 + n.wide.r * 0.35 + n.near.a * 0.15;
	float lush = smoothstep(0.52, 0.72, dry);
	float straw = smoothstep(0.47, 0.27, dry);
	float lawn = mask.b;
	vec3 tint = mix(vec3(1.0), vec3(0.74, 0.9, 0.7), lush * 0.85);
	tint = mix(tint, vec3(1.32, 1.1, 0.78), straw * mix(0.75, 0.3, lawn));
	c *= mix(vec3(0.9 + 0.2 * n.wide.a), tint, green);

	// Rings um befestigte Höfe liegt Schotter und Staub
	c = mix(c, mix(soil, pebble, 0.5) * (0.85 + 0.3 * n.near.g), smoothstep(0.02, 0.2, firm) * (1.0 - green));

	// Grasstriche: nah einzelne Halme, weiter weg Büschel; in der Ferne mitteln sie sich weg
	float s1 = texture(litter_tex, p * 0.71).a;
	float s2 = texture(litter_tex, TILT * p * 0.21).a;
	float strokes = (s1 - 0.47) * 0.75 + (s2 - 0.47) * 0.7;
	// Ausgetretenes: erst wird das Gras struppig und gelb, dann schaut die Erde heraus
	float bare = mask.r + (n.near.r - 0.5) * 0.6 + (n.near.g - 0.5) * 0.2 + (s1 - 0.5) * 0.3;
	c = mix(c, c * vec3(1.28, 1.02, 0.72), smoothstep(0.12, 0.45, bare) * green * 0.8);
	Look o;
	o.albedo = c * (1.0 + strokes * mix(0.25, 1.0, green)) + c * vec3(0.3, 0.22, 0.0) * max(s1 - 0.72, 0.0) * green;
	o.rough = 0.95;
	o.lean = vec2(s1 - s2, s2 - 0.5) * 0.12 * green;
	o.albedo *= 1.0 + wind_sheen(p, 0.2) * green * (1.0 - 0.5 * lawn);              // Böen laufen als Wellen durch die Wiese

	// Erde: kahle Stellen und was ausgetreten ist
	bare = smoothstep(0.42, 0.72, bare);
	if (bare > 0.004) {
		Look e = loose(p, n, soil, pebble, pebble * 0.7, 0.22, 0.4);
		o.albedo = mix(o.albedo, e.albedo * 1.05, bare);
		o.lean = mix(o.lean, e.lean, bare);
	}
	// Laub und Nadeln unter Bäumen: einzelne Blätter, nach außen immer weniger
	if (mask.g > 0.02) {
		vec4 l1 = texture(litter_tex, p * 0.43 + 0.21);
		vec4 l2 = texture(litter_tex, TILT * p.yx * 0.52);
		vec4 l = l1.b < l2.b ? l1 : l2;
		float lies = 1.0 - smoothstep(mask.g * 0.9 - 0.03, mask.g * 0.9 + 0.03, l.b);
		vec3 leaf = mix(vec3(0.23, 0.12, 0.045), vec3(0.32, 0.22, 0.075), l.r);
		leaf = mix(leaf, vec3(0.15, 0.17, 0.05), step(0.74, l.r));
		o.albedo = mix(o.albedo * (1.0 - 0.3 * mask.g), leaf * (0.45 + 0.75 * l.g), lies * 0.92);
	}
	// Befestigte Höfe und Plätze, am Rand ausgebrochen
	float paved = smoothstep(0.42, 0.6, firm + (n.near.r - 0.5) * 0.5 + (n.near.g - 0.5) * 0.2);
	if (paved > 0.004) {
		bool square = green < 0.5 && warm;   // warme Farbe auf der Karte = Marktplatz
		o.albedo = mix(o.albedo, slabs(p, n, o.albedo, square, px), paved);
		o.rough = mix(o.rough, 0.88, paved);
		o.lean *= 1.0 - paved;
	}
	return o;
}
