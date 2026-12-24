class_name BoatReadout
extends RefCounted
## Anzeige unten rechts, solange man in einem Boot sitzt: Tempo wie im Van, dazu Echolot (Wassertiefe, rot bei
## Untiefe) und Windpfeil. Der Pfeil zeigt vom Boot aus gesehen, wohin der Wind schiebt.

const TOP := {&"dinghy": 60.0, &"workboat": 45.0, &"pedalo": 12.0}
const SHOAL := 1.0               ## m unter dem Kiel


func draw(c: Control, boat: Boat, heading: float) -> void:
	var font := UiKit.font(&"bold")
	var at := Vector2(c.size.x - 120, c.size.y - 110)
	var ink := Palette.INK
	c.draw_circle(at, 70.0, Color(Palette.WHITE, 0.85))
	c.draw_arc(at, 60.0, PI * 0.75, PI * 2.25, 40, Color(ink, 0.2), 8.0, true)
	var v := boat.km_h()
	var f := clampf(v / float(TOP.get(boat.tune.id, 50.0)), 0.0, 1.0)
	c.draw_arc(at, 60.0, PI * 0.75, PI * 0.75 + f * PI * 1.5, 40, UiKit.SKY, 8.0, true)
	c.draw_string(font, at + Vector2(-70, 6), str(roundi(v)), HORIZONTAL_ALIGNMENT_CENTER, 140, 34, ink)
	c.draw_string(font, at + Vector2(-70, 26), "km/h", HORIZONTAL_ALIGNMENT_CENTER, 140, 14, Color(ink, 0.7))
	var free := boat.depth + boat.tune.keel_y
	var low := free < SHOAL
	c.draw_string(font, at + Vector2(-70, 50), Fmt.t("%.1f m deep") % maxf(boat.depth, 0.0), HORIZONTAL_ALIGNMENT_CENTER, 140, 14, Color("c9402f") if low else Color(ink, 0.7))
	_wind(c, at + Vector2(-104, 30), heading)


## Kleiner Windanzeiger links neben dem Tacho.
func _wind(c: Control, at: Vector2, heading: float) -> void:
	c.draw_circle(at, 26.0, Color(Palette.WHITE, 0.85))
	var air := Waves.air
	var force := clampf(air.length() / 9.0, 0.0, 1.0)
	var dir := (air.normalized() if air.length() > 0.05 else Vector2.UP).rotated(heading)      # oben = Blickrichtung
	var side := dir.orthogonal()
	var long := lerpf(9.0, 17.0, force)
	c.draw_line(at - dir * long, at + dir * (long - 5.0), UiKit.INK, 4.0, true)
	c.draw_colored_polygon(PackedVector2Array([at + dir * long, at + dir * (long - 9.0) + side * 6.5, at + dir * (long - 9.0) - side * 6.5]), UiKit.INK)
