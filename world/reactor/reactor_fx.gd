class_name ReactorFx
extends RefCounted
## Effekte des Kraftwerks auf der Bühne von Fx: Rucken der Anlage, neue Stufe, Feuerwerk über den
## Kühltürmen, wenn der Reaktor am Netz ist.

const SPARKLE: Array[Color] = [Color("6cffb0"), Color("ffe066"), Color("9fdcff"), Color("ff9d7a"), Color("c9b6ff")]
## Feuerwerk: [Zeit in s, Versatz über dem Kraftwerk in m, Farbe]
const SHOW := [
	[0.3, Vector3(-10, 34, 6), 0], [0.9, Vector3(14, 40, 14), 1], [1.4, Vector3(2, 30, 30), 2], [2.0, Vector3(-18, 38, 24), 3],
	[2.5, Vector3(20, 33, -4), 4], [3.1, Vector3(-4, 44, 10), 1], [3.4, Vector3(10, 36, 34), 0], [3.9, Vector3(0, 48, 16), 2],
	[4.1, Vector3(-14, 42, 0), 4], [4.3, Vector3(16, 46, 24), 3],
]


static func _on() -> bool:
	return Fx.stage != null and is_instance_valid(Fx.stage) and Fx.stage.is_inside_tree()


static func jolt(pos: Vector3, amount: float) -> void:
	if _on():
		Fx.stage.shake(amount, pos)


static func stage(near: bool) -> void:
	if _on() and near:
		Fx.stage.overlay.glow(UiKit.MINT, 0.22)


static func alarm() -> void:
	if _on():
		Fx.stage.overlay.glow(UiKit.ALARM, 0.45)


## Am Netz: Raketen über dem Werk, für alle im Tal zu sehen
static func online(base: Vector3) -> void:
	if not _on():
		return
	for shot: Array in SHOW:
		Fx.stage.get_tree().create_timer(shot[0]).timeout.connect(_rocket.bind(base + shot[1], SPARKLE[shot[2]]))


static func _rocket(at: Vector3, color: Color) -> void:
	if not _on():
		return
	Sfx.play("confetti", at, 4.0, randf_range(0.6, 0.8))
	Fx.stage.burst(FxParticles.Form.DOT, 70, at, {"colors": [color, color.lightened(0.5)], "spread": 1.0, "speed": Vector2(7.0, 12.0),
		"gravity": 2.6, "life": Vector2(1.2, 2.2), "size": Vector2(0.35, 0.7)})
	Fx.stage.burst(FxParticles.Form.STAR, 18, at, {"colors": [Color.WHITE, color], "spread": 1.0, "speed": Vector2(3.0, 7.0),
		"gravity": 2.0, "life": Vector2(1.0, 1.8), "size": Vector2(0.5, 0.9)})
	Fx.stage.flash(at, color, 10.0, 60.0, 0.5)
