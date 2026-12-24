class_name FishReadout
extends RefCounted
## Angeln im HUD: oben, was gerade zu tun ist; beim Ausholen die Weite um das Fadenkreuz; beim Biss ein großer
## Zeitring; im Drill die Schnurspannung mit grünem Bereich, wohin der Fisch zieht und wie müde er schon ist;
## am Ende der Ring für den Kescher. Alles kommt aus RodHand.readout().

const BAR := Vector2(380, 26)
const LOW := 0.11                ## wie FishFight
const HIGH := 0.94
const TOP := 1.12                ## rechter Rand des Balkens

var _drop := 0.0
var _pop := 0.0
var _t := 0.0
var _last := Angler.Phase.READY
var _lean := 0.0


func draw(c: Control, d: Dictionary, dt: float, toasts := 0) -> void:
	_t += dt
	_drop = lerpf(_drop, 46.0 * maxi(toasts - 1, 0), 1.0 - exp(-dt * 12.0))
	if d.is_empty():
		return
	var friend := String(d.get("friend", ""))
	if friend != "":
		_pill(c, Fmt.t("X: Hold the net for %s") % friend, UiKit.LILAC_BG, 58.0)
	if not d.has("phase") or not d.able:
		return
	if d.phase != _last:
		_last = d.phase
		_pop = 1.0
	_pop = maxf(_pop - dt * 3.5, 0.0)
	_status(c, d)
	match int(d.phase):
		Angler.Phase.WINDUP:
			_swing(c, d.power)
		Angler.Phase.BITE:
			_bite(c, d)
		Angler.Phase.FIGHT:
			_fight(c, d, dt)
		Angler.Phase.NET:
			_net(c, d)


func _status(c: Control, d: Dictionary) -> void:
	var text := ""
	var tint := UiKit.PAPER
	match int(d.phase):
		Angler.Phase.READY:
			text = Fmt.t("Hold LMB: Swing back, let go to cast")
			var s: Dictionary = d.spot
			if not s.is_empty() and s.distance < 130.0:
				if s.inside:
					text += " · " + (Fmt.t("The water is glowing!") if s.shiny else Fmt.t("Gulls overhead, good spot"))
				else:
					text += " · " + Fmt.t("Gulls circling %d m away") % roundi(s.distance)
		Angler.Phase.WAIT:
			text = Fmt.t("Wait until the float goes under · Hold LMB: Reel in")
		Angler.Phase.BITE:
			text = Fmt.t("LMB: Strike!")
			tint = UiKit.BUTTER
		Angler.Phase.FIGHT:
			if d.run:
				text = Fmt.t("It runs! Let go and give it line")
				tint = UiKit.ALARM_BG
			elif d.tension > HIGH:
				text = Fmt.t("Too tight! Let go")
				tint = UiKit.ALARM_BG
			elif d.tension < LOW:
				text = Fmt.t("Too loose! Hold LMB: Reel in")
				tint = UiKit.BUTTER
			else:
				text = Fmt.t("Hold LMB: Reel in · A D: Lean against it")
		Angler.Phase.NET:
			text = Fmt.t("X: Net it!") if d.calm else Fmt.t("Wait until it holds still")
			tint = UiKit.MINT if d.calm else UiKit.PAPER
	if d.note != "":
		text = Fmt.t(d.note)
		tint = d.tint
	if text != "":
		_pill(c, text, tint, 0.0)


