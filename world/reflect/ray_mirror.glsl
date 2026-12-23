#[raygen]
#version 460
#extension GL_EXT_ray_tracing : require
// Spiegelbild mit Raytracing: Je Bildpunkt der Spiegelfläche gehen Strahlen vom gespiegelten Auge
// durch die Fläche in die Welt. Beleuchtet wird wie im Spiel, nur einfacher: Sonne mit Schatten, die
// Lampen in der Nähe und das Grundlicht des Raums oder des Himmels. Das Ergebnis ist linear und noch
// unbelichtet, wie das Bild der zweiten Kamera. Aufbau der Speicher: ray_scene.gd und ray_view.gd.

layout(set = 0, binding = 0) uniform accelerationStructureEXT tlas;
layout(set = 0, binding = 1, rgba16f) uniform writeonly image2D dest;
layout(set = 0, binding = 6, std430) restrict readonly buffer Light {
	vec4 sun_way;            // Richtung zur Sonne, Leuchtkraft
	vec4 sun_color;          // Farbe, Zahl der Lampen
	vec4 base;               // feste Farbe des Grundlichts, Anteil des Himmels daran
	vec4 sky[6];             // Himmelslicht aus +x -x +y -y +z -z; sky[0].w Zahl der Abziehbilder
	vec4 room[4][3];         // Räume: Mitte und Gewicht (0 = keiner), halbe Maße und Übergang, Grundlicht
	vec4 lamp[24][4];        // Lampen: Ort und Reichweite, Farbe und Abfall, Richtung und Kegel, Schatten
	vec4 decal[16][4];       // Abziehbilder: drei Zeilen Welt → Bild (-1 bis 1), Farbe, Ebene und Deckkraft
} light;
layout(set = 0, binding = 7) uniform sampler2DArray pictures;
layout(set = 0, binding = 8) uniform sampler2D sky;

layout(push_constant, std430) uniform Push {
	vec4 eye;                // gespiegeltes Auge, Strahlen je Bildpunkt
	vec4 corner;             // linke obere Ecke der Fläche, Reichweite
	vec4 right;              // ganze Breite, 1 = das Bild des Himmels gilt
	vec4 down;               // ganze Höhe
	vec4 facing;             // Normale der Fläche zum Betrachter
	vec4 sky_u;              // Richtung → Stelle im Bild des Himmels (RaySky.rows)
	vec4 sky_v;
	vec4 sky_w;
} push;

struct Hit {
	vec4 color;              // Farbe, Entfernung (unter 0: nichts getroffen)
	vec4 normal;             // Normale, Glanzkante
	vec4 glow;               // eigenes Leuchten; 1 = unbeleuchtet, unter 0 = weiche Streuung
	float cover;             // Deckkraft, unter 1 geht der Strahl dahinter weiter (Markierungen)
};
layout(location = 0) rayPayloadEXT Hit hit;

const float PI = 3.14159265;
const int LAYERS = 4;       // so viele durchscheinende Flächen übereinander
const vec2 SPOTS[4] = vec2[](vec2(0.375, 0.125), vec2(0.875, 0.375), vec2(0.125, 0.625), vec2(0.625, 0.875));

// Himmelslicht aus sechs Richtungen
vec3 sky_light(vec3 n) {
	vec3 k = n * n;
	return k.x * light.sky[n.x > 0.0 ? 0 : 1].rgb + k.y * light.sky[n.y > 0.0 ? 2 : 3].rgb + k.z * light.sky[n.z > 0.0 ? 4 : 5].rgb;
}

vec3 sky_color(vec3 way) {
	float w = dot(push.sky_w.xyz, way);
	if (push.right.w < 0.5 || w <= 0.0) {
		return sky_light(way);
	}
	return textureLod(sky, vec2(dot(push.sky_u.xyz, way), dot(push.sky_v.xyz, way)) / w, 0.0).rgb;
}

