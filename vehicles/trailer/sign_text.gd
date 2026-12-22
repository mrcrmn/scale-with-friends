class_name SignText
extends RefCounted
## Schrift auf Schildern so groß, dass sie auf ihre Fläche passt, auch in längeren Übersetzungen.


## wide × high = Platz in Metern, biggest = größte Schrift (m je Zeile). Umbrüche stehen im Text.
static func fit(l: Label3D, wide: float, high: float, biggest := 1.0) -> void:
	var font := l.font if l.font else ThemeDB.fallback_font
	var px := font.get_multiline_string_size(l.text, HORIZONTAL_ALIGNMENT_CENTER, -1, l.font_size)
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	l.pixel_size = minf(minf(wide / maxf(px.x, 1.0), high / maxf(px.y, 1.0)), biggest / l.font_size)
