#[compute]
#version 450
// Netze mit Knochen (Arme der Blobs) für das Raytracing biegen. Ruhelage und Gewichte kommen einmal
// vom Prozessor, die Knochen jedes Bild.
layout(local_size_x = 64) in;

struct Rest { vec4 at; vec4 normal; vec4 bones; vec4 weights; };
layout(set = 0, binding = 0, std430) restrict readonly buffer Rests { Rest rest[]; };
layout(set = 0, binding = 1, std430) restrict readonly buffer Bones { vec4 bones[]; };      // drei Zeilen je Knochen
layout(set = 0, binding = 2, std430) restrict writeonly buffer Spot { float spot[]; };
layout(set = 0, binding = 3, std430) restrict writeonly buffer Geo { uint geo[]; };

layout(push_constant, std430) uniform Push { uint count; uint out_vertex; uint a; uint b; } p;

vec2 to_oct(vec3 n) {
	n /= abs(n.x) + abs(n.y) + abs(n.z);
	return n.z >= 0.0 ? n.xy : (1.0 - abs(n.yx)) * mix(vec2(-1.0), vec2(1.0), greaterThanEqual(n.xy, vec2(0.0)));
}

void main() {
	uint i = gl_GlobalInvocationID.x;
	if (i >= p.count) {
		return;
	}
	Rest r = rest[i];
	vec4 x = vec4(0.0);
	vec4 y = vec4(0.0);
	vec4 z = vec4(0.0);
	for (int k = 0; k < 4; k++) {
		uint b = uint(r.bones[k]) * 3u;
		x += bones[b] * r.weights[k];
		y += bones[b + 1u] * r.weights[k];
		z += bones[b + 2u] * r.weights[k];
	}
	vec4 at = vec4(r.at.xyz, 1.0);
	vec3 n = r.normal.xyz;
	spot[i * 3u] = dot(x, at);
	spot[i * 3u + 1u] = dot(y, at);
	spot[i * 3u + 2u] = dot(z, at);
	geo[(p.out_vertex + i) * 4u] = packSnorm2x16(to_oct(normalize(vec3(dot(x.xyz, n), dot(y.xyz, n), dot(z.xyz, n)))));
}
