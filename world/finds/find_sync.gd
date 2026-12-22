class_name FindSync
extends Node
## Schatzsuche über das Netz: Wer gräbt oder schraubt, zeigt es sofort bei sich und fragt den Host. Der zählt
## (FindLog), gibt den Fund genau einmal heraus und sagt allen den neuen Stand. Liegt als Kind „Finds“ unter
## der Welt, damit der Node-Pfad auf allen Rechnern gleich ist.

const TRUST := 4.6             ## m zur Stelle, die der Host noch glaubt (Position kommt verzögert an)
const SCREW_TIME := 1.1        ## s je Schraube mit dem einfachen Akkuschrauber
const HARD: Array[Color] = [Color("ffd98a"), Color("fff3d0")]

var world: Node
var log := FindLog.new()
var plan: FindPlan
var spots := {}                ## Fund → FindSpot
var stand: ShovelStand
## Startargument --finds: gräbt ohne Taste weiter
var auto := false

var _places: Places
var _drill := 0.0              ## Fortschritt an der aktuellen Schraube (s)
var _strike := {}              ## Spieler → [Fund oder &"", Punkt] für den laufenden Stich
var _day := -1
var _day_t := 0.0


func _init(w: Node, free_spots: DecorSpots, saved: Variant = null) -> void:
	world = w
	name = "Finds"
	_places = w.places
	plan = FindPlan.new(free_spots)
	for id: StringName in plan.choices:
		for p: Vector2 in plan.choices[id]:
			free_spots.cover(p, Vector2(1.5, 1.5))    # an allen möglichen: Gäste erfahren erst später, welche gelten
	free_spots.cover(ShovelStand.PLACE, Vector2(1.0, 0.5), Vector2.from_angle(-ShovelStand.TURN))
	if decides():
		log.begin(plan, randi(), saved)


func _ready() -> void:
	stand = ShovelStand.new(world)
	var at := ShovelStand.PLACE
	stand.transform = Transform3D(Basis(Vector3.UP, ShovelStand.TURN), Vector3(at.x, world.valley.height(at.x, at.y), at.y))
	add_child(stand)
	_rebuild()


func me() -> int:
	return Net.my_id()


## Entscheidet dieser Rechner (Host oder ohne Netz)?
func decides() -> bool:
	return not Net.is_online() or Net.is_host()


# --- Auskunft für andere (Bewohner, Zettel, Zielführung) -------------------------------------------

## Fundstellen dieses Spielstands, auf Host und Gast gleich: [{id, kind (&"tree", &"lake", &"hill", &"rack"),
## place („east of the lighthouse“), pos (Vector3), open (liegt noch etwas dort?), hints (fertige Sätze)}].
func places() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for s in log.sites:
		var where := FindPlan.where(s.id, s.pos, _places)
		var lines: Array[String] = []
		for i in FindPlan.hints(s.id).size():
			lines.append(FindPlan.hint(s.id, where, i))
		out.append({"id": s.id, "kind": s.id, "place": where, "pos": point(s), "open": not s.taken, "hints": lines})
	return out


## Ein Satz zu einer Stelle, an der noch etwas liegt; leer, wenn alles gefunden ist. Gleiche Zahl, gleicher Satz.
func hint(which := 0) -> String:
	var open := places().filter(func(p: Dictionary) -> bool: return p.open)
	if open.is_empty():
		return ""
	var p: Dictionary = open[posmod(which, open.size())]
	return p.hints[posmod(which / open.size(), p.hints.size())]


## Wie hint(), aber Satz und Ort getrennt, damit jeder Rechner beides selbst übersetzt; {} = alles gefunden.
func rumor(which := 0) -> Dictionary:
	var open := places().filter(func(p: Dictionary) -> bool: return p.open)
	if open.is_empty():
		return {}
	var p: Dictionary = open[posmod(which, open.size())]
	var lines := FindPlan.hints(p.id)
	var text := lines[posmod(which / open.size(), lines.size())]
	return {"text": text, "args": [p.place] if text.contains("%s") else []}


