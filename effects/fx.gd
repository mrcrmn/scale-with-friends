class_name Fx
extends RefCounted
## Effekte auslösen, von überall mit einer Zeile: Fx.crate(...), Fx.impact(...), Fx.milestone(...).
## Jede Funktion ist ein Rezept aus den Bausteinen der Bühne (fx_stage.gd) samt Klang.
## Ohne Bühne (headless, --no-fx) laufen nur die Klänge, sonst passiert nichts.
##
## Abstufung: klein (Schritt, Hüpfer, Aufheben) – mittel (Kiste auf, Schraube fest, Bestellung) –
## groß (Server läuft, Training fertig) – riesig (Veröffentlichung, Seed, Series A).

const DUST: Array[Color] = [Color("cbbfa9"), Color("b9ad98"), Color("d6cbb8")]
const DUST_GRASS: Array[Color] = [Color("a9a77c"), Color("8f9a68"), Color("bdb38c")]
const DUST_SAND: Array[Color] = [Color("d3b988"), Color("c4a874"), Color("dfc79b")]
const SMOKE: Array[Color] = [Color("8d8a92"), Color("a5a2a8"), Color("77747d")]
const TIRE_SMOKE: Array[Color] = [Color("d5d2d2"), Color("c2bfc1")]
const PARTY: Array[Color] = [UiKit.CORAL, UiKit.MINT, UiKit.BUTTER, UiKit.SKY, UiKit.LILAC, Color("ff5f8f")]
const HOT: Array[Color] = [Color("ffa02e"), Color("ffc53d"), Color("ff7a22")]
const ARC: Array[Color] = [Color("5cb8ff"), Color("a6dcff"), Color("ffd84d")]
const GOLD: Array[Color] = [Color("ffc02e"), Color("f7b024"), Color("ffd257")]

static var stage: FxStage
static var _screws := Combo.new(9.0, 9)      ## Schrauben: Zeit zum Zielen lässt die Serie leben


## Bühne aufstellen (einmal je Welt, wenn der eigene Blob steht).
static func start(world: Node) -> void:
	var flags := OS.get_cmdline_user_args()
	if Args.is_headless() or flags.has("--no-fx"):
		return
	stage = FxStage.new(world)
	world.add_child(stage)
	world.add_child(FxWatch.new(world, stage))
	world.add_child(SettingsPanel.new(world))
	var at := flags.find("--fx-demo")
	if at >= 0:
		var only := flags[at + 1] if at + 1 < flags.size() and not flags[at + 1].begins_with("--") else ""
		world.add_child(FxDemo.new(world, stage, only))


static func _on() -> bool:
	return stage != null and is_instance_valid(stage) and stage.is_inside_tree()


static func _now() -> float:
	return Time.get_ticks_msec() / 1000.0


## Staubfarben je Untergrund (Van.Surface).
static func dust_of(surface: int) -> Array[Color]:
	match surface:
		Van.Surface.GRASS:
			return DUST_GRASS
		Van.Surface.SAND:
			return DUST_SAND
	return DUST


# ---------------------------------------------------------------------------
# Klein: Bewegung
# ---------------------------------------------------------------------------

## Ein Schritt. power: 0 gehen, 1 rennen.
static func step(pos: Vector3, surface: int, power: float, own: bool) -> void:
	var sound: String = ["step_hard", "step_grass", "step_sand"][clampi(surface, 0, 2)]
	Sfx.play(sound, pos, lerpf(-9.0, -3.0, power) - (3.0 if own else 0.0), lerpf(0.95, 1.08, power))
	if _on() and power > 0.5:
		stage.burst(FxParticles.Form.PUFF, 2, pos + Vector3.UP * 0.05, {"colors": dust_of(surface), "speed": Vector2(0.2, 0.7),
			"spread": 0.8, "life": Vector2(0.3, 0.55), "size": Vector2(0.09, 0.16), "ground": pos.y, "alpha": 0.7})


