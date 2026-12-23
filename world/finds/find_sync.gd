class_name FindSync
extends Node
## Schatzsuche über das Netz: Wer gräbt oder schraubt, zeigt es sofort bei sich und fragt den Host. Der zählt
## (FindLog), gibt den Fund genau einmal heraus und sagt allen den neuen Stand. Liegt als Kind „Finds“ unter
## der Welt, damit der Node-Pfad auf allen Rechnern gleich ist.

const TRUST := 4.6             ## m zur Stelle, die der Host noch glaubt (Position kommt verzögert an)
const HARD: Array[Color] = [Color("ffd98a"), Color("fff3d0")]
const CATEGORY := &"fund"      ## Buchung für gefundenes Bargeld
## Worin das Geld lag, für den Kontoauszug
const CASH_IN := {&"lake": "beer money", &"safe": "cold wallet", &"beep": "battery fund"}
const VAN_COVER := Vector2(1.5, 3.2)   ## halbe Fläche, auf der am Lieferwagen kein Gras wächst
## Was auf dem Schirm steht, wenn jemand etwas findet
const CHEERS := {
	&"sunk": "LIQUID ASSETS", &"van": "OUT FOR DELIVERY", &"safe": "COLD WALLET", &"beep": "PEACE AND QUIET",
}
## Wer eine Zahl des Tresors kennt: Haushalt und sein Satz. %s ist die Zahl.
const SECRETS := [
	{"story": &"miner", "text": "Carl made me memorize one number. It's %s. I sold the other two."},
	{"story": &"renovator", "text": "Carl wrote a number on my wall. I painted over it. It was %s. Three coats of %s."},
	{"story": &"smoker", "text": "Carl? Traded me a number for a brisket. %s. Best deal he ever made."},
]

var world: Node
var log := FindLog.new()
var plan: FindPlan
var spots := {}                ## Fund → FindSpot
var stand: ShovelStand
## Startargument --finds: gräbt ohne Taste weiter
var auto := false

var _places: Places
var _toil := 0.0               ## Fortschritt am aktuellen Schritt (s): Schraube, Kurbelumdrehung, Paket …
var _toil_at: FindSpot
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
			# an allen möglichen: Gäste erfahren erst später, welche gelten
			if FindPlan.kind(id) == FindPlan.Kind.VAN:
				var yaw := plan._yaw(id, p)
				var into := Vector2(sin(yaw), cos(yaw))       # vom Heck zum Bug
				free_spots.cover(p + into * FindPlan.VAN_BACK, VAN_COVER, Vector2(-into.y, into.x))
			else:
				free_spots.cover(p, Vector2(1.5, 1.5))
	free_spots.cover(ShovelStand.PLACE, Vector2(1.0, 0.5), Vector2.from_angle(-ShovelStand.TURN))
	if decides():
		log.begin(plan, randi(), saved)


func _ready() -> void:
	stand = ShovelStand.new(world)
	var at := ShovelStand.PLACE
	stand.transform = Transform3D(Basis(Vector3.UP, ShovelStand.TURN), Vector3(at.x, world.valley.height(at.x, at.y), at.y))
	add_child(stand)
	add_child(BeeperCall.new(world))
	_rebuild()
	_join_talk()


## Bewohner und Boten wissen etwas: bedingte Sätze (DialogLine.need = find_<Fund>) und die Zahlen des Tresors.
func _join_talk() -> void:
	var talk: TalkSync = world.get("talk")
	if talk == null:
		return
	for id: StringName in FindPlan.FINDS:
		talk.conditions[StringName("find_%s" % id)] = is_open.bind(id)
	talk.said.connect(_on_said)
	if decides():
		for i in SECRETS.size():
			if talk.home_of(SECRETS[i].story) == "":
				log.learn(i)       # den Haushalt gibt es in dieser Stadt nicht: Carl hat die Zahl selbst notiert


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


## Liegt an dieser Stelle noch etwas?
func is_open(id: StringName) -> bool:
	var s := log.site(id)
	return not s.is_empty() and not s.taken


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


## Zahl des Tresors, die dieser Haushalt noch nicht verraten hat, als Gerücht {"text", "args"}; sonst {}.
func secret_for(story: StringName) -> Dictionary:
	if not is_open(&"safe"):
		return {}
	for i in SECRETS.size():
		if SECRETS[i].story == story and not log.knows(i):
			var n := str(log.digit(i))
			var text: String = SECRETS[i].text
			var args := []
			args.resize(text.count("%s"))
			args.fill(n)
			return {"text": text, "args": args}
	return {}


