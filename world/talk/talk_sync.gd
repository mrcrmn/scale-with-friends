class_name TalkSync
extends Node
## Gespräche und Gefallen über das Netz: Wer jemanden anspricht, fragt den Host. Der führt das Gespräch
## (Conversation) und das Buch der Gefallen (FavorBook), gibt Dank und Ware heraus und schickt allen den
## aktuellen Satz. Wer in der Nähe steht, liest mit. Liegt als Kind „Talk“ unter der Welt.
##
## Wer spricht, steht im Schlüssel: „home/<Haus>/<Person>“ für Bewohner, sonst vergibt ihn der TalkSpot.

signal book_changed
signal said(key: String)
signal hushed(key: String)

const REACH := 4.0               ## m: von hier aus kann man jemanden ansprechen (Prüfung auf dem Host)
const AWAY := 5.5                ## weiter weg ist das Gespräch zu Ende
const HEAR := 11.0               ## bis hier liest man mit
const IDLE := 45.0               ## s ohne Taste: Er hat noch anderes zu tun
const CHECK := 0.25
const TIP_AFTER := 20.0          ## s nach dem ersten Training: Hinweis, wer Hilfe braucht
const CATEGORY := &"gefallen"
const FRONT_DOOR := Vector2(1.0, 8.0)     ## Garage: Bei gleichen Haushalten bittet der nächste

var world: Node
var book := FavorBook.new()
## Laufende Gespräche, auf jedem Rechner: Schlüssel → {"peer", "beat", "hours"}
var talks := {}
## Bedingungen für Sätze (DialogLine.need): Name → Callable() -> bool. Andere Systeme tragen sich ein,
## z. B. world.talk.conditions[&"find_open"] = func() -> bool: return …
var conditions := {}
var _live := {}                  ## nur Host: Schlüssel → {"talk": Conversation, "idle", "bag", "favor"}
var _visits := {}                ## nur Host: Schlüssel → wie oft schon gesprochen
var _spots := {}                 ## Schlüssel → TalkSpot
var _homes := {}                 ## Geschichte → Haus, das dort um etwas bittet
var _life: TownLife
var _subtitles: Subtitles
var _tipped := false
var _check := 0.0


func _init(w: Node) -> void:
	world = w
	name = "Talk"


func _ready() -> void:
	Game.sim_event.connect(_on_sim_event)
	Net.player_left.connect(func(peer: int) -> void:
		if decides():
			_end(key_of(peer)))
	TalkVoice.make()
	for f in book.favors:
		if f.goal == FavorData.Goal.FIND:
			add_child(FavorFind.new(self, f))


func me() -> int:
	return Net.my_id()


## Entscheidet dieser Rechner (Host oder ohne Netz)?
func decides() -> bool:
	return not Net.is_online() or Net.is_host()


# --- Wer steht wo ---------------------------------------------------------------------------------

func life() -> TownLife:
	if not is_instance_valid(_life):
		_life = get_tree().get_first_node_in_group(&"town_life") as TownLife
	return _life


## Haus, das bei dieser Geschichte bittet: der nächste Haushalt zur Garage („“ = keiner).
func home_of(story: StringName) -> String:
	if not _homes.has(story):
		_homes[story] = nearest_home(world.town, story)
	return _homes[story]


static func nearest_home(town: TownPlan, story: StringName) -> String:
	var best := ""
	var dist := INF
	var homes := StoryPlan.of(town).homes
	for lot in town.of_kind(&"house"):
		var d := Vector2(lot.pos).distance_squared_to(FRONT_DOOR)
		if d < dist and (homes[lot.id] as Household).story == story:
			dist = d
			best = lot.id
	return best


func _spot(key: String) -> TalkSpot:
	if not is_instance_valid(_spots.get(key)):
		for s: TalkSpot in get_tree().get_nodes_in_group(&"talk_spots"):
			_spots[s.key] = s
	return _spots.get(key) if is_instance_valid(_spots.get(key)) else null


