class_name ArcheryBot
extends Node
## --archery [play|draw|zoom|bot|watch]: stellt den eigenen Blob an den Schießstand und gibt ihm einen
## Bogen. „draw“ und „zoom“ halten gespannt auf das mittlere Ziel (für Bilder), „bot“ schießt eine ganze
## Partie und schreibt das Ergebnis mit ARCHERY in die Ausgabe, „watch“ sieht dem Testblob (--dummy) zu.

const SPOTS: Array[Vector3] = [Vector3(-0.4, 0.08, 0.5), Vector3(1.9, 0.08, 0.6), Vector3(-1.9, 0.08, 0.9), Vector3(0.7, 0.08, 1.9)]
const WATCH := [Vector3(-2.3, 0.08, -2.7), Vector3(1.5, 1.0, 0.3)]     ## Platz und Blickziel des Zuschauers
const DUMMY := 99
const WAIT_FOR_GUESTS := 14.0

var world: Node
var sync: ArcherySync
var mode := "play"
var brain := ArcherBot.new(0.9, 3)
var _dummy_brain := ArcherBot.new(0.75, 8)
var _aim := -1                 ## Ziel, das er gerade anvisiert
var _miss := Vector2.ZERO
var _t := 0.0
var _joined := false
var _ask_at := 0.3
var _dummy := {"pull": 0.0, "aim": 1, "rest": 1.0}
var _told := false


func _init(w: Node, how: String) -> void:
	world = w
	sync = w.archery
	mode = how
	name = "ArcheryBot"


func _ready() -> void:
	var slot: int = Net.players.get(Net.my_id(), {}).get("color", 0)
	if mode == "watch":
		stand(world.local_blob, WATCH[0])
		look_at_point(world.local_blob, sync.place.to_global(WATCH[1]))
	else:
		stand(world.local_blob, SPOTS[slot % SPOTS.size()])
	var other := _dummy_blob()
	if other:
		stand(other, SPOTS[1] if mode != "watch" else SPOTS[0])


func stand(blob: Blob, at: Vector3) -> void:
	blob.global_position = sync.place.to_global(at)
	blob.look_yaw = -PI * 0.5
	blob.look_pitch = 0.0
	blob.rotation.y = blob.look_yaw
	blob.velocity = Vector3.ZERO
	blob.reset_physics_interpolation()


func _dummy_blob() -> Blob:
	return sync.blob_of(DUMMY)


static func look_at_point(blob: Blob, point: Vector3) -> void:
	face(blob, (point - blob.global_position - Vector3.UP * Blob.EYE_HEIGHT).normalized())


static func face(blob: Blob, dir: Vector3) -> void:
	blob.look_yaw = atan2(-dir.x, -dir.z)
	blob.look_pitch = asin(clampf(dir.y, -1.0, 1.0))


func _process(dt: float) -> void:
	_t += dt
	if sync.hand == null:
		return
	if not _joined and _t > _ask_at:
		_ask_at = _t + 1.5                         # der Host sieht den Gast vielleicht noch am alten Platz: noch einmal fragen
		_joined = mode == "watch" or sync.hand.holds()
		if not _joined:
			sync.ask_join()
		if _dummy_blob() and sync.decides():
			sync.host_join(DUMMY)
	if _dummy_blob():
		_drive_dummy(dt)
	if not sync.hand.holds():
		return
	match mode:
		"draw", "zoom":
			sync.hand.bot = {"use": _t > 1.2, "aim": mode == "zoom"}
			_point_at(1, Vector2.ZERO)
		"bot":
			_play()


func _point_at(i: int, miss: Vector2) -> void:
	var blob: Blob = world.local_blob
	var stand_at := sync.place.global_transform
	var play := sync.play
	var dir := ArcherBot.lead(stand_at.affine_inverse() * blob.camera.global_position, i, play.salt, play.clock, play.tempo(), play.wind.at(play.clock))
	var off := sync.hand.offset + miss if mode == "bot" else Vector2.ZERO
	dir = stand_at.basis * dir
	face(blob, dir)
	blob.look_yaw -= off.x                         # gegenhalten, soweit er kann
	blob.look_pitch -= off.y


func _play() -> void:
	var s := sync.play.state
	if s.phase == MatchState.Phase.OVER:
		sync.hand.bot = {"use": false}
		_report()
		return
	if s.phase == MatchState.Phase.LOBBY:
		var full := not Net.is_online() or s.players.size() > 1 or _t > WAIT_FOR_GUESTS
		if sync.decides() and full and _t > 1.5:
			sync.ask_start()
		return
	aim_and_shoot()


## Ein Bild zielen; schießt, sobald voll gespannt ist und das Ziel steht.
func aim_and_shoot() -> void:
	var hand := sync.hand
	if hand.bot.is_empty() or not hand.ready_to_shoot():   # die Taste muss erst einmal los sein
		_aim = -1
		hand.bot = {"use": false}
		return
	if _aim < 0:
		_aim = brain.choose(sync.play.clock)
		_miss = brain.miss()
	_point_at(_aim, _miss)
	var full := hand.bow.draw >= 1.0 and hand.bow.held > 0.25
	hand.bot = {"use": not full, "aim": hand.bow.draw > 0.5}
	if full:
		_aim = -1


func _exit_tree() -> void:
	if not _told:
		print("ARCHERY Abbruch: ", sync.play.to_dict())


func _report() -> void:
	if _told:
		return
	_told = true
	var s := sync.play.state
	var list := []
	for p in s.players:
		list.append("%s %d" % [Net.player_name(p), s.score(p)])
	print("ARCHERY Ergebnis: %s, %d Pfeile kleben" % [", ".join(list), sync.play.stuck.size()])


## Der Testblob schießt auf dem Host mit, damit man die Haltung von außen sieht.
func _drive_dummy(dt: float) -> void:
	var blob := _dummy_blob()
	var play := sync.play
	if not play.state.has(DUMMY):
		return
	var d := _dummy
	d.rest = maxf(float(d.rest) - dt, 0.0)
	if blob.visual.bow_arm:
		blob.visual.bow_arm.nocked = float(d.rest) < 0.5
	if not play.may_shoot(DUMMY) or d.rest > 0.0:
		d.pull = 0.0
		sync.show_draw(DUMMY, 0.0)
		return
	var eye := sync.place.to_local(blob.global_position + Vector3.UP * Blob.EYE_HEIGHT)
	var dir := ArcherBot.lead(eye, d.aim, play.salt, play.clock, play.tempo(), play.wind.at(play.clock))
	face(blob, sync.place.global_basis * dir)
	blob.rotation.y = blob.look_yaw
	d.pull = float(d.pull) + dt / BowDraw.PULL_TIME
	sync.show_draw(DUMMY, minf(d.pull, 1.0))
	if d.pull > 2.4:
		var off := _dummy_brain.miss()
		dir = (dir + Vector3(off.x, off.y, 0)).normalized()
		sync._host_shot(DUMMY, {"from": eye, "dir": dir, "draw": 1.0, "clock": play.clock}, 0)
		d.aim = _dummy_brain.choose(play.clock)
		d.rest = 1.1
