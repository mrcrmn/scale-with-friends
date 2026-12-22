class_name CarLook
extends RefCounted
## Aussehen eines Autos, fertig gewürfelt (siehe CarLooks).

var paint: StringName
var pattern := 0
var main := Color.WHITE
var second := Color.WHITE
var accent := Color.WHITE
var gloss := 0.3
var rim: StringName
var rim_color := Color.WHITE
var extras := 0                ## Zubehör: ein Bit je Eintrag in CarData.extras
var dirt := 0.0                ## Schmutz vom Schweller aufwärts (0–1)
var dent := 0.0                ## Tiefe der Beulen (0 = keine)
var scatter := 0.0             ## Lage von Beulen, Flecken und Spritzern (0–1)
var odd_panel := 0             ## Zone der Tür oder Haube in fremder Farbe (0 = keine, siehe CarPaint.PANELS)
var odd_color := Color.WHITE
var side_text := ""
var front_text := ""
var rear_text := ""
var roof_text := ""
var sticker := ""
var text_color := Color.BLACK
var driver_color := 0          ## Index in Palette.BLOBS
var driver_hat: StringName


func wears(car: CarData, part: StringName) -> bool:
	var i := car.extras.keys().find(part)
	return i >= 0 and extras & (1 << i) != 0


## Zwei Autos mit gleichem Schlüssel sehen auf den ersten Blick gleich aus.
func key() -> String:
	return "%s|%s" % [main.to_html(false), second.to_html(false) if pattern != PaintData.Pattern.SOLID else ""]