## Dialog und Person zu einem Schlüssel: {"dialog", "who", "lot"} oder {}
func speaker(key: String) -> Dictionary:
	if key.begins_with("home/"):
		var part := key.split("/")
		var home: Household = StoryPlan.of(world.town).homes.get(part[1]) if part.size() == 3 else null
		return {"dialog": home.story, "who": int(part[2]), "lot": part[1], "upset": home.upset} if home else {}
	var s := _spot(key)
	return {"dialog": s.dialog, "who": s.who, "lot": "", "upset": true} if s else {}


## Wo die Figur gerade steht. Der Host rechnet das für Bewohner aus, auch wenn er sie nicht zeichnet.
func where(key: String) -> Vector3:
	if key.begins_with("home/"):
		return life().place_of(key) if life() else Vector3.INF
	var s := _spot(key)
	return s.global_position if s else Vector3.INF


## Richtung, in die sie schaut (waagerecht, in der Welt)
func front_of(key: String) -> Vector3:
	if key.begins_with("home/"):
		return life().front_of(key) if life() else Vector3.BACK
	var s := _spot(key)
	return -s.global_basis.z.normalized() if s else Vector3.BACK


func partner_of(key: String) -> Vector3:
	var blob: Blob = world.blobs.get(int(talks[key].peer)) if talks.has(key) else null
	return blob.global_position if is_instance_valid(blob) else Vector3.INF


## 1, solange der Satz dieser Figur gesprochen wird; am Ende kurz ausblenden
func speaking(key: String) -> float:
	if not talks.has(key):
		return 0.0
	var gone := (Time.get_ticks_msec() - int(talks[key].at)) / 1000.0
	return clampf((Subtitles.seconds(line_of(talks[key].beat)) - gone) * 4.0, 0.0, 1.0)


## Mit wem dieser Spieler gerade spricht („“ = mit niemandem)
func key_of(peer: int) -> String:
	for key: String in talks:
		if int(talks[key].peer) == peer:
			return key
	return ""


## Gespräch, das hier zu lesen ist: das eigene, sonst das nächste in Hörweite.
func nearest_talk(at: Vector3) -> String:
	var own := key_of(me())
	if own != "":
		return own
	var best := ""
	var dist := HEAR
	for key: String in talks:
		var d := where(key).distance_to(at)
		if d < dist:
			dist = d
			best = key
	return best


func title_of(key: String) -> String:
	var s := speaker(key)
	var data := DialogData.of(s.dialog) if not s.is_empty() else null
	return tr(data.name_of(s.who)) if data else ""


func prompt_for(spot: TalkSpot, _blob: Node) -> String:
	if key_of(me()) != "":
		return ""
	if talks.has(spot.key):
		return tr("%s is busy talking") % title_of(spot.key)
	return tr("E: Talk to %s") % title_of(spot.key)


## Hat diese Figur eine Bitte, oder wartet sie auf uns? (Sprechblase über dem Kopf)
func wants(key: String) -> FavorData:
	var s := speaker(key)
	if s.is_empty() or s.lot != "" and home_of(s.dialog) != s.lot:
		return null
	var news := book.message_for(s.dialog)
	if news:
		return news
	var f := book.asked_by(s.dialog, s.who)
	return f if f and book.state(f.id) != FavorBook.State.DONE else null


# --- Eigene Tasten --------------------------------------------------------------------------------

func start(key: String) -> void:
	if key_of(me()) != "" or talks.has(key):
		return
	if decides():
		_begin(me(), key, bag())
	else:
		_req_start.rpc_id(1, key, bag())


## E: weiter
func press() -> void:
	if decides():
		_advance(me())
	else:
		_req_press.rpc_id(1)


## Zahl: Antwort n (ab 0)
func pick(n: int) -> void:
	var key := key_of(me())
	var choices: Array = talks[key].beat.choices if key != "" else []
	if n < 0 or n >= choices.size():
		return
	if choices[n].act == Conversation.BUY and not world.local_blob.inventory.can_add(ItemDB.get_item(choices[n].id)):
		Sfx.play("ui_deny", null, -4.0)
		world.hud.toast(tr("No free slot in your hotbar"), Palette.ZONE)
		return
	if decides():
		_choose(me(), n)
	else:
		_req_pick.rpc_id(1, n)


func leave() -> void:
	if decides():
		_end(key_of(me()))
	else:
		_req_leave.rpc_id(1)


