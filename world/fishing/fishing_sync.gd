class_name FishingSync
extends Node
## Angeln „Gone Phishing“ (world.fishing): Der Host würfelt, was beißt, führt Fangbuch und Markt und legt den
## Fang ins Boot oder auf den Steg. Werfen, Anschlag und Drill rechnet, wer die Rute hält (RodHand), und
## schickt allen, was man davon sieht.
##
## Ablauf: ask_cast → Host zieht einen Fisch (FishPlan.draw) → _bites beim Werfer → Drill → ask_result(landed)
## → Host prüft Zeit und Haken → _show_catch bei allen → danach entsteht der Fisch als Gegenstand.
## Rutenständer und Fischkisten stehen an allen drei Anlegestellen (HarborPlan: rods, market).

const ROD := &"angelrute"
const RATE := 1.0 / 12.0
const RODS := 3                  ## je Ständer
const TRUST := 5.0               ## m bis zu Ständer und Kiste (Prüfung auf dem Host)
const CAST_TRUST := 32.0
const WET := 0.35                ## m Wasser, ab hier schwimmt die Pose
const MOST := 40                 ## so viele Fische dürfen herumliegen
const NEAR_BOX := 6.0            ## m: Was so nah an der Kiste liegt, wird mitverkauft …
const NEAR_BOAT := 16.0          ## … und die Ladung von Booten in dieser Nähe
const TUG := 330.0               ## N am Boot bei voller Spannung und Kraft 1
const LOST_S := 3.0              ## s im Wasser, dann schwimmt ein Fisch davon
const SOON := 0.6                ## s: so viel früher als erwartet darf die Meldung kommen

var world: Node
var hand: RodHand
var states := {}                 ## Peer → RodState (Mitspieler und eigener)
var stands: Array[RodStand] = []
var markets: Array[FishMarket] = []
var shoals: FishSpots
var show: FishShow
var card: CatchCard
var stock: Array[int] = []       ## Ruten je Ständer
var force := &""                 ## Vorführung: Dieser Fisch beißt als Nächstes
var hurry := false               ## Prüflauf: Es beißt sofort

var _lines := {}                 ## Peer → FishLine
var _casts := {}                 ## Host: Peer → {fish, kg, due, hooked}
var _spots: Array[Dictionary] = []
var _slot := -1
var _wet := {}                   ## Host: uid → s im Wasser
var _t := 0.0
var _day := -1
var _last := Angler.Phase.READY
var _rng := RandomNumberGenerator.new()


func _init(w: Node) -> void:
	world = w
	name = "Fishing"
	process_priority = 3         # nach Kamera und Viewmodel, sonst hinge die Schnur ein Bild nach
	_rng.randomize()


func _ready() -> void:
	for d in HarborPlan.docks(world.valley.height):
		var s := RodStand.new(self, stands.size())
		s.transform = d.rods
		add_child(s)
		stands.append(s)
		stock.append(RODS)
		var m := FishMarket.new(self, markets.size())
		m.transform = d.market
		add_child(m)
		markets.append(m)
	show = FishShow.new(self)
	add_child(show)
	shoals = FishSpots.new(self)
	add_child(shoals)
	Net.player_left.connect(host_player_left)


func me() -> int:
	return Net.my_id()


## Entscheidet dieser Rechner (Host oder ohne Netz)?
func decides() -> bool:
	return not Net.is_online() or Net.is_host()


func book() -> FishBook:
	return Game.sim.fishing if Game.sim else null


# --- Wasser ---------------------------------------------------------------------------------------

## Wassertiefe in m, 0 = Land
func depth(x: float, z: float) -> float:
	var v: ValleyLayout = world.valley
	if v.water_weight(x, z) <= 0.0 or not is_equal_approx(v.water_level(x, z), ValleyLayout.WATER_LEVEL):
		return 0.0
	return maxf(ValleyLayout.WATER_LEVEL - v.height(x, z), 0.0)


