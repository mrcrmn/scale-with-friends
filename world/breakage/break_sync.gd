class_name BreakSync
extends Node
## Umfahren: Zerbrechliches am Straßenrand gibt nach, wenn der Van schnell genug dagegenfährt. Wer den Van
## rechnet, stellt den Treffer fest und zeigt ihn sofort; der Host führt die Liste (BreakLog) und sagt es allen.
## Nach einem Spieltag steht das Stück wieder, sobald niemand hinsieht. Liegt als Kind „Bruch“ unter der Welt.
##
## Welches Modell bricht, sich biegt oder hält, steht in data/breakage/ (BreakTable).

## Der Van hat etwas umgefahren (nur auf dem Rechner, der ihn rechnet, einmal je Stück).
## point: Stelle an der Karosserie (Welt), direction: Fahrtrichtung, strength: 0–1.
signal van_struck(point: Vector3, direction: Vector3, strength: float)

const REACH := 18.0              ## m: weiter weg vom Van glaubt der Host keinen Treffer
const SEEN := 160.0              ## m: bis hier sieht und hört man es
const AGAIN := 1.0               ## s, bis dasselbe Stück noch einmal getroffen werden kann
const SWAY := 1.4                ## s federt ein gebogener Mast nach
const JOLT := 1.8                ## m/s je Takt; mehr hielte FxWatch für einen Unfall
const HALF := Vector3(VanBody.WIDTH * 0.5, 1.0, VanBody.LENGTH * 0.5)

var world: Node
var index := BreakIndex.new()
var book := BreakLog.new()
var solids := BreakSolids.new()
var debris := BreakDebris.new()
var _settled := false
var _waiting: Array = []         ## Stand aus Netz oder Spielstand, bis die Welt fertig ist
var _untouched: Array[BreakPiece] = []   ## Kollision noch abzuschalten
var _cool := {}                  ## Stück → Zeit des letzten Treffers
var _sway := {}                  ## Stück → {"t", "from", "to"}
var _brake := Vector3.ZERO       ## Tempo, das der Van noch verliert
var _now := 0.0
var _slow := 0.0


func _init(w: Node) -> void:
	world = w
	name = "Bruch"
	BreakMark.index = index


func _ready() -> void:
	add_child(debris)
	_settle.call_deferred()


func _exit_tree() -> void:
	MeshSource.forget()
	if BreakMark.index == index:
		BreakMark.index = null


## Entscheidet dieser Rechner (Host oder ohne Netz)?
func decides() -> bool:
	return not Net.is_online() or Net.is_host()


## Die Welt steht: Ab jetzt wird nichts mehr verzeichnet.
func _settle() -> void:
	MeshSource.forget()
	CityBake.forget()
	HomesDecor.forget()
	if BreakMark.index == index:
		BreakMark.index = null
	var loose: Array[VisualInstance3D] = []
	for n: Node in world.find_children("*", "Label3D", true, false) + world.find_children("*", "OmniLight3D", true, false):
		if not world.van.is_ancestor_of(n) and not index.owns(n):
			loose.append(n)
	var decor: Node = world.get_node_or_null(^"Deko")
	for n: Node in decor.find_children("*", "MeshInstance3D", true, false) if decor else []:
		if not index.baked.has((n as MeshInstance3D).mesh):
			loose.append(n)
	index.settle(world.valley.height, loose)
	_settled = true
	_show_all(_waiting)
	_waiting = []


# --- Treffer ----------------------------------------------------------------------------------

func _physics_process(dt: float) -> void:
	_now += dt
	if not _untouched.is_empty() and _now > 0.1:
		var space: PhysicsDirectSpaceState3D = world.get_world_3d().direct_space_state
		for p in _untouched:
			if p.state != BreakPiece.State.WHOLE:
				solids.take(p, space)
		_untouched.clear()
	var van: Van = world.van
	if _settled and van and van.simulating:
		_look_ahead(van, dt)
		_slow_down(van)
	_slow -= dt
	if _slow <= 0.0:
		_slow = 1.0
		if decides():
			_mend()


func _look_ahead(van: Van, dt: float) -> void:
	var v := van.linear_velocity
	var speed := Vector2(v.x, v.z).length()
	if speed < 1.0 or van.freeze:
		return
	for p in index.around(van.global_position, 5.5 + speed * dt * BreakHit.AHEAD):
		if p.host or p.absent or p.state == BreakPiece.State.GONE or speed < p.kind.min_speed or _now - float(_cool.get(p, -INF)) < AGAIN:
			continue
		if BreakHit.touches(van.global_transform, HALF, v, dt, p):
			_strike(van, p, v)
	# Was gleich drankommt, schon zerlegen
	if speed > 3.0 and Engine.get_physics_frames() % 12 == 0:
		for p in index.around(van.global_position + v * 0.7, 6.0 + speed * 0.3):
			if p.host == null and not p.absent and p.state == BreakPiece.State.WHOLE:
				debris.prepare(p)