## Was der eigene Blob dabeihat: ids und Arten
func bag() -> Array[StringName]:
	var out: Array[StringName] = []
	if world.local_blob:
		for it: ItemInstance in world.local_blob.inventory.all_items():
			out.append(it.data.id)
			if it.data.kind() != &"":
				out.append(it.data.kind())
	return out


@rpc("any_peer", "call_remote", "reliable")
func _req_start(key: String, has: Array) -> void:
	if Net.is_host():
		_begin(multiplayer.get_remote_sender_id(), key, has)


@rpc("any_peer", "call_remote", "reliable")
func _req_press() -> void:
	if Net.is_host():
		_advance(multiplayer.get_remote_sender_id())


@rpc("any_peer", "call_remote", "reliable")
func _req_pick(n: int) -> void:
	if Net.is_host():
		_choose(multiplayer.get_remote_sender_id(), n)


@rpc("any_peer", "call_remote", "reliable")
func _req_leave() -> void:
	if Net.is_host():
		_end(key_of(multiplayer.get_remote_sender_id()))


# --- Host: Gespräch führen --------------------------------------------------------------------------

func _begin(peer: int, key: String, has: Array) -> void:
	var guest: Blob = world.blobs.get(peer)
	var s := speaker(key)
	if Game.sim == null or guest == null or s.is_empty() or talks.has(key) or key_of(peer) != "":
		return
	if guest.global_position.distance_to(where(key)) > REACH:
		return
	var data := DialogData.of(s.dialog)
	if data == null:
		return
	var visit := int(_visits.get(key, 0))
	var hours: float = world.day_night.clock.hours
	var ctx := {"who": s.who, "hours": hours, "stage": _stage() if s.upset else 0, "visit": visit, "holds": holds,
		"has": func(f: FavorData) -> bool: return has.has(f.item), "asks": s.lot == "" or home_of(s.dialog) == s.lot, "rumor": rumor_for(key, visit)}
	var talk := Conversation.new(data, ctx, book)
	if talk.over():
		return
	_visits[key] = visit + 1
	_live[key] = {"talk": talk, "idle": 0.0, "bag": has, "favor": &""}
	_show(peer, key, hours)


## Host: Diese Figur sagt von sich aus einen Satz zu diesem Spieler. false: Einer von beiden redet gerade.
func tell(peer: int, key: String, text: String) -> bool:
	var s := speaker(key)
	var data := DialogData.of(s.dialog) if not s.is_empty() else null
	if data == null or talks.has(key) or key_of(peer) != "" or not where(key).is_finite():
		return false
	_live[key] = {"talk": Conversation.single(data, s.who, text), "idle": 0.0, "bag": [], "favor": &""}
	_show(peer, key, world.day_night.clock.hours)
	return true


## Host: Was diese Figur gerade sagt, hört auf (sie hat Wichtigeres zu sagen).
func hush(key: String) -> void:
	_end(key)


func _stage() -> int:
	var site := Game.sim.sites.get_site(Neighbors.SITE)
	return (site.footprint as Footprint).stage if site.has("footprint") else 0


## Gerücht über eine Fundstelle: jeder kennt ein anderes, bei jedem zweiten Besuch erzählt er es.
func rumor_for(key: String, visit: int) -> Dictionary:
	var finds: FindSync = world.get("finds")
	if finds == null:
		return {}
	var secret := finds.secret_for(speaker(key).get("dialog", &""))
	if not secret.is_empty():
		return secret
	if (absi(key.hash()) + visit) % 2 == 1:
		return {}
	return finds.rumor(absi(key.hash()) / 2 + visit / 2)


## Gilt eine Bedingung (DialogLine.need)? Unbekannte gelten nie.
func holds(what: StringName) -> bool:
	if conditions.has(what):
		return bool((conditions[what] as Callable).call())
	match what:
		&"training":
			return Game.sim.training != null and Game.sim.training.is_busy()
		&"released":
			return Game.sim.market.released
	return false


