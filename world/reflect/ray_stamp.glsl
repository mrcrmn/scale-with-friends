#[compute]
#version 450
// Ein Bild des Spiels verkleinert in eine Ebene des gemeinsamen Bilderstapels malen (RayPictures).
// Gespeichert wird die Wurzel, damit acht Bit je Farbe auch in dunklen Tönen reichen.
layout(local_size_x = 8, local_size_y = 8) in;

layout(set = 0, binding = 0) uniform sampler2D source;
layout(set = 0, binding = 1, rgba8) uniform restrict writeonly image2DArray stack;

layout(push_constant, std430) uniform Push { uint layer; uint side; uint a; uint b; } p;

void main() {
	ivec2 at = ivec2(gl_GlobalInvocationID.xy);
	vec4 sum = vec4(0.0);
	for (int y = 0; y < 4; y++) {
		for (int x = 0; x < 4; x++) {
			vec4 c = textureLod(source, (vec2(at) + (vec2(x, y) + 0.5) * 0.25) / float(p.side), 0.0);
			sum += vec4(c.rgb * c.a, c.a);
		}
	}
	imageStore(stack, ivec3(at, p.layer), vec4(sqrt(sum.rgb / max(sum.a, 0.001)), sum.a / 16.0));
}