## Zettel am Tresor: wen man fragen muss, und die Zahlen, die schon jemand verraten hat.
func safe_note() -> String:
	var talk: TalkSync = world.get("talk")
	var rows := PackedStringArray([Fmt.t("SEED PHRASE. DO NOT SHARE!")])
	for i in SECRETS.size():
		var who := DialogData.of(SECRETS[i].story).name_of(0)
		var number := talk.number_of(SECRETS[i].story) if talk else 0
		rows.append("%s: %s" % [Fmt.t("%s, No. %d") % [who, number] if number > 0 else who, str(log.digit(i)) if log.knows(i) else "?"])
	return "\n".join(rows)


## Carls Zettel an einer Grabstelle: verrät die nächste, an der noch etwas liegt. Er kennt nur seine eigenen.
func note_after(id: StringName) -> String:
	var n := log.sites.size()
	var from := 0
	for i in n:
		if log.sites[i].id == id:
			from = i
	for k in range(1, n):
		var s := log.sites[(from + k) % n]
		if not s.taken and FindPlan.is_carls(s.id):
			return Fmt.t("Next one:\n%s.\n– C.") % FindPlan.spot_text(s.id, s.pos, _places)
	return Fmt.t("Note to self:\nstop burying things.\n– C.")


func _stand_note() -> String:
	var open := log.open_sites().filter(func(s: Dictionary) -> bool: return FindPlan.is_carls(s.id))
	if open.is_empty():
		return Fmt.t("All dug up!\nWell done.")
	var mark := ""
	match FindPlan.kind(open[0].id):
		FindPlan.Kind.DIG:
			mark = Fmt.t("Look for the X!")
		FindPlan.Kind.RACK:
			mark = Fmt.t("Look for the flag!")
		FindPlan.Kind.HAUL:
			mark = Fmt.t("Look for the buoy!")
		FindPlan.Kind.SAFE:
			mark = Fmt.t("Ask the neighbors!")
	return Fmt.t("Carl's stash:\n%s.\n%s") % [FindPlan.spot_text(open[0].id, open[0].pos, _places), mark]


# --- Aufbau ---------------------------------------------------------------------------------------

func _rebuild() -> void:
	for n: Node in spots.values():
		n.name = "weg"
		n.queue_free()
	spots.clear()
	for s in log.sites:
		var n := FindSpot.make(world, s)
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
		_rest()
		return
	var pressed := auto or Input.is_action_pressed("use")
	var spot: FindSpot = b.focus as FindSpot if is_instance_valid(b.focus) else null
	var hands := spot != null and FindLog.tool_for(spot.id) == &""
	if b.inventory.best_tool(&"shovel", true) and not hands:
		_rest()
		if pressed and not b.visual.dig.busy():
			_stab(b)
	elif spot and spot.work_time() > 0.0:
		_labor(b, spot, auto or Input.is_action_pressed("interact") if hands else pressed, dt)
	else:
		_rest()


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


## Taste halten, bis der Schritt geschafft ist: Schraube, Kurbelumdrehung, Paket, Zahl am Tresor, Ast.
func _labor(b: Blob, spot: FindSpot, pressed: bool, dt: float) -> void:
	var kind := FindLog.tool_for(spot.id)
	var tool := b.inventory.best_tool(kind, true) if kind != &"" else null
	if (kind != &"" and tool == null) or not pressed or spot.done() or spot.taken or not spot.can_work():
		_rest()
		return
	if spot != _toil_at:
		_rest()
		_toil_at = spot
	if _toil == 0.0:
		_working(spot.id)
		if Net.is_online():
			_working.rpc(spot.id)
	_toil += dt * (tool.speed_factor if tool else 1.0)
	spot.turning = _toil / spot.work_time()
	if b.viewmodel:
		b.viewmodel.look_kick(randf_range(-0.004, 0.004), randf_range(-0.004, 0.004))
	if _toil >= spot.work_time():
		_toil = 0.0
		request_work(spot.id)


## Losgelassen oder weggeschaut: Der angefangene Schritt zählt nicht.
func _rest() -> void:
	_toil = 0.0
	if is_instance_valid(_toil_at):
		_toil_at.turning = 0.0
	_toil_at = null