func _show(peer: int, key: String, hours: float) -> void:
	var beat := (_live[key].talk as Conversation).beat()
	match beat.act:
		Conversation.REWARD:
			if book.finish(beat.id, Net.player_name(peer), Game.sim.clock.day):
				_reward(book.find(beat.id), peer)
		Conversation.TOLD:
			if book.ready(beat.id, Net.player_name(peer), Game.sim.clock.day):
				_share_book()
	_say(key, peer, beat, hours)
	if Net.is_online():
		_say.rpc(key, peer, beat, hours)


func _advance(peer: int) -> void:
	var key := key_of(peer)
	if not _live.has(key):
		return
	var live: Dictionary = _live[key]
	live.idle = 0.0
	var talk: Conversation = live.talk
	if talk.next():
		_show(peer, key, talks[key].hours)
	elif talk.over():
		_end(key)


func _choose(peer: int, n: int) -> void:
	var key := key_of(peer)
	if not _live.has(key) or _live[key].favor != &"":
		return
	_live[key].idle = 0.0
	var talk: Conversation = _live[key].talk
	var c := talk.choose(n)
	if c.is_empty():
		return
	var f := book.find(c.id)
	match c.act:
		Conversation.ACCEPT:
			if book.accept(f.id, Net.player_name(peer), Game.sim.clock.day):
				_share_book()
				Game.sim.report({"type": &"favor_open", "title": f.title, "task": f.task})
			_react(peer, key, [f.accepted])
		Conversation.DECLINE:
			_react(peer, key, [f.refused])
		Conversation.GIVE:
			_live[key].favor = f.id              # erst wenn es wirklich übergeben ist, geht es weiter
			if peer == me():
				_hand_over(key, f.id)
			else:
				_hand_over.rpc_id(peer, key, f.id)
		Conversation.BUY:
			_react(peer, key, [_sell(peer, talk.data, c.id)])
		_:
			_end(key)


func _react(peer: int, key: String, lines: Array) -> void:
	(_live[key].talk as Conversation).answer(lines)
	_show(peer, key, talks[key].hours)


func _end(key: String) -> void:
	if not talks.has(key):
		return
	_live.erase(key)
	_hush(key)
	if Net.is_online():
		_hush.rpc(key)


## Verkauft wird nur gegen Geld, das da ist.
func _sell(peer: int, data: DialogData, id: StringName) -> Dictionary:
	for w in data.wares:
		if w.item.id != id:
			continue
		if Game.sim.ledger.cash < w.price():
			return Conversation.say("Your card says no. My card reader is very polite about it.")
		Game.sim.ledger.book(-float(w.price()), &"cafe", w.shop, Game.sim.time_h)
		world.sync.give_item(peer, world.make_item(id))
		world.sync.fx_all(&"sound", where(key_of(peer)) + Vector3.UP, ["ui_cash", -4.0, 1.0])
		Game.send_state()
		return Conversation.say("There you go. Careful, it is still a product, not a service.")
	return Conversation.say("We are out of that.")


# --- Übergabe und Dank ------------------------------------------------------------------------------

## Beim Spieler, der etwas abgibt: Gegenstand aus der Tasche, dann dem Host Bescheid geben.
@rpc("authority", "call_remote", "reliable")
func _hand_over(key: String, favor: StringName) -> void:
	var f := book.find(favor)
	var bag_of: Inventory = world.local_blob.inventory if world.local_blob else null
	var ok := false
	if f and bag_of:
		for it in bag_of.all_items():
			if it.data.id == f.item or it.data.kind() == f.item:
				ok = true
				if f.goal == FavorData.Goal.BRING:
					bag_of.remove_uid(it.uid)
				break
	if decides():
		_handed(me(), key, ok)
	else:
		_req_handed.rpc_id(1, key, ok)


@rpc("any_peer", "call_remote", "reliable")
func _req_handed(key: String, ok: bool) -> void:
	if Net.is_host():
		_handed(multiplayer.get_remote_sender_id(), key, ok)


func _handed(peer: int, key: String, ok: bool) -> void:
	if not _live.has(key) or int(talks[key].peer) != peer or _live[key].favor == &"":
		return
	var f := book.find(_live[key].favor)
	_live[key].favor = &""
	if ok and book.finish(f.id, Net.player_name(peer), Game.sim.clock.day):
		_reward(f, peer)
		_react(peer, key, Array(f.thanks))
	else:
		_react(peer, key, [f.waiting])