## Landung nach einem Sprung oder Sturz.
static func land(pos: Vector3, speed: float, surface: int) -> void:
	if not _on():
		return
	var k := clampf((speed - 2.5) / 9.0, 0.0, 1.0)
	stage.burst(FxParticles.Form.PUFF, 6 + int(k * 12.0), pos + Vector3.UP * 0.06, {"colors": dust_of(surface),
		"speed": Vector2(1.0, 1.6 + k * 3.0), "dir": Vector3.UP * 0.12, "spread": 0.95, "box": Vector3(0.18, 0.0, 0.18),
		"life": Vector2(0.35, 0.7), "size": Vector2(0.12, 0.2 + k * 0.14), "ground": pos.y})
	if k > 0.25:
		stage.wave(pos, dust_of(surface)[2], 0.7 + k * 0.9, 0.35)
		stage.shake(0.12 + k * 0.25, pos)


## Absprung: zwei Wölkchen unter den Füßen.
static func jump(pos: Vector3, surface: int) -> void:
	if _on():
		stage.burst(FxParticles.Form.PUFF, 4, pos + Vector3.UP * 0.05, {"colors": dust_of(surface), "speed": Vector2(0.6, 1.3),
			"dir": Vector3.DOWN * 0.1, "spread": 1.0, "life": Vector2(0.25, 0.45), "size": Vector2(0.09, 0.15), "ground": pos.y})


## Bauchklatscher.
static func flop(pos: Vector3, speed: float) -> void:
	var k := clampf(speed / 9.0, 0.15, 1.0)
	Sfx.play("flop", pos, lerpf(-9.0, 0.0, k))
	if not _on():
		return
	var ground := stage.ground_below(pos)
	var at := Vector3(pos.x, ground, pos.z)
	stage.burst(FxParticles.Form.PUFF, 8 + int(k * 10.0), at + Vector3.UP * 0.08, {"colors": DUST, "speed": Vector2(1.0, 3.0),
		"dir": Vector3.UP * 0.1, "spread": 0.95, "life": Vector2(0.35, 0.7), "size": Vector2(0.14, 0.3), "ground": ground})
	stage.burst(FxParticles.Form.STAR, 3 + int(k * 5.0), pos + Vector3.UP * 0.35, {"colors": [UiKit.BUTTER, Color("ffb347")],
		"speed": Vector2(1.6, 3.0), "spread": 0.6, "gravity": 5.0, "life": Vector2(0.6, 1.0), "size": Vector2(0.1, 0.17), "ground": ground})
	stage.wave(at, DUST[2], 0.8 + k * 0.7, 0.4)
	stage.shake(0.15 + k * 0.3, pos)


## Gegenstand aufgehoben: er streckt sich kurz.
static func lift(p: Prop) -> void:
	if _on() and p.is_inside_tree():
		stage.squash.hit(p.visual, -0.09, p.data.size)


## Gegenstand schlägt auf: Klang nach Gewicht, Staub, er staucht sich.
static func impact(p: Prop, speed: float) -> void:
	var k := clampf((speed - 1.5) / 6.0, 0.0, 1.0)
	var loud := lerpf(-11.0, 1.0, k)
	var heavy := p.mass > 8.0
	var paper := p.data is CrateData
	if heavy:
		Sfx.play("set_heavy", p.global_position, loud, clampf(1.18 - p.mass * 0.006, 0.8, 1.15))
	elif paper:
		Sfx.play("set_light", p.global_position, loud, clampf(1.15 - p.mass * 0.03, 0.85, 1.15))
	else:
		Sfx.play("clack", p.global_position, loud - 2.0, 1.1)
	if not _on():
		return
	stage.squash.hit(p.visual, 0.08 + k * 0.2, p.data.size)
	if not p.is_large():
		return
	var ground := stage.ground_below(p.global_position, 1.6)
	var half := p.data.size * 0.5
	var at := Vector3(p.global_position.x, ground + 0.05, p.global_position.z)
	stage.burst(FxParticles.Form.PUFF, 5 + int(k * 10.0) + (4 if heavy else 0), at, {"colors": DUST, "speed": Vector2(0.7, 1.4 + k * 2.0),
		"dir": Vector3.UP * 0.08, "spread": 0.96, "box": Vector3(half.x, 0.0, half.z), "life": Vector2(0.35, 0.75),
		"size": Vector2(0.1, 0.18 + k * 0.14), "ground": ground})
	if heavy:
		stage.shake(0.1 + k * 0.28, p.global_position)


