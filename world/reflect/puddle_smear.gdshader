// Verwischt das Spiegelbild der Pfützen (PuddleView) senkrecht, fast gar nicht waagerecht: So laufen
// Lichter auf nassem Asphalt zu Streifen aus. Jeder Bildpunkt der Vorlage wird erfasst, sonst flackerten
// kleine Lampen beim Gehen.
shader_type canvas_item;

uniform sampler2D sharp : filter_linear, repeat_disable;

const int TAPS = 9;                  // nach oben und unten je so viele, im Abstand von zwei Zeilen

void fragment() {
	vec2 px = TEXTURE_PIXEL_SIZE;
	px = 1.0 / vec2(textureSize(sharp, 0));
	vec3 sum = vec3(0.0);
	float weight = 0.0;
	for (int i = -TAPS; i <= TAPS; i++) {
		float t = float(i) / float(TAPS + 1);
		float w = (1.0 - t * t) * (1.0 - t * t);
		vec2 at = UV + vec2(0.0, float(i) * 2.0 * px.y);
		// Gedeckelt, damit ein einzelner heller Punkt nicht den ganzen Streifen überstrahlt
		sum += w * min(texture(sharp, at - vec2(px.x, 0.0)).rgb, vec3(12.0));
		sum += w * min(texture(sharp, at + vec2(px.x, 0.0)).rgb, vec3(12.0));
		weight += 2.0 * w;
	}
	COLOR = vec4(sum / weight, 1.0);
}
