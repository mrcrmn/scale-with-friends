class_name GoalTracker
extends Node
## Zielführung in der Welt: liest den nächsten Schritt aus der Simulation, sammelt die Lage
## rund um den eigenen Blob (GoalGuide entscheidet) und löst das Ziel auf einen Punkt auf.
## Das HUD zeichnet daraus Zielkarte und Wegmarker; abgeschlossene Schritte gibt es als Meldung.

signal step_done(title: String)

const INTERVAL := 0.25
const THERE := 18.0      ## m: so nah am selbst gewählten Ziel gilt man als angekommen

var world: Node
## Aktueller Schritt (GoalSteps.next) und Ziel (GoalGuide.plan)
var step := {}
var goal := {}
## Angekommene Lieferungen zum Abholen: [{pos (Vector3), pickup, count, title}]
var deliveries: Array[Dictionary] = []
## Weltpunkt des Ziels, INF = keiner
var point := Vector3.INF

var _t := 0.0
var _last_step := 0
var _last_title := ""


func _init(game_world: Node) -> void:
	world = game_world
	name = "GoalTracker"


func _process(delta: float) -> void:
	_t -= delta
	if _t > 0.0:
		return
	_t = INTERVAL
	refresh()


func refresh() -> void:
	var snap := Game.snapshot()
	_check_waypoint()
	step = GoalSteps.next(snap)
	var n := int(step.get("step", 0))
	if _last_step > 0 and n > _last_step:
		step_done.emit(_last_title)
	_last_step = n
	_last_title = String(step.get("main", step.get("title", "")))
	goal = GoalGuide.plan(step, facts(snap))
	point = _resolve(goal.get("target", GoalGuide.NONE))
	# Mit den Pizzen unterwegs geht die nächste Haustür vor, außer es brennt gerade
	var tour: Dictionary = world.gigs.goal() if world.get("gigs") else {}
	if tour.is_empty() and world.get("taxis"):
		tour = world.taxis.goal()          # neben einem Robotaxi: was es braucht
	if not tour.is_empty() and not bool(goal.get("urgent", false)):
		goal = tour
		point = tour.point
	var me: Blob = world.local_blob
	if point != Vector3.INF and me and is_instance_valid(me):
		GoalGuide.add_travel(goal, me.global_position.distance_to(point), me.vehicle != null)
	deliveries.clear()
	for a: Dictionary in GoalSteps.arrived(snap):
		var p := _site_point(a.site)
		if p != Vector3.INF:
			deliveries.append({"pos": p, "pickup": a.pickup, "count": a.count, "title": a.title, "site": a.site})


## Am selbst gewählten Ziel (z. B. ein Laden) angekommen: Das Navi ist wieder frei.
func _check_waypoint() -> void:
	var b: Blob = world.local_blob
	var places: Places = world.get("places")
	if Game.waypoint.is_empty() or places == null or b == null or not is_instance_valid(b):
		return
	var at: Vector2 = places.get_place(StringName(Game.waypoint.place)).get("pos", Vector2.INF)
	if at == Vector2.INF or at.distance_to(Vector2(b.global_position.x, b.global_position.z)) < THERE:
		Game.set_waypoint("")


