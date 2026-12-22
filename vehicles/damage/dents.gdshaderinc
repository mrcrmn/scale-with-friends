// Dellen, Kratzer und Schrammen aus der Trefferliste eines Autos (car_damage.gd). Alle Orte sind am
// Fahrzeug gemessen (Meter, -Z vorn). dent_push() drückt im vertex() das Blech ein, dent_look() rechnet
// im fragment() die Neigung derselben Form genau aus: Falten und Kratzer sind deshalb viel feiner als
// das Netz. Ohne Treffer kostet beides nur den Vergleich mit hit_count.

const int MAX_HITS = 10;                    // CarDamage.MAX
uniform int hit_count = 0;
uniform vec4 hit_at[MAX_HITS];              // Ort, Stärke 0..1
uniform vec4 hit_dir[MAX_HITS];             // wohin das Blech gedrückt wird, Zufallszahl

float dent_hash(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1130, 0.0973));
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

float dent_noise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	vec4 a = vec4(dent_hash(i), dent_hash(i + vec3(1.0, 0.0, 0.0)), dent_hash(i + vec3(0.0, 1.0, 0.0)), dent_hash(i + vec3(1.0, 1.0, 0.0)));
	vec4 b = vec4(dent_hash(i + vec3(0.0, 0.0, 1.0)), dent_hash(i + vec3(1.0, 0.0, 1.0)), dent_hash(i + vec3(0.0, 1.0, 1.0)), dent_hash(i + vec3(1.0)));
	vec4 m = mix(a, b, f.z);
	return mix(mix(m.x, m.y, f.x), mix(m.z, m.w, f.x), f.y);
}

/// Maße wie CarDamage.RADIUS und DEPTH
float dent_radius(float power) {
	return mix(0.24, 0.82, power);
}

float dent_depth(float power) {
	return mix(0.012, 0.23, power);
}

/// Dellen sind breiter als hoch (CarDamage._stretch)
vec3 dent_stretch(vec3 dir) {
	return vec3(mix(0.78, 1.0, abs(dir.x)), 1.12, mix(0.78, 1.0, abs(dir.z)));
}

/// Tiefe der Delle i an der Stelle p in w, ihre Steigung in xyz: eine weiche Mulde, durchzogen von
/// Knautschfalten mit scharfen Graten. near: 1 in der Mitte, 0 am Rand.
vec4 dent_shape(int i, vec3 p, out float near) {
	vec3 k = dent_stretch(hit_dir[i].xyz);
	vec3 d = (p - hit_at[i].xyz) * k;
	float power = hit_at[i].w;
	float r = dent_radius(power);
	float q = dot(d, d) / (r * r);
	near = max(1.0 - q, 0.0);
	if (q >= 1.0) {
		return vec4(0.0);
	}
	float f = near * near;
	vec3 slope = -4.0 * near * d / (r * r);
	float turn = hit_dir[i].w * TAU;
	vec3 one = normalize(cross(hit_dir[i].xyz, vec3(sin(turn), 0.35, cos(turn)))) * mix(15.0, 7.5, power);
	vec3 two = normalize(cross(hit_dir[i].xyz, one)) * mix(11.0, 6.0, power) + one * 0.35;
	// Falten sind krumm: Jede schlängelt sich entlang der anderen
	float la = dot(d, two) * 1.15 + turn * 2.3;
	float lb = dot(d, one) * 0.95 + turn * 3.1;
	float a = dot(d, one) + turn + 0.62 * sin(la);
	float b = dot(d, two) + turn * 1.7 + 0.62 * sin(lb);
	vec3 da = one + two * (0.713 * cos(la));
	vec3 db = two + one * (0.589 * cos(lb));
	float amount = 0.10 + 0.26 * power;
	float fold = 1.0 - amount * (abs(sin(a)) + 0.7 * abs(sin(b)));
	vec3 fold_slope = -amount * (da * cos(a) * sign(sin(a)) + 0.7 * db * cos(b) * sign(sin(b)));
	float deep = dent_depth(power);
	return vec4((slope * fold + f * fold_slope) * k, f * fold) * deep;
}

/// Verschiebung des Blechs an der Stelle p.
vec3 dent_push(vec3 p) {
	vec3 sum = vec3(0.0);
	for (int i = 0; i < min(hit_count, MAX_HITS); i++) {
		float near;
		sum += hit_dir[i].xyz * dent_shape(i, p, near).w;
	}
	return sum;
}

/// Aussehen an der Stelle p mit der Normale n (beides am Fahrzeug, unverbeult). tilted: neue Normale.
/// Ergebnis: x Kratzer, y Grundierung, z blankes Blech, w wie stark es hier getroffen ist (alles 0..1).
vec4 dent_look(vec3 p, vec3 n, out vec3 tilted) {
	tilted = n;
	float hurt = 0.0;
	float crease = 0.0;
	vec3 along = vec3(0.0, 0.0, 1.0);
	float strongest = 0.0;
	for (int i = 0; i < min(hit_count, MAX_HITS); i++) {
		float near;
		vec3 dir = hit_dir[i].xyz;
		vec4 shape = dent_shape(i, p, near);
		if (near <= 0.0) {
			continue;
		}
		tilted += n * dot(dir, shape.xyz) - shape.xyz * dot(dir, n);
		// Nur die getroffene Seite verliert Lack, nicht das Blech dahinter
		float facing = smoothstep(0.05, 0.5, -dot(dir, n));
		float k = smoothstep(0.0, 0.85, near) * mix(0.42, 1.0, hit_at[i].w) * mix(0.25, 1.0, facing);
		hurt = max(hurt, k);
		crease = max(crease, near * hit_at[i].w);
		if (k > strongest) {
			strongest = k;
			// Geschrammt wird quer zum Stoß, meist waagerecht
			along = normalize(vec3(-dir.z, 0.06 * sin(hit_dir[i].w * 40.0), dir.x) + vec3(0.0, 0.0, 0.001));
		}
	}
	tilted = normalize(tilted);
	if (hurt <= 0.0) {
		return vec4(0.0);
	}
	float s = dot(p, along);
	vec3 cross_way = p - along * s;
	float fine = dent_noise(cross_way * 150.0 + along * s * 2.6);
	float wide = dent_noise(cross_way * 42.0 + along * s * 1.9 + 7.0);
	float scratch = smoothstep(0.0, 0.10, fine * 0.55 + wide * 0.45 - mix(0.92, 0.50, hurt));
	float blotch = dent_noise(p * 13.0) * 0.6 + dent_noise(p * 37.0) * 0.4;
	float primer = smoothstep(0.0, 0.05, blotch - mix(1.02, 0.50, hurt * hurt));
	float bare = smoothstep(0.0, 0.05, blotch - mix(1.12, 0.60, hurt * hurt));
	return vec4(scratch * (1.0 - bare * 0.5), primer, bare, max(hurt * 0.6, crease));
}