# ---------------------------------------------------------------------------
# Mittel: Kisten, Schrauben, Rack
# ---------------------------------------------------------------------------

## Kiste platzt auf: Pappfetzen, Lichtstrahl, Plopp.
static func crate(pos: Vector3, color: Color, size: Vector3) -> void:
	Sfx.play("crate_open", pos, 0.0)
	if not _on():
		return
	var ground := stage.ground_below(pos)
	var half := size * 0.45
	stage.burst(FxParticles.Form.CARD, 26, pos + Vector3.UP * half.y, {"colors": [color, color.darkened(0.12), color.lightened(0.08)],
		"box": half, "speed": Vector2(2.2, 4.8), "dir": Vector3.UP, "spread": 0.55, "gravity": 11.0,
		"life": Vector2(1.6, 2.8), "size": Vector2(0.07, 0.2), "ground": ground, "delay": 0.17})
	stage.burst(FxParticles.Form.PUFF, 14, pos, {"colors": DUST, "box": half, "speed": Vector2(1.0, 2.6), "spread": 0.9,
		"life": Vector2(0.4, 0.8), "size": Vector2(0.18, 0.32), "ground": ground, "delay": 0.17})
	stage.burst(FxParticles.Form.STAR, 9, pos + Vector3.UP * half.y, {"colors": [UiKit.BUTTER, UiKit.CORAL, UiKit.MINT],
		"speed": Vector2(2.4, 4.2), "spread": 0.45, "gravity": 4.5, "life": Vector2(0.8, 1.3), "size": Vector2(0.09, 0.16),
		"ground": ground, "delay": 0.17})
	var beam := maxf(size.x, size.z)
	stage.burst(FxParticles.Form.BEAM, 1, Vector3(pos.x, ground + 0.02, pos.z), {"colors": [Color("ffdf9a")], "speed": Vector2.ZERO,
		"life": Vector2(0.95, 0.95), "size": Vector2(beam, beam) * 1.15, "delay": 0.15})
	stage.burst(FxParticles.Form.DOT, 12, pos + Vector3.UP * half.y, {"colors": [Color("ffd98a")], "box": half, "speed": Vector2(0.4, 1.2),
		"dir": Vector3.UP, "spread": 0.25, "life": Vector2(0.7, 1.3), "size": Vector2(0.05, 0.11), "delay": 0.2, "over": 0.35})
	stage.wave(Vector3(pos.x, ground, pos.z), Color("ffdf9a"), beam * 1.7, 0.45, 0.17)
	stage.flash(pos + Vector3.UP * (half.y + 0.35), Color("ffdca0"), 3.2, 4.5, 0.4)
	stage.shake(0.3, pos)


## Schraube sitzt (Minigame, Bildschirmkoordinaten): Funken, Ring und jedes Mal ein höherer Ton.
static func screw(at: Vector2) -> void:
	Sfx.play("screw", null, -4.0, Combo.pitch(_screws.hit(_now())))
	if _on():
		stage.overlay.sparks(at, Color("ffc04d"), 14)
		stage.shake(0.1)


## Neues Minigame: Die Tonleiter der Schrauben fängt unten an.
static func reset_screws() -> void:
	_screws.reset()


## Server bzw. Karte ist im Minigame eingerastet.
static func snap(at: Vector2, sound: String) -> void:
	Sfx.play(sound, null, -3.0)
	if _on():
		stage.overlay.sparks(at, UiKit.MINT, 10, 260.0)
		stage.shake(0.12)


