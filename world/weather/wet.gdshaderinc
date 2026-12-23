// Nässe für alles, was Boden oder Wasser ist. Die Werte setzt WeatherView als globale
// Shader-Parameter; stehen sie auf 0, rechnet hier nichts.

global uniform vec4 weather_ground;                 // Nässe, Pfützen, Regen, Wolkendecke (je 0-1)
global uniform vec4 weather_roof_at;                // Mitte der Dachkarte (x, z), Kantenlänge nah und fern (0 = keine)
global uniform sampler2D weather_roof : filter_linear, repeat_enable;       // Höhe des obersten Dachs, siehe ShelterMap
global uniform sampler2D weather_roof_far : filter_linear, repeat_enable;
global uniform vec4 puddle_eye;                     // Kamera, zu der das Spiegelbild gehört, und seine Stärke (PuddleMirror)
global uniform float puddle_height;                 // Höhe der Spiegelebene
global uniform sampler2D puddle_sharp : filter_linear, repeat_disable;      // Spiegelbild, linear
global uniform sampler2D puddle_soft : filter_linear, repeat_disable;       // dasselbe, senkrecht verwischt
// Wie weit eine Pfütze über oder unter der Ebene liegen darf, wie in PuddlePlane.off_plane()
const float PUDDLE_NEAR = 0.06;
const float PUDDLE_NEAR_PER_M = 0.045;
const float PUDDLE_OUT = 2.2;

// 1 unter freiem Himmel, 0 unter Dach, Brücke oder im Tunnel
float open_sky(vec3 world) {
	vec2 off = abs(world.xz - weather_roof_at.xy);
	float reach = max(off.x, off.y);
	if (reach < weather_roof_at.z * 0.47) {
		return smoothstep(-0.9, -0.35, world.y - textureLod(weather_roof, world.xz / weather_roof_at.z, 0.0).r);
	}
	if (reach < weather_roof_at.w * 0.47) {
		return smoothstep(-2.8, -1.8, world.y - textureLod(weather_roof_far, world.xz / weather_roof_at.w, 0.0).r);
	}
	return 1.0;
}

float drop_hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

// Ringe einschlagender Tropfen als Neigung der Oberfläche. cells = Felder je Meter, px = Bildpunkt in Metern
vec2 rain_rings(vec2 p, float cells, float px) {
	float amount = weather_ground.z;
	float fade = clamp(0.12 / (px * cells) - 0.4, 0.0, 1.0);
	if (amount * fade <= 0.0) {
		return vec2(0.0);
	}
	vec2 lean = vec2(0.0);
	for (int i = 0; i < 2; i++) {
		vec2 q = p * cells * (1.0 + 0.37 * float(i)) + float(i) * 7.3;
		vec2 cell = floor(q);
		float beat = TIME * 1.15 + drop_hash(cell + 3.1);
		vec2 seed = cell + floor(beat) * 17.0;
		vec2 d = fract(q) - 0.5 - (vec2(drop_hash(seed), drop_hash(seed + 5.7)) - 0.5) * 0.4;
		float age = fract(beat);
		float far = length(d);
		float wave = (far - age * 0.3) * 26.0;
		float ring = sin(wave) * exp(-wave * wave * 0.08) * (1.0 - age) * smoothstep(0.0, 0.05, age);
		lean += d / max(far, 0.02) * ring * step(drop_hash(seed + 9.2), 0.25 + 0.75 * amount);
	}
	return lean * fade;
}

