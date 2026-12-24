class_name Whiteboard
extends Node3D
## Ein Whiteboard in der Welt: Modell, Malfläche mit Leinwand (BoardCanvas) und Ablage mit vier Stiften
## und Schwamm. Was draufsteht, weiß feed, was unterwegs ist, tray; wer malen darf und in welcher
## Reihenfolge, entscheidet BoardSync. Ursprung = Mitte der Malfläche, davor ist +Z, links ist −X.

const FILE := "whiteboard.glb"
const FACE := Vector2(1.6, 1.0)            ## Malfläche in m
const BACK := 0.024                        ## so weit steht die Malfläche vor der Wand
const ROLL_Y := 1.32                       ## Höhe der Mitte beim fahrbaren Board
const TRAY_TOP := -0.512                   ## tiefer beginnt die Ablage
const SLOT_REACH := 0.12                   ## m neben der Mitte eines Platzes gilt er noch
const SWEEP_S := 1.0                       ## Dauer von „alles wischen“
const SWEEP_LANES := 5
const SWEEP_BROAD := 1.9                   ## Wischbahn der Animation, Vielfaches vom Schwamm
const SWEEP_SID := -1000000
const CALM_S := 1.0                        ## so lange Ruhe, dann wird ein unstimmiges Bild erneuert …
const LATE_S := 3.0                        ## … spätestens aber nach dieser Zeit
const LIFT := 0.014                        ## angeschauter Stift hebt sich

signal swept                               ## „alles wischen“ ist fertig

var index := 0
var key: StringName
var rolling := false
var boards: Node                           ## BoardSync
var feed := BoardFeed.new()
var tray := BoardTray.new()
var canvas: BoardCanvas
var artist := -1                           ## wer hier malen darf: −1 = jeder, 0 = niemand (PitchTable)

var _things: Array[Node3D] = []            ## je Platz das Modell auf der Ablage
var _rest := PackedVector3Array()
var _face_mat: ShaderMaterial
var _sweep := -1.0                         ## 0..1 = es wird gerade gewischt
var _calm := 0.0
var _late := 0.0
var _hover := -1
var _sound: BoardSound


func _init(id: StringName, wheels: bool, number: int) -> void:
	key = id
	rolling = wheels
	index = number
	name = "Whiteboard_%s" % id


func _ready() -> void:
	add_to_group("whiteboards")
	var model := ModelShelf.take(FILE, &"BoardRoll" if rolling else &"BoardWall")
	add_child(model)
	ShadeNet.fuse(model)
	var at: Array = (model.get_meta("extras", {}) as Dictionary).get("tray", [])
	for i in BoardTray.SLOTS.size():
		_rest.append(Vector3(at[i * 3], at[i * 3 + 1], at[i * 3 + 2]))
		var thing := ModelShelf.take(FILE, BoardTray.SLOTS[i])
		thing.position = _rest[i]
		# Stifte liegen mit der Kappe nach links, jeder ein wenig anders
		thing.rotation.y = PI * 0.5 + [0.05, -0.04, 0.02, -0.06][i] if i < 4 else 0.05
		add_child(thing)
		_things.append(thing)
	canvas = BoardCanvas.new()
	add_child(canvas)
	var quad := QuadMesh.new()
	quad.size = FACE
	var face := MeshInstance3D.new()
	face.name = "Malflaeche"
	face.mesh = quad
	face.position.z = 0.0006
	face.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_face_mat = ShaderMaterial.new()
	_face_mat.shader = load("res://world/board/board_face.gdshader")
	_face_mat.set_shader_parameter("canvas", canvas.get_texture())
	_face_mat.set_shader_parameter("base", Palette.natural(Color("f6f7f5")))
	_face_mat.set_shader_parameter("seed", index * 5.3)
	face.material_override = _face_mat
	add_child(face)
	Garage.solid(self, Vector3(FACE.x + 0.06, FACE.y + 0.06, BACK), Vector3(0, 0, -BACK * 0.5))
	Garage.solid(self, Vector3(1.12, 0.085, 0.104), Vector3(0, -0.553, 0.05))
	if rolling:
		Garage.solid(self, Vector3(1.72, 0.82, 0.1), Vector3(0, -ROLL_Y + 0.41, 0))      # Gestell
	_sound = BoardSound.new()
	add_child(_sound)
	refresh_tray()
	repaint()


## Zeigen oder verstecken (Halle vor dem Einzug). Versteckt stößt man auch nicht dagegen.
func set_shown(on: bool) -> void:
	if visible == on:
		return
	visible = on
	process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED


# --- Maße ----------------------------------------------------------------------------------

## Weltpunkt → Meter auf dem Board: x nach rechts und y nach unten ab der linken oberen Ecke, z davor.
func to_board(point: Vector3) -> Vector3:
	var p := to_local(point)
	return Vector3(p.x + FACE.x * 0.5, FACE.y * 0.5 - p.y, p.z)