func point(s: Dictionary) -> Vector3:
	var p: Vector2 = s.pos
	return Vector3(p.x, world.valley.height(p.x, p.y), p.y)


## Carls Zettel an einer Grabstelle: verrät die nächste, an der noch etwas liegt.
func note_after(id: StringName) -> String:
	var n := log.sites.size()
	var from := 0
	for i in n:
		if log.sites[i].id == id:
			from = i
	for k in range(1, n):
		var s := log.sites[(from + k) % n]
		if not s.taken:
			return Fmt.t("Next one:\n%s.\n– C.") % FindPlan.spot_text(s.id, s.pos, _places)
	return Fmt.t("Note to self:\nstop burying things.\n– C.")


func _stand_note() -> String:
	var open := log.open_sites()
	if open.is_empty():
		return Fmt.t("All dug up!\nWell done.")
	var mark := Fmt.t("Look for the X!") if FindPlan.is_dig(open[0].id) else Fmt.t("Look for the flag!")
	return Fmt.t("Carl's old GPUs:\n%s.\n%s") % [FindPlan.spot_text(open[0].id, open[0].pos, _places), mark]


# --- Aufbau ---------------------------------------------------------------------------------------

func _rebuild() -> void:
	for n: Node in spots.values():
		n.name = "weg"
		n.queue_free()
	spots.clear()
	for s in log.sites:
		var n: FindSpot = FindSite.new(world, s) if FindPlan.is_dig(s.id) else DesertRack.new(world, s)
		n.transform = Transform3D(Basis(Vector3.UP, s.yaw), point(s))
		if FindPlan.is_dig(s.id):
			n.basis = _sloped(point(s), s.yaw)
		add_child(n)
		spots[s.id] = n
	stand.set_note(_stand_note())
	stand.show_count(log.shovels)


## Der Erdwall liegt auf dem Hang, nicht waagerecht darin.
func _sloped(at: Vector3, yaw: float) -> Basis:
	var h := func(x: float, z: float) -> float: return world.valley.height(at.x + x, at.z + z)
	var up := Vector3(h.call(-0.9, 0.0) - h.call(0.9, 0.0), 1.8, h.call(0.0, -0.9) - h.call(0.0, 0.9)).normalized()
	return Basis(Quaternion(Vector3.UP, up)) * Basis(Vector3.UP, yaw)


# --- Eigener Blob ---------------------------------------------------------------------------------

func _process(dt: float) -> void:
	for peer: int in world.blobs:
		_swing(peer, dt)
	_day_t -= dt
	if _day_t <= 0.0 and decides():
		_day_t = 1.0
		_check_day()


func _physics_process(dt: float) -> void:
	var b: Blob = world.local_blob
	if b == null or not is_instance_valid(b) or not _free_hands(b):
		_drill = 0.0
		return
	var pressed := auto or Input.is_action_pressed("use")
	if b.inventory.best_tool(&"shovel", true):
		if pressed and not b.visual.dig.busy():
			_stab(b)
	elif b.focus is DesertRack:
		_unscrew(b, b.focus, pressed, dt)
	else:
		_drill = 0.0


static func _free_hands(b: Blob) -> bool:
	return b.input_enabled and not b.phone_open and b.carried == null and b.plug == null and b.vehicle == null and not b.is_ragdoll()


## Neuer Stich: an der Grabstelle vor einem, sonst dort, wohin man schaut.
func _stab(b: Blob) -> void:
	var id := &""
	var at := b.focus_point
	for s: FindSpot in spots.values():
		if s is FindSite and not s.taken and _in_front(b, s):
			if s.done():
				return   # Kiste liegt frei: nicht mit der Schaufel darauf schlagen
			id = s.id
			at = s.global_position + s.global_basis * Vector3(randf_range(-0.35, 0.35), 0.05, randf_range(-0.3, 0.3))
	_strike[me()] = [id, at]
	b.visual.dig.start()
	if Net.is_online():
		_stabbed.rpc(at)