func _reward(f: FavorData, peer: int) -> void:
	if f.cash > 0:
		Game.sim.ledger.book(f.cash, CATEGORY, f.title, Game.sim.time_h)
	var blob: Blob = world.blobs.get(peer)
	for id in f.gifts:
		var it: ItemInstance = world.make_item(id)
		if it.data.is_small():
			world.sync.give_item(peer, it)
		elif blob:
			var beside := Transform3D(Basis(Vector3.UP, blob.rotation.y), blob.global_position + blob.global_basis.x * 0.9)
			world.spawn_prop(it, beside.translated(Vector3.UP * (it.data.size.y * 0.5 + 0.15)))
	if f.candidate != &"":
		Game.sim.recommend(f.candidate)
	Game.sim.report({"type": &"favor_done", "title": f.title, "cash": f.cash, "gifts": f.gifts.duplicate(), "candidate": f.candidate})
	if blob:
		world.sync.fx_all(&"sound", blob.global_position + Vector3.UP, ["success", -6.0, 1.0])
	_share_book()
	Game.send_state()


func _share_book() -> void:
	book_changed.emit()
	if Net.is_online():
		_book.rpc(book.to_dict())


@rpc("authority", "call_remote", "reliable")
func _book(d: Dictionary) -> void:
	book.load_dict(d)
	book_changed.emit()


## Gesuchtes gefunden (FavorFind)
func found(id: StringName) -> void:
	if decides():
		_find(me(), id)
	else:
		_req_found.rpc_id(1, id)


@rpc("any_peer", "call_remote", "reliable")
func _req_found(id: StringName) -> void:
	if Net.is_host():
		_find(multiplayer.get_remote_sender_id(), id)


func _find(peer: int, id: StringName) -> void:
	var f := book.find(id)
	var blob: Blob = world.blobs.get(peer)
	var at := FavorFind.place(world, id)
	if f == null or blob == null or f.goal != FavorData.Goal.FIND or blob.global_position.distance_to(at.origin) > REACH + 1.0:
		return
	if book.ready(id, Net.player_name(peer), Game.sim.clock.day):
		world.sync.fx_all(&"sound", at.origin, ["meow", -2.0, 1.0])
		Game.sim.report({"type": &"favor_ready", "title": f.title, "name": DialogData.of(f.giver).name_of(f.person)})
		_share_book()


# --- Bei allen --------------------------------------------------------------------------------------

@rpc("authority", "call_remote", "reliable")
func _say(key: String, peer: int, beat: Dictionary, hours: float) -> void:
	var fresh := not talks.has(key)
	talks[key] = {"peer": peer, "beat": beat, "hours": hours, "at": Time.get_ticks_msec()}
	if fresh and key.begins_with("home/") and life():
		life().clocks.hold(key, hours)
	if Args.talk != "":
		print("TALK %s an %d: %s %s" % [key, peer, line_of(beat), beat.choices.map(line_of)])
	said.emit(key)


@rpc("authority", "call_remote", "reliable")
func _hush(key: String) -> void:
	if not talks.erase(key):
		return
	if life():
		life().clocks.release(key)
	if Args.talk != "":
		print("TALK %s zu Ende" % key)
	hushed.emit(key)


## Übersetzter Satz mit eingesetzten Werten; Zahlen sind Preise.
static func line_of(beat: Dictionary) -> String:
	var text := String(TranslationServer.translate(beat.text))
	var args: Array = beat.get("args", [])
	if args.is_empty():
		return text
	return text % args.map(func(a: Variant) -> String: return String(TranslationServer.translate(a)) if a is String else Fmt.money(float(a)))


func _process(delta: float) -> void:
	_check -= delta
	if _check > 0.0:
		return
	_check = CHECK
	_attach()
	if _subtitles == null and world.hud:
		_subtitles = Subtitles.new(self)
		world.add_child(_subtitles)
	var key := key_of(me())
	if key != "" and _gone(world.local_blob, key, AWAY):
		leave()
	if not decides():
		return
	for k: String in _live.keys():
		_live[k].idle += CHECK
		if _live[k].idle > IDLE or _gone(world.blobs.get(int(talks[k].peer)), k, AWAY + 2.0):
			_end(k)


