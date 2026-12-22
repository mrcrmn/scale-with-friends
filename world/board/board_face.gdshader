shader_type spatial;
// Malfläche des Whiteboards: glatte Platte mit alten Wischspuren, darauf die Leinwand (BoardCanvas).
// Die Leinwand hat keine Mipmaps; von weitem mittelt der Shader deshalb selbst über das, was ein
// Bildpunkt abdeckt. Dazu der Zielpunkt des eigenen Stifts.
render_mode diffuse_burley, specular_schlick_ggx;

#include "res://world/look/shaders/look.gdshaderinc"

uniform sampler2D canvas : filter_linear, repeat_disable, hint_default_white;
uniform vec4 base : source_color = vec4(0.86, 0.87, 0.86, 1.0);
uniform vec4 ghost : source_color = vec4(0.55, 0.60, 0.72, 1.0);
uniform vec2 size = vec2(1.6, 1.0);       // Meter
uniform float seed = 0.0;
/// Zielpunkt: xy in Metern ab links oben, z Radius, w Deckkraft
uniform vec4 aim = vec4(0.0);
uniform vec4 aim_color : source_color = vec4(0.1, 0.1, 0.1, 1.0);
uniform bool aim_ring = false;

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

vec3 to_linear(vec3 c) {
	return mix(pow((c + 0.055) / 1.055, vec3(2.4)), c / 12.92, lessThan(c, vec3(0.04045)));
}

vec3 ink_at(vec2 uv) {
	vec2 dx = dFdx(uv);
	vec2 dy = dFdy(uv);
	vec2 texels = vec2(textureSize(canvas, 0));
	int nx = clamp(int(ceil(length(dx * texels) * 0.55)), 1, 5);
	int ny = clamp(int(ceil(length(dy * texels) * 0.55)), 1, 5);
	vec3 sum = vec3(0.0);
	for (int j = 0; j < ny; j++) {
		for (int i = 0; i < nx; i++) {
			vec2 at = uv + dx * ((float(i) + 0.5) / float(nx) - 0.5) + dy * ((float(j) + 0.5) / float(ny) - 0.5);
			sum += textureLod(canvas, at, 0.0).rgb;
		}
	}
	return sum / float(nx * ny);
}

void vertex() {
	LOOK_VERTEX(VERTEX)
}

void fragment() {
	vec2 m = UV * size;
	// Alte Wischbögen: kaum sichtbar, brechen aber den Glanz
	vec2 bent = vec2(m.x * 0.9 + 0.25 * sin(m.y * 3.1 + seed), m.y * 1.1 + 0.18 * sin(m.x * 4.3 + seed * 1.7));
	float smear = noise(bent * vec2(2.2, 17.0) + seed) * noise(bent * 2.6 + 7.0 + seed);
	vec3 col = mix(base.rgb, ghost.rgb, 0.10 * smoothstep(0.18, 0.75, smear));
	float gloss = 0.24 + 0.16 * smear;
	vec3 ink = ink_at(UV);
	col *= to_linear(ink);
	gloss = mix(gloss, 0.55, 1.0 - min(ink.r, min(ink.g, ink.b)));
	if (aim.w > 0.0) {
		float d = distance(m, aim.xy);
		float px = max(fwidth(d), 0.0002);
		if (aim_ring) {
			float ring = 1.0 - smoothstep(0.0012, 0.0012 + px * 1.5, abs(d - aim.z));
			float fill = 0.10 * (1.0 - smoothstep(aim.z - px, aim.z, d));
			col = mix(col, aim_color.rgb, max(ring * 0.55, fill) * aim.w);
		} else {
			float r = max(aim.z, px * 1.6);
			float halo = 1.0 - smoothstep(r + px, r + px * 2.5, d);
			col = mix(col, vec3(0.95), halo * 0.75 * aim.w);
			col = mix(col, aim_color.rgb, (1.0 - smoothstep(r - px, r + px * 0.5, d)) * aim.w);
		}
	}
	ALBEDO = col;
	ROUGHNESS = gloss;
	SPECULAR = 0.45;
	LOOK_FRAGMENT(LOOK_CALM)
}

LOOK_LIGHT
