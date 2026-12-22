class_name PitchGhost
extends Node
## Wer malt, steht den Ratenden im Bild. Solange der Zeichner zwischen der eigenen Kamera und dem Board
## steht, wird er durchscheinend, nur auf dem eigenen Bildschirm.

const FAINT := 0.72                ## so durchsichtig wird er
const FACE_FAINT := 0.94           ## sein Gesicht liegt hinter dem Bauch und läge sonst über dem Bild
const RATE := 5.0                  ## 1/s
const MARGIN := 700.0              ## Rasterpunkte (35 cm): etwa ein halber Blob neben dem Rand

var table: PitchTable
var _parts: Array[GeometryInstance3D] = []
var _face := {}                    ## Teile davon, die zum Gesicht gehören
var _of: Blob
var _amount := 0.0


func _init(t: PitchTable) -> void:
	table = t
	name = "Ghost"


func _process(delta: float) -> void:
	var blob := _drawer()
	if blob != _of and _amount > 0.0:
		_fade(0.0)                         # Wechsel: der vorige ist sofort wieder da
	if blob != _of:
		_of = blob
		_amount = 0.0
	if blob == null:
		return
	var goal := FAINT if _in_the_way(blob) else 0.0
	if _amount == goal:
		return
	if _amount == 0.0:
		_parts.assign(blob.visual.find_children("*", "GeometryInstance3D", true, false))
		_face.clear()
		for p in _parts:
			if _belongs_to_face(p, blob.visual):
				_face[p] = true
	_fade(move_toward(_amount, goal, RATE * FAINT * delta))


## Blob, der gerade malt und nicht der eigene ist, sonst null.
func _drawer() -> Blob:
	if not (table.stage() in [PitchRound.Stage.DRAW, PitchRound.Stage.REVEAL]) or table.draws(table.me()) or not table.plays(table.me()):
		return null
	var b: Variant = table.world.blobs.get(table.seen.drawer)
	return b as Blob if is_instance_valid(b) and b is Blob and (b as Blob).visual else null


func _in_the_way(blob: Blob) -> bool:
	var cam := get_viewport().get_camera_3d()
	var b := table.place()
	if cam == null or b == null:
		return false
	var from := cam.global_position
	var to := blob.global_position + Vector3.UP * 1.1 - from
	var hit := b.ray(from, to.normalized())
	return hit.z > to.length() - 0.3 and Whiteboard.inside(Vector2(hit.x, hit.y), MARGIN)


func _fade(amount: float) -> void:
	_amount = amount
	for p in _parts:
		if is_instance_valid(p):
			p.transparency = amount * (FACE_FAINT / FAINT if _face.has(p) else 1.0)


static func _belongs_to_face(part: Node, top: Node) -> bool:
	while part != null and part != top:
		for word: String in ["Eye", "Pupil", "Lid", "Brow", "Mouth"]:
			if String(part.name).begins_with(word):
				return true
		part = part.get_parent()
	return false
