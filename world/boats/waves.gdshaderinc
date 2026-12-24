// Wellen auf See, Fluss und Hafenbecken: dieselbe Rechnung wie Waves (waves.gd), damit Boote genau auf
// dem Wasser liegen, das man sieht. test_waves.gd vergleicht die Zahlen in beiden Dateien.
global uniform vec4 water_sea;          // Uhr (s, läuft alle 600 s um), Wellenhöhe Hs (m), frei, frei

const int SEA_COUNT = 5;
// Richtung x, Richtung z, Wellenzahl (1/m), Kreisfrequenz (1/s)
const vec4 SEA_WAVE[5] = {
	vec4(0.8716, 0.4902, 0.36960, 1.90590),
	vec4(0.5394, 0.8420, 0.55603, 2.33525),
	vec4(0.9956, 0.0933, 0.84908, 2.89027),
	vec4(0.0984, 0.9951, 1.23200, 3.47670),
	vec4(0.9529, -0.3031, 1.74533, 4.13643) };
// Höhe als Anteil von Hs, Phase
const vec2 SEA_SHAPE[5] = {
	vec2(0.2408, 0.0), vec2(0.1950, 1.9), vec2(0.1376, 4.1), vec2(0.0860, 2.7), vec2(0.0516, 5.3) };

const vec2 SEA_LAKE = vec2(540.0, 420.0);
const vec2 SEA_LAKE_R = vec2(190.0, 150.0);

// Wie offen das Wasser liegt: 1 mitten auf dem See, am Ufer und im Fluss ruhiger, hinter der Mole fast glatt
float sea_open(vec2 p) {
	float e = length((p - SEA_LAKE) / SEA_LAKE_R);
	return mix(0.32, 1.0, 1.0 - smoothstep(0.45, 1.05, e)) * (1.0 - 0.45 * smoothstep(505.0, 545.0, p.y) * smoothstep(440.0, 470.0, p.x));
}

// Steigung in x und z, dazu die Höhe (m). keep: Anteil je Welle, damit kurze in der Ferne wegbleiben
vec3 sea_wave(vec2 p, float[5] keep) {
	vec3 sum = vec3(0.0);
	float amp = water_sea.y * sea_open(p);
	for (int i = 0; i < SEA_COUNT; i++) {
		float a = amp * SEA_SHAPE[i].x * keep[i];
		float at = SEA_WAVE[i].z * dot(SEA_WAVE[i].xy, p) - SEA_WAVE[i].w * water_sea.x + SEA_SHAPE[i].y;
		sum += vec3(SEA_WAVE[i].xy * (a * SEA_WAVE[i].z * cos(at)), a * sin(at));
	}
	return sum;
}
