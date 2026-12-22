// Wind für alles, was wächst: Böen laufen als Wellen quer zu ihrer Front über das Land, dazu zittert nah
// das Laub. Die Verschiebung hängt nur vom Ort ab: Ecken, die aufeinander liegen, bleiben zusammen, auch wo
// zwei Netze aneinanderstoßen. Wie weit sich was biegt, sagt PlantWind, je Ecke im UV2 oder je Material.
global uniform vec4 weather_wind;                   // Stärke (1 = normales Wetter), Zusatzzeit, Neigung in Windrichtung, frei

const vec2 WIND_TO = vec2(0.8716, 0.4902);          // dorthin weht es, wie Rain.WIND
const float WIND_SPEED = 5.0;                       // m/s, so schnell ziehen die Böen
const float FLUTTER_NEAR = 38.0;                    // bis hier zittert das Laub voll …
const float FLUTTER_FAR = 60.0;                     // … ab hier gar nicht mehr

float wind_time() {
	return TIME + weather_wind.y;
}

// Wie stark es an dieser Stelle gerade bläst (0-1)
float wind_gust(vec2 at) {
	float along = dot(at, WIND_TO) - wind_time() * WIND_SPEED;
	float across = dot(at, vec2(-WIND_TO.y, WIND_TO.x));
	float bent = along + 2.6 * sin(across * 0.11 + along * 0.04);                // Fronten sind nie gerade
	float front = 0.5 + 0.5 * sin(bent * 0.33);                                 // alle 19 m
	float group = 0.5 + 0.5 * sin(along * 0.061 + across * 0.045 + 1.6 * sin(across * 0.023));
	float small = 0.5 + 0.5 * sin(bent * 0.87 + across * 0.29);
	return front * front * mix(0.4, 1.0, group) * 0.82 + small * 0.18;
}

// Gras, das eine Böe umlegt, zeigt seine helle Seite: Daran sieht man die Wellen über die Wiese ziehen.
// Rückgabe: Anteil, um den es heller (oder zwischen den Böen dunkler) wird
float wind_sheen(vec2 at, float amount) {
	return amount * min(weather_wind.x, 2.2) * (wind_gust(at) - 0.33);
}

// Feines Zittern in Metern je Meter Ausschlag: benachbarte Ecken gegeneinander
vec3 wind_tremble(vec3 at) {
	float t = wind_time();
	return vec3(sin(at.x * 5.3 + at.y * 7.1 + at.z * 2.9 + t * 8.3),
			0.7 * sin(at.y * 4.7 + at.z * 6.7 - at.x * 3.7 + t * 10.1),
			sin(at.z * 5.9 + at.x * 4.3 - at.y * 6.1 + t * 7.3));
}

// 1 nah bis 0 in der Ferne. eye = Kamera des Hauptbildes, damit der Schatten dasselbe rechnet
float wind_near(vec3 at, vec3 eye) {
	return 1.0 - smoothstep(FLUTTER_NEAR, FLUTTER_FAR, distance(at, eye));
}

// Verschiebung in der Welt. at = Ort der Ecke, bend = Ausschlag in Metern bei normalem Wind,
// flutter = Zittern in Metern (schon mit wind_near gewichtet)
vec3 wind_push(vec3 at, float bend, float flutter) {
	float gust = wind_gust(at.xz);
	float along = dot(at.xz, WIND_TO);
	float rock = sin(wind_time() * 2.7 - along * 0.55);                          // zurückfedern
	float push = weather_wind.x * (0.1 + gust + 0.17 * rock) + weather_wind.z;
	float side = weather_wind.x * 0.16 * sin(wind_time() * 1.9 + along * 0.4);
	vec2 to = (WIND_TO * push + vec2(-WIND_TO.y, WIND_TO.x) * side) * bend;
	return vec3(to.x, 0.0, to.y) + wind_tremble(at) * flutter * min(weather_wind.x, 2.0) * (0.45 + 0.75 * gust);
}

// Kletterpflanzen: nur an der Wand entlang. code = UV2.x < 0, siehe PlantWind.climb()
vec3 wind_climb(vec3 at, float code, float flutter) {
	float yaw = -code - 1.0;
	vec3 shake = wind_tremble(at);
	float slide = shake.x + 0.9 * (wind_gust(at.xz) * 2.0 - 0.6);
	return vec3(cos(yaw) * slide, 0.6 * shake.y, sin(yaw) * slide) * flutter * min(weather_wind.x, 2.2);
}
