// Punktraster mit fester Größe auf dem Bildschirm: Das Gitter verdoppelt seine Weite mit der
// Entfernung, dabei schrumpfen drei von vier Punkten weg und der vierte wächst. So wandert oder
// flimmert nichts, wenn sich Kamera oder Gegenstand bewegen.
vec2 look_raster(vec2 uv, float pixel, float want) {
	uv = mat2(vec2(0.866, 0.5), vec2(-0.5, 0.866)) * uv;
	float level = log2(want * pixel);
	float cell = exp2(floor(level));
	float f = fract(level);
	float big = 4.0 / (1.0 + 3.0 * (1.0 - f));
	float small = max(big * (1.0 - f), 1.0e-3);
	vec2 g = uv / cell;
	vec2 i = floor(g);
	vec2 r = g - i;
	float rank = 9.0;
	float steep = 1.0;
	for (int k = 0; k < 4; k++) {
		vec2 c = vec2(float(k & 1), float(k >> 1));
		vec2 odd = mod(i + c, 2.0);
		float w = odd.x + odd.y < 0.5 ? big : small;
		float d = length(r - c);
		float v = 3.1416 * d * d / w;
		if (v < rank) {
			rank = v;
			steep = 6.2832 * d / w;
		}
	}
	return vec2(rank, steep * pixel / cell);
}