## Fällt die Pose hier ins Wasser? Stege, Kai und Boote zählen nicht.
func is_wet(p: Vector3) -> bool:
	return depth(p.x, p.z) >= WET and top_at(p) < ValleyLayout.WATER_LEVEL + 0.05


## Oberkante dessen, was hier steht (Boden, Steg, Boot)
func top_at(p: Vector3) -> float:
	var q := PhysicsRayQueryParameters3D.create(Vector3(p.x, 9.0, p.z), Vector3(p.x, -12.0, p.z), 1 | 8)
	var hit: Dictionary = (world as Node3D).get_world_3d().direct_space_state.intersect_ray(q)
	return (hit.position as Vector3).y if not hit.is_empty() else world.valley.height(p.x, p.z)


## Gute Stellen dieses Abschnitts (auf jedem Rechner dieselben)
func spots() -> Array[Dictionary]:
	if Game.sim == null:
		return _spots
	var hours := Game.sim.clock.total_hours()
	var slot := FishPlan.slot_of(hours)
	if slot != _slot:
		_slot = slot
		_spots = FishPlan.spots(Game.sim.weather.seed, hours, depth)
	return _spots


## Nächste Stelle: {"distance", "shiny", "inside"} oder {}
func spot_near(p: Vector3) -> Dictionary:
	var best := {}
	for s in spots():
		var d := Vector2(p.x, p.z).distance_to(s.pos)
		if best.is_empty() or d < best.distance:
			best = {"distance": d, "shiny": s.shiny, "inside": d <= FishPlan.RADIUS + 14.0}
	return best


# --- Laufend --------------------------------------------------------------------------------------

func _process(dt: float) -> void:
	if hand == null and world.local_blob:
		hand = RodHand.new(world.local_blob, self)
		add_child(hand)
		world.local_blob.angler = hand
		card = CatchCard.new()
		card.blocked = world.bench_card.blocked
		world.add_child(card)
	if hand and is_instance_valid(hand.blob):
		states[me()] = hand.state
	for id: int in states.keys():
		var b: Blob = world.blobs.get(id)
		if not is_instance_valid(b):
			_forget(id)
			continue
		var s: RodState = states[id]
		if id != me():
			s.follow(dt)
			if b.visual:
				pose(b.visual.rod, s)
		if s.phase >= Angler.Phase.FLIGHT and not _lines.has(id):
			_lines[id] = FishLine.new()
			add_child(_lines[id])
		if _lines.has(id):
			(_lines[id] as FishLine).show_state(s, tip_of(b), dt)
	for id: int in world.blobs:                       # auch wer die Rute nur trägt, bewegt sie
		var b: Blob = world.blobs[id]
		if id != me() and is_instance_valid(b) and b.visual:
			b.visual.rod.step(dt)
	_pull_boats()
	if decides():
		_look_after(dt)


## Haltung aus dem Stand
static func pose(rod: RodHold, s: RodState) -> void:
	if s.phase == Angler.Phase.FLIGHT and rod.wind > 0.5:
		rod.flick()                                   # Mitspieler: Der Wurf kommt als Phasenwechsel an
	rod.wind = s.wind
	rod.fight = 1.0 if s.fighting() else 0.0
	rod.load = clampf(s.tension, 0.0, 1.0) if s.fighting() else 0.0
	rod.lean = s.lean if s.fighting() else 0.0
	rod.pull = s.side
	rod.reel = s.reel


## Rutenspitze dieses Blobs, INF = gerade nicht zu sehen
func tip_of(b: Blob) -> Vector3:
	var item: Node3D = null
	if b.local and b.viewmodel and b.viewmodel.is_visible_in_tree():
		item = b.viewmodel.held()
	elif b.visual and b.visual.model:
		item = b.visual.model.arms[1].item
	return RodHold.tip(item)


