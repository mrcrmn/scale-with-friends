// Angelschnur zwischen zwei Punkten. Der Schlauch läuft im Netz von z = 0 bis 1 mit Halbmesser 1 und wird hier
// gespannt. Er hängt durch wie ein Seil, wird in der Ferne nie dünner als gut ein Bildpunkt und zittert
// (sing), wenn viel Zug darauf ist. Orte in Weltkoordinaten.
shader_type spatial;
render_mode cull_back, world_vertex_coords, shadows_disabled;

uniform vec3 from_at;
uniform vec3 to_at;
uniform float slack = 0.3;
uniform float sing = 0.0;
uniform vec3 color : source_color = vec3(0.93, 0.95, 0.90);
uniform vec3 hot : source_color = vec3(1.0, 0.32, 0.22);

void vertex() {
	vec3 tube = VERTEX - MODEL_MATRIX[3].xyz;      // der Knoten ist nie gedreht oder skaliert
	float t = tube.z;
	vec3 way = to_at - from_at;
	vec3 dir = normalize(way + vec3(0.0, 1e-4, 0.0));
	vec3 side = normalize(cross(dir, vec3(0.0, 1.0, 0.0)) + vec3(1e-5, 0.0, 0.0));
	vec3 up = cross(side, dir);
	vec3 at = from_at + way * t;
	float thick = max(0.0022, distance(at, CAMERA_POSITION_WORLD) * 0.00062);
	float dip = slack * 4.0 * t * (1.0 - t);
	float buzz = sing * 0.022 * sin(t * PI) * sin(TIME * 95.0 + t * 9.0);
	VERTEX = at + (side * tube.x + up * tube.y) * thick - vec3(0.0, dip, 0.0) + side * buzz;
	NORMAL = side * NORMAL.x + up * NORMAL.y;
}

void fragment() {
	ALBEDO = mix(color, hot, smoothstep(0.35, 1.0, sing));
	EMISSION = ALBEDO * 0.10;
	ROUGHNESS = 0.4;
}
