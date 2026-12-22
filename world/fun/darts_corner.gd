class_name DartsCorner
extends Node3D
## Dartecke in der Bar: Scheibe, steckende und fliegende Pfeile, Kreidetafel und die Bedienung mit E und X.
## Zeigt nur, was DartsSync weiß. Pfeile und Treffer stehen in Koordinaten der Scheibe (DartLane).

const STAY := 30.0                 ## s bleibt ein Pfeil in einem Blob stecken
const BITE := 0.016                ## m tief steckt die Spitze
const RING := 0.43                 ## Außenrand des Reifens um die Scheibe
const RING_Z := 0.02
const WALL_Z := -0.045             ## Bretter hinter der Scheibe
const FLOOR := -1.40               ## tiefer landet kein Pfeil
const CHALK := Color("ece6d6")
const FAINT := Color("a9a597")
const NAME_LENGTH := 9
const HEARD := 14.0                ## m; so weit weg bekommt man den Sieg noch mit

var sync: DartsSync
var board: Node3D                  ## Mitte der Scheibe, +Z zeigt zum Werfer
var tip := 0.1                     ## m vom Griff bis zur Spitze

var _stuck: Array[Node3D] = []
var _flying: Array[Dictionary] = []
var _blocked := {}                 ## Nummer des Pfeils in diesem Zug → er steckt in jemandem
var _phase := MatchState.Phase.LOBBY
var _title: Label3D
var _round: Label3D
var _names: Array[Label3D] = []
var _scores: Array[Label3D] = []
var _turn: Label3D
var _best: Label3D


func _init(s: DartsSync) -> void:
	sync = s
	name = "Dartecke"
	board = Node3D.new()
	board.name = "Scheibe"
	board.transform = Bar.DARTS
	add_child(board)
	board.add_child(ModelShelf.take(Bar.MODELS, &"Dartboard"))
	var dart := ModelShelf.take(Bar.MODELS, DartItem.ID) as MeshInstance3D
	tip = -dart.get_aabb().position.z
	dart.free()
	_build_area()
	_build_slate()
	refresh({})


## Zwei dünne Flächen: an der Scheibe und in Reichweite von der Wurflinie. Sie halten niemanden auf.
func _build_area() -> void:
	var area := Area3D.new()
	area.collision_layer = 1
	area.collision_mask = 0
	area.monitoring = false
	board.add_child(area)
	for z: float in [0.09, 1.0]:
		var col := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = Vector3(1.5, 1.5, 0.03) if z > 0.5 else Vector3(1.0, 1.0, 0.03)
		col.shape = shape
		col.position = Vector3(0, 0, z)
		area.add_child(col)


func to_board(world_point: Vector3) -> Vector3:
	return board.global_transform.affine_inverse() * world_point


func to_world(at: Vector2) -> Vector3:
	return board.global_transform * Vector3(at.x, at.y, 0)


# --- Bedienung ----------------------------------------------------------------------------------

func interaction_prompt(blob: Node) -> String:
	var st := sync.shown.state
	var mine := sync.playing_here()
	if st.phase == MatchState.Phase.PLAY:
		if not mine:
			return tr("Darts: round %d of %d") % [st.round_no, DartMatch.ROUNDS]
		if not st.is_turn(sync.me()):
			return tr("%s is throwing · X: Leave") % Net.player_name(st.current())
		if blob.get("carried") != null or blob.get("plug") != null:
			return tr("Hands full")
		if not DartLane.behind_line(to_board((blob as Node3D).global_position)):
			return tr("Stand behind the line")
		return tr("Your throw · X: Leave")
	if mine:
		return tr("E: Start · X: Leave") if st.phase == MatchState.Phase.LOBBY else tr("E: Rematch · X: Leave")
	if st.players.size() >= st.max_players:
		return tr("Darts: four is a full board")
	return tr("E: Join darts (%d/%d)") % [st.players.size(), st.max_players]


func interact(_blob: Node) -> void:
	if sync.shown.playing():
		return
	sync.ask(&"start" if sync.playing_here() else &"join")


