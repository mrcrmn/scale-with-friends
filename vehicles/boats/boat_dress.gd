class_name BoatDress
## Was ein fahrbares Boot persönlich macht: Name und Kennzeichen, Gebrauchsspuren, Aufkleber und bewegte Teile
## (Schraube, Motor, Ruder, Steuerrad, Hebel, Zeiger, Kompass, Echolot, Kurbeln). Alles nur fürs Auge.

const SIDES: Array[float] = [-1.0, 1.0]
const DIAL := 2.2                ## rad vom Mittelstrich bis zum Anschlag
const REDRAW := 0.25             ## s zwischen zwei Bildern des Echolots


static func on(b: Boat) -> void:
	match b.tune.id:
		&"dinghy": _dinghy(b.model, b.title, b.index)
		&"workboat": _workboat(b.model, b.title)
		&"pedalo": _pedalo(b.model, b.title, b.index)
	var screen := b.model.part(&"Screen")
	if screen:
		var small := b.tune.id == &"dinghy"
		var l := Shapes.label("", 64, Color("9ff0d4"))
		l.name = "Echolot"
		l.outline_size = 0
		l.shaded = false
		l.double_sided = false
		l.line_spacing = -8.0
		l.pixel_size = 0.00030 if small else 0.00040
		l.position.z = 0.0035
		l.visibility_range_end = 5.0
		screen.add_child(l)


static func _dinghy(m: BoatModel, title: String, index: int) -> void:
	for s in SIDES:
		var out := Vector3(s * 0.89, 0.455, 0)
		m.letter(TranslationServer.translate(title), Vector3(s * 0.883, 0.312, 0.60), out, 0.105, Palette.WHITE)
		m.letter("SWF·%04d" % (42 + index * 86), Vector3(s * 0.80, 0.372, -0.70), Vector3(s * 0.62, 0.78, -0.12), 0.062, Palette.WHITE)
	m.letter("15 AI", Vector3(0.14, 0.73, 1.80), Vector3.RIGHT, 0.085, Color("ef6b4c"), &"Motor", 16.0)
	m.letter("15 AI", Vector3(-0.14, 0.73, 1.80), Vector3.LEFT, 0.085, Color("ef6b4c"), &"Motor", 16.0)
	m.letter(TranslationServer.translate("DO NOT POP"), Vector3(0, 0.275, 1.628), Vector3.BACK, 0.06, Color("3b2a20"), &"", 14.0)
	Wear.add_all(m, [
		[&"boat_algae", Vector3(0.88, 0.07, 0.6), Vector3(0.75, -0.6, 0).normalized(), Vector2(2.4, 0.16), 0.0, 0.5],
		[&"boat_algae", Vector3(-0.88, 0.07, 0.6), Vector3(-0.75, -0.6, 0).normalized(), Vector2(2.4, 0.16), 0.0, 0.5],
		[&"boat_scrape", Vector3(0.905, 0.21, -0.35), Vector3.RIGHT, Vector2(0.8, 0.16), 0.04, 0.55],
		[&"boat_scrape", Vector3(-0.905, 0.21, 1.25), Vector3.LEFT, Vector2(0.6, 0.14), -0.05, 0.5],
		[&"boat_puddle", Vector3(0.12, 0.12, 0.95), Vector3.UP, Vector2(0.55, 0.42), 0.5, 0.7],
		[&"boat_prints", Vector3(-0.12, 0.12, -0.35), Vector3.UP, Vector2(0.3, 1.0), 0.1, 0.5],
		[&"boat_sticker_duck", Vector3(-0.30, 0.20, 1.63), Vector3.BACK, Vector2(0.17, 0.17), -0.12],
		[&"boat_gull", Vector3(0.62, 0.42, -0.35), Vector3.UP, Vector2(0.18, 0.18), 0.8, 0.9],
	])