## Lage der Welt für GoalGuide.
func facts(snap: Dictionary) -> Dictionary:
	var b: Blob = world.local_blob
	var w := {"loose": {"server": 0, "gpu": 0, "server_crate": 0, "gpu_crate": 0, "cutter": 0, "tool": 0, "tool_parcel": 0, "rack_kit": 0}}
	if b and is_instance_valid(b):
		w.has_cutter = b.inventory.has_tool(&"cutter")
		w.carrying_server = b.carried != null and _kind(b.carried.data) == &"server"
		var gpu := b.inventory.find_hardware(&"gpu")
		w.holding_gpu = gpu != null
		w.gpu_slot = b.inventory.hotbar.find(gpu) + 1 if gpu else 0
		w.gpu_ready = gpu != null and b.inventory.selected_item() == gpu
		w.cutter_slot = _tool_slot(b.inventory, &"cutter")
		w.cutter_ready = w.cutter_slot == b.inventory.selected + 1
		w.has_drill = b.inventory.has_tool(&"screwdriver")
		w.has_shovel = b.inventory.has_tool(&"shovel")
		w.carrying_rack_kit = b.carried != null and b.carried.data is RackKitData
	var rack: Rack = world.garage.rack if world.garage else null
	if rack:
		w.rack_built = rack.built
		var servers := 0
		var gpus := 0
		var free := 0
		for uid: int in rack.model.devices:
			var d: Dictionary = rack.model.devices[uid]
			if int(d.gpu_slots) > 0:
				servers += 1
				gpus += (d.gpus as Array).size()
				free += rack.model.free_gpu_slots(uid)
		w.rack_servers = servers
		w.gpus_installed = gpus
		w.free_gpu_slots = free
	# Was beim Händler noch niemand angefasst hat, soll erst in den Van, nicht dort ausgepackt werden
	var shop: Shop = world.shop if GoalSteps.arrived(snap).any(func(a: Dictionary) -> bool: return a.pickup) else null
	for p: Prop in _loose_props():
		var key := _loose_key(p)
		if key != &"" and not (shop and shop.in_zone(p.global_position)):
			w.loose[key] += 1
	var cords: RackCords = world.get("cords")
	if cords:
		w.holding_plug = b != null and b.plug != null and b.plug.rack != null
		w.dark_rack = _dark(cords).any(func(c: RackCord) -> bool: return not c.rack.model.devices.is_empty())
		w.rack_plugged = not _dark(cords).any(func(c: RackCord) -> bool: return c.rack == rack)
	w.finds = int((snap.get("setup", {}) as Dictionary).get("finds", 0))
	w.arrived = _arrived(snap)
	w.cutter_eta = _tool_eta(snap, &"cutter")
	w.drill_eta = _tool_eta(snap, &"screwdriver")
	w.tripped = AppViews.any_tripped(snap)
	var st: Dictionary = snap.get("stats", {})
	w.temp = float(st.get("temp", 20.0))
	w.door_open = world.garage.door.open if world.garage and world.garage.door else true
	w.hall_free = _free_hall_racks().size()
	return w


## Hotbar-Platz des Werkzeugs ab 1; 0 = nicht in der Hotbar
static func _tool_slot(inv: Inventory, kind: StringName) -> int:
	for i in inv.hotbar.size():
		var it: ItemInstance = inv.hotbar[i]
		if it and it.data is ToolData and (it.data as ToolData).tool_kind == kind:
			return i + 1
	return 0


## Wann das bestellte Werkzeug ankommt (Uhrzeit); leer = keins unterwegs
static func _tool_eta(snap: Dictionary, kind: StringName) -> String:
	for o: Dictionary in snap.get("orders", []):
		if o.status != OrderBook.UNTERWEGS:
			continue
		var item := ItemDB.get_item(StringName(o.get("item_id", &"")))
		if item is ToolData and (item as ToolData).tool_kind == kind:
			return GoalSteps.eta_clock(snap, o)
	return ""


## Die erste angekommene Lieferung: vor der Garage geht vor Abholung beim Händler
static func _arrived(snap: Dictionary) -> Dictionary:
	var list := GoalSteps.arrived(snap)
	if list.is_empty():
		return {}
	for a: Dictionary in list:
		if not a.pickup:
			return a
	return list[0]


func _resolve(target: StringName) -> Vector3:
	var g: Garage = world.garage
	if g == null:
		return Vector3.INF
	match target:
		GoalGuide.LAPTOP:
			var me: Blob = world.local_blob
			var laptop := Laptop.nearest(get_tree(), (me if me and is_instance_valid(me) else g as Node3D).global_position)
			return laptop.global_position + Vector3.UP * 0.3 if laptop else Vector3.INF
		GoalGuide.RACK, GoalGuide.RACK_SPOT:
			return _above(g.rack)
		GoalGuide.BREAKER:
			return g.breaker.global_position + Vector3.UP * 0.35
		GoalGuide.DOOR:
			return g.door.switch_position() + Vector3.UP * 0.25
		GoalGuide.HALL:
			var h: Hall = world.hall
			return h.door.switch_position() + Vector3.UP * 0.25 if h and h.door else Vector3.INF
		GoalGuide.DATACENTER:
			return world.datacenter.goal_point() if world.datacenter else Vector3.INF
		GoalGuide.PARCEL:
			return _site_point(_arrived(Game.snapshot()).get("site", &"garage"))
		GoalGuide.PICKUP:
			return _site_point(&"shop")
		GoalGuide.PLUG:
			return _nearest(_plugs())
		GoalGuide.SOCKET:
			var b: Blob = world.local_blob
			return _nearest(world.cords.free_strips(b.plug)) if b and b.plug and b.plug.rack else Vector3.INF
		GoalGuide.SHOVELS:
			return world.finds.stand.global_position + Vector3.UP * 1.9
		GoalGuide.HALL_RACK:
			return _nearest(_free_hall_racks().map(_above))
		GoalGuide.SERVER, GoalGuide.GPU, GoalGuide.SERVER_CRATE, GoalGuide.GPU_CRATE, GoalGuide.CUTTER, \
				GoalGuide.TOOL, GoalGuide.TOOL_PARCEL, GoalGuide.RACK_KIT:
			var at := _nearest(_loose_props().filter(func(p: Prop) -> bool: return _loose_key(p) == target) \
				.map(func(p: Prop) -> Vector3: return p.global_position))
			return at + Vector3.UP * 0.55 if at != Vector3.INF else Vector3.INF
	return Vector3.INF