func _forget(id: int) -> void:
	states.erase(id)
	if _lines.has(id):
		(_lines[id] as Node).queue_free()
		_lines.erase(id)


## Fische ziehen am Boot. Jeder setzt es, es wirkt nur, wo das Boot gerechnet wird.
func _pull_boats() -> void:
	if world.boats == null:
		return
	for b: Boat in world.boats.boats:
		b.tug = Vector3.ZERO
	for id: int in states:
		var s: RodState = states[id]
		if not s.fighting() or not s.at.is_finite():
			continue
		var b: Boat = world.boats.boat_of(id)
		if b:
			var way := s.at - b.global_position
			way.y = 0.0
			b.tug += way.normalized() * TUG * clampf(s.tension, 0.0, 1.0) * s.pull


## Eigener Stand an alle: zwölfmal je Sekunde, solange etwas los ist, und sofort bei neuer Phase.
func tell_state(s: RodState, since: float) -> void:
	if not Net.is_online():
		return
	var fresh := s.phase != _last
	if not fresh and (s.phase == Angler.Phase.READY or since < RATE):
		return
	_last = s.phase
	hand._sent = 0.0
	if fresh:
		_state_sure.rpc(s.pack())
	else:
		_state.rpc(s.pack())


@rpc("any_peer", "call_remote", "unreliable_ordered")
func _state(a: Array) -> void:
	_take_state(multiplayer.get_remote_sender_id(), a)


@rpc("any_peer", "call_remote", "reliable")
func _state_sure(a: Array) -> void:
	_take_state(multiplayer.get_remote_sender_id(), a)


func _take_state(id: int, a: Array) -> void:
	if not states.has(id):
		states[id] = RodState.new()
	(states[id] as RodState).unpack(a)


func host_player_left(id: int) -> void:
	_casts.erase(id)
	_forget(id)


# --- Wurf und Biss --------------------------------------------------------------------------------

func ask_cast(at: Vector3) -> void:
	if decides():
		_host_cast(me(), at)
	else:
		_req_cast.rpc_id(1, at)


@rpc("any_peer", "call_remote", "reliable")
func _req_cast(at: Vector3) -> void:
	if Net.is_host() and at.is_finite():
		_host_cast(multiplayer.get_remote_sender_id(), at)


func _host_cast(peer: int, at: Vector3) -> void:
	var b: Blob = world.blobs.get(peer)
	if b == null or Game.sim == null or b.global_position.distance_to(at) > CAST_TRUST or depth(at.x, at.z) < WET:
		return
	if fish_around() >= MOST:
		_tell(peer, "No room for more fish. Sell some first.")
		return
	var sim := Game.sim
	var spot := FishPlan.spot_at(spots(), Vector2(at.x, at.z))
	var hours := sim.clock.hours
	var rain := clampf(sim.weather.at(sim.clock.total_hours()).rain, 0.0, 1.0)
	var where := {"depth": depth(at.x, at.z), "hour": hours, "rain": rain, "river": at.x < FishPlan.RIVER_EAST, "pier": world.boats.boat_of(peer) == null,
		"luck": FishPlan.luck(spot, hours, rain, book().dry(Net.player_name(peer))), "legends": book().legends_left(sim.clock.day, hours)}
	var f := FishBook.find(force) if force != &"" else FishPlan.draw(FishBook.fish(), where, _rng)
	if f == null:
		return
	var kg := FishPlan.weigh(f, _rng)
	var wait := 1.2 if hurry else FishPlan.wait(spot, _rng)
	_casts[peer] = {"fish": f, "kg": kg, "due": Time.get_ticks_msec() + int((wait - SOON) * 1000.0), "hooked": false}
	var start := _rng.randi() & 0x7fffffff
	if peer == me():
		_bites(f.id, kg, wait, start)
	else:
		_bites.rpc_id(peer, f.id, kg, wait, start)


