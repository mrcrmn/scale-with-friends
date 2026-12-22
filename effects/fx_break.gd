class_name FxBreak
extends RefCounted
## Effekte zum Umfahren (BreakKind.effect), Rezepte auf der Bühne aus fx.gd: Bretter, Blech, Laub, Glas …
## Die Farben kommen vom Stück selbst, ein roter Briefkasten splittert also rot.

const GLINT: Array[Color] = [Color("e6f6ff"), Color("bfe3f5"), Color("ffffff")]
const SPRAY: Array[Color] = [Color("bfe6f7"), Color("e4f6fc"), Color("8fcdea")]
const JET := 4.5                 ## s, so lange sprudelt ein Hydrant
const HUSH := 0.35              ## s zwischen zwei Wörtern: Ein ganzer Zaun ruft nur einmal
const WORDS := {&"wood": ["CRACK!", "SPLINTER!"], &"metal": ["CLANG!", "CLONK!"], &"plastic": ["POP!", "BOINK!"],
	&"leaves": ["RUSTLE!", "FWOOSH!"], &"stone": ["CRUNCH!", "THUD!"], &"glass": ["CRASH!", "SMASH!"], &"cloth": ["FLAP!", "FLOOF!"],
	&"hydrant": ["SPLASH!", "GUSH!"], &"pole": ["BOING!", "CLONG!"]}


static var _said := -INF


## Ein Stück ist umgefahren. at: Mitte des Treffers, foot: sein Fuß, way: Geschwindigkeit des Vans,
## k: Wucht 0–1, size: Maße, colors: Farben des Stücks, inside: der eigene Blob sitzt im Van.
static func hit(kind: BreakKind, at: Vector3, foot: Vector3, way: Vector3, k: float, size: Vector3, colors: Array[Color], inside: bool) -> void:
	Sfx.play(kind.sound, at, lerpf(-7.0, 1.5, k), lerpf(1.12, 0.94, k))
	if not Fx._on():
		return
	var stage := Fx.stage
	var dir := way.normalized() + Vector3.UP * 0.55
	var fast := clampf(way.length() / 18.0, 0.25, 1.0)
	var ground := foot.y + 0.02
	var half := (size * 0.5).min(Vector3(1.2, 1.2, 1.2)) * 0.7
	stage.shake((0.16 + k * 0.45) * (1.0 if inside else 0.7), Vector3.INF if inside else at)
	stage.burst(FxParticles.Form.PUFF, 7 + int(k * 12.0), Vector3(at.x, ground + 0.15, at.z), {"colors": Fx.DUST, "dir": dir, "spread": 0.75, "box": Vector3(half.x, 0.1, half.z),
		"speed": Vector2(1.0, 3.5) * (0.6 + fast), "life": Vector2(0.5, 1.0), "size": Vector2(0.2, 0.5), "ground": ground})
	var chips := {"colors": colors, "dir": dir, "spread": 0.5, "box": half, "speed": Vector2(3.0, 10.0) * fast, "gravity": 9.8,
		"life": Vector2(0.9, 2.2), "size": Vector2(0.05, 0.13), "ground": ground}
	match kind.effect:
		&"wood":
			stage.burst(FxParticles.Form.CARD, 16 + int(k * 22.0), at, chips)
		&"leaves":
			stage.burst(FxParticles.Form.CONFETTI, 40 + int(k * 50.0), at, chips.merged({"spread": 0.8, "gravity": 3.0, "life": Vector2(1.4, 3.2), "size": Vector2(0.06, 0.14)}, true))
			stage.burst(FxParticles.Form.PUFF, 8, at, {"colors": colors, "dir": dir, "spread": 0.9, "box": half, "speed": Vector2(1.0, 3.0), "life": Vector2(0.4, 0.8), "size": Vector2(0.2, 0.4)})
		&"cloth":
			stage.burst(FxParticles.Form.CONFETTI, 18 + int(k * 20.0), at, chips.merged({"spread": 0.7, "gravity": 4.0, "size": Vector2(0.08, 0.2)}, true))
		&"plastic":
			stage.burst(FxParticles.Form.CARD, 8 + int(k * 12.0), at, chips)
			stage.burst(FxParticles.Form.STAR, 3 + int(k * 4.0), at + Vector3.UP * 0.2, {"colors": [UiKit.BUTTER, Color("ffb347")], "dir": dir, "spread": 0.6,
				"speed": Vector2(2.0, 5.0), "gravity": 6.0, "life": Vector2(0.6, 1.1), "size": Vector2(0.12, 0.2), "ground": ground})
		&"stone":
			stage.burst(FxParticles.Form.CARD, 12 + int(k * 14.0), at, chips.merged({"size": Vector2(0.07, 0.18)}, true))
			stage.burst(FxParticles.Form.PUFF, 12, at, {"colors": colors, "dir": dir, "spread": 0.8, "box": half, "speed": Vector2(1.0, 4.0), "life": Vector2(0.7, 1.4), "size": Vector2(0.3, 0.7), "ground": ground})
		&"glass":
			stage.burst(FxParticles.Form.CARD, 14, at, chips)
			stage.burst(FxParticles.Form.CONFETTI, 40 + int(k * 40.0), at, chips.merged({"colors": GLINT, "spread": 0.65, "size": Vector2(0.03, 0.09)}, true))
			stage.burst(FxParticles.Form.DOT, 12, at, {"colors": GLINT, "dir": dir, "spread": 0.7, "box": half, "speed": Vector2(2.0, 6.0), "gravity": 9.8, "life": Vector2(0.4, 0.9), "size": Vector2(0.04, 0.09), "ground": ground})
		_:
			_sparks(stage, at, dir, k, ground)
			stage.burst(FxParticles.Form.CARD, 6 + int(k * 8.0), at, chips)
	if kind.effect == &"hydrant":
		_jet(stage, foot)
	if k > 0.3 and Fx._now() - _said > HUSH:
		_said = Fx._now()
		var words: Array = WORDS.get(kind.effect, ["BONK!"])
		stage.word(words[randi() % words.size()], at + Vector3.UP * 0.9, Color("ffb347"), 0.26 + 0.14 * k)