float open_way(vec3 from, vec3 way, float far) {
	hit.color.w = 1.0;
	traceRayEXT(tlas, gl_RayFlagsOpaqueEXT | gl_RayFlagsTerminateOnFirstHitEXT | gl_RayFlagsSkipClosestHitShaderEXT,
			0x02, 0, 0, 0, from, 0.002, way, far, 0);
	return hit.color.w < 0.0 ? 1.0 : 0.0;
}

// Grundlicht am Ort at aus Richtung n. bare: Himmel allein, so wie er sich in matten Flächen spiegelt
vec3 around(vec3 at, vec3 n, bool bare) {
	vec3 c = sky_light(n);
	c = bare ? c : light.base.rgb + c * light.base.w;
	for (int i = 0; i < 4; i++) {
		vec4 mid = light.room[i][0];
		if (mid.w > 0.0) {
			// wie bei ReflectionProbe: Stärke (intensity) und Abstand zum Rand mischen den Himmel dazu
			vec3 inside = clamp((light.room[i][1].xyz - abs(at - mid.xyz)) / max(light.room[i][1].w, 0.01), 0.0, 1.0);
			float in_room = inside.x * inside.y * inside.z;
			c = mix(c, light.room[i][2].rgb, in_room * in_room * mid.w);
		}
	}
	return c;
}

// Licht, das matte Flächen als Glanz zurückwerfen (Näherung nach Karis, Rauheit 0,8 wie Palette.mat)
float sheen(float facing) {
	const vec4 R = 0.8 * vec4(-1.0, -0.0275, -0.572, 0.022) + vec4(1.0, 0.0425, 1.04, -0.04);
	float k = min(R.x * R.x, exp2(-9.28 * facing)) * R.x + R.y;
	vec2 ab = vec2(-1.04, 1.04) * k + R.zw;
	return 0.028 * ab.x + ab.y;
}

// Anteil des Lichts nach Winkel; soft: Haut, Laub und Lack streuen es auch auf die abgewandte Seite
float spread(float facing, float soft) {
	return soft > 0.0 ? max((facing + soft) / ((1.0 + soft) * (1.0 + soft)), 0.0) : max(facing, 0.0);
}

// Risse, Flecken und Aufkleber liegen als Decal über den Flächen (wie Decal der Engine, ohne Normalen)
vec3 decals(vec3 c, vec3 at, vec3 n) {
	int number = int(light.sky[0].w);
	for (int i = 0; i < number; i++) {
		vec4 p = vec4(at, 1.0);
		vec3 q = vec3(dot(light.decal[i][0], p), dot(light.decal[i][1], p), dot(light.decal[i][2], p));
		if (any(greaterThan(abs(q), vec3(1.0)))) {
			continue;
		}
		vec4 look = light.decal[i][3];
		vec4 ink = textureLod(pictures, vec3(q.xz * 0.5 + 0.5, floor(look.w)), 0.0);
		c = mix(c, ink.rgb * ink.rgb * look.rgb, ink.a * fract(look.w) * pow(1.0 - abs(q.y), 0.02)
				* smoothstep(0.6, 1.0, dot(n, normalize(light.decal[i][1].xyz)) * 0.5 + 0.5));
	}
	return c;
}