static func _workboat(m: BoatModel, title: String) -> void:
	for s in SIDES:
		m.letter(TranslationServer.translate(title), Vector3(s * 1.262, 0.60, 0.62), Vector3(s, 0.02, 0), 0.17, Palette.WHITE)
		m.letter("SWF·0503", Vector3(s * 0.985, 0.86, -2.22), Vector3(s * 0.93, -0.02, -0.36), 0.12, Palette.WHITE)
	m.letter(TranslationServer.translate(title), Vector3(0, 0.56, 3.445), Vector3.BACK, 0.15, Palette.WHITE)
	m.letter(TranslationServer.translate("PORT 443"), Vector3(0, 0.38, 3.445), Vector3.BACK, 0.085, Palette.WHITE)
	m.letter(TranslationServer.translate("MAX. 4 USERS OR 1.2 T OF TECHNICAL DEBT"), Vector3(0, 1.06, -0.538), Vector3.BACK, 0.035, Palette.INK, &"", 6.0)
	Wear.add_all(m, [
		[&"boat_algae", Vector3(1.20, 0.06, 1.3), Vector3.RIGHT, Vector2(4.0, 0.22), 0.0, 0.7],
		[&"boat_algae", Vector3(-1.20, 0.06, 1.3), Vector3.LEFT, Vector2(4.0, 0.22), 0.0, 0.7],
		[&"boat_scrape", Vector3(1.24, 0.42, -0.35), Vector3.RIGHT, Vector2(1.3, 0.24), 0.03, 0.8],
		[&"boat_scrape", Vector3(-1.24, 0.40, 1.85), Vector3.LEFT, Vector2(1.1, 0.22), -0.04, 0.8],
		[&"boat_rust", Vector3(0.72, 0.24, 3.45), Vector3.BACK, Vector2(0.26, 0.40), 0.0, 0.8],
		[&"boat_rust", Vector3(1.24, 0.50, 2.86), Vector3.RIGHT, Vector2(0.22, 0.42), 0.0, 0.6],
		[&"boat_prints", Vector3(-0.35, 0.315, 2.1), Vector3.UP, Vector2(0.34, 1.7), 0.18, 0.55],
		[&"boat_puddle", Vector3(0.55, 0.315, 2.75), Vector3.UP, Vector2(0.8, 0.6), 0.9, 0.6],
		[&"boat_coffee", Vector3(-0.52, 1.545, -0.74), Vector3.UP, Vector2(0.13, 0.13), 0.4, 0.9],
		[&"boat_sticker_cloud", Vector3(-0.62, 0.93, -0.53), Vector3.BACK, Vector2(0.18, 0.18), 0.1],
		[&"boat_sticker_anchor", Vector3(-0.30, 1.02, -0.53), Vector3.BACK, Vector2(0.13, 0.13), -0.2],
		[&"boat_gull", Vector3(0.5, 2.462, -0.75), Vector3.UP, Vector2(0.3, 0.3), 0.3],
		[&"boat_gull", Vector3(-0.35, 1.135, -2.75), Vector3.UP, Vector2(0.22, 0.22), 2.1],
	])


static func _pedalo(m: BoatModel, title: String, index: int) -> void:
	for s in SIDES:
		m.letter(TranslationServer.translate(title), Vector3(s * 0.851, 0.075, 0.0), Vector3(s, 0.32, 0), 0.10, Palette.WHITE)
	m.letter(str(7 + index * 2), Vector3(0, 0.62, -1.545), Vector3(0, 0.18, -1), 0.2, Color("8f7ad6"), &"", 40.0)
	m.letter(TranslationServer.translate("INVESTORS SIT IN THE BACK"), Vector3(0, 0.264, 1.40), Vector3.UP, 0.055, Palette.INK, &"", 9.0)
	Wear.add_all(m, [
		[&"boat_algae", Vector3(0.85, -0.02, 0.0), Vector3.RIGHT, Vector2(2.8, 0.17), 0.0, 0.6],
		[&"boat_algae", Vector3(-0.85, -0.02, 0.0), Vector3.LEFT, Vector2(2.8, 0.17), 0.0, 0.6],
		[&"boat_prints", Vector3(0.0, 0.275, -0.5), Vector3.UP, Vector2(0.3, 1.0), 0.6, 0.5],
		[&"boat_puddle", Vector3(-0.42, 0.275, -0.72), Vector3.UP, Vector2(0.42, 0.34), 0.2, 0.6],
		[&"boat_sticker_heart", Vector3(0.62, 0.275, -1.1), Vector3.UP, Vector2(0.24, 0.24), 0.4],
		[&"boat_gull", Vector3(-0.2, 1.60, -1.5), Vector3.UP, Vector2(0.16, 0.16), 0.3, 0.9],
	])