## Rack wächst aus dem Boden: sechs Schläge die Tonleiter hinauf, Funken auf Höhe der Teile.
static func rack_built(rack: Rack) -> void:
	const PARTS := 6
	const TIME := 0.62
	var base := rack.global_position
	for i in PARTS:
		var y := Rack.HEIGHT * (i + 0.5) / PARTS
		var at := base + Vector3.UP * y
		rack.get_tree().create_timer(TIME * i / PARTS + 0.02).timeout.connect(func() -> void:
			Sfx.play("rack_part", at, -3.0, Combo.pitch(i)))
	if not _on():
		return
	var half := Vector3(Rack.WIDTH, 0.0, Rack.DEPTH) * 0.5
	for i in PARTS:
		var y := Rack.HEIGHT * (i + 0.5) / PARTS
		for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			var at := rack.to_global(Vector3(corner.x * half.x, y, corner.y * half.z))
			stage.burst(FxParticles.Form.SPARK, 6, at, {"colors": HOT, "speed": Vector2(1.5, 4.0), "spread": 0.9, "gravity": 9.0,
				"life": Vector2(0.35, 0.7), "size": Vector2(0.03, 0.055), "ground": base.y, "delay": TIME * i / PARTS})
	stage.burst(FxParticles.Form.PUFF, 18, base + Vector3.UP * 0.05, {"colors": DUST, "box": half, "speed": Vector2(0.8, 2.0),
		"dir": Vector3.UP * 0.1, "spread": 0.95, "life": Vector2(0.4, 0.8), "size": Vector2(0.15, 0.28), "ground": base.y})
	stage.wave(base, Color("ffdf9a"), 1.7, 0.6, TIME)
	stage.burst(FxParticles.Form.STAR, 12, base + Vector3.UP * Rack.HEIGHT, {"colors": [UiKit.BUTTER, UiKit.MINT, UiKit.SKY],
		"speed": Vector2(1.5, 3.2), "spread": 0.6, "gravity": 4.0, "life": Vector2(0.8, 1.3), "size": Vector2(0.09, 0.15),
		"ground": base.y, "delay": TIME})
	stage.shake(0.3, base)
	rack.get_tree().create_timer(TIME).timeout.connect(func() -> void:
		if _on():
			stage.word(rack.tr("RACK READY!"), base + Vector3.UP * (Rack.HEIGHT + 0.12), UiKit.BUTTER, 0.27))


## Server steckt im Rack (für alle sichtbar): Funken an den Schienen.
static func server_seated(rack: Rack, unit: int, height: int) -> void:
	var at := rack.to_global(Vector3(0.0, Rack.unit_local_y(unit) + height * RackModel.UNIT_HEIGHT * 0.5, Rack.DEPTH * 0.5 + 0.03))
	Sfx.play("latch", at, 0.0)
	if not _on():
		return
	for side: float in [-1.0, 1.0]:
		stage.burst(FxParticles.Form.SPARK, 14, at + rack.global_basis.x * side * Rack.OPENING * 0.5, {"colors": HOT,
			"dir": rack.global_basis.z + Vector3.UP * 0.4 + rack.global_basis.x * side * 0.5, "spread": 0.4, "speed": Vector2(1.5, 3.6),
			"gravity": 9.0, "life": Vector2(0.35, 0.7), "size": Vector2(0.028, 0.05), "ground": rack.global_position.y})
	stage.burst(FxParticles.Form.PUFF, 6, at, {"colors": DUST, "box": Vector3(0.2, 0.02, 0.02), "dir": rack.global_basis.z, "spread": 0.5,
		"speed": Vector2(0.5, 1.2), "life": Vector2(0.35, 0.6), "size": Vector2(0.08, 0.14)})
	stage.shake(0.22, at)