static func _in_front(b: Blob, s: FindSpot) -> bool:
	var to := (s.global_position - b.global_position) * Vector3(1, 0, 1)
	var look := Vector3(-sin(b.look_yaw), 0, -cos(b.look_yaw))
	return to.length() < 0.8 or to.length() < FindSite.REACH and to.normalized().dot(look) > 0.35


## Ein Mitspieler sticht zu: Bewegung und Erde auch hier zeigen.
@rpc("any_peer", "call_remote", "unreliable")
func _stabbed(at: Vector3) -> void:
	var peer := multiplayer.get_remote_sender_id()
	var b: Blob = world.blobs.get(peer)
	if b and b.visual:
		_strike[peer] = [&"", at]
		b.visual.dig.start()


func _swing(peer: int, dt: float) -> void:
	var b: Blob = world.blobs[peer]
	if not is_instance_valid(b) or b.visual == null or not b.visual.dig.step(dt):
		return
	var s: Array = _strike.get(peer, [&"", Vector3.INF])
	_hit(b, s[1])
	if peer == me() and s[0] != &"":
		request_work(s[0])


## Das Blatt trifft: Erde, Sand oder harter Boden.
func _hit(b: Blob, at: Vector3) -> void:
	var mine: bool = b == world.local_blob
	if mine and b.viewmodel:
		b.viewmodel.look_kick(0.0, -0.02)
	b.visual.squash(0.12)
	if at == Vector3.INF or at.distance_to(b.global_position) > TRUST:
		Sfx.play("whoosh", b.global_position, -12.0, 1.2)
		return
	var surface: int = world.surface_at(at)
	if surface == Van.Surface.ASPHALT or at.y > world.valley.height(at.x, at.z) + 0.6:
		Sfx.play("clack", at, -3.0, 0.7)
		if Fx._on():
			Fx.stage.burst(FxParticles.Form.SPARK, 8, at, {"colors": HARD, "dir": Vector3.UP, "spread": 0.8, "speed": Vector2(1.5, 3.5),
				"gravity": 7.0, "life": Vector2(0.15, 0.35), "size": Vector2(0.02, 0.05), "ground": at.y})
		return
	var sand := surface == Van.Surface.SAND
	Sfx.play("step_sand" if sand else "step_grass", at, -1.0, randf_range(0.6, 0.75))
	Sfx.play("gravel", at, -9.0, randf_range(0.8, 1.0))
	if not Fx._on():
		return
	var colors: Array[Color] = Fx.DUST_SAND if sand else FindSite.SOIL
	var back := ((b.global_position - at) * Vector3(1, 0, 1)).normalized()
	var side := Vector3.UP.cross(back)
	# Beim Einstich staubt es, beim Hebeln fliegt die Erde über die Schulter
	Fx.stage.burst(FxParticles.Form.PUFF, 7, at + Vector3.UP * 0.05, {"colors": colors, "dir": Vector3.UP * 0.5, "spread": 0.8,
		"speed": Vector2(0.5, 1.4), "life": Vector2(0.35, 0.7), "size": Vector2(0.10, 0.22), "ground": at.y, "alpha": 0.75})
	Fx.stage.burst(FxParticles.Form.DOT, 22, at + Vector3.UP * 0.15, {"colors": colors, "dir": Vector3.UP * 1.3 + back * 0.35 + side * 0.6,
		"spread": 0.24, "speed": Vector2(2.4, 4.6), "gravity": 9.8, "life": Vector2(0.7, 1.1), "size": Vector2(0.035, 0.10), "ground": at.y,
		"delay": 0.16, "over": 0.10})
	if mine:
		Fx.stage.shake(0.06, at)


