// Langes Tuch an der Fassade: oben fest, nach unten hin weht es mit dem Wind.
shader_type spatial;
render_mode diffuse_lambert_wrap, specular_schlick_ggx;

global uniform vec4 weather_wind;        // Ausschlag (1 = wie immer), Zusatzzeit, Neigung in Windrichtung

uniform vec3 albedo : source_color = vec3(1.0);
uniform float metal = 0.0;
uniform float rough = 0.85;

void vertex() {
	float down = max(-VERTEX.y - 0.05, 0.0);
	float blow = TIME + weather_wind.y;
	float root = MODEL_MATRIX[3].x * 0.7;
	float gust = sin(blow * 1.1 + root - VERTEX.y * 1.4) + 0.45 * sin(blow * 2.7 + root + VERTEX.x * 2.0 - VERTEX.y * 2.2);
	float swing = gust * 0.028 * down * min(weather_wind.x, 2.5);
	VERTEX.z -= max(swing + 0.02 * down, -0.02);        // nie durch die Wand (die liegt bei +z)
}

void fragment() {
	ALBEDO = albedo;
	METALLIC = metal;
	ROUGHNESS = rough;
}
