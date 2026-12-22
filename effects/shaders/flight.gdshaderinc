// Flugbahn der Effektteilchen. Jedes Teilchen trägt seine Startwerte in der Instanz-Matrix
// (32 Bit genau) und rechnet daraus selbst, wo es gerade ist; die CPU fasst es nie wieder an.
//   Spalte 0: Startgeschwindigkeit   Spalte 1: Geburt, Lebensdauer, Größe
//   Spalte 2: Zufall 0..1, Schwerkraft, Bodenhöhe   Spalte 3: Startpunkt (Weltkoordinaten)

uniform float clock;
uniform float drag : hint_range(0.0, 20.0) = 0.0;     // Luftwiderstand je Sekunde
uniform float bounce : hint_range(0.0, 1.0) = 0.0;    // Rückprall; 0 = bleibt liegen bzw. schwebt

const float TURN = 6.28318531;

struct Flight {
	vec3 pos;
	vec3 vel;
	float age;      // Sekunden seit der Geburt
	float part;     // 0..1 Anteil der Lebensdauer
	float size;
	float seed;
	float flying;   // Sekunden in Bewegung (steht still, sobald es liegt)
	bool live;
};

float hash(float n) {
	return fract(sin(n * 127.1) * 43758.5453);
}

// Drehung um eine Achse
mat3 spin_matrix(vec3 axis, float angle) {
	float s = sin(angle);
	float c = cos(angle);
	vec3 t = axis * (1.0 - c);
	return mat3(
		vec3(t.x * axis.x + c, t.x * axis.y + s * axis.z, t.x * axis.z - s * axis.y),
		vec3(t.y * axis.x - s * axis.z, t.y * axis.y + c, t.y * axis.z + s * axis.x),
		vec3(t.z * axis.x + s * axis.y, t.z * axis.y - s * axis.x, t.z * axis.z + c));
}

Flight fly(mat4 data, float radius) {
	Flight f;
	vec3 v = data[0].xyz;
	float life = max(data[1].y, 0.001);
	float g = data[2].y;
	float ground = data[2].z + radius * data[1].z;
	f.age = clock - data[1].x;
	f.part = f.age / life;
	f.size = data[1].z;
	f.seed = data[2].x;
	f.live = f.age >= 0.0 && f.part < 1.0;
	f.flying = max(f.age, 0.0);
	f.pos = data[3].xyz;
	f.vel = v;
	if (!f.live) {
		return f;
	}
	float t = f.age;
	if (bounce > 0.0 && g > 0.0) {
		// Wurfparabel mit bis zu drei Aufprallen, danach bleibt es liegen
		float h = max(f.pos.y - ground, 0.0);
		float vy = v.y;
		float run = 1.0;
		float flat_time = 0.0;
		bool rest = true;
		for (int i = 0; i < 4; i++) {
			float land = (vy + sqrt(vy * vy + 2.0 * g * h)) / g;
			if (t < land) {
				h += vy * t - 0.5 * g * t * t;
				vy -= g * t;
				flat_time += t * run;
				rest = false;
				break;
			}
			vy = sqrt(vy * vy + 2.0 * g * h) * bounce;
			h = 0.0;
			t -= land;
			flat_time += land * run;
			run *= 0.55;
		}
		f.pos.xz += v.xz * flat_time;
		f.pos.y = ground + (rest ? 0.0 : h);
		f.vel = rest ? vec3(0.0) : vec3(v.x * run, vy, v.z * run);
		f.flying = flat_time;
		return f;
	}
	if (drag > 0.001) {
		float fade = (1.0 - exp(-drag * t)) / drag;
		f.pos += v * fade;
		f.pos.y -= g * (t - fade) / drag;
		f.vel = v * exp(-drag * t);
		f.vel.y -= g * fade;
	} else {
		f.pos += v * t;
		f.pos.y -= 0.5 * g * t * t;
		f.vel.y -= g * t;
	}
	f.pos.y = max(f.pos.y, ground);
	return f;
}