// blur: kleiner Versatz der Sonne, damit ihre Schatten weich auslaufen wie im Hauptbild
vec3 lit(vec3 at, vec3 way, Hit h, vec2 blur) {
	vec3 n = h.normal.xyz;
	float soft = -h.glow.w;
	if (h.glow.w > 0.5) {
		return h.glow.rgb;
	}
	vec3 off = at + n * 0.004;
	vec3 sum = around(at, n, false);
	vec3 raw = light.sun_color.rgb * light.sun_way.w;        // alles Licht ohne Winkel und Schatten, für den Saum
	float sun = dot(n, light.sun_way.xyz);
	sun = spread(sun, soft);
	if (sun > 0.0 && light.sun_way.w > 0.0) {
		vec3 side = normalize(cross(light.sun_way.xyz, vec3(0.31, 0.17, 0.93)));
		vec3 to = normalize(light.sun_way.xyz + side * blur.x + cross(side, light.sun_way.xyz) * blur.y);
		sum += light.sun_color.rgb * light.sun_way.w * sun * open_way(off, to, 200.0);
	}
	int lamps = int(light.sun_color.w);
	for (int i = 0; i < lamps; i++) {
		vec3 to = light.lamp[i][0].xyz - at;
		float far = length(to);
		float reach = light.lamp[i][0].w;
		if (far >= reach) {
			continue;
		}
		raw += light.lamp[i][1].rgb;
		to /= far;
		float angle = dot(n, to);
		float facing = spread(angle, soft);
		if (facing <= 0.0) {
			continue;
		}
		float edge = far / reach;
		edge *= edge;
		edge = max(1.0 - edge * edge, 0.0);
		float power = edge * edge * pow(max(far, 0.0001), -light.lamp[i][1].w);
		vec4 cone = light.lamp[i][2];
		if (cone.w > -1.0) {
			float across = max(dot(-to, cone.xyz), cone.w);
			float rim = max(0.0001, (1.0 - across) / (1.0 - cone.w));
			power *= 1.0 - pow(rim, light.lamp[i][3].y);
		}
		if (light.lamp[i][3].x > 0.5 && power * facing > 0.004) {
			power *= open_way(off, to, far - 0.05) * smoothstep(-0.02, 0.22 * step(0.01, soft), angle);
		}
		sum += light.lamp[i][1].rgb * power * facing;
	}
	// Heller Saum wie RIM der Engine: hängt nur vom Blick ab und rechnet Licht ohne das 1/PI der matten Fläche
	bool skin = soft > 0.0 && soft < 0.7;               // Haut: Rauheit 0,62, sonst 0,8 (Palette.mat)
	float rim = PI * h.normal.w * pow(max(1.0 - max(dot(n, -way), 0.0), 0.0001), skin ? 6.1 : 3.2);
	vec3 color = decals(h.color.rgb, at, n);
	return color * (sum + rim * mix(vec3(1.0), color, skin ? 0.6 : 0.8) * raw) + around(at, reflect(way, n), true) * sheen(clamp(dot(n, -way), 0.0, 1.0)) + h.glow.rgb;
}

void main() {
	int rays = int(push.eye.w);
	vec4 sum = vec4(0.0);
	float turn = 6.2832 * fract(52.9829189 * fract(dot(vec2(gl_LaunchIDEXT.xy), vec2(0.06711056, 0.00583715))));
	for (int i = 0; i < rays; i++) {
		vec2 uv = (vec2(gl_LaunchIDEXT.xy) + (rays == 1 ? vec2(0.5) : SPOTS[i])) / vec2(gl_LaunchSizeEXT.xy);
		vec3 at = push.corner.xyz + uv.x * push.right.xyz + uv.y * push.down.xyz;
		vec3 way = normalize(at - push.eye.xyz);
		vec2 soft = vec2(cos(turn + 1.5708 * float(i)), sin(turn + 1.5708 * float(i))) * 0.02 * sqrt((float(i) + 0.5) / float(rays));
		float left = 1.0;                                // was noch durchkommt
		float far = push.corner.w;
		for (int k = 1; k <= LAYERS; k++) {
			hit.color = vec4(0.0, 0.0, 0.0, -1.0);
			traceRayEXT(tlas, gl_RayFlagsOpaqueEXT, 0x01, 0, 0, 0, at, 0.004, way, far, 0);
			Hit h = hit;
			if (h.color.w < 0.0) {
				sum += vec4(sky_color(way), 1.0) * left;
				break;
			}
			at += way * h.color.w;
			far -= h.color.w;
			float cover = k == LAYERS ? 1.0 : h.cover;
			if (cover > 0.01) {
				sum += vec4(lit(at, way, h, soft), 1.0) * left * cover;
				left *= 1.0 - cover;
			}
			if (left < 0.02) {
				break;
			}
		}
	}
	imageStore(dest, ivec2(gl_LaunchIDEXT.xy), sum / float(rays));
}