## Rasterpunkt (BoardLog) → Welt, lift Meter vor der Fläche.
func to_world(at: Vector2, lift := 0.0) -> Vector3:
	return to_global(Vector3(at.x * BoardLog.STEP - FACE.x * 0.5, FACE.y * 0.5 - at.y * BoardLog.STEP, lift))


## Wo ein Blick die Ebene des Boards trifft: xy = Rasterpunkt, z = Entfernung in m (INF = gar nicht).
func ray(from: Vector3, dir: Vector3) -> Vector3:
	var a := to_local(from)
	var d := global_basis.inverse() * dir
	if a.z <= 0.02 or d.z > -0.02:
		return Vector3(0, 0, INF)
	var t := -a.z / d.z
	var p := a + d * t
	return Vector3((p.x + FACE.x * 0.5) / BoardLog.STEP, (FACE.y * 0.5 - p.y) / BoardLog.STEP, t)


static func inside(at: Vector2, margin := 0.0) -> bool:
	return Rect2(Vector2.ZERO, BoardLog.SIZE).grow(margin).has_point(at)


## Zeigt dieser Weltpunkt auf die Malfläche (und nicht auf Ablage oder Gestell)?
func on_face(point: Vector3) -> bool:
	if not point.is_finite():
		return false
	var p := to_board(point)
	return p.z > -0.01 and inside(Vector2(p.x, p.y) / BoardLog.STEP)


## Angeschauter Platz der Ablage, −1 = keiner.
func slot_at(point: Vector3) -> int:
	if not point.is_finite():
		return -1
	var p := to_local(point)
	if p.y > TRAY_TOP + 0.03 or p.y < TRAY_TOP - 0.12 or p.z < 0.0:
		return -1
	var best := -1
	for i in _rest.size():
		var reach := SLOT_REACH + (0.04 if i == 4 else 0.0)
		if absf(p.x - _rest[i].x) < reach and (best < 0 or absf(p.x - _rest[i].x) < absf(p.x - _rest[best].x)):
			best = i
	return best


# --- Benutzen ------------------------------------------------------------------------------

func interaction_prompt(blob: Blob) -> String:
	if blob.carried or to_local(blob.global_position).z < 0.1:
		return ""
	if on_face(blob.focus_point):
		var play := _play()
		return " · ".join([_face_prompt(blob), play.prompt(self) if play else ""].filter(func(t: String) -> bool: return t != ""))
	var tool := BoardToolData.in_hand(blob)
	var slot := slot_at(blob.focus_point)
	if slot < 0:
		return ""
	var back := _comes_back(blob, slot)
	if back:
		return tr("E: Put back (%s)") % tr(back.data.display_name)
	if not tray.is_home(slot):
		return tr("Out drawing somewhere: %s") % tr(_data(slot).display_name)
	return (tr("E: Swap for (%s)") if tool else tr("E: Take (%s)")) % tr(_data(slot).display_name)


func _face_prompt(blob: Blob) -> String:
	if not free_for(boards.me() if boards else 0):
		return ""
	var tool := BoardToolData.in_hand(blob)
	if tool:
		return tr("LMB: Wipe · hold E: Wipe everything") if tool.is_wipe() else tr("LMB: Draw")
	return tr("E: Grab a marker") if first_pen() >= 0 else ""


func interact(blob: Blob) -> void:
	if boards == null or interaction_prompt(blob) == "":
		return
	if on_face(blob.focus_point):
		if free_for(boards.me()) and BoardToolData.in_hand(blob) == null:
			boards.take(self, first_pen())
		return                             # E mit Schwamm halten: siehe BoardHand
	var slot := slot_at(blob.focus_point)
	var back := _comes_back(blob, slot)
	if back:
		boards.put(self, back)
	elif tray.is_home(slot):
		boards.take(self, slot)


## X: Pitch & Guess an diesem Board
func inspect(blob: Blob) -> void:
	var play := _play()
	if play and blob.carried == null and on_face(blob.focus_point):
		play.use(self)


func _play() -> PitchTable:
	return boards.world.get("pitch") as PitchTable if boards and boards.world else null


func free_for(peer: int) -> bool:
	return artist < 0 or artist == peer


## Was E an diesem Platz ablegt: das Werkzeug in der Hand, wenn der Platz frei oder seiner ist,
## sonst das passende aus der Hotbar. null = nichts.
func _comes_back(blob: Blob, slot: int) -> ItemInstance:
	if tray.is_home(slot):
		return null
	var held := blob.inventory.selected_item()
	if held and held.data is BoardToolData:
		return held
	for it in blob.inventory.all_items():
		if it.data.id == BoardTray.SLOTS[slot]:
			return it
	return null


func first_pen() -> int:
	for i: int in [1, 0, 2, 3]:
		if tray.is_home(i):
			return i
	return -1


static func _data(slot: int) -> ItemData:
	return ItemDB.get_item(BoardTray.SLOTS[slot])


func refresh_tray() -> void:
	for i in _things.size():
		_things[i].visible = tray.is_home(i)