## Kabel, deren Stecker lose herumliegt, während ihr Rack steht und benutzt werden kann
static func _dark(cords: RackCords) -> Array:
	return cords.cords.filter(func(c: RackCord) -> bool:
		return c.rack.built and c.rack.available() and c.state.mode == CordState.LOOSE)


## Wo diese Stecker liegen; Racks mit Servern gehen vor
func _plugs() -> Array:
	var dark := _dark(world.cords)
	var full := dark.filter(func(c: RackCord) -> bool: return not c.rack.model.devices.is_empty())
	return (dark if full.is_empty() else full).map(func(c: RackCord) -> Vector3: return c.plug_position() + Vector3.UP * 0.45)


## Markierung über einem Rack
static func _above(r: Rack) -> Vector3:
	return r.global_position + Vector3.UP * (Rack.HEIGHT + 0.25)


func _free_hall_racks() -> Array:
	if world.hall == null:
		return []
	return (world.hall.racks as Array).filter(func(r: Rack) -> bool: return r.available() and r.model.devices.is_empty())


## Der Punkt, der dem eigenen Blob am nächsten liegt (INF = keiner da)
func _nearest(points: Array) -> Vector3:
	var b: Blob = world.local_blob
	var from: Vector3 = b.global_position if b and is_instance_valid(b) else Vector3.ZERO
	var best := Vector3.INF
	for p: Vector3 in points:
		if from.distance_squared_to(p) < from.distance_squared_to(best):
			best = p
	return best


## Lose Teile: liegen herum und werden von niemandem getragen.
func _loose_props() -> Array[Prop]:
	return (world.all_props() as Array[Prop]).filter(func(p: Prop) -> bool: return not p.is_carried())


static func _loose_key(p: Prop) -> StringName:
	if p.is_unpaid():
		return &""   # steht noch im Laden
	if p.data is ToolData and (p.data as ToolData).tool_kind == &"cutter":
		return GoalGuide.CUTTER
	if p.data is ToolData and (p.data as ToolData).tool_kind == &"shovel":
		return &""   # Schatzsuche, gehört nicht zum Einkauf
	if p.data is ToolData:
		return GoalGuide.TOOL
	if p.data is RackKitData:
		return GoalGuide.RACK_KIT
	if p.data is HardwareData:
		var k := _kind(p.data)
		return k if k in [&"server", &"gpu"] else &""
	if p.opens_by_hand():
		var tools := Deliveries.inside(p.item).any(func(e: Dictionary) -> bool: return ItemDB.get_item(e.id) is ToolData)
		return GoalGuide.TOOL_PARCEL if tools else &""
	if p.data is CrateData:
		var inner := ItemDB.get_item((p.data as CrateData).contents)
		var k := _kind(inner)
		if k == &"server":
			return GoalGuide.SERVER_CRATE
		if k == &"gpu":
			return GoalGuide.GPU_CRATE
	return &""


static func _kind(d: ItemData) -> StringName:
	return (d as HardwareData).hardware_kind if d is HardwareData else &""


## Wo eine angekommene Lieferung liegt: Abholzone beim Händler oder vor der Tür (wie world._deliver).
func _site_point(site: StringName) -> Vector3:
	match site:
		&"shop":
			var s: Shop = world.shop
			return s.global_transform * (s.zone_center + Vector3.UP * 1.2) if s else Vector3.INF
		Datacenter.SITE:
			return world.datacenter.global_transform * Datacenter.PARCEL_SPOT + Vector3.UP * 0.9 if world.datacenter else Vector3.INF
		&"hall":
			var h: Hall = world.hall
			return h.global_transform * Hall.PARCEL_SPOT + Vector3.UP * 0.9 if h else Vector3.INF
		_:
			var g: Garage = world.garage
			return g.global_transform * (Garage.PARCEL_SPOT + Vector3.UP * 1.2) if g else Vector3.INF