static func animate(b: Boat, dt: float) -> void:
	var m := b.model
	var d := b.drive
	var t := b.tune
	var spun: float = m.get_meta(&"spun", 0.0)
	match t.kind:
		BoatTuning.Kind.OUTBOARD:
			spun = fmod(spun + d.spin * 42.0 * dt * (1.0 if d.push >= 0.0 else -1.0), TAU)
			m.turn(&"Motor", Basis(Vector3.UP, -d.angle))
			m.turn(&"Prop", Basis(Vector3.BACK, spun))
		BoatTuning.Kind.SHAFT:
			spun = fmod(spun + d.spin * 30.0 * dt * (1.0 if d.push >= 0.0 else -1.0), TAU)
			m.turn(&"Prop", Basis(Vector3.BACK, spun))
			m.turn(&"Rudder", Basis(Vector3.UP, -d.angle))
			m.turn(&"Wheel", Basis(Vector3.BACK, d.steer * 2.6))
			m.turn(&"Lever", Basis(Vector3.RIGHT, -d.lever * 0.65))
			_needles(b, dt)
		BoatTuning.Kind.PEDAL:
			m.turn(&"Crank0", Basis(Vector3.RIGHT, -d.crank))
			m.turn(&"Crank1", Basis(Vector3.RIGHT, -d.crank - PI * 0.5))
			m.turn(&"Paddle", Basis(Vector3.RIGHT, -d.crank * 1.6))
			m.turn(&"Tiller", Basis(Vector3.UP, -d.steer * 0.55))
			m.turn(&"Rudder", Basis(Vector3.UP, -d.angle))
	m.set_meta(&"spun", spun)
	_sounder(b, dt)


static func _needles(b: Boat, dt: float) -> void:
	var m := b.model
	var on := 1.0 if b.drive.running else 0.0
	var now: Vector4 = m.get_meta(&"dials", Vector4(-1, -1, -1, 0))
	var shake := sin(Time.get_ticks_msec() * 0.031) * 0.012 * on
	var goal := Vector4(lerpf(-1.0, 1.0, b.drive.rpm / (b.tune.max_rpm * 1.15)) + shake if on > 0.0 else -1.0,
		lerpf(-1.0, 1.0, clampf(b.km_h() / 40.0, 0.0, 1.0)), lerpf(-1.0, 0.45, on) + sin(b.rotation.x * 6.0) * 0.1, b.drive.steer)
	now = now.lerp(goal, 1.0 - exp(-6.0 * dt))
	m.set_meta(&"dials", now)
	m.turn(&"NeedleRpm", Basis(Vector3.BACK, -now.x * DIAL))
	m.turn(&"NeedleSpeed", Basis(Vector3.BACK, -now.y * DIAL))
	m.turn(&"NeedleFuel", Basis(Vector3.BACK, -now.z * DIAL * 0.6))
	m.turn(&"NeedleRudder", Basis(Vector3.BACK, now.w * DIAL * 0.6))
	m.turn(&"Compass", Basis(Vector3.UP, -b.global_rotation.y))
	var sweep: float = m.get_meta(&"sweep", 0.0)
	sweep = fmod(sweep + dt * 2.4 * on, TAU)
	m.set_meta(&"sweep", sweep)
	m.turn(&"Radar", Basis(Vector3.UP, sweep))


## Echolot: Tiefe, Tempo und eine Zeile Weisheit. Zeichnet nur, wer davorsitzt.
static func _sounder(b: Boat, dt: float) -> void:
	var screen := b.model.part(&"Screen")
	if screen == null:
		return
	var l := screen.get_node_or_null("Echolot") as Label3D
	if l == null:
		return
	var wait: float = l.get_meta(&"wait", 0.0) - dt
	if wait <= 0.0:
		wait = REDRAW
		l.text = sounder_text(b.depth, b.km_h(), b.aground) if b.drive.running else ""
	l.set_meta(&"wait", wait)


static func sounder_text(depth: float, km_h: float, aground: bool) -> String:
	if aground:
		return Fmt.t("BEACH MODE\nplease push")
	var note := Fmt.t("shallow learning") if depth < 1.4 else Fmt.t("deep learning") if depth > 3.6 else Fmt.t("depth is fine")
	return "%.1f m\n%d km/h\n%s" % [maxf(depth, 0.0), roundi(km_h), note]
