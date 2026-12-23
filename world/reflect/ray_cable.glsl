#[compute]
#version 450
// Kabel für das Raytracing biegen: dieselbe Rechnung wie vertex() in world/cable/cable.gdshader, nur
// landen Orte und Normalen in den Speichern der Strahlen.
layout(local_size_x = 64) in;

layout(set = 0, binding = 0, std430) restrict readonly buffer Rest { vec4 rest[]; };     // Querschnitt (2), Stelle am Kabel
layout(set = 0, binding = 1) uniform sampler2D points;                                   // Zeile 0 voriger, 1 aktueller Schritt
layout(set = 0, binding = 2, std430) restrict writeonly buffer Spot { float spot[]; };
layout(set = 0, binding = 3, std430) restrict writeonly buffer Geo { uint geo[]; };

layout(push_constant, std430) uniform Push {
	vec3 tug; float between;
	float radius; float lift; float sunk_end; float pad;
	uint vertices; uint first; int count; int pad2;
} p;

const float TUG_POINTS = 8.0;

vec2 to_oct(vec3 n) {
	n /= abs(n.x) + abs(n.y) + abs(n.z);
	return n.z >= 0.0 ? n.xy : (1.0 - abs(n.yx)) * mix(vec2(-1.0), vec2(1.0), greaterThanEqual(n.xy, vec2(0.0)));
}

vec3 at(int i) {
	i = clamp(i, 0, p.count - 1);
	vec3 c = mix(texelFetch(points, ivec2(i, 0), 0).xyz, texelFetch(points, ivec2(i, 1), 0).xyz, p.between);
	c.y += p.lift * smoothstep(0.0, 2.0, float(i)) * mix(1.0, smoothstep(0.0, 2.0, float(p.count - 1 - i)), p.sunk_end);
	return c + p.tug * smoothstep(float(p.count - 1) - TUG_POINTS, float(p.count - 1), float(i));
}

void main() {
	uint k = gl_GlobalInvocationID.x;
	if (k >= p.vertices) {
		return;
	}
	vec2 ring = rest[k].xy;
	float s = clamp(rest[k].z, 0.0, float(p.count - 1));
	int i = min(int(s), p.count - 2);
	float t = s - float(i);
	vec3 b = at(i);
	vec3 c = at(i + 1);
	vec3 a = i > 0 ? at(i - 1) : b * 2.0 - c;
	vec3 d = i < p.count - 2 ? at(i + 2) : c * 2.0 - b;
	vec3 mid = 0.5 * (2.0 * b + (c - a) * t + (2.0 * a - 5.0 * b + 4.0 * c - d) * t * t + (3.0 * b - a - 3.0 * c + d) * t * t * t);
	vec3 along = 0.5 * ((c - a) + 2.0 * (2.0 * a - 5.0 * b + 4.0 * c - d) * t + 3.0 * (3.0 * b - a - 3.0 * c + d) * t * t);
	along = length(along) > 1e-6 ? normalize(along) : vec3(1.0, 0.0, 0.0);
	vec3 side = normalize(cross(along, vec3(0.443, 0.826, 0.348)));
	vec3 up = cross(side, along);
	vec3 n = side * ring.x + up * ring.y;
	vec3 o = mid + n * p.radius;
	spot[k * 3u] = o.x;
	spot[k * 3u + 1u] = o.y;
	spot[k * 3u + 2u] = o.z;
	uint g = (p.first + k) * 4u;
	geo[g] = packSnorm2x16(to_oct(n));
	geo[g + 1u] = 0xffffffffu;
	geo[g + 2u] = 0u;
	geo[g + 3u] = 0u;
}