static func _sparks(stage: FxStage, at: Vector3, dir: Vector3, k: float, ground: float) -> void:
	stage.burst(FxParticles.Form.SPARK, 14 + int(k * 30.0), at, {"colors": Fx.HOT, "dir": dir, "spread": 0.55, "speed": Vector2(3.0, 9.0), "gravity": 9.8,
		"life": Vector2(0.4, 1.0), "size": Vector2(0.035, 0.075), "ground": ground})
	stage.flash(at, Color("ffc27a"), 2.0 + k * 2.0, 5.0, 0.18)


## Fontäne aus dem Rohr, die langsam versiegt: eine wabernde Wassersäule, oben fällt sie auseinander. Die
## Teilchen kommen in kleinen Stößen; vorab gestreute würde der Staub der Räder aus dem Vorrat verdrängen.
static func _jet(stage: FxStage, foot: Vector3) -> void:
	const BEAT := 0.1
	const HIGH := 2.7
	var column := _column()
	stage.add_child(column)
	column.global_position = foot
	column.scale = Vector3(1.6, 0.1, 1.6)
	var parts := int(JET / BEAT)
	var tween := column.create_tween()
	for i in parts:
		var push := 1.0 - 0.65 * i / parts
		var wide := randf_range(0.85, 1.2)
		tween.tween_callback(_squirt.bind(stage, foot, HIGH * push, BEAT))
		tween.tween_property(column, "scale", Vector3(wide, HIGH * push * randf_range(0.92, 1.08), wide), BEAT)
	tween.tween_property(column, "scale", Vector3(0.5, 0.02, 0.5), 0.35)
	tween.tween_callback(column.queue_free)
	Sfx.play("hydrant_spray", foot, -3.0)


## Wassersäule, 1 m hoch ab dem Fuß.
static func _column() -> Node3D:
	var pipe := CylinderMesh.new()
	pipe.bottom_radius = 0.09
	pipe.top_radius = 0.2
	pipe.height = 1.0
	pipe.radial_segments = 14
	pipe.rings = 1
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(Palette.natural(SPRAY[0]), 0.72)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.roughness = 0.12
	pipe.material = mat
	var mi := MeshInstance3D.new()
	mi.mesh = pipe
	mi.position.y = 0.5
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 120.0
	var foot := Node3D.new()
	foot.add_child(mi)
	return foot


static func _squirt(stage: FxStage, foot: Vector3, high: float, time: float) -> void:
	var top := foot + Vector3.UP * high * 0.92
	var same := {"over": time, "ground": foot.y, "colors": SPRAY, "dir": Vector3.UP}
	stage.burst(FxParticles.Form.PUFF, 4, top, same.merged({"spread": 0.55, "box": Vector3(0.12, 0.1, 0.12), "speed": Vector2(1.5, 4.0),
		"gravity": 7.0, "life": Vector2(0.5, 0.9), "size": Vector2(0.3, 0.6)}))
	stage.burst(FxParticles.Form.PUFF, 1, foot + Vector3.UP * 0.1, same.merged({"spread": 0.9, "speed": Vector2(0.8, 2.0),
		"life": Vector2(0.4, 0.8), "size": Vector2(0.3, 0.5)}))
	stage.burst(FxParticles.Form.DOT, 7, top, same.merged({"spread": 0.45, "speed": Vector2(2.0, 5.0), "gravity": 9.8,
		"life": Vector2(1.0, 1.6), "size": Vector2(0.05, 0.11)}))