func _strike(van: Van, p: BreakPiece, v: Vector3) -> void:
	var speed := Vector2(v.x, v.z).length()
	var lean := BreakHit.lean(p.lean, p.kind, v) if p.kind.mode == BreakKind.Mode.BENDS else Vector2.ZERO
	_cool[p] = _now
	_brake += Vector3(-v.x, 0.0, -v.z).normalized() * BreakHit.loss(p.kind, speed)
	var low := p.low_box()
	var local := van.global_transform.affine_inverse() * p.frame * low.get_center()
	var point := van.global_transform * Vector3(clampf(local.x, -HALF.x, HALF.x), clampf(local.y, 0.35, 1.3), clampf(local.z, -HALF.z, HALF.z))
	_break(p, lean, v)
	van_struck.emit(point, v.normalized(), BreakHit.dent(p.kind, speed))
	if decides():
		_judge(Net.my_id(), p.id, p.foot(), lean, v)
	else:
		_req_hit.rpc_id(1, p.id, p.foot(), lean, v)


## Tempo in kleinen Schritten nehmen: Mehrere Zaunfelder auf einmal sind kein Aufprall.
func _slow_down(van: Van) -> void:
	if _brake.is_zero_approx():
		return
	var part := _brake.limit_length(JOLT)
	_brake -= part
	van.apply_central_impulse(part * van.mass)


## Hier zeigen, dass ein Stück bricht (lean = ZERO) oder sich biegt.
func _break(p: BreakPiece, lean: Vector2, v: Vector3) -> void:
	var before := p.lean
	_take(p, lean)
	var cam := world.get_viewport().get_camera_3d() if not Args.is_headless() else null
	if cam == null or cam.global_position.distance_to(p.foot()) > SEEN:
		p.draw()
		return
	var van: Van = world.van
	var blob: Blob = world.local_blob
	var speed := v.length()
	var low := p.low_box()
	var at := p.frame * Vector3(low.get_center().x, clampf(low.end.y * 0.6, 0.2, 1.1), low.get_center().z)
	FxBreak.hit(p.kind, at, p.foot(), v, BreakHit.strength(p.kind, speed), p.box.size, colors_of(p), blob != null and is_instance_valid(blob) and blob.vehicle == van)
	if p.state == BreakPiece.State.GONE:
		debris.burst(p, v, van.global_transform * Vector3(0, 0.6, -HALF.z))
		p.draw()
	else:
		_sway[p] = {"t": 0.0, "from": before, "to": lean}


## Zustand setzen; die Kollision verschwindet im nächsten Physiktakt, beim eigenen Treffer sofort.
func _take(p: BreakPiece, lean: Vector2) -> void:
	p.state = BreakPiece.State.GONE if lean == Vector2.ZERO else BreakPiece.State.BENT
	p.lean = lean
	_sway.erase(p)
	if Engine.is_in_physics_frame():
		solids.take(p, world.get_world_3d().direct_space_state)
	else:
		_untouched.append(p)


## Bis zu vier Farben, die am Stück vorkommen.
static func colors_of(p: BreakPiece) -> Array[Color]:
	var out: Array[Color] = []
	for b in p.bits:
		if b.mat == null:
			continue
		var c := b.tint
		var own: Variant = b.source[Mesh.ARRAY_COLOR]
		if own is PackedColorArray and not (own as PackedColorArray).is_empty():
			c *= (own as PackedColorArray)[(own as PackedColorArray).size() / 2]
		elif b.mat is StandardMaterial3D:
			c *= (b.mat as StandardMaterial3D).albedo_color
		c.a = 1.0
		if not out.has(c):
			out.append(c)
		if out.size() == 4:
			break
	return out if not out.is_empty() else [Palette.WOOD] as Array[Color]


func _process(delta: float) -> void:
	for p: BreakPiece in _sway.keys():
		var s: Dictionary = _sway[p]
		s.t += delta
		var k: float = 1.0 - exp(-4.2 * s.t) * cos(15.0 * s.t)
		if s.t >= SWAY:
			k = 1.0
			_sway.erase(p)
		p.lean = (s.from as Vector2).lerp(s.to, k)
		p.draw()


# --- Netz -------------------------------------------------------------------------------------