func inspect(_blob: Node) -> void:
	if sync.playing_here():
		sync.ask(&"leave")


# --- Pfeile -------------------------------------------------------------------------------------

## Pfeil losfliegen lassen. hit = Blob, der im Weg steht (0 = niemand).
func fly(by: int, from: Vector3, at: Vector2, hit: int) -> void:
	var node := DartItem.model(Net.player_color(by))
	board.add_child(node)
	var f := {"by": by, "node": node, "from": from, "to": _landing(at), "t": 0.0, "hit": hit, "end": 1.0, "at": at, "landed": false}
	var victim: Blob = sync.world.blobs.get(hit)
	if victim:
		f.end = DartLane.crosses(from, f.to, to_board(victim.global_position), DartsSync.BODY_RADIUS, DartsSync.BODY_HEIGHT)
		if f.end < 0.0:
			f.end = 1.0
			f.hit = 0
	node.transform = DartLane.flight(from, f.to, 0.0)
	_flying.append(f)
	Sfx.play("whoosh", board.global_transform * from, -9.0, 1.5)
	var thrower: Blob = sync.world.blobs.get(by)
	if thrower and not thrower.local and thrower.visual:
		thrower.visual.squash(0.9)


## Wo der Griff des Pfeils am Ende ist: auf der Scheibe, am Reifen oder in den Brettern dahinter.
func _landing(at: Vector2) -> Vector3:
	var z := 0.0
	if at.length() > DartBoard.EDGE:
		z = RING_Z if at.length() < RING else WALL_Z
	return Vector3(at.x, maxf(at.y, FLOOR), z + tip - BITE)


func _process(delta: float) -> void:
	for i in range(_flying.size() - 1, -1, -1):
		var f := _flying[i]
		var node: Node3D = f.node
		f.t += delta / DartLane.FLIGHT
		if f.landed:
			if f.t > 3.0:              # der Host hat den Wurf nicht gezählt
				node.queue_free()
				_flying.remove_at(i)
			continue
		node.transform = DartLane.flight(f.from, f.to, minf(f.t, f.end))
		if f.t >= f.end:
			_land(f)


## Angekommen: im Blob oder in der Scheibe. Dort bleibt er, bis der Host den Wurf bestätigt (refresh).
func _land(f: Dictionary) -> void:
	var node: Node3D = f.node
	f.landed = true
	node.transform = DartLane.flight(f.from, f.to, f.end)
	if f.hit != 0:
		_flying.erase(f)
		_stick(node, sync.world.blobs.get(f.hit))
	else:
		Sfx.play("dart" if (f.at as Vector2).length() < RING else "clack", node.global_position, -2.0)


## Der Pfeil steckt im Blob, bis er ihn nach einer Weile verliert. Tut nicht weh, quietscht aber.
func _stick(node: Node3D, victim: Blob) -> void:
	if victim == null or victim.visual == null or victim.visual.model == null:
		node.queue_free()
		return
	node.reparent(victim.visual.model.pivot, true)
	Sfx.play("boing", node.global_position, -3.0, 1.5)
	victim.visual.hiccup()
	get_tree().create_timer(STAY).timeout.connect(node.queue_free)
	if victim.local:
		sync.world.hud.toast(tr("You caught a dart. It still counts."), Palette.ZONE)


## Pfeile, die gerade in diesem Blob stecken (für die Prüfung).
func stuck_in(victim: Blob) -> int:
	return victim.visual.model.pivot.get_children().filter(func(n: Node) -> bool: return String(n.name).begins_with(DartItem.ID)).size()