#[miss]
#version 460
#extension GL_EXT_ray_tracing : require
struct Hit { vec4 color; vec4 normal; vec4 glow; float cover; };
layout(location = 0) rayPayloadInEXT Hit hit;
void main() {
	hit.color.w = -1.0;
}

#[closest_hit]
#version 460
#extension GL_EXT_ray_tracing : require
// Was getroffen wurde: Farbe, Normale und Leuchten aus den Tabellen von ray_scene.gd.
struct Hit { vec4 color; vec4 normal; vec4 glow; float cover; };
layout(location = 0) rayPayloadInEXT Hit hit;
hitAttributeEXT vec2 bary;

struct Part { uint first_vertex; uint first_index; uint material; uint tint; };
struct Look {
	vec4 color;              // Farbe (linear), Art (siehe RayMaterials.Kind)
	vec4 glow;               // Leuchten, Glanzkante
	vec4 a;                  // je nach Art
	vec4 b;
	vec4 c;
};
layout(set = 0, binding = 2, std430) restrict readonly buffer Geo { uint geo[]; };      // 4 Werte je Ecke
layout(set = 0, binding = 3, std430) restrict readonly buffer Index { uint index[]; };
layout(set = 0, binding = 4, std430) restrict readonly buffer Parts { Part parts[]; };
layout(set = 0, binding = 5, std430) restrict readonly buffer Looks { Look looks[]; };
layout(set = 0, binding = 7) uniform sampler2DArray pictures;

const uint NO_INDEX = 0xffffffffu;
const uint SHORT = 0x80000000u;      // Index mit 16 Bit
const int PLAIN = 0;
const int UNLIT = 1;
const int VERTEX = 2;        // Farbe der Ecken, sRGB
const int SKIN = 3;          // Haut der Blobs
const int FIXED = 4;         // Instances: Nummer der Farbe im UV
const int PAVED = 5;         // Belag: Nummer in der Farbe der Ecke
const int BAKED = 6;         // BakedMesh: Farbe und Leuchten in den Ecken
const int SLOTS = 7;         // Verkehrsautos: Farbplatz im UV
const int MARKS = 8;         // was auf der Fahrbahn liegt (marks.gdshader)

vec3 linear(vec3 c) {
	return mix(pow((c + 0.055) / 1.055, vec3(2.4)), c / 12.92, lessThan(c, vec3(0.04045)));
}

vec3 oct(uint v) {
	vec2 e = unpackSnorm2x16(v);
	vec3 n = vec3(e, 1.0 - abs(e.x) - abs(e.y));
	float t = max(-n.z, 0.0);
	n.xy += mix(vec2(t), vec2(-t), greaterThanEqual(n.xy, vec2(0.0)));
	return n;
}

vec3 painted(float layer, vec2 uv) {
	vec3 c = textureLod(pictures, vec3(uv, layer), 0.0).rgb;
	return c * c;                                       // gespeichert ist die Wurzel (RayPictures)
}