func _gone(blob: Blob, key: String, reach: float) -> bool:
	return not is_instance_valid(blob) or blob.vehicle != null or blob.global_position.distance_to(where(key)) > reach


## Figuren aus fremden Dateien ansprechbar machen (Barkeeper und Paketboten) und zeigen, wer etwas möchte.
func _attach() -> void:
	for s: TalkSpot in get_tree().get_nodes_in_group(&"talk_spots"):
		s.show_wish(not talks.has(s.key) and wants(s.key) != null)
	_attach_keeper(world.casino, &"barkeeper")
	_attach_keeper(world.get("bar"), &"landlord")
	if world.courier:
		for site: StringName in world.courier.couriers:
			var c: Node3D = world.courier.couriers[site]
			if is_instance_valid(c) and c.get_node_or_null(^"Ansprechen") == null:
				c.add_child(TalkSpot.new(&"courier", "courier/%s" % site))


func _attach_keeper(house: Node3D, dialog: StringName) -> void:
	if house == null or house.has_meta(&"talks"):
		return
	house.set_meta(&"talks", true)
	var keeper: Node3D = house.find_child("Barkeeper", true, false)
	if keeper:
		# Tiefer als die Fläche des Tresens (BarCounter), damit der Blick auf ihn das Gespräch meint
		keeper.add_child(TalkSpot.new(dialog, String(dialog), 0, Vector3(1.0, 1.5, 1.45)))


# --- Hinweis beim ersten Training ---------------------------------------------------------------------

func _on_sim_event(e: Dictionary) -> void:
	if e.get("type", &"") != &"training_started" or not decides() or _tipped:
		return
	_tipped = true
	get_tree().create_timer(TIP_AFTER).timeout.connect(give_tip)


## Sagt, wer in der Nähe Hilfe braucht und gerade draußen ist.
func give_tip() -> void:
	if Game.sim == null or not is_instance_valid(life()):
		return
	var names := []
	for f in book.in_state([FavorBook.State.NEW]):
		var lot := home_of(f.giver)
		if lot != "" and life().place_of("home/%s/%d" % [lot, f.person]).is_finite():
			names.append([DialogData.of(f.giver).name_of(f.person), (StoryPlan.of(world.town).homes[lot] as Household).number])
	if not names.is_empty():
		Game.sim.report({"type": &"favor_tip", "people": names.slice(0, 2)})


# --- Karte, Spielstand, spätes Beitreten ----------------------------------------------------------------

## Wo es bei einem offenen Gefallen weitergeht (INF: unbekannt, z. B. eine Katze)
func goal_of(f: FavorData) -> Vector3:
	var who := f.target if f.goal == FavorData.Goal.TELL and book.state(f.id) == FavorBook.State.OPEN else f.giver
	return door_of(who)


## Haus dieser Geschichte
func door_of(story: StringName) -> Vector3:
	var lot := home_of(story)
	for l in world.town.of_kind(&"house"):
		if l.id == lot:
			return Vector3(l.pos.x, l.height, l.pos.y)
	return Vector3.INF


func number_of(story: StringName) -> int:
	var lot := home_of(story)
	return (StoryPlan.of(world.town).homes[lot] as Household).number if lot != "" else 0


func to_save() -> Dictionary:
	return {"book": book.to_dict(), "tipped": _tipped, "visits": _visits.duplicate()}


func apply_save(d: Variant) -> void:
	if d is Dictionary:
		book.load_dict(d.get("book"))
		_tipped = bool(d.get("tipped", false))
		_visits = (d.get("visits", {}) as Dictionary).duplicate()
		book_changed.emit()


func snapshot() -> Dictionary:
	return {"book": book.to_dict(), "talks": talks.duplicate(true)}


func apply_snapshot(d: Variant) -> void:
	if not (d is Dictionary):
		return
	_book(d.get("book", {}))
	var running: Dictionary = d.get("talks", {})
	for key: String in running:
		_say(key, int(running[key].peer), running[key].beat, float(running[key].hours))