## Karte steckt im Server.
static func gpu_seated(rack: Rack, unit: int, height: int) -> void:
	var at := rack.to_global(Vector3(-0.12, Rack.unit_local_y(unit) + height * RackModel.UNIT_HEIGHT * 0.5, Rack.DEPTH * 0.5 + 0.04))
	Sfx.play("gpu_in", at, 0.0)
	if not _on():
		return
	stage.burst(FxParticles.Form.DOT, 14, at, {"colors": [UiKit.NEON, UiKit.SKY], "dir": rack.global_basis.z, "spread": 0.55,
		"speed": Vector2(0.5, 1.8), "life": Vector2(0.4, 0.8), "size": Vector2(0.05, 0.12)})
	stage.word("+1 GPU", at + rack.global_basis.z * 0.15, UiKit.NEON, 0.18)


## Strom liegt an: Die Leuchten laufen als Welle durchs Rack nach oben. fresh: erster Start (groß).
static func rack_online(rack: Rack, fresh: bool) -> void:
	var mid := rack.global_position + Vector3.UP
	Sfx.play("spin_up", mid, 0.0 if fresh else -5.0)
	if not _on():
		return
	const RUN := 0.75
	var front := Rack.DEPTH * 0.5 + 0.035
	for i in 26:
		var k := i / 25.0
		var y := lerpf(Rack.BASE, Rack.HEIGHT - 0.06, k)
		for side: float in [-1.0, 1.0]:
			stage.burst(FxParticles.Form.DOT, 1, rack.to_global(Vector3(side * (Rack.WIDTH * 0.5 - 0.035), y, front)), {
				"colors": [Color("5cffa0").lerp(Color("6fd0ff"), k)], "speed": Vector2.ZERO, "life": Vector2(0.6, 0.6),
				"size": Vector2(0.3, 0.3), "delay": 0.1 + RUN * k})
	for uid: int in rack.model.devices:
		var d: Dictionary = rack.model.devices[uid]
		var y := Rack.unit_local_y(d.unit) + int(d.height) * RackModel.UNIT_HEIGHT * 0.5
		for i in 5:
			stage.burst(FxParticles.Form.DOT, 1, rack.to_global(Vector3(lerpf(-0.2, 0.2, i / 4.0), y, front)), {"colors": [UiKit.NEON],
				"speed": Vector2.ZERO, "life": Vector2(0.7, 0.7), "size": Vector2(0.24, 0.24), "delay": 0.1 + RUN * y / Rack.HEIGHT + i * 0.03})
	if fresh:
		var top := rack.global_position + Vector3.UP * Rack.HEIGHT
		stage.burst(FxParticles.Form.STAR, 10, top, {"colors": [UiKit.NEON, UiKit.SKY, UiKit.BUTTER], "speed": Vector2(1.4, 2.8),
			"spread": 0.6, "gravity": 3.5, "life": Vector2(0.8, 1.3), "size": Vector2(0.08, 0.14), "ground": rack.global_position.y, "delay": RUN})
		stage.flash(mid + rack.global_basis.z * 0.9, Color("8dffc4"), 1.6, 3.5, 0.9)
		stage.word(rack.tr("ONLINE!"), top + Vector3.UP * 0.1, UiKit.NEON, 0.27)


# ---------------------------------------------------------------------------
# Strom, Hitze, Tor
# ---------------------------------------------------------------------------

## Sicherung fliegt: Blitz, Knall, Funkenregen, Rauch.
static func breaker_trip(pos: Vector3, out: Vector3) -> void:
	Sfx.play("zap", pos, 1.0)
	if not _on():
		return
	var ground := stage.ground_below(pos)
	stage.burst(FxParticles.Form.SPARK, 70, pos, {"colors": ARC + HOT, "dir": out + Vector3.UP * 0.35, "spread": 0.5, "speed": Vector2(1.8, 6.0),
		"gravity": 9.8, "life": Vector2(0.6, 1.4), "size": Vector2(0.03, 0.06), "ground": ground, "over": 0.3})
	stage.burst(FxParticles.Form.DOT, 3, pos + out * 0.08, {"colors": [Color("9fd6ff")], "speed": Vector2.ZERO, "life": Vector2(0.16, 0.24),
		"size": Vector2(0.7, 1.1)})
	stage.burst(FxParticles.Form.PUFF, 10, pos + out * 0.1, {"colors": SMOKE, "dir": Vector3.UP + out * 0.3, "spread": 0.3,
		"speed": Vector2(0.4, 1.1), "gravity": -0.4, "life": Vector2(1.0, 1.9), "size": Vector2(0.12, 0.24), "over": 0.5})
	stage.flash(pos + out * 0.35, Color("a9dcff"), 7.0, 7.0, 0.3)
	stage.word("ZAP!", pos + out * 0.25 + Vector3.UP * 0.35, Color("9fdcff"), 0.26)
	stage.shake(0.5, pos)