// Linien, Flicken und Flecken wie in marks.gdshader, ohne ihr Rauschen: Farbe und Deckkraft.
// q: Lage im Rechteck (m), size: halbe Maße, code: Art, Stärke, Zufall, Abnutzung
vec4 mark(Look look, vec2 q, vec2 size, vec4 code) {
	int kind = int(code.r * 32.0);
	float strength = code.g;
	float worn = code.a;
	vec2 rim = size - abs(q);
	float e = min(rim.x, rim.y);
	float round_way = length(q / size);
	vec3 tar = look.glow.rgb;
	vec3 patch_color = look.b.rgb;
	if (kind == 11 || kind == 12) {                     // Farbe, weiß und gelb
		float a = (1.0 - smoothstep(0.62, 0.92, worn * 1.15)) * mix(1.0, 0.82, worn);
		return vec4((kind == 12 ? look.a.rgb : look.color.rgb) * 0.96 * mix(1.0, 0.8, worn), a);
	} else if (kind == 9) {                             // überstrichene Linie
		return vec4(mix(patch_color * 1.1, look.color.rgb * 0.5, 0.125), strength * (1.0 - smoothstep(0.62, 0.92, worn * 1.15)));
	} else if (kind == 0) {                             // Flicken mit vergossener Kante
		vec3 fresh = mix(patch_color, look.c.rgb * 0.62, code.b * 0.7);
		return vec4(mix(fresh, tar, e < 0.035 && code.b > 0.35 ? 0.75 : 0.0), mix(0.75, 1.0, strength));
	} else if (kind == 10) {                            // Kragen um den Schachtdeckel
		return vec4(mix(patch_color * 1.1, tar, e < 0.03 ? 0.7 : 0.0), 1.0);
	} else if (kind == 8) {                             // Rost
		return vec4(vec3(0.08), 1.0);
	} else if (kind == 7) {                             // Vergussfuge
		return vec4(tar * 1.25, abs(q.y) < 0.03 ? 0.85 : 0.0);
	} else if (kind == 3) {                             // Öl
		return vec4(vec3(0.025), (1.0 - smoothstep(0.35, 0.85, round_way)) * 0.62 * strength);
	} else if (kind == 4) {                             // Bremsspur
		return vec4(vec3(0.02), smoothstep(size.y, -size.y * 0.4, q.y) * smoothstep(0.0, 0.8, rim.y) * strength * 0.42);
	} else if (kind == 5) {                             // feuchte Mulde
		return vec4(vec3(0.055, 0.05, 0.045), (1.0 - smoothstep(0.5, 0.8, round_way)) * 0.5 * strength);
	} else if (kind == 2) {                             // Schlagloch, von weitem nur ein dunkler Fleck
		return vec4(look.c.rgb * 0.45, 1.0 - smoothstep(0.4, 0.65, round_way));
	}
	return vec4(0.0);                                   // Risse und Schotter hängen am Rauschbild
}

uint corner(uint first, uint i) {
	if (first == NO_INDEX) {
		return i;
	}
	if ((first & SHORT) == 0u) {
		return index[first + i];
	}
	uint k = (first & ~SHORT) + i;
	return (index[k >> 1] >> ((k & 1u) * 16u)) & 0xffffu;
}

