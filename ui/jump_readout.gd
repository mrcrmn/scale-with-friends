class_name JumpReadout
extends RefCounted
## Sprungweite der Park & Fly Open im HUD: groß oben in der Mitte, zählt im Flug mit und steht danach
## kurz mit den Zugaben still. Bei Rekorden übernimmt das Band aus effects/fx_overlay.gd.

const LIVE := 64
const DONE := 52

var _pop := 0.0                   ## kurzes Hüpfen beim Aufsetzen
var _was_live := false


func draw(c: Control, d: Dictionary, delta: float) -> void:
	if d.is_empty() or d.kind in [&"record", &"day"]:
		_was_live = false
		return
	if _was_live and not d.live:
		_pop = 1.0
	_was_live = d.live
	_pop = maxf(0.0, _pop - delta * 3.0)
	var font := UiKit.font(&"title")
	var bold := UiKit.font(&"bold")
	var fs := roundi((LIVE if d.live else DONE) * (1.0 + 0.18 * _pop))
	var text := Fmt.t("%.1f m") % float(d.meters)
	# Breite nach der längsten Zahl derselben Stellenzahl, sonst zittert das Schild beim Zählen
	var w := font.get_string_size(Fmt.t("%.1f m") % (88.8 if float(d.meters) < 100.0 else 888.8), HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 56.0
	if d.bonus != "":
		w = maxf(w, bold.get_string_size(d.bonus, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x + 48.0)
	var h := fs + (54.0 if d.bonus != "" else 26.0)
	var at := Vector2(c.size.x * 0.5, c.size.y * 0.19)
	var r := Rect2(at - Vector2(w, h) * 0.5, Vector2(w, h))
	c.draw_style_box(UiKit.box(Color(UiKit.BUTTER if d.live else UiKit.PAPER, 0.96), 22, 3, UiKit.INK, 4, 0), r)
	c.draw_string(font, Vector2(r.position.x, r.position.y + 12.0 + fs * 0.8), text, HORIZONTAL_ALIGNMENT_CENTER, w, fs, UiKit.INK)
	if d.bonus != "":
		c.draw_string(bold, Vector2(r.position.x, r.end.y - 15.0), d.bonus, HORIZONTAL_ALIGNMENT_CENTER, w, 18, UiKit.SOFT)