func _pill(c: Control, text: String, tint: Color, down: float) -> void:
	text = KeyText.show(text)
	var font := UiKit.font(&"bold")
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
	var r := Rect2(Vector2((c.size.x - w) * 0.5 - 20.0, 104.0 + _drop + down), Vector2(w + 40.0, 40.0))
	c.draw_style_box(UiKit.box(Color(tint, 0.95), 18, 2, UiKit.INK, 3, 0), r)
	c.draw_string(font, r.position + Vector2(20.0, 26.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, UiKit.INK)


## Ausholen: Bogen um das Fadenkreuz und die Weite
func _swing(c: Control, power: float) -> void:
	var mid := c.size * 0.5
	c.draw_arc(mid, 40.0, PI * 0.75, PI * 2.25, 48, Color(UiKit.INK, 0.45), 11.0, true)
	c.draw_arc(mid, 40.0, PI * 0.75, PI * 0.75 + PI * 1.5 * maxf(power, 0.01), 48, UiKit.MINT.lerp(UiKit.BUTTER, power), 7.0, true)
	_word(c, "%d m" % roundi(Angler.reach_of(power)), mid + Vector2(0, 62.0), 20, UiKit.PAPER)


## Biss: großes Ausrufezeichen im Ring, der abläuft
func _bite(c: Control, d: Dictionary) -> void:
	var mid := Vector2(c.size.x * 0.5, c.size.y * 0.40)
	var tier := int(d.tier)
	var color := FishRarity.color(tier) if tier >= FishRarity.Tier.RARE else UiKit.BUTTER
	var r := 46.0 * (1.0 + 0.35 * _pop + 0.04 * sin(_t * 30.0))
	c.draw_circle(mid, r + 5.0, UiKit.INK)
	c.draw_circle(mid, r, color)
	c.draw_arc(mid, r + 13.0, -PI * 0.5, -PI * 0.5 + TAU * float(d.bite), 48, UiKit.INK, 11.0, true)
	c.draw_arc(mid, r + 13.0, -PI * 0.5, -PI * 0.5 + TAU * float(d.bite), 48, UiKit.PAPER, 6.0, true)
	var font := UiKit.font(&"title")
	c.draw_string(font, mid + Vector2(-60.0, 22.0), "!", HORIZONTAL_ALIGNMENT_CENTER, 120.0, 64, UiKit.INK)


## Drill: Spannung, Seite, Kraft und Abstand
func _fight(c: Control, d: Dictionary, dt: float) -> void:
	var tier := maxi(int(d.tier), 0)
	var at := Vector2((c.size.x - BAR.x) * 0.5, c.size.y * 0.70)
	var shake := float(d.strain)
	if shake > 0.05:
		at += Vector2(sin(_t * 71.0), cos(_t * 83.0)) * 4.0 * shake
	var box := Rect2(at, BAR)
	c.draw_style_box(UiKit.box(Color(UiKit.PAPER, 0.96), 13, 3, UiKit.INK, 4, 0), box)
	var inner := box.grow(-4.0)
	var x := func(v: float) -> float: return inner.position.x + inner.size.x * clampf(v / TOP, 0.0, 1.0)
	c.draw_rect(Rect2(inner.position, Vector2(x.call(LOW) - inner.position.x, inner.size.y)), Color(UiKit.MUTE, 0.55))
	c.draw_rect(Rect2(Vector2(x.call(LOW), inner.position.y), Vector2(x.call(HIGH) - x.call(LOW), inner.size.y)), Color(UiKit.MINT, 0.65))
	c.draw_rect(Rect2(Vector2(x.call(0.72), inner.position.y), Vector2(x.call(HIGH) - x.call(0.72), inner.size.y)), Color(UiKit.BUTTER, 0.8))
	c.draw_rect(Rect2(Vector2(x.call(HIGH), inner.position.y), Vector2(inner.end.x - x.call(HIGH), inner.size.y)), UiKit.CORAL)
	var m: float = x.call(float(d.tension))
	c.draw_style_box(UiKit.box(UiKit.PAPER, 6, 3, UiKit.INK, 0, 0), Rect2(m - 7.0, box.position.y - 7.0, 14.0, BAR.y + 14.0))
	if shake > 0.02:                                  # so nah am Reißen
		c.draw_style_box(UiKit.box(UiKit.CORAL, 5, 2, UiKit.INK, 0, 0), Rect2(box.position.x, box.position.y - 18.0, maxf(BAR.x * shake, 10.0), 9.0))
	# Fisch: Farbe der Stufe, Kraft als Ring, Abstand daneben
	_lean = lerpf(_lean, float(d.lean), 1.0 - exp(-12.0 * dt))
	var mid := Vector2(c.size.x * 0.5, box.end.y + 38.0)
	var wide := 120.0
	c.draw_line(mid - Vector2(wide, 0), mid + Vector2(wide, 0), Color(UiKit.INK, 0.55), 8.0, true)
	c.draw_line(mid - Vector2(wide - 1.0, 0), mid + Vector2(wide - 1.0, 0), Color(UiKit.PAPER, 0.9), 4.0, true)
	var good := float(d.hold)
	if absf(d.side) > 0.12:                          # dorthin gehört die Rute: weg vom Fisch
		var out := -signf(d.side)
		for i in 3:
			var tip := mid + Vector2(out * (wide * 0.45 + i * 20.0 + 6.0 * fmod(_t * 1.6, 1.0)), 0)
			c.draw_polyline(PackedVector2Array([tip + Vector2(-out * 8.0, -10), tip, tip + Vector2(-out * 8.0, 10)]), UiKit.INK, 8.0, true)
			c.draw_polyline(PackedVector2Array([tip + Vector2(-out * 8.0, -10), tip, tip + Vector2(-out * 8.0, 10)]), UiKit.MINT if good > 0.6 else UiKit.BUTTER, 4.0, true)
	var hand := mid + Vector2(_lean * wide, 0)
	c.draw_style_box(UiKit.box(UiKit.MINT if good > 0.6 else UiKit.CORAL if good < -0.1 else UiKit.PAPER, 6, 3, UiKit.INK, 0, 0), Rect2(hand - Vector2(7, 17), Vector2(14, 34)))
	var fish := mid + Vector2(float(d.side) * wide, 0)
	var color := FishRarity.color(tier)
	c.draw_circle(fish, 21.0, UiKit.INK)
	c.draw_circle(fish, 18.5, color)
	c.draw_arc(fish, 25.0, -PI * 0.5, -PI * 0.5 + TAU * maxf(float(d.energy), 0.001), 40, UiKit.INK, 8.0, true)
	c.draw_arc(fish, 25.0, -PI * 0.5, -PI * 0.5 + TAU * maxf(float(d.energy), 0.001), 40, UiKit.CORAL if d.run else UiKit.PAPER, 4.5, true)
	c.draw_texture_rect(UiKit.icon_tex("fish", 26), Rect2(fish - Vector2(13, 13), Vector2(26, 26)), false)
	_word(c, "%d m" % ceili(float(d.distance)), Vector2(box.end.x + 40.0, box.get_center().y + 7.0), 20, UiKit.PAPER)


## Kescher: Ring läuft ab, grün = jetzt
func _net(c: Control, d: Dictionary) -> void:
	var mid := Vector2(c.size.x * 0.5, c.size.y * 0.66)
	var r := 38.0 * (1.12 if d.calm else 1.0) + (3.0 * sin(_t * 26.0) if not d.calm else 0.0)
	c.draw_circle(mid, r + 4.0, UiKit.INK)
	c.draw_circle(mid, r, UiKit.MINT if d.calm else FishRarity.PALE[maxi(int(d.tier), 0)])
	c.draw_arc(mid, r + 11.0, -PI * 0.5, -PI * 0.5 + TAU * maxf(float(d.net), 0.001), 48, UiKit.INK, 10.0, true)
	c.draw_arc(mid, r + 11.0, -PI * 0.5, -PI * 0.5 + TAU * maxf(float(d.net), 0.001), 48, UiKit.PAPER if d.net > 0.3 else UiKit.CORAL, 5.5, true)
	c.draw_texture_rect(UiKit.icon_tex("fish", 40), Rect2(mid - Vector2(20, 20), Vector2(40, 40)), false)


static func _word(c: Control, text: String, at: Vector2, fs: int, color: Color) -> void:
	var font := UiKit.font(&"title")
	c.draw_string_outline(font, at - Vector2(70, 0), text, HORIZONTAL_ALIGNMENT_CENTER, 140.0, fs, 8, UiKit.INK)
	c.draw_string(font, at - Vector2(70, 0), text, HORIZONTAL_ALIGNMENT_CENTER, 140.0, fs, color)