void main() {
	Part part = parts[gl_InstanceCustomIndexEXT + gl_GeometryIndexEXT];
	Look look = looks[part.material];
	uvec3 at = uvec3(0, 1, 2) + uint(gl_PrimitiveID) * 3;
	at = uvec3(corner(part.first_index, at.x), corner(part.first_index, at.y), corner(part.first_index, at.z));
	at = (at + part.first_vertex) * 4;
	vec3 w = vec3(1.0 - bary.x - bary.y, bary);
	vec3 n = oct(geo[at.x]) * w.x + oct(geo[at.y]) * w.y + oct(geo[at.z]) * w.z;
	vec4 vertex = unpackUnorm4x8(geo[at.x + 1]) * w.x + unpackUnorm4x8(geo[at.y + 1]) * w.y + unpackUnorm4x8(geo[at.z + 1]) * w.z;
	vec2 uv = uintBitsToFloat(uvec2(geo[at.x + 2], geo[at.x + 3])) * w.x + uintBitsToFloat(uvec2(geo[at.y + 2], geo[at.y + 3])) * w.y
			+ uintBitsToFloat(uvec2(geo[at.z + 2], geo[at.z + 3])) * w.z;
	vec4 tint = unpackUnorm4x8(part.tint);
	vec3 local = gl_ObjectRayOriginEXT + gl_ObjectRayDirectionEXT * gl_HitTEXT;
	vec3 local_n = n;
	n = normalize(vec3(n * gl_WorldToObjectEXT));       // Kehrwert transponiert: auch bei schiefem Maßstab richtig

	vec3 color = look.color.rgb;
	vec3 glow = look.glow.rgb;
	int kind = int(look.color.w);
	float cover = 1.0;
	if (kind == VERTEX) {
		vec3 c = vertex.rgb * tint.rgb;
		color *= look.b.x > 0.5 ? linear(c) : c;
	} else if (kind == SKIN) {
		vec3 pos = local + look.c.xyz;
		color *= mix(0.86, 1.06, smoothstep(0.0, 1.0, pos.y / 1.224));
		if (look.c.w > 0.5 && pos.z < 0.0) {
			float d = length(vec2(pos.x / 0.238, (pos.y - 0.365) / 0.262));
			color = mix(color, look.a.rgb * mix(0.93, 1.0, smoothstep(0.1, 0.5, pos.y)), 1.0 - smoothstep(0.985, 1.015, d));
			vec2 c = vec2((abs(pos.x) - 0.245) / 0.066, (pos.y - 0.728) / 0.046);
			color = mix(color, look.b.rgb, 0.8 * exp(-dot(c, c)));
		}
	} else if (kind == FIXED) {
		int code = int(uv.x * 16.0);
		color = code == 0 ? pow(vertex.rgb * tint.rgb, vec3(2.2)) : looks[part.material + 1 + code].color.rgb;
		glow = code == 11 ? color * look.glow.w : vec3(0.0);
	} else if (kind == PAVED) {
		uint first = geo[at.x + 1];
		Look belag = looks[part.material + 1 + int(unpackUnorm4x8(first).r * 32.0)];
		color = mix(belag.color.rgb, belag.a.rgb, clamp(vertex.g, 0.0, 1.0) * 0.8);
	} else if (kind == BAKED) {
		color = linear(vertex.rgb);
		glow = color * uv.x;
	} else if (kind == SLOTS) {
		int slot = look.a.x >= 0.0 ? int(look.a.x) : int(uv.x * 32.0);
		color = looks[part.material + 1 + slot].color.rgb;
	} else if (kind == MARKS) {
		vec2 q = unpackHalf2x16(geo[at.x + 2]) * w.x + unpackHalf2x16(geo[at.y + 2]) * w.y + unpackHalf2x16(geo[at.z + 2]) * w.z;
		vec4 on = mark(look, q, unpackHalf2x16(geo[at.x + 3]), unpackUnorm4x8(geo[at.x + 1]));
		color = on.rgb;
		glow = vec3(0.0);
		cover = on.a;
	}
	// Gemalte Struktur oder Bild (a: Ebene, Maßstab, 0 = von drei Seiten, 1 = in der Welt, 2 = nach UV)
	if (kind <= VERTEX && look.a.x >= 0.0) {
		if (look.a.z > 1.5) {
			vec3 c = painted(look.a.x, uv * look.a.y + look.b.yz);
			color *= c;
			glow *= look.b.w > 0.5 ? c : vec3(1.0);
		} else {
			bool world = look.a.z > 0.5;
			vec3 p = (world ? gl_WorldRayOriginEXT + gl_WorldRayDirectionEXT * gl_HitTEXT : local) * look.a.y;
			vec3 k = abs(world ? n : normalize(local_n));
			color *= painted(look.a.x, k.x > max(k.y, k.z) ? p.zy : (k.y > k.z ? p.xz : p.xy));
		}
	}
	// Dünne Bleche haben nur eine Seite: Die Rückseite bekommt das Licht von hinten
	if (dot(n, gl_WorldRayDirectionEXT) > 0.0) {
		n = -n;
	}
	hit.color = vec4(color, gl_HitTEXT);
	hit.normal = vec4(n, look.glow.w);
	hit.glow = kind == UNLIT ? vec4(color, 1.0) : vec4(glow, kind == SKIN ? -0.62 : (kind == FIXED || kind == SLOTS ? -0.8 : 0.0));
	hit.cover = cover;
}