## Stand zeigen; t beschreibt den Wurf, der dazu geführt hat ({} = keiner).
func refresh(t: Dictionary) -> void:
	for f: Dictionary in _flying.duplicate():
		if not f.landed and f.by == int(t.get("by", 0)):
			_land(f)                   # ein Bild zu früh bestätigt
		if f.landed and _flying.has(f):
			f.node.queue_free()
			_flying.erase(f)
	var g := sync.shown
	if g.hits.is_empty():
		_blocked.clear()
	elif int(t.get("hit", 0)) != 0:
		_blocked[g.hits.size() - 1] = true
	for d in _stuck:
		d.queue_free()
	_stuck.clear()
	var owner_id := g.state.current() if g.playing() else (g.state.winners[0] if not g.state.winners.is_empty() else 0)
	for i in g.hits.size():
		if not _blocked.has(i):
			_stuck.append(_planted(g.hits[i], Net.player_color(owner_id), t.has("by") and i == g.hits.size() - 1))
	_write()
	if t.has("sound"):
		Sfx.play(t.sound, board.global_position if is_inside_tree() else null, -6.0)
	if t.has("by"):
		_call_out(t)
	if g.state.phase == MatchState.Phase.OVER and _phase == MatchState.Phase.PLAY:
		_celebrate()
	_phase = g.state.phase


## Pfeil in der Scheibe; ein frischer zittert noch.
func _planted(at: Vector2, color: Color, fresh: bool) -> Node3D:
	var node := DartItem.model(color)
	board.add_child(node)
	var turn := Basis.from_euler(Vector3(-0.13 + at.x * 0.3, -at.x * 0.35, 0.0))
	var grip := _landing(at)
	var point := grip - Vector3(0, 0, tip)
	node.transform = Transform3D(turn, point + turn.z * tip)
	if fresh and is_inside_tree():
		node.create_tween().tween_method(_quiver.bind(node, turn, point), 0.0, 1.0, 0.45)
	return node


## Nachzittern: Die Spitze steckt fest, der Schaft schwingt aus.
func _quiver(k: float, node: Node3D, turn: Basis, point: Vector3) -> void:
	var b := turn * Basis(Vector3.RIGHT, sin(k * 34.0) * 0.10 * (1.0 - k))
	node.transform = Transform3D(b, point + b.z * tip)


# --- Ansagen ------------------------------------------------------------------------------------

func _call_out(t: Dictionary) -> void:
	var text := DartBoard.short(t)
	var color := CHALK
	if t.bust:
		text = tr("BUST")
		color = UiKit.ALARM
		Sfx.play("slot_lose", board.global_position, -4.0)
	elif int(t.get("turn", 0)) >= 100 or int(t.ring) in [DartBoard.Ring.BULL, DartBoard.Ring.TRIPLE]:
		color = UiKit.BUTTER
	if int(t.get("turn", 0)) >= 100:
		text = "%d!" % int(t.turn)
		Sfx.play("fanfare" if int(t.turn) < 180 else "fanfare_big", board.global_position, -3.0)
	elif int(t.ring) == DartBoard.Ring.BULL and not t.bust:
		Sfx.play("bell", board.global_position, -4.0)
	var l := _label(board, Vector3(0, 0.52, 0.12), 0.16, color, HORIZONTAL_ALIGNMENT_CENTER)
	l.text = text
	l.outline_size = 14
	l.outline_modulate = Color("2b2231")
	l.shaded = false
	l.no_depth_test = false
	var tween := l.create_tween().set_parallel()
	tween.tween_property(l, "position:y", 0.66, 1.3).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tween.tween_property(l, "modulate:a", 0.0, 0.5).set_delay(0.9)
	tween.tween_property(l, "outline_modulate:a", 0.0, 0.5).set_delay(0.9)
	tween.chain().tween_callback(l.queue_free)


## Partie vorbei: Band für alle in der Bar, Konfetti um den Sieger.
func _celebrate() -> void:
	var st := sync.shown.state
	var own: Blob = sync.world.local_blob
	if st.winners.is_empty() or own == null or own.global_position.distance_to(board.global_position) > HEARD:
		return
	var names := " & ".join(st.winners.map(func(p: int) -> String: return Net.player_name(p)))
	if Fx.stage and is_instance_valid(Fx.stage) and Fx.stage.overlay:
		Fx.stage.overlay.banner(tr("301 · THE STAND-UP"), (tr("%s WINS") % names).to_upper(), UiKit.BUTTER, Milestones.Tier.BIG)
	var feet: Array[Vector3] = []
	for p in st.winners:
		var b: Blob = sync.world.blobs.get(p)
		if b:
			feet.append(b.global_position)
	Fx.party(feet, 90, false)