## Sicherung wieder drin.
static func breaker_reset(pos: Vector3, out: Vector3) -> void:
	Sfx.play("power_up", pos, -2.0)
	if _on():
		stage.burst(FxParticles.Form.DOT, 18, pos + out * 0.06, {"colors": [UiKit.NEON, UiKit.BUTTER], "dir": out + Vector3.UP * 0.6, "spread": 0.5,
			"speed": Vector2(0.6, 1.8), "life": Vector2(0.5, 1.0), "size": Vector2(0.05, 0.12)})
		stage.flash(pos + out * 0.4, Color("9dffc9"), 1.8, 4.0, 0.5)


## Rolltor ist unten bzw. oben angekommen.
static func door_end(pos: Vector3, width: float, closed: bool) -> void:
	Sfx.play("door_stop", pos, 0.0 if closed else -7.0, 1.0 if closed else 1.25)
	if _on() and closed:
		stage.burst(FxParticles.Form.PUFF, 16, pos + Vector3.UP * 0.05, {"colors": DUST, "box": Vector3(width * 0.5, 0.0, 0.05),
			"speed": Vector2(0.5, 1.7), "dir": Vector3.UP * 0.1, "spread": 0.95, "life": Vector2(0.4, 0.8), "size": Vector2(0.14, 0.26), "ground": pos.y})
		stage.shake(0.28, pos)


## Dampf über einem überhitzten oder kaputten Gerät.
static func steam(pos: Vector3, colors := SMOKE, count := 12, size := 1.0) -> void:
	if _on():
		stage.burst(FxParticles.Form.PUFF, count, pos, {"colors": colors, "box": Vector3(0.22, 0.05, 0.25) * minf(size, 1.0), "speed": Vector2(0.4, 1.0) * sqrt(size),
			"spread": 0.25, "gravity": -0.5 * size, "life": Vector2(1.1, 2.0), "size": Vector2(0.12, 0.26) * size, "over": 0.8})


# ---------------------------------------------------------------------------
# Van
# ---------------------------------------------------------------------------

## Staubfahne hinter einem Rad.
static func trail(pos: Vector3, vel: Vector3, surface: int) -> void:
	if _on():
		stage.burst(FxParticles.Form.PUFF, 1, pos + Vector3.UP * 0.12, {"colors": dust_of(surface), "dir": Vector3.UP * 0.7 + vel * 0.06, "spread": 0.35,
			"speed": Vector2(0.5, 1.5), "gravity": -0.15, "life": Vector2(0.7, 1.4), "size": Vector2(0.28, 0.5), "ground": pos.y, "alpha": 0.75})


## Reifenqualm beim Rutschen.
static func tire_smoke(pos: Vector3) -> void:
	if _on():
		stage.burst(FxParticles.Form.PUFF, 1, pos + Vector3.UP * 0.1, {"colors": TIRE_SMOKE, "spread": 0.5, "speed": Vector2(0.3, 1.0),
			"gravity": -0.3, "life": Vector2(0.6, 1.2), "size": Vector2(0.22, 0.42), "ground": pos.y, "alpha": 0.8})