## Beim Werfer: Das kommt gleich an den Haken.
@rpc("authority", "call_remote", "reliable")
func _bites(id: StringName, kg: float, wait: float, start: int) -> void:
	var f := FishBook.find(id)
	if hand and f:
		hand.angler.expect(f, kg, wait, start)


## Vom Werfer: &"hooked", &"landed" oder &"lost"
func ask_result(what: StringName, at: Vector3) -> void:
	if decides():
		_host_result(me(), what, at)
	else:
		_req_result.rpc_id(1, what, at)


@rpc("any_peer", "call_remote", "reliable")
func _req_result(what: StringName, at: Vector3) -> void:
	if Net.is_host() and at.is_finite():
		_host_result(multiplayer.get_remote_sender_id(), what, at)


func _host_result(peer: int, what: StringName, at: Vector3) -> void:
	if not _casts.has(peer) or Game.sim == null:
		return
	var c: Dictionary = _casts[peer]
	match what:
		&"hooked":
			if Time.get_ticks_msec() >= int(c.due):
				c.hooked = true
				book().hooked(c.fish, Game.sim.clock.day, Game.sim.clock.hours)
		&"landed":
			_casts.erase(peer)
			if c.hooked:
				_land(peer, c.fish, c.kg, at)
		_:
			_casts.erase(peer)


# --- Fang -----------------------------------------------------------------------------------------

func _land(peer: int, f: FishData, kg: float, at: Vector3) -> void:
	var b: Blob = world.blobs.get(peer)
	if b == null:
		return
	var news := book().caught(f, kg, Net.player_name(peer))
	Game.send_state()
	var to := _place_for(b, f)
	_show_catch(peer, f.id, kg, news, at, to[0], to[1])
	if Net.is_online():
		_show_catch.rpc(peer, f.id, kg, news, at, to[0], to[1])
	await get_tree().create_timer(FishShow.fly_s(f.rarity)).timeout
	if not is_inside_tree():
		return
	var it: ItemInstance = world.make_item(f.id)
	it.extra["kg"] = kg
	var boat: Boat = world.boats.boats[to[0]] if to[0] >= 0 else null
	var xf: Transform3D = boat.deck() * (to[1] as Transform3D) if boat else to[1]
	var p: Prop = world.spawn_prop(it, xf if boat else world.free_place(xf, f.size))
	if boat and p:
		world.boats.host_stow(p, boat, to[1])


## Wohin der Fang kommt: [Boot oder −1, Lage an Deck bzw. in der Welt]
func _place_for(b: Blob, f: FishData) -> Array:
	var boat: Boat = world.boats.boat_of(b.peer_id)
	if boat:
		return [boat.index, _deck_place(boat, f)]
	# Neben den Füßen, wo Boden ist
	for turn: float in [-1.0, 1.0, 2.4, -2.4, PI, 0.0]:
		var p := b.global_position + Basis(Vector3.UP, b.look_yaw + turn) * Vector3(0, 0, -0.95)
		if absf(top_at(p) - b.global_position.y) < 0.35:
			return [-1, Transform3D(_flat(f, b.look_yaw + turn + 0.4), Vector3(p.x, top_at(p) + f.size.x * 0.5 + 0.06, p.z))]
	return [-1, Transform3D(_flat(f, b.look_yaw), b.global_position + Vector3.UP * 0.3)]


## Auf der Seite liegend (Stiefel und Ente bleiben stehen)
static func _flat(f: FishData, yaw: float) -> Basis:
	var lies := f.size.y > f.size.x * 1.15 and not f.junk
	return Basis(Vector3.UP, yaw) * (Basis(Vector3.BACK, PI * 0.5) if lies else Basis())


