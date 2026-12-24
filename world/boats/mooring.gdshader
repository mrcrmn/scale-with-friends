// Leine zwischen zwei Punkten: Der Schlauch läuft im Netz von z = 0 bis 1 und wird hier gespannt. Er hängt
// durch wie ein Seil und schaukelt ein wenig mit. Orte in Weltkoordinaten.
shader_type spatial;
render_mode cull_back, world_vertex_coords;

instance uniform vec3 from_at;
instance uniform vec3 to_at;
instance uniform float slack = 0.25;

uniform vec3 color : source_color = vec3(0.86, 0.80, 0.68);

varying float along;

void vertex() {
	vec3 tube = VERTEX - MODEL_MATRIX[3].xyz;      // der Knoten ist nie gedreht oder skaliert
	float t = tube.z;
	along = t;
	vec3 way = to_at - from_at;
	vec3 dir = normalize(way);
	vec3 side = normalize(cross(dir, vec3(0.0, 1.0, 0.0)) + vec3(1e-5, 0.0, 0.0));
	vec3 up = cross(side, dir);
	float dip = slack * 4.0 * t * (1.0 - t) * (1.0 + 0.12 * sin(TIME * 1.3 + from_at.x));
	VERTEX = from_at + way * t + side * tube.x + up * tube.y - vec3(0.0, dip, 0.0);
	NORMAL = side * NORMAL.x + up * NORMAL.y;
}

void fragment() {
	// Schlag des Seils
	float twist = step(0.5, fract(along * 26.0 + UV.x * 2.0));
	ALBEDO = color * mix(0.82, 1.0, twist);
	ROUGHNESS = 0.95;
}
