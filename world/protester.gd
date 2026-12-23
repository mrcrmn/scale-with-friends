class_name Protester
extends Node3D
## Anwohner mit grimmigem Blick, der hüpfend ein Schild am Stiel hochhält (Blickrichtung +Z). Fährt ihm der Van
## zu nahe, lässt er es fallen und springt weg (VanDodge). Wessen Schild zerbrochen ist, der droht mit den
## Fäusten, bis er ein neues hat. Liegt unter einem Knoten, der stehen bleibt und zum Tor schaut.

const HELD := Vector3(0.62, 0.3, 0.16)   ## Stiel in der Hand; am Boden steht das Schild ohne die 0,3 m
const TEXT_SIZE := 22
const RED := Color("d1495b")
const SHOCK_S := 1.3             ## so lange bleibt ihm der Mund offen stehen
const HUSH := 0.5                ## s zwischen zwei Rufen der Gruppe
const NEAR := 10.0               ## m: So nah war es der Van; sonst war das Schild schon vorher weg

static var _said := -INF

var model: BlobModel
var sign_root := Node3D.new()    ## Schild samt Schrift; unsichtbar, wenn es zerbrochen ist
var dodge: VanDodge
var _spot: TalkSpot
var _mood: BlobMood
var _index := 0
var _t := 0.0
var _shock := 0.0
var _down := 0.0                 ## 0 hoch gehalten, 1 am Boden
var _fall := 0.0
var _had := true


func _init(index: int, color: Color, spot: TalkSpot) -> void:
	_index = index
	_spot = spot
	_mood = BlobMood.new(index + 1)
	_t = index * 0.53
	name = "Protester%d" % index
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	model = BlobModel.new(color)
	model.rotation.y = PI            # Blobs schauen nach -Z
	model.arms[1].swing(Vector3(0.0, 0.0, 0.3))  # der freie Arm hängt
	add_child(model)
	sign_root.name = "Sign"
	sign_root.position = HELD
	sign_root.add_child(Instances.single(&"protest_sign"))
	add_child(sign_root)
	_grab()


## Steht an seinem Platz: Dorthin kommt er nach jedem Sprung zurück.
func settle() -> void:
	dodge = VanDodge.new((get_parent() as Node3D).global_position)


func has_sign() -> bool:
	return sign_root.visible


## Fuß des Schilds am Boden, wenn er still steht (Welt)
func sign_foot() -> Transform3D:
	return global_transform * Transform3D(Basis(), HELD * Vector3(1, 0, 1))


## van: Lage des Vans, v: seine Geschwindigkeit
func step(delta: float, van: Transform3D, v: Vector3) -> void:
	_t += delta
	_shock = maxf(_shock - delta, 0.0)
	var was := dodge.phase
	if dodge.step(delta, van, v):
		_startle()
	elif was != dodge.phase and dodge.phase != VanDodge.Phase.BACK:
		Fx.land(dodge.at, 5.0, Van.Surface.GRASS)
	if _had and not has_sign() and van.origin.distance_to(dodge.home) < NEAR:
		_say(tr("MY SIGN!"))
	_had = has_sign()
	var home := dodge.is_home()
	# Hüpfen und Schild schwenken, jeder ein wenig versetzt
	position.y = absf(sin(_t * 3.2 + _index * 1.7)) * 0.12 if home else 0.0
	var rest := _spot.global_rotation.y
	rotation.y = lerp_angle(rotation.y, angle_difference(rest, _spot.facing(rest)), minf(delta * 6.0, 1.0))
	model.position = Vector3.ZERO if home else to_local(dodge.at)
	var turn := PI
	if not home:
		var to := to_local(van.origin) - model.position
		turn = atan2(-to.x, -to.z)
	model.rotation.y = lerp_angle(model.rotation.y, turn, minf(delta * 9.0, 1.0))
	_mood.step(delta, BlobMood.Mood.SCARED if _shock > 0.0 else BlobMood.Mood.ANGRY)
	model.set_face(_mood)
	_lay(delta, home)
	if has_sign() and _down < 0.4:
		_grab()
	else:
		_shake_fists()


## Solange er weg ist, kippt das Schild um; danach hebt er es wieder auf.
func _lay(delta: float, home: bool) -> void:
	if home:
		_fall = 0.0
		_down = move_toward(_down, 0.0, delta * 3.0)
	else:
		_fall += delta * 7.0
		_down = minf(_down + _fall * delta, 1.0)
	sign_root.position = HELD.lerp(Vector3(HELD.x, 0.03, HELD.z), minf(_down * 2.0, 1.0))
	sign_root.rotation = Vector3(_down * 1.53, 0.0, sin(_t * 2.1 + _index) * 0.18 * (1.0 - _down))


func _startle() -> void:
	_shock = SHOCK_S
	Sfx.play("squeak", dodge.at, -2.0, 1.15 + 0.1 * _index)
	Fx.jump(dodge.at, Van.Surface.GRASS)
	_say(tr("HEY!"))


func _say(text: String) -> void:
	if Fx._on() and Fx._now() - _said > HUSH:
		_said = Fx._now()
		Fx.stage.word(text, model.global_position + Vector3.UP * 1.9, Color("ff6f61"), 0.3)


## Ohne Schild: vor Schreck beide Arme hoch, danach drohen beide Fäuste im Wechsel.
func _shake_fists() -> void:
	for i in 2:
		var arm := model.arms[i]
		var side := -1.0 if i == 0 else 1.0
		arm.relax()
		arm.pose_fingers(FingerPose.relaxed() if _shock > 0.0 else FingerPose.fist())
		var up := 2.5 + 0.25 * sin(_t * 19.0 + i * PI) if _shock > 0.0 else 2.15 + 0.4 * sin(_t * 8.0 + i * PI + _index)
		arm.rotation = Vector3(0.0, 0.0, side * up)


## Die linke Hand umfasst den Stiel des Schilds und geht beim Schwenken mit.
func _grab() -> void:
	var grip := Grips.of_model("street.glb", &"protest_sign")
	var arm := model.arms[0]
	arm.rotation = Vector3.ZERO
	model.arms[1].swing(Vector3(0.0, 0.0, 0.3))
	model.arms[1].pose_fingers(FingerPose.relaxed())
	# ohne Größe: Ein neues Schild wächst kurz (BreakSync)
	var stick := (model.transform * arm.transform).affine_inverse() * sign_root.transform.orthonormalized()
	arm.reach(stick * HandShape.mirrored(grip.item).affine_inverse(), Vector3(-0.8, -0.5, -0.4))
	arm.pose_fingers(grip.fingers)