@rpc("any_peer", "call_remote", "unreliable")
func _working(id: StringName) -> void:
	if spots.has(id):
		(spots[id] as FindSpot).start_work()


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
	var tool := FindLog.tool_for(id)
	if not _at_site(peer, id) or (tool != &"" and _tool_kind(peer) != tool) or not log.work(id, peer, Time.get_ticks_msec() / 1000.0):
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
	(spots[id] as FindSpot).turning = 0.0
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


## Wer zuerst fragt, bekommt alles; für alle anderen ist die Stelle ab jetzt leer. Bargeld geht an die Firma.
func _open(peer: int, id: StringName) -> void:
	if not _at_site(peer, id) or not log.take(id):
		return
	var find: Dictionary = FindPlan.FINDS[id]
	for what in FindPlan.loot(id):
		var it: ItemInstance = world.make_item(what)
		if what == find.get("item", &""):
			it.condition = find.condition
		_hand_out(peer, it)
	if FindPlan.cash(id) > 0 and Game.sim:
		Game.sim.ledger.book(FindPlan.cash(id), CATEGORY, "Found: %s" % CASH_IN.get(id, "cash"), Game.sim.time_h)
	report()
	Game.send_state()
	_show_taken(id, peer)
	if Net.is_online():
		_taken.rpc(id, peer)
	print("FIND %s: %s und %d € an Spieler %d, noch %d offen" % [id, ", ".join(FindPlan.loot(id)), FindPlan.cash(id), peer, log.open_sites().size()])


## Kleines in die Tasche, Großes neben den Finder.
func _hand_out(peer: int, it: ItemInstance) -> void:
	if it.data.is_small():
		world.sync.give_item(peer, it)
		return
	var b: Blob = world.blobs[peer]
	var beside := Transform3D(Basis(Vector3.UP, b.rotation.y), b.global_position + b.global_basis.x * 0.95)
	world.spawn_prop(it, beside.translated(Vector3.UP * (it.data.size.y * 0.5 + 0.15)))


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
	var left := log.open_sites().size()
	Sfx.play("fanfare", null, -8.0)
	if peer != me():
		if world.hud:
			world.hud.toast(tr("%s found something: %s") % [Net.player_name(peer), prize(id)], Palette.LED_GREEN)
		return
	if world.hud and FindPlan.has_card(id):
		world.hud.toast(tr("%s: %d%% condition") % [tr(ItemDB.get_item(FindPlan.FINDS[id].item).display_name), roundi(float(FindPlan.FINDS[id].condition) * 100.0)], Palette.LED_GREEN)
	if Fx._on():
		var more := tr("That was the last one.") if left == 0 else tr("%d more out there") % left
		Fx.stage.overlay.banner(tr(CHEERS.get(id, "FINDERS KEEPERS")), "%s · %s" % [prize(id), more], UiKit.BUTTER, Milestones.Tier.BIG)
		if finder:
			Fx.party([finder.global_position] as Array[Vector3], 40, false)


## Der Fund in Worten: „3 × Cold Brew, €60“.
static func prize(id: StringName) -> String:
	var count := {}
	for what in FindPlan.loot(id):
		count[what] = int(count.get(what, 0)) + 1
	var parts := PackedStringArray()
	for what: StringName in count:
		var title := Fmt.t(ItemDB.get_item(what).display_name)
		parts.append(title if count[what] == 1 else "%d × %s" % [count[what], title])
	if FindPlan.cash(id) > 0:
		parts.append(Fmt.money(FindPlan.cash(id)))
	return ", ".join(parts)


# --- Zahlen des Tresors ---------------------------------------------------------------------------

## Jemand hat etwas gesagt: War es eine Zahl? Der Host schreibt sie auf, alle sehen sie auf dem Zettel.
func _on_said(key: String) -> void:
	if not decides() or not is_open(&"safe"):
		return
	var line := String(world.talk.talks[key].beat.text)
	for i in SECRETS.size():
		if SECRETS[i].text == line and log.learn(i):
			_know(log.known)
			if Net.is_online():
				_know.rpc(log.known)


@rpc("authority", "call_remote", "reliable")
func _know(known: int) -> void:
	log.known = known
	if spots.has(&"safe"):
		(spots[&"safe"] as ColdSafe).refresh()
	Sfx.play("ui_notify", null, -4.0)
	if world.hud:
		world.hud.toast(tr("Carl's safe: %d of %d numbers") % [log.known_count(), FindLog.DIGITS], Palette.LED_GREEN)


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
