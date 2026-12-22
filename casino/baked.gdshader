shader_type spatial;
// Eine Fläche für viele Farben: BakedMesh legt die Werte der Palette-Materialien in die Ecken.
// COLOR Farbe (sRGB), UV.x Leuchtkraft, UV.y Metall, UV2.x Rauheit. Sonst wie Palette.mat().

varying flat vec3 tone;

void vertex() {
	vec3 c = COLOR.rgb;
	tone = mix(pow((c + vec3(0.055)) / 1.055, vec3(2.4)), c / 12.92, lessThan(c, vec3(0.04045)));
}

void fragment() {
	ALBEDO = tone;
	EMISSION = tone * UV.x;
	METALLIC = UV.y;
	ROUGHNESS = UV2.x;
	SPECULAR = mix(0.35, 0.5, step(0.01, UV.y));
	RIM = 0.1;
	RIM_TINT = 0.8;
}