@rpc("any_peer", "call_remote", "reliable")
func _req_hit(id: StringName, foot: Vector3, lean: Vector2, v: Vector3) -> void:
	if Net.is_host():
		_judge(multiplayer.get_remote_sender_id(), id, foot, lean, v)


## Host: glaubhaft? Dann merken und allen sagen.
func _judge(peer: int, id: StringName, foot: Vector3, lean: Vector2, v: Vector3) -> void:
	if peer != Net.my_id() and not _is_likely(peer, id, foot, lean, v):
		_mended.rpc_id(peer, id, foot)
		return
	lean = lean.limit_length(BreakHit.LEAN_MAX)
	if not book.hit(id, foot, lean, world.day_night.clock.total_hours()):
		return
	if peer != Net.my_id():
		_show(id, foot, lean, v)
	if Net.is_online():
		_broken.rpc(id, foot, lean, v)
	if book.annoyed(world.day_night.clock.day) and Game.sim:
		Game.sim._emit({"type": &"street_wreck", "count": book.today()})


## Sitzt der Gast am Steuer, ist der Van in der Nähe, und gibt es das Stück?
func _is_likely(peer: int, id: StringName, foot: Vector3, lean: Vector2, v: Vector3) -> bool:
	if not (foot.is_finite() and lean.is_finite() and v.is_finite()) or v.length() > 80.0:
		return false
	var van: Van = world.van
	var p := index.find(id, foot)
	return p != null and not p.absent and van.seats.authority() == peer and (lean != Vector2.ZERO) == (p.kind.mode == BreakKind.Mode.BENDS) \
			and foot.distance_to(van.global_position) < REACH + v.length() * 0.4


@rpc("authority", "call_remote", "reliable")
func _broken(id: StringName, foot: Vector3, lean: Vector2, v: Vector3) -> void:
	_show(id, foot, lean, v)


## Treffer eines anderen Rechners; den eigenen kennt man schon.
func _show(id: StringName, foot: Vector3, lean: Vector2, v: Vector3) -> void:
	var p := index.find(id, foot)
	if p == null or p.state == BreakPiece.State.GONE:
		return
	if p.kind.mode == BreakKind.Mode.BENDS and _now - float(_cool.get(p, -INF)) < AGAIN * 3.0:
		return
	_break(p, lean, v)


# --- Wieder aufstellen ------------------------------------------------------------------------

func _mend() -> void:
	if book.entries.is_empty():
		return
	var viewers := [[world.van.global_position, Vector3.ZERO]]
	for b: Blob in world.blobs.values():
		if not b.has_meta("dummy"):
			viewers.append([b.global_position, Basis(Vector3.UP, b.look_yaw) * Vector3.FORWARD])
	for e in book.mend(world.day_night.clock.total_hours(), viewers):
		_stand_up(e.id, e.foot)
		if Net.is_online():
			_mended.rpc(e.id, e.foot)


## Host: Diese Stücke stehen sofort wieder, auch wenn jemand hinsieht (die Nachbarn stellen neue Schilder auf).
func renew(list: Array[BreakPiece]) -> void:
	if not decides():
		return
	for p in list:
		if book.forget(p.id, p.foot()):
			_stand_up(p.id, p.foot())
			if Net.is_online():
				_mended.rpc(p.id, p.foot())


@rpc("authority", "call_remote", "reliable")
func _mended(id: StringName, foot: Vector3) -> void:
	_stand_up(id, foot)


func _stand_up(id: StringName, foot: Vector3) -> void:
	var p := index.find(id, foot)
	if p == null or p.state == BreakPiece.State.WHOLE:
		return
	p.state = BreakPiece.State.WHOLE
	p.lean = Vector2.ZERO
	_sway.erase(p)
	_untouched.erase(p)
	solids.give_back(p)
	p.draw()
	if p.prop and p.prop.is_visible_in_tree():
		p.prop.scale = Vector3.ONE * 0.2
		create_tween().tween_property(p.prop, "scale", Vector3.ONE, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


# --- Beitritt und Spielstand ------------------------------------------------------------------

func to_save() -> Array:
	return book.to_save()


## Stand vom Host (Beitritt) oder aus dem Spielstand.
func apply_save(list: Variant) -> void:
	book.load_save(list)
	if _settled:
		_show_all(book.entries)
	else:
		_waiting = book.entries.duplicate()


func _show_all(list: Array) -> void:
	for e: Dictionary in list.duplicate():
		var p := index.find(e.id, e.foot)
		if p:
			_take(p, e.lean)
			p.draw()
		elif decides():
			book.entries.erase(e)          # die Karte hat sich geändert, das Stück gibt es nicht mehr