## Akkuschrauber an der Blende: halten, bis die Schraube draußen ist.
func _unscrew(b: Blob, rack: DesertRack, pressed: bool, dt: float) -> void:
	var tool := b.inventory.best_tool(&"screwdriver", true)
	if tool == null or not pressed or rack.done() or rack.taken:
		_drill = 0.0
		rack.turning = 0.0
		return
	if _drill == 0.0:
		_drilling(rack.id)
		if Net.is_online():
			_drilling.rpc(rack.id)
	_drill += dt * tool.speed_factor
	rack.turning = _drill / SCREW_TIME
	if b.viewmodel:
		b.viewmodel.look_kick(randf_range(-0.004, 0.004), randf_range(-0.004, 0.004))
	if _drill >= SCREW_TIME:
		_drill = 0.0
		request_work(rack.id)


@rpc("any_peer", "call_remote", "unreliable")
func _drilling(id: StringName) -> void:
	var rack := spots.get(id) as DesertRack
	if rack == null:
		return
	Sfx.play("drill", rack.next_screw(), -4.0, 0.9)
	if Fx._on():
		Fx.stage.burst(FxParticles.Form.DOT, 8, rack.next_screw(), {"colors": [Color("8a5a3a"), Color("b9764a")], "dir": rack.global_basis * Vector3.FORWARD,
			"spread": 0.5, "speed": Vector2(0.4, 1.2), "gravity": 6.0, "life": Vector2(0.4, 0.8), "size": Vector2(0.012, 0.028), "ground": rack.global_position.y})


# --- Arbeiten -------------------------------------------------------------------------------------

func request_work(id: StringName) -> void:
	if decides():
		_work(me(), id)
	else:
		_req_work.rpc_id(1, id)


@rpc("any_peer", "call_remote", "reliable")
func _req_work(id: StringName) -> void:
	if Net.is_host():
		_work(multiplayer.get_remote_sender_id(), id)


func _work(peer: int, id: StringName) -> void:
	if not _at_site(peer, id) or _tool_kind(peer) != FindLog.tool_for(id) or not log.work(id, peer, Time.get_ticks_msec() / 1000.0):
		return
	var n: int = log.site(id).stage
	_show_stage(id, n, peer)
	if Net.is_online():
		_staged.rpc(id, n, peer)


@rpc("authority", "call_remote", "reliable")
func _staged(id: StringName, n: int, peer: int) -> void:
	_show_stage(id, n, peer)


func _show_stage(id: StringName, n: int, peer: int) -> void:
	var s := log.site(id)
	if s.is_empty():
		return
	s.stage = n
	(spots[id] as FindSpot).show_stage(n, world.blobs.get(peer))


func _at_site(peer: int, id: StringName) -> bool:
	var b: Blob = world.blobs.get(peer)
	var s := log.site(id)
	return b != null and not s.is_empty() and b.global_position.distance_to(point(s)) < TRUST


## Was ein Spieler gerade in der Hand hat, aus Sicht des Hosts.
func _tool_kind(peer: int) -> StringName:
	var data: ItemData = null
	if peer == me():
		var it: ItemInstance = world.local_blob.inventory.selected_item()
		data = it.data if it else null
	else:
		data = ItemDB.get_item(world.sync.held.get(peer, [&""])[0])
	return (data as ToolData).tool_kind if data is ToolData else &""


# --- Finden ---------------------------------------------------------------------------------------

func request_open(id: StringName) -> void:
	if decides():
		_open(me(), id)
	else:
		_req_open.rpc_id(1, id)


@rpc("any_peer", "call_remote", "reliable")
func _req_open(id: StringName) -> void:
	if Net.is_host():
		_open(multiplayer.get_remote_sender_id(), id)


## Wer zuerst fragt, bekommt die Karte; für alle anderen ist die Kiste ab jetzt leer.
func _open(peer: int, id: StringName) -> void:
	if not _at_site(peer, id) or not log.take(id):
		return
	var find: Dictionary = FindPlan.FINDS[id]
	var card: ItemInstance = world.make_item(find.item)
	card.condition = find.condition
	world.sync.give_item(peer, card)
	report()
	Game.send_state()
	_show_taken(id, peer)
	if Net.is_online():
		_taken.rpc(id, peer)
	print("FIND %s: %s an Spieler %d, noch %d offen" % [id, find.item, peer, log.open_sites().size()])


