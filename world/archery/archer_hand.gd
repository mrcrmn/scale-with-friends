class_name ArcherHand
extends Node
## Bogenhand des eigenen Blobs: LMB halten spannt, loslassen schießt, RMB zoomt, F gibt den Bogen zurück.
## Das Fadenkreuz bleibt in der Mitte, das Visier wandert: ruhig, solange man frisch ist, zitternd nach zu
## langem Halten und mit Bier im Blut nach Tipsy.aim_sway().

const ZOOM_FOV := 40.0
const ZOOM_S := 0.16
const LOOK_ZOOMED := 0.5
const LOOK_DRAWN := 0.75

var blob: Blob
var sync: ArcherySync
var bow := BowDraw.new()
var offset := Vector2.ZERO     ## Visier neben der Bildmitte (Bogenmaß, x rechts, y hoch)
var zoom := 0.0
var last := {}                 ## letzter eigener Treffer fürs HUD
## Prüfläufe drücken hier statt auf der Maus: {"use": bool, "aim": bool}
var bot := {}

var _view: BowView
var _had := false
var _locked := false           ## Taste erst loslassen (z. B. nach dem Klick ins Fenster)
var _captured := false
var _last_t := 0.0
var _was_ready := false


func _init(b: Blob, s: ArcherySync) -> void:
	blob = b
	sync = s
	name = "Hand"
	process_priority = 1       # nach der Kamera (Blob), vor dem Viewmodel


func holds() -> bool:
	return sync.play.state.has(blob.peer_id)


## Hände frei zum Zielen?
func able() -> bool:
	return holds() and blob.carried == null and blob.vehicle == null and not blob.is_ragdoll() \
		and (blob.input_enabled or not bot.is_empty()) and not blob.phone_open and not blob.mirror_view


func takes_use() -> bool:
	return holds()


## F: Bogen zurückgeben. false = hatte keinen.
func put_down() -> bool:
	if not holds():
		return false
	Sfx.play("clack", blob.global_position, -8.0, 1.2)
	sync.ask_leave()
	return true


func look_factor() -> float:
	return lerpf(LOOK_DRAWN if bow.draw > 0.0 else 1.0, LOOK_ZOOMED, zoom)


func fov(normal: float) -> float:
	return lerpf(normal, ZOOM_FOV, smoothstep(0.0, 1.0, zoom))


## Darf jetzt geschossen werden?
func ready_to_shoot() -> bool:
	return able() and sync.play.may_shoot(blob.peer_id) and near_line()


## Steht er am Stand? Nur von dort zählt ein Schuss.
func near_line() -> bool:
	var p := sync.place.to_local(blob.global_position)
	return Vector2(p.x, p.z).length() < ArcheryRound.REACH - 0.15


func _pressed(action: StringName) -> bool:
	if not bot.is_empty():
		return bool(bot.get(String(action), false))
	return Input.is_action_pressed(action)


func _process(dt: float) -> void:
	_last_t = maxf(_last_t - dt, 0.0)
	var now := holds()
	if now != _had:
		_had = now
		bow = BowDraw.new()
		_locked = true
		if now:
			_view = BowView.new(self, blob.viewmodel)
			blob.viewmodel.bow = _view
			Sfx.play("pop", blob.global_position, -6.0, 0.9)
		else:
			_view.drop()
			blob.viewmodel.bow = null
			_view = null
	if not now:
		zoom = move_toward(zoom, 0.0, dt / ZOOM_S)
		offset = Vector2.ZERO
		return
	if blob.carried or blob.plug:
		sync.ask_leave()                       # beide Hände voll: Der Bogen geht zurück
	var grabbed := Input.mouse_mode == Input.MOUSE_MODE_CAPTURED or not bot.is_empty()
	var down := _pressed(&"use") and grabbed
	if not down:
		_locked = false
	elif not _captured:
		_locked = true
	_captured = grabbed
	var ok := able()
	zoom = move_toward(zoom, 1.0 if ok and _pressed(&"aim") and grabbed else 0.0, dt / ZOOM_S)
	if not ok:
		bow.cancel()
		return
	var fire := ready_to_shoot()
	var before := bow.draw
	var worn := bow.gave_up
	var power := bow.step(dt, down and not _locked, fire)
	if before <= 0.0 and bow.draw > 0.0:
		Sfx.play("bow_pull", blob.global_position + Vector3.UP, -10.0)
	if bow.gave_up and not worn:
		Sfx.play("deflate", blob.global_position, -10.0, 1.5)
	offset = bow.sway(blob.tipsy.aim_sway(Time.get_ticks_msec() / 1000.0)) if bow.draw > 0.0 else offset.lerp(Vector2.ZERO, 1.0 - exp(-dt * 10.0))
	if blob.visual and blob.visual.bow_arm:
		blob.visual.bow_arm.draw = bow.draw
		blob.visual.bow_arm.nocked = bow.nocked
	if power > 0.0:
		_loose(power)


func _loose(power: float) -> void:
	var cam := blob.camera.global_transform
	var dir := cam.basis * Vector3(tan(offset.x), tan(offset.y), -1.0).normalized()
	var stand := sync.place.global_transform.affine_inverse()
	sync.shoot(stand * cam.origin, (stand.basis * dir).normalized(), power)
	if _view:
		_view.rig.twang = 0.0
	if blob.visual and blob.visual.bow_arm:
		blob.visual.bow_arm.loose()
	blob.viewmodel.poke(0.7)
	blob._cam_bump.kick(Vector3(0, 0.35 * power, 0))


func muzzle() -> Vector3:
	return _view.muzzle() if _view else blob.camera.global_position


## Eigener Treffer: kurz im Bild loben.
func praise(hit: Dictionary) -> void:
	last = hit
	_last_t = 1.6


# --- HUD ----------------------------------------------------------------------------------------

## Alles, was ArcheryReadout zeichnet.
func readout() -> Dictionary:
	var s := sync.play.state
	var me := blob.peer_id
	var list := []
	for p in s.players:
		list.append({"name": Net.player_name(p), "score": s.score(p), "turn": s.is_turn(p), "me": p == me, "won": s.winners.has(p)})
	return {
		"phase": s.phase, "round": s.round_no, "players": list, "mine": s.is_turn(me), "ready": ready_to_shoot(),
		"who": Net.player_name(s.current()) if s.current() != 0 else "", "arrows": sync.play.arrows,
		"time": s.time_left, "waits": sync.play.rest > 0.0, "line": near_line(), "able": able(),
		"draw": bow.draw, "shiver": bow.shiver(), "tired": bow.gave_up, "offset": offset, "fov": blob.camera.fov,
		"hit": last if _last_t > 0.0 else {}, "fresh": clampf(_last_t / 1.6, 0.0, 1.0),
	}