# --- Kreidetafel --------------------------------------------------------------------------------

func _build_slate() -> void:
	var slate := Node3D.new()
	slate.name = "Tafel"
	slate.transform = Bar.SLATE
	add_child(slate)
	var half := Bar.SLATE_SIZE * 0.5 - Vector2(0.07, 0.07)
	var left := HORIZONTAL_ALIGNMENT_LEFT
	var right := HORIZONTAL_ALIGNMENT_RIGHT
	_title = _label(slate, Vector3(-half.x, half.y - 0.08, 0.004), 0.17, CHALK, left)
	_round = _label(slate, Vector3(half.x, half.y - 0.10, 0.004), 0.075, FAINT, right)
	for i in 4:
		var y := half.y - 0.29 - 0.155 * i
		_names.append(_label(slate, Vector3(-half.x, y, 0.004), 0.115, CHALK, left))
		_scores.append(_label(slate, Vector3(half.x, y, 0.004), 0.13, CHALK, right))
	_turn = _label(slate, Vector3(-half.x, -half.y + 0.245, 0.004), 0.085, UiKit.BUTTER, left)
	_best = _label(slate, Vector3(-half.x, -half.y + 0.075, 0.004), 0.058, FAINT, left)


## height = Schriftgröße in m
func _label(to: Node3D, at: Vector3, height: float, color: Color, align: HorizontalAlignment) -> Label3D:
	var l := Shapes.label("", 72, color)
	l.pixel_size = height / 72.0
	l.font = UiKit.font(&"title")
	l.outline_size = 0
	l.double_sided = false
	l.shaded = true
	l.horizontal_alignment = align
	l.position = at
	l.visibility_range_end = Bar.READ
	to.add_child(l)
	return l


func _write() -> void:
	var st := sync.shown.state
	var g := sync.shown
	_title.text = str(DartMatch.START)
	_round.text = ""
	if st.phase == MatchState.Phase.PLAY:
		_round.text = tr("ROUND %d/%d") % [st.round_no, DartMatch.ROUNDS]
	elif st.phase == MatchState.Phase.OVER:
		_round.text = tr("GAME OVER")
	var order: Array[int] = g.ranking() if st.phase == MatchState.Phase.OVER else st.players
	for i in 4:
		var there := i < order.size()
		_names[i].text = ""
		_scores[i].text = ""
		if not there:
			continue
		var p := order[i]
		var now := st.is_turn(p)
		_names[i].text = ("> " if now else "") + short_name(p)
		_scores[i].text = str(st.score(p)) if st.phase != MatchState.Phase.LOBBY else "-"
		var tone := Net.player_color(p).lerp(CHALK, 0.45) if now or st.winners.has(p) else CHALK
		_names[i].modulate = tone
		_scores[i].modulate = tone
	if st.players.is_empty():
		_names[0].text = tr("Free board.")
		_names[1].text = tr("1 to 4 players")
	_turn.text = ""
	if not g.hits.is_empty():
		var sum := 0
		var parts: Array[String] = []
		for at in g.hits:
			var f := DartBoard.field(at)
			parts.append(DartBoard.short(f))
			sum += int(f.points)
		_turn.text = "%s = %s" % ["  ".join(parts), tr("bust") if g.bust else str(sum)]
	elif st.phase == MatchState.Phase.OVER and st.players.size() > 1:
		_turn.text = tr("%s buys the round") % short_name(g.ranking()[-1])
	var r := sync.records
	_best.text = "%s\n%s" % [
		tr("Best turn: %d, %s") % [r.turn, r.turn_by.left(NAME_LENGTH)] if r.turn > 0 else tr("Best turn: still open"),
		tr("Fewest darts: %d, %s") % [r.darts, r.darts_by.left(NAME_LENGTH)] if r.darts > 0 else tr("Fewest darts: still open")]


static func short_name(peer: int) -> String:
	return Net.player_name(peer).left(NAME_LENGTH)