// Macht eine Bodenfläche nass. dip = Senke 0-1 (dort bleibt das Wasser stehen), drink = wie viel der
// Grund schluckt (0 Asphalt, 1 Wiese), up = Neigung (1 = eben), px = Bildpunkt in Metern.
// water = Wasserfilm und Pfütze (je 0-1) für water_image(). Rückgabe: Glanz (SPECULAR), 0 = trocken.
float soak(inout vec3 albedo, inout float rough, inout vec2 lean, vec3 world, float dip, float drink, float up, float px, out vec2 water) {
	water = vec2(0.0);
	if (weather_ground.x + weather_ground.y < 0.002) {
		return 0.0;
	}
	float open = open_sky(world);
	if (open <= 0.0) {
		return 0.0;
	}
	// Die Nässe trocknet fleckig ab: Senken bleiben am längsten dunkel
	float film = smoothstep(0.0, 0.45, weather_ground.x * 1.45 - (1.0 - dip) * 0.45 * (1.0 - weather_ground.z)) * open;
	float level = weather_ground.y * mix(1.0, 0.5, drink) * smoothstep(0.985, 0.998, up) * open;
	float edge = 1.0 - level * 0.4;              // bei vollen Pfützen liegt ein Viertel der Straße unter Wasser
	float pool = smoothstep(edge, edge + 0.03, dip) * step(0.02, level) * mix(1.0, 0.7, drink);
	film = max(film, smoothstep(edge - 0.1, edge, dip) * step(0.02, level) * 0.85);

	// Nasser Stein wird dunkler und satter, heller Beton am stärksten
	albedo = mix(albedo, mix(pow(albedo, vec3(1.25)) * 0.62, albedo * 0.74, drink), film);
	rough = mix(rough, mix(0.32, 0.8, drink), film);
	// Pfütze: zur Mitte hin tiefer und dunkler, darin spiegelt der Himmel
	float deep = smoothstep(edge, edge + 0.16, dip) * pool;
	albedo = mix(albedo, albedo * mix(vec3(0.7, 0.74, 0.78), vec3(0.42, 0.46, 0.5), deep), pool);
	rough = mix(rough, 0.07, pool);
	lean = mix(lean * (1.0 - 0.35 * film), rain_rings(world.xz, 3.1, px) * 0.32, pool);
	water = vec2(film * (1.0 - drink) * (1.0 - pool), pool);
	return max(mix(0.42, 0.1, drink) * film, 0.6 * pool);
}

// Was sich im Wasser spiegelt: das Bild der zweiten Kamera (PuddleMirror) anstelle des Himmelsglanzes,
// für RADIANCE. Fresnel rechnet die Engine. Nachgeschlagen wird nach Richtung: Der Sehstrahl prallt vom
// Wasser ab, seine Neigung (Regenringe) verschiebt das Bild. Gilt nur für die Kamera, für die es gemalt
// wurde; Spiegel und andere Kameras sehen weiter den Himmel.
vec4 water_image(vec2 water, vec2 lean, vec3 world, vec3 eye, mat4 view, mat4 proj) {
	if (puddle_eye.w <= 0.0 || water.x + water.y < 0.004 || distance(eye, puddle_eye.xyz) > 0.2) {
		return vec4(0.0);
	}
	vec3 ray = world - eye;
	float far = length(ray);
	// Zu weit über oder unter der Spiegelebene passt das Bild nicht mehr
	float room = PUDDLE_NEAR + PUDDLE_NEAR_PER_M * far;
	float there = puddle_eye.w * (1.0 - smoothstep(room, room * PUDDLE_OUT, abs(world.y - puddle_height)));
	if (there <= 0.0) {
		return vec4(0.0);
	}
	vec3 up = normalize(vec3(lean.x * water.y, 1.0, lean.y * water.y));
	vec3 off = reflect(ray / far, up);
	vec3 at = (view * vec4(off.x, -off.y, off.z, 0.0)).xyz;
	vec2 uv = vec2(0.5) + vec2(-0.5, -0.5) * vec2(at.x * proj[0][0], at.y * abs(proj[1][1])) / max(-at.z, 0.01);
	uv = clamp(uv, vec2(0.002), vec2(0.998));
	vec3 clear = textureLod(puddle_sharp, uv, 0.0).rgb;
	// Nasser Asphalt zieht Lichter senkrecht in die Länge
	vec3 streak = vec3(0.0);
	for (int i = -2; i <= 2; i++) {
		streak += textureLod(puddle_soft, uv + vec2(0.0, float(i) * 0.035), 0.0).rgb * (0.26 - 0.05 * abs(float(i)));
	}
	// Weit weg sind Regenringe kleiner als ein Bildpunkt; sie trüben die Pfütze nur noch
	clear = mix(clear, streak, weather_ground.z * 0.55 * smoothstep(8.0, 45.0, far));
	// Echtes Wasser gibt steil von oben nur 3 % zurück, im Spiel darf man sich darin erkennen
	float facing = 1.0 - clamp(-dot(ray, up) / far, 0.0, 1.0);
	float lift = (0.11 + 0.89 * pow(facing, 3.0)) / (0.058 + 0.942 * pow(facing, 5.0));
	return vec4(mix(streak * 1.5, clear * lift, water.y / (water.x + water.y)), there);
}