## Aufprall. hit: Geschwindigkeitsänderung in m/s, pos etwa die Stelle des Aufpralls.
static func crash(pos: Vector3, hit: Vector3, inside: bool) -> void:
	var power := hit.length()
	var hard := power > 4.5
	var k := clampf((power - 2.0) / 9.0, 0.0, 1.0)
	Sfx.play("crash" if hard else "bump", pos, lerpf(-6.0, 2.0, k))
	if not _on():
		return
	stage.shake((0.3 + k * 0.6) * (1.0 if inside else 0.8), Vector3.INF if inside else pos)
	var ground := stage.ground_below(pos)
	stage.burst(FxParticles.Form.PUFF, 6 + int(k * 14.0), pos, {"colors": DUST, "dir": hit, "spread": 0.7, "speed": Vector2(1.0, 3.0),
		"life": Vector2(0.5, 0.9), "size": Vector2(0.2, 0.45), "ground": ground})
	if hard:
		stage.burst(FxParticles.Form.SPARK, 18 + int(k * 34.0), pos, {"colors": HOT, "dir": hit.normalized() + Vector3.UP * 0.5, "spread": 0.6,
			"speed": Vector2(2.5, 8.0), "gravity": 9.8, "life": Vector2(0.4, 1.0), "size": Vector2(0.035, 0.075), "ground": ground})
		stage.burst(FxParticles.Form.STAR, 5 + int(k * 6.0), pos + Vector3.UP * 0.3, {"colors": [UiKit.BUTTER, Color("ffb347")], "dir": hit.normalized() + Vector3.UP,
			"spread": 0.5, "speed": Vector2(2.0, 4.5), "gravity": 6.0, "life": Vector2(0.7, 1.2), "size": Vector2(0.14, 0.24), "ground": ground})
		stage.flash(pos, Color("ffc27a"), 3.0, 6.0, 0.2)
		stage.word("BONK!" if k < 0.5 else "CRASH!", pos + Vector3.UP * 0.9, Color("ffb347"), 0.42)


# ---------------------------------------------------------------------------
# Geld und Meilensteine
# ---------------------------------------------------------------------------

## Geldanzeige des HUD: Kontostand hinein, mitzählende Zahl heraus.
static func count_cash(value: float) -> float:
	return stage.overlay.count_cash(value) if _on() else value


## Bildschirmort der Geldanzeige: Dorthin fliegen die Münzen.
static func cash_spot(at: Vector2) -> void:
	if _on():
		stage.overlay.cash_at = at


## Ereignis der Simulation feiern (oder betrauern). places: Füße aller Blobs.
static func milestone(event: Dictionary, places: Array[Vector3]) -> void:
	var m := Milestones.of(event)
	if m.is_empty():
		return
	var tier: int = m.tier
	var sound := String(m.get("sound", ""))
	if sound != "":
		Sfx.play(sound, null, [-13.0, -7.0, -3.0, -1.0][tier])
	if not _on():
		return
	var bad := bool(m.get("bad", false))
	if bad:
		stage.overlay.glow(UiKit.ALARM, 0.3 if tier == Milestones.Tier.SMALL else 0.5)
		return
	if m.has("stamp"):
		stage.overlay.stamp(stage.tr(m.stamp), UiKit.RED if m.stamp == "ORDERED" else UiKit.BLUE)
	if tier < Milestones.Tier.BIG:
		return
	var color := color_of(m.get("color", &"BUTTER"))
	stage.overlay.banner(stage.tr(m.kicker), Milestones.headline(event), color, tier)
	party(places, Milestones.confetti(tier), tier == Milestones.Tier.HUGE)
	stage.overlay.glow(color, 0.35 if tier == Milestones.Tier.BIG else 0.55)
	stage.shake(Milestones.trauma(tier))
	stage.punch(4.0 if tier == Milestones.Tier.BIG else 9.0)


static func color_of(name: StringName) -> Color:
	return {&"CORAL": UiKit.CORAL, &"MINT": UiKit.MINT, &"SKY": UiKit.SKY, &"LILAC": UiKit.LILAC}.get(name, UiKit.BUTTER)