## Freier Platz an Deck: dort, wo am wenigsten liegt; ist alles voll, obendrauf.
func _deck_place(boat: Boat, f: FishData) -> Transform3D:
	var box := boat.tune.hold
	var taken: Array[Vector3] = []
	for uid: int in world.boats.stowed:
		if world.boats.stowed[uid][0] == boat.index:
			taken.append((world.boats.stowed[uid][1] as Transform3D).origin)
	var best := Vector3.INF
	var room := -1.0
	for i in 28:
		var p := Vector3(lerpf(box.position.x + 0.2, box.end.x - 0.2, _rng.randf()), 0.0, lerpf(box.position.z + 0.25, box.end.z - 0.25, _rng.randf()))
		p.y = _deck_height(boat, p)
		if p.y > box.position.y + 0.55:
			continue                                 # Sitzbank oder Bordwand
		var near := 9.0
		for t in taken:
			near = minf(near, Vector2(t.x - p.x, t.z - p.z).length())
		if near > room:
			room = near
			best = p
	if not best.is_finite():
		best = box.get_center() * Vector3(1, 0, 1) + Vector3(0, box.position.y, 0)
	var thick := f.size.x if f.size.y > f.size.x * 1.15 and not f.junk else f.size.y
	var up := thick * 0.5 + 0.005
	for t in taken:
		if Vector2(t.x - best.x, t.z - best.z).length() < 0.24:
			up = maxf(up, t.y - best.y + 0.06 + thick * 0.5)
	return Transform3D(_flat(f, _rng.randf_range(-0.9, 0.9) + (PI if _rng.randf() < 0.5 else 0.0)), best + Vector3.UP * minf(up, 0.6))


func _deck_height(boat: Boat, p: Vector3) -> float:
	var deck := boat.deck()
	var from := deck * Vector3(p.x, boat.tune.hold.position.y + 0.9, p.z)
	var q := PhysicsRayQueryParameters3D.create(from, deck * Vector3(p.x, boat.tune.hold.position.y - 0.4, p.z), 8)
	var hit := boat.get_world_3d().direct_space_state.intersect_ray(q)
	return (deck.affine_inverse() * (hit.position as Vector3)).y if not hit.is_empty() else boat.tune.hold.position.y


@rpc("authority", "call_remote", "reliable")
func _show_catch(peer: int, id: StringName, kg: float, news: StringName, from: Vector3, boat: int, to: Transform3D) -> void:
	var f := FishBook.find(id)
	if f == null:
		return
	show.fly(f, from, world.boats.boats[boat] if boat >= 0 and boat < world.boats.boats.size() else null, to, world.blobs.get(peer), peer == me())
	var who := Net.player_name(peer)
	if peer == me() and card:
		card.add(f, kg, news)
	elif world.hud:
		if f.rarity >= FishRarity.Tier.EPIC:
			world.hud.toast(Fmt.t("%s landed something %s: %s, %s!") % [who, Fmt.t(FishRarity.title(f.rarity)).to_lower(), Fmt.t(f.display_name), FishText.kg(kg)], FishRarity.color(f.rarity))
		elif news != &"" or f.rarity >= FishRarity.Tier.RARE:
			world.hud.toast(Fmt.t("%s caught a %s, %s") % [who, Fmt.t(f.display_name), FishText.kg(kg)], FishRarity.PALE[f.rarity])


# --- Kescher halten -------------------------------------------------------------------------------

## Mitspieler am Kescher: sagt es dem, der die Rute hält.
func ask_help(peer: int) -> void:
	if Net.is_online() and peer != me():
		_help.rpc_id(peer)


@rpc("any_peer", "call_remote", "reliable")
func _help() -> void:
	var helper: Blob = world.blobs.get(multiplayer.get_remote_sender_id())
	if hand == null or helper == null or helper.global_position.distance_to(hand.blob.global_position) > RodHand.HELP + 2.0:
		return
	if hand.angler.help_net():
		hand._on(&"landed", hand.blob.visual.rod)
		world.hud.toast(Fmt.t("%s held the net. Teamwork!") % Net.player_name(helper.peer_id), UiKit.MINT)


# --- Rutenständer ---------------------------------------------------------------------------------

