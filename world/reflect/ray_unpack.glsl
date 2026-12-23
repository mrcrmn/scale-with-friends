#[compute]
#version 450
// Netze der Engine für das Raytracing auspacken: Orte als drei Gleitkommazahlen (daraus wird die BLAS
// gebaut), dazu je Ecke Normale, Farbe und UV in einen gemeinsamen Speicher. Gequetschte Netze (alle
// importierten .glb) speichern den Ort in den Grenzen der Fläche und die Normale als gedrehte Achse.
layout(local_size_x = 64) in;

layout(set = 0, binding = 0, std430) restrict readonly buffer Raw { uint raw[]; };
layout(set = 0, binding = 1, std430) restrict writeonly buffer Spot { float spot[]; };
layout(set = 0, binding = 2, std430) restrict writeonly buffer Geo { uint geo[]; };

layout(push_constant, std430) uniform Push {
	vec3 low; uint count;
	vec3 span; uint packed_mesh;
	vec4 uv_span;
	uint normals; uint normal_step; uint attributes; uint attribute_step;
	int color; int uv; uint out_vertex; int twin;      // twin: UV2 mitnehmen (Markierungen), sonst -1
} p;

vec3 oct(vec2 e) {
	vec3 n = vec3(e, 1.0 - abs(e.x) - abs(e.y));
	float t = max(-n.z, 0.0);
	n.xy += mix(vec2(t), vec2(-t), greaterThanEqual(n.xy, vec2(0.0)));
	return normalize(n);
}

vec2 to_oct(vec3 n) {
	n /= abs(n.x) + abs(n.y) + abs(n.z);
	return n.z >= 0.0 ? n.xy : (1.0 - abs(n.yx)) * mix(vec2(-1.0), vec2(1.0), greaterThanEqual(n.xy, vec2(0.0)));
}

vec2 pair(uint word, vec2 span) {
	if (p.packed_mesh == 1u) {
		vec2 v = unpackUnorm2x16(raw[word]);
		return span.x != 0.0 || span.y != 0.0 ? (v - 0.5) * span : v;
	}
	return uintBitsToFloat(uvec2(raw[word], raw[word + 1u]));
}

void main() {
	uint i = gl_GlobalInvocationID.x;
	if (i >= p.count) {
		return;
	}
	vec3 at;
	float turn = 0.0;
	if (p.packed_mesh == 1u) {
		vec2 a = unpackUnorm2x16(raw[i * 2u]);
		vec2 b = unpackUnorm2x16(raw[i * 2u + 1u]);
		at = p.low + vec3(a, b.x) * p.span;
		turn = abs(b.y * 2.0 - 1.0) * 3.14159265;
	} else {
		at = uintBitsToFloat(uvec3(raw[i * 3u], raw[i * 3u + 1u], raw[i * 3u + 2u]));
	}
	vec3 n = vec3(0.0, 1.0, 0.0);
	if (p.normal_step > 0u) {
		n = oct(unpackUnorm2x16(raw[p.normals + i * p.normal_step]) * 2.0 - 1.0);
		if (p.packed_mesh == 1u) {
			float c = cos(turn);
			n = (1.0 - c) * n.z * n + sin(turn) * vec3(-n.y, n.x, 0.0) + vec3(0.0, 0.0, c);
		}
	}
	uint tint = 0xffffffffu;
	vec2 uv = vec2(0.0);
	uint base = p.attributes + i * p.attribute_step;
	if (p.color >= 0) {
		tint = raw[base + uint(p.color)];
	}
	if (p.uv >= 0) {
		uv = pair(base + uint(p.uv), p.uv_span.xy);
	}
	spot[i * 3u] = at.x;
	spot[i * 3u + 1u] = at.y;
	spot[i * 3u + 2u] = at.z;
	uint o = (p.out_vertex + i) * 4u;
	geo[o] = packSnorm2x16(to_oct(n));
	geo[o + 1u] = tint;
	geo[o + 2u] = p.twin >= 0 ? packHalf2x16(uv) : floatBitsToUint(uv.x);
	geo[o + 3u] = p.twin >= 0 ? packHalf2x16(pair(base + uint(p.twin), p.uv_span.zw)) : floatBitsToUint(uv.y);
}