## Konfettikanonen links und rechts neben jedem Blob; huge: zweite Salve, Münzen und Lichtkegel.
static func party(places: Array[Vector3], count: int, huge: bool) -> void:
	if not _on() or count <= 0:
		return
	Sfx.play("confetti", null, -4.0)
	if huge:
		stage.get_tree().create_timer(0.55).timeout.connect(func() -> void: Sfx.play("confetti", null, -7.0, 1.1))
	var cam := stage.view()
	for foot in places:
		var ground := stage.ground_below(foot + Vector3.UP * 0.5)
		# Vor dem eigenen Blick zünden, bei den anderen rund um den Blob
		var fwd := Vector3.FORWARD
		if cam and cam.global_position.distance_to(foot) < 2.5:
			fwd = (cam.global_basis * Vector3.FORWARD * Vector3(1, 0, 1)).normalized()
		var side := fwd.cross(Vector3.UP).normalized()
		for s: float in [-1.0, 1.0]:
			var at := foot + fwd * 1.9 + side * s * 1.7 + Vector3.UP * 0.25
			var aim := Vector3.UP * 1.25 - side * s * 0.42 + fwd * 0.15
			for salvo in (2 if huge else 1):
				stage.burst(FxParticles.Form.CONFETTI, count / (2 if not huge else 4), at, {"colors": PARTY, "dir": aim, "spread": 0.3,
					"speed": Vector2(5.0, 11.5), "gravity": 5.2, "life": Vector2(2.6, 4.6), "size": Vector2(0.05, 0.095), "ground": ground,
					"delay": salvo * 0.55, "over": 0.12})
			stage.burst(FxParticles.Form.STAR, 8 if huge else 4, at, {"colors": [UiKit.BUTTER, UiKit.CORAL, UiKit.SKY], "dir": aim, "spread": 0.35,
				"speed": Vector2(3.5, 6.5), "gravity": 5.0, "life": Vector2(1.2, 2.0), "size": Vector2(0.1, 0.18), "ground": ground})
			stage.burst(FxParticles.Form.PUFF, 5, at, {"colors": [Color("e9e2d6")], "dir": aim, "spread": 0.4, "speed": Vector2(1.0, 2.6),
				"life": Vector2(0.4, 0.8), "size": Vector2(0.15, 0.3), "ground": ground})
			if huge:
				stage.burst(FxParticles.Form.BEAM, 1, Vector3(at.x, ground + 0.02, at.z), {"colors": [Color("ffe2a0")], "speed": Vector2.ZERO,
					"life": Vector2(1.6, 1.6), "size": Vector2(1.0, 1.0)})
		if huge:
			stage.burst(FxParticles.Form.COIN, 30, foot + fwd * 2.4 + Vector3.UP * 0.3, {"colors": GOLD, "dir": Vector3.UP, "spread": 0.28,
				"speed": Vector2(3.5, 6.5), "gravity": 9.8, "life": Vector2(2.4, 3.6), "size": Vector2(0.09, 0.13), "ground": ground, "over": 0.5})


## Schritt der Zielführung abgeschlossen: kurzes Glitzern vor dem Blob.
static func step_done(foot: Vector3) -> void:
	Sfx.play("sparkle", null, -12.0)
	if not _on():
		return
	var cam := stage.view()
	if cam == null:
		return
	var at := foot + (cam.global_basis * Vector3.FORWARD * Vector3(1, 0, 1)).normalized() * 1.8 + Vector3.UP * 0.3
	stage.burst(FxParticles.Form.CONFETTI, 34, at, {"colors": PARTY, "dir": Vector3.UP, "spread": 0.35, "speed": Vector2(3.5, 7.5), "gravity": 5.2,
		"life": Vector2(1.6, 2.8), "size": Vector2(0.045, 0.08), "ground": stage.ground_below(at)})
	stage.burst(FxParticles.Form.STAR, 6, at, {"colors": [UiKit.BUTTER, UiKit.MINT], "spread": 0.4, "speed": Vector2(2.5, 4.5), "gravity": 5.0,
		"life": Vector2(0.9, 1.5), "size": Vector2(0.08, 0.14), "ground": stage.ground_below(at)})