## Angeschauten Stift leicht anheben (nur auf dem eigenen Bildschirm).
func hover(slot: int) -> void:
	if slot != _hover:
		_hover = slot
		set_process(true)


## Zielpunkt des eigenen Stifts: at in Rasterpunkten, INF = keiner.
func show_aim(at: Vector2, tool := 0) -> void:
	if not at.is_finite():
		_face_mat.set_shader_parameter("aim", Vector4.ZERO)
		return
	var wipe := tool == BoardLog.WIPE
	var r := BoardLog.WIPE_WIDTH * 0.5 * BoardLog.STEP if wipe else 0.0032
	_face_mat.set_shader_parameter("aim", Vector4(at.x * BoardLog.STEP, at.y * BoardLog.STEP, r, 0.9))
	_face_mat.set_shader_parameter("aim_ring", wipe)
	_face_mat.set_shader_parameter("aim_color", Palette.natural(Color("4a4d5e") if wipe else BoardToolData.ink_color(tool)))


# --- Malen ---------------------------------------------------------------------------------

## Neue Punkte des eigenen Stifts: sofort zu sehen, verschickt werden sie gebündelt.
func draft(p: BoardLog.Piece) -> void:
	feed.draft(p)
	canvas.add(p)
	_calm = 0.0


## Vom Host bestätigte Stücke; number > 0 = Antwort auf ein eigenes.
func commit(pieces: Array[BoardLog.Piece], number := 0) -> void:
	for p in feed.accept(pieces, number):
		if _sweep < 0.0:
			canvas.add(p)
	_calm = 0.0
	if feed.stale:
		set_process(true)


func refuse(number: int) -> void:
	feed.refuse(number)
	_calm = 0.0
	set_process(true)


## Alles wischen: Das Protokoll ist sofort leer, zu sehen ist eine kurze Runde mit dem Schwamm. Was
## inzwischen dazukommt, erscheint danach.
func wipe() -> void:
	feed.clear()
	canvas.drop_rebuild()
	_sweep = 0.0
	set_process(true)


func sweeping() -> bool:
	return _sweep >= 0.0


## Wo der Schwamm beim Wischen gerade ist (Rasterpunkt).
func sweep_at() -> Vector2:
	return _lane(_sweep)


## Alles aus dem Protokoll neu zeichnen.
func repaint() -> void:
	feed.stale = false
	_late = 0.0
	var own := feed.pending()
	if feed.log.pieces.is_empty() and own.is_empty():
		canvas.wipe_all()
	else:
		canvas.rebuild(feed.log.pack(), own, feed.known)


## Geräusch an dieser Stelle: speed in m/s.
func scratch(at: Vector2, wipes: bool, speed: float) -> void:
	_sound.scratch(to_world(at, 0.02), wipes, speed)


func _process(delta: float) -> void:
	var busy := false
	if _sweep >= 0.0:
		_step_sweep(delta)
		busy = true
	elif feed.stale:
		busy = true
		_calm += delta
		_late += delta
		if (_calm > CALM_S or _late > LATE_S) and not canvas.busy():
			repaint()
	for i in _things.size():
		var goal := _rest[i].y + (LIFT if i == _hover else 0.0)
		var y := lerpf(_things[i].position.y, goal, 1.0 - exp(-18.0 * delta))
		if absf(y - goal) < 0.0002:
			y = goal
		else:
			busy = true
		_things[i].position.y = y
	set_process(busy)


func _step_sweep(delta: float) -> void:
	var before := _sweep
	_sweep = minf(_sweep + delta / SWEEP_S, 1.0)
	var p := BoardLog.Piece.new()
	p.sid = SWEEP_SID
	p.tool = BoardLog.WIPE
	p.broad = SWEEP_BROAD
	p.flags = (BoardLog.BEGIN if before <= 0.0 else 0) | (BoardLog.END if _sweep >= 1.0 else 0)
	var n := ceili((_sweep - before) * 90.0)
	for k in range(1, n + 1):
		p.at.append(_lane(lerpf(before, _sweep, float(k) / n)))
	canvas.add(p)
	_sound.scratch(to_world(p.at[-1], 0.02), true, 1.4)
	if _sweep >= 1.0:
		_sweep = -1.0
		repaint()
		swept.emit()


## Weg des Schwamms: Bahnen von oben nach unten, am Rand ein Bogen.
static func _lane(t: float) -> Vector2:
	var eased := t * t * (3.0 - 2.0 * t) * 0.6 + t * 0.4
	var way := eased * SWEEP_LANES
	var lane := mini(int(way), SWEEP_LANES - 1)
	var x := smoothstep(0.0, 1.0, way - lane) * 0.5 + (way - lane) * 0.5
	if lane % 2 == 1:
		x = 1.0 - x
	var y := (lane + 0.5 + (way - lane - 0.5) * 0.35) / SWEEP_LANES
	return Vector2(lerpf(90.0, BoardLog.SIZE.x - 90.0, x), y * BoardLog.SIZE.y).clamp(Vector2.ZERO, Vector2(BoardLog.SIZE))