func ask_rod(stand: int) -> void:
	if decides():
		_host_rod(me(), stand)
	else:
		_req_rod.rpc_id(1, stand)


@rpc("any_peer", "call_remote", "reliable")
func _req_rod(stand: int) -> void:
	if Net.is_host():
		_host_rod(multiplayer.get_remote_sender_id(), stand)


func _host_rod(peer: int, stand: int) -> void:
	var b: Blob = world.blobs.get(peer)
	if b == null or stand < 0 or stand >= stands.size() or stock[stand] <= 0 or b.global_position.distance_to(stands[stand].global_position) > TRUST:
		return
	stock[stand] -= 1
	world.sync.give_item(peer, world.make_item(ROD))
	world.sync.fx_all(&"sound", stands[stand].global_position + Vector3.UP, ["set_light", -4.0, 1.25])
	_tell_stock()


## Eigene Rute zurück in den Ständer.
func put_back(b: Blob, stand: int) -> void:
	var it := b.inventory.selected_item()
	if not RodHold.holds(it):
		return
	b.inventory.remove_uid(it.uid)
	Sfx.play("set_light", stands[stand].global_position + Vector3.UP, -4.0, 0.95)
	if decides():
		_rod_back(stand)
	else:
		_rod_back.rpc_id(1, stand)


@rpc("any_peer", "call_remote", "reliable")
func _rod_back(stand: int) -> void:
	if decides() and stand >= 0 and stand < stock.size():
		stock[stand] = mini(stock[stand] + 1, RODS)
		_tell_stock()


func _tell_stock() -> void:
	_stock(stock)
	if Net.is_online():
		_stock.rpc(stock)


@rpc("authority", "call_remote", "reliable")
func _stock(list: Array) -> void:
	for i in mini(list.size(), stands.size()):
		stock[i] = clampi(int(list[i]), 0, RODS)
		stands[i].show_count(stock[i])


# --- Verkauf --------------------------------------------------------------------------------------

## Was an dieser Kiste zu verkaufen wäre: {"pocket": [{uid, id, kg}], "props": [Prop]}
func on_offer(b: Blob, market: int) -> Dictionary:
	var out := {"pocket": [], "props": []}
	for it: ItemInstance in b.inventory.hotbar:
		if it and it.data is FishData:
			out.pocket.append({"uid": it.uid, "id": it.data.id, "kg": weight_of(it)})
	out.props = _props_near(market)
	return out


static func weight_of(it: ItemInstance) -> float:
	var f := it.data as FishData
	return clampf(float(it.extra.get("kg", (f.kg.x + f.kg.y) * 0.5)), f.kg.x, f.kg.y)


## Fische bei der Kiste und in Booten, die daneben liegen
func _props_near(market: int) -> Array[Prop]:
	var out: Array[Prop] = []
	var box := markets[market].global_position
	for p: Prop in world.all_props():
		if not p.data is FishData or not p.is_inside_tree():
			continue
		var far := p.global_position.distance_to(box)
		var e: Array = world.boats.stowed.get(p.uid(), [])
		if far < NEAR_BOX or not e.is_empty() and (world.boats.boats[e[0]] as Boat).global_position.distance_to(box) < NEAR_BOAT:
			out.append(p)
	return out


func ask_sell(market: int) -> void:
	var offer := on_offer(world.local_blob, market)
	if decides():
		_host_sell(me(), market, offer.pocket)
	else:
		_req_sell.rpc_id(1, market, offer.pocket)


@rpc("any_peer", "call_remote", "reliable")
func _req_sell(market: int, pocket: Array) -> void:
	if Net.is_host():
		_host_sell(multiplayer.get_remote_sender_id(), market, pocket)


