class_name CourierBody
extends AnimatableBody3D
## Fester Körper des Paketboten: hält Spieler auf und schiebt sie sanft vor sich her. Ihn selbst hält
## nichts auf, seinen Weg um alle herum sucht der Host (courier_service.gd). Hat jemand eine Wand oder ein
## Auto im Rücken, gibt der Körper nach, bis wieder Platz ist: Sonst drückte er ihn hinein.
## Steht auf jedem Rechner; wirksam ist er dort nur für den eigenen Blob, die anderen folgen dem Netz.

const RADIUS := 0.36
const HEIGHT := 1.25
const SQUEEZE := 0.1             ## so tief steckt niemand in ihm, den er bloß vor sich her schiebt (m)
const CRUSH := 0.22              ## ab hier gibt er sofort nach (m)
const PATIENCE := 0.2            ## so lange darf es eng sein (s)
const ROOM := 0.12               ## so viel Platz braucht man hinter sich, um geschoben zu werden (m)

var _shape := CollisionShape3D.new()
var _back := PhysicsShapeQueryParameters3D.new()
var _tight := PATIENCE           ## wer beim Aussteigen im Weg steht, wird nicht weggestoßen


func _init() -> void:
	name = "Body"
	sync_to_physics = false
	top_level = true
	collision_layer = Blob.LAYER
	collision_mask = 0
	var c := CapsuleShape3D.new()
	c.radius = RADIUS
	c.height = HEIGHT
	_shape.shape = c
	_shape.position.y = HEIGHT * 0.5
	_shape.disabled = true
	add_child(_shape)
	var ball := SphereShape3D.new()
	ball.radius = Blob.RADIUS - 0.05
	_back.shape = ball
	_back.collision_mask = 1 | Van.LAYER


func is_solid() -> bool:
	return not _shape.disabled


## Jeden Physikschritt: feet = Füße des Boten, others = Füße der Blobs, die hier gegen ihn laufen.
func follow(feet: Vector3, others: Array[Vector3], delta: float) -> void:
	global_position = feet
	var deep := -INF
	for at in others:
		var d := overlap(feet, at)
		deep = maxf(deep, INF if d > -0.05 and _cornered(feet, at) else d)
	_tight = tightness(_tight, deep, delta)
	_shape.disabled = _tight >= PATIENCE


## Steht der Blob, vom Boten aus gesehen, mit dem Rücken zu etwas Festem?
func _cornered(feet: Vector3, blob: Vector3) -> bool:
	var away := Vector3(blob.x - feet.x, 0.0, blob.z - feet.z).normalized()
	_back.transform.origin = blob + away * ROOM + Vector3.UP * Blob.HEIGHT * 0.55
	return not get_world_3d().direct_space_state.intersect_shape(_back, 1).is_empty()


## Wie tief ein Blob im Boten steckt (m), negativ = Abstand. Wer über oder unter ihm ist, zählt nicht.
static func overlap(feet: Vector3, blob: Vector3) -> float:
	if absf(blob.y - feet.y) > minf(HEIGHT, Blob.HEIGHT) * 0.8:
		return -INF
	return RADIUS + Blob.RADIUS - Vector2(blob.x - feet.x, blob.z - feet.z).length()


## Wie lange es schon eng ist. Ab PATIENCE gibt der Körper nach, erst mit Luft dazwischen ist er wieder fest.
static func tightness(now: float, deep: float, delta: float) -> float:
	if deep > CRUSH:
		return PATIENCE
	if now >= PATIENCE:
		return PATIENCE if deep > -0.03 else 0.0
	return minf(now + delta, PATIENCE) if deep > SQUEEZE else 0.0
