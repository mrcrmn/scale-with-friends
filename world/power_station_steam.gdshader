shader_type spatial;
// Dampf aus runden Wolken, ein Zeichenaufruf je Quelle. Jede Wolke entsteht zu einem festen Zeitpunkt:
// Nur wer zwischen on_at und off_at geboren ist, ist zu sehen. So reißt die Säule bei der Notabschaltung
// unten ab und der Rest zieht davon. INSTANCE_CUSTOM: Phase, Zufall, Zufall.
render_mode depth_draw_never, shadows_disabled;

uniform float now = 0.0;
uniform float on_at = 1e9;
uniform float off_at = 1e9;
uniform float level = 1.0;              // Leistung: Größe und Dichte
uniform float life = 26.0;
uniform vec2 size = vec2(6.8, 24.0);    // Radius am Anfang und am Ende
uniform float climb = 92.0;
uniform float drift = 58.0;
uniform float opacity = 0.88;
uniform float daylight = 1.0;
uniform vec3 underglow = vec3(0.0);     // Licht von unten bei Nacht, Rot bei Alarm

global uniform vec4 weather_wind;

varying float fade;
varying float young;

void vertex() {
	float t = fract(now / life + INSTANCE_CUSTOM.x);
	float born = now - t * life;
	float alive = step(on_at, born) * step(born, off_at);
	float a = INSTANCE_CUSTOM.y * TAU;
	float grow = mix(size.x, size.y, pow(t, 0.75)) * (0.75 + 0.5 * INSTANCE_CUSTOM.z) * mix(0.72, 1.0, level);
	vec3 way = vec3(0.86, 0.0, 0.5) * drift * t * t * clamp(weather_wind.x, 0.4, 2.2);        // x = Windstärke, 1 = normal
	way.y = climb * pow(t, 0.8) * mix(0.8, 1.0, level);
	way.xz += vec2(cos(a + t * 3.0), sin(a + t * 2.3)) * size.x * (0.25 + 1.4 * t);
	fade = alive * smoothstep(0.0, 0.06, t) * (1.0 - smoothstep(0.42, 1.0, t)) * mix(0.55, 1.0, level);
	young = 1.0 - smoothstep(0.0, 0.5, t);
	float lump = 1.0 + 0.12 * sin(VERTEX.x * 5.0 + a) * sin(VERTEX.y * 4.0 + a * 2.0 + t * 3.0) + 0.08 * sin(VERTEX.z * 7.0 + a);
	VERTEX = VERTEX * grow * lump * step(0.001, fade) + way;
}

void fragment() {
	ALBEDO = vec3(0.93, 0.93, 0.92);
	float rim = smoothstep(0.02, 0.75, dot(NORMAL, VIEW));
	ALPHA = opacity * fade * rim;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	BACKLIGHT = vec3(0.30, 0.31, 0.33) * daylight;
	EMISSION = underglow * young + vec3(0.15, 0.155, 0.165) * daylight;
}