@rpc("authority", "call_remote", "reliable")
func _taken(id: StringName, peer: int) -> void:
	_show_taken(id, peer)


func _show_taken(id: StringName, peer: int) -> void:
	var s := log.site(id)
	if s.is_empty():
		return
	s.taken = true
	var finder: Blob = world.blobs.get(peer)
	(spots[id] as FindSpot).show_taken(finder)
	for n: Node in spots.values():
		if n is FindSite:
			(n as FindSite).set_note(note_after(n.id))
	stand.set_note(_stand_note())
	var card := ItemDB.get_item(FindPlan.FINDS[id].item)
	var left := log.open_sites().size()
	Sfx.play("fanfare", null, -8.0)
	if peer != me():
		if world.hud:
			world.hud.toast(tr("%s found a %s!") % [Net.player_name(peer), tr(card.display_name)], Palette.LED_GREEN)
		return
	if world.hud:
		world.hud.toast(tr("%s: %d%% condition") % [tr(card.display_name), roundi(float(FindPlan.FINDS[id].condition) * 100.0)], Palette.LED_GREEN)
	if Fx._on():
		var more := tr("That was the last one.") if left == 0 else tr("%d more out there") % left
		Fx.stage.overlay.banner(tr("FINDERS KEEPERS"), "%s · %s" % [tr("Old graphics card"), more], UiKit.BUTTER, Milestones.Tier.BIG)
		if finder:
			Fx.party([finder.global_position] as Array[Vector3], 40, false)


# --- Schaufeln ------------------------------------------------------------------------------------

func request_shovel() -> void:
	if decides():
		_give_shovel(me())
	else:
		_req_shovel.rpc_id(1)


@rpc("any_peer", "call_remote", "reliable")
func _req_shovel() -> void:
	if Net.is_host():
		_give_shovel(multiplayer.get_remote_sender_id())


func _give_shovel(peer: int) -> void:
	var b: Blob = world.blobs.get(peer)
	if b == null or b.global_position.distance_to(stand.global_position) > TRUST or not log.take_shovel():
		return
	world.sync.give_item(peer, world.make_item(&"schaufel"))
	world.sync.fx_all(&"sound", stand.global_position, ["set_light", -4.0, 1.2])
	_tell_shovels()


## Eigene Schaufel zurück in den Ständer.
func put_back(b: Blob) -> void:
	var it := b.inventory.selected_item()
	if it == null or log.shovels >= FindLog.SHOVELS:
		return
	b.inventory.remove_uid(it.uid)
	Sfx.play("set_light", stand.global_position, -4.0, 0.9)
	if decides():
		_shovel_back()
	else:
		_shovel_back.rpc_id(1)


@rpc("any_peer", "call_remote", "reliable")
func _shovel_back() -> void:
	if decides() and log.return_shovel():
		_tell_shovels()


func _tell_shovels() -> void:
	_shovels(log.shovels)
	if Net.is_online():
		_shovels.rpc(log.shovels)


@rpc("authority", "call_remote", "reliable")
func _shovels(n: int) -> void:
	log.shovels = n
	stand.show_count(n)


func _check_day() -> void:
	report()
	var day: int = world.day_night.clock.day
	if day != _day:
		if _day >= 0 and log.new_day():
			_tell_shovels()
		_day = day


## Der Simulation melden, wie viel noch draußen liegt (für die Zielführung, auch bei Gästen).
func report() -> void:
	if Game.sim and not Game.mirror:
		Game.sim.setup.finds = log.open_sites().size()


# --- Spielstand und spätes Beitreten --------------------------------------------------------------

func to_save() -> Dictionary:
	return log.to_save()


func snapshot() -> Dictionary:
	return log.snapshot()


func apply_snapshot(d: Variant) -> void:
	log.apply_snapshot(d)
	_rebuild()