func _host_sell(peer: int, market: int, pocket: Array) -> void:
	var b: Blob = world.blobs.get(peer)
	if Game.sim == null or b == null or market < 0 or market >= markets.size() or b.global_position.distance_to(markets[market].global_position) > TRUST:
		return
	var list := []
	var uids := []
	for e: Variant in pocket.slice(0, Inventory.HOTBAR_SIZE):
		var f := FishBook.find(StringName(e.get("id", ""))) if e is Dictionary else null
		if f and f.is_small():
			list.append({"id": f.id, "kg": clampf(float(e.get("kg", f.kg.x)), f.kg.x, f.kg.y)})
			uids.append(int(e.get("uid", 0)))
	for p in _props_near(market):
		if p.is_carried() and not p.holds.has(peer):
			continue
		list.append({"id": p.data.id, "kg": weight_of(p.item)})
		world.remove_prop(p)
	if list.is_empty():
		_tell(peer, "No fish, no money. The lake is right there.")
		return
	var sim := Game.sim
	var job := sim.gigs.find(GigBoard.FISHING)
	var got := book().sell(list, sim.clock.day, sim.clock.hours)
	sim.ledger.book(got.sum, GigBoard.CATEGORY, job.title, sim.time_h)
	sim.gigs.earn(GigBoard.FISHING, got.sum, Net.player_name(peer), sim.clock.day, sim.clock.hours)
	Game.send_state()
	_sold(peer, market, got.rows, got.sum, uids)
	if Net.is_online():
		_sold.rpc(peer, market, got.rows, got.sum, uids)


@rpc("authority", "call_remote", "reliable")
func _sold(peer: int, market: int, rows: Array, sum: float, uids: Array) -> void:
	if peer == me() and world.local_blob:
		for uid: int in uids:
			world.local_blob.inventory.remove_uid(uid)
	markets[market].celebrate(rows, sum)
	if world.hud:
		var text := Fmt.t("%d fish sold for %s") % [rows.size(), Fmt.money(sum)] if peer == me() else Fmt.t("%s sold %d fish for %s") % [Net.player_name(peer), rows.size(), Fmt.money(sum)]
		world.hud.toast(text, UiKit.MINT)


# --- Aufpassen ------------------------------------------------------------------------------------

func fish_around() -> int:
	var n := 0
	for p: Prop in world.all_props():
		if p.data is FishData:
			n += 1
	return n


func _look_after(dt: float) -> void:
	_t -= dt
	if _t > 0.0:
		return
	_t = 0.5
	if Game.sim:
		var day := GigBoard.day_of(Game.sim.clock.day, Game.sim.clock.hours)
		if day != _day:                              # Die Genossenschaft bringt morgens neue Ruten
			_day = day
			stock.fill(RODS)
			_tell_stock()
	# Fische, die ins Wasser fallen, sind weg
	var now := {}
	for p: Prop in world.all_props():
		if not p.data is FishData or (p.data as FishData).junk or p.is_carried() or world.boats.stowed.has(p.uid()) or world.sync.owner_of(p.uid()) != 1:
			continue
		var at := p.global_position
		if at.y > ValleyLayout.WATER_LEVEL + 0.25 or depth(at.x, at.z) <= 0.1:
			continue
		now[p.uid()] = float(_wet.get(p.uid(), 0.0)) + 0.5
		if now[p.uid()] >= LOST_S:
			now.erase(p.uid())
			world.sync.fx_all(&"sound", at, ["splash", -6.0, 1.2])
			world.remove_prop(p)
	_wet = now


func _tell(peer: int, text: String) -> void:
	if peer == me():
		_told(text)
	else:
		_told.rpc_id(peer, text)


@rpc("authority", "call_remote", "reliable")
func _told(text: String) -> void:
	Sfx.play("ui_deny", null, -4.0)
	if world.hud:
		world.hud.toast(tr(text), Palette.ZONE)


func snapshot() -> Dictionary:
	return {"stock": stock.duplicate()}


func apply_snapshot(d: Variant) -> void:
	if d is Dictionary and d.get("stock") is Array:
		_stock(d.stock)
