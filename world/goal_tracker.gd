class_name GoalTracker
extends Node
## Zielführung in der Welt: liest den nächsten Schritt aus der Simulation, sammelt die Lage
## rund um den eigenen Blob (GoalGuide entscheidet) und löst das Ziel auf einen Punkt auf.
## Das HUD zeichnet daraus Zielkarte und Wegmarker; abgeschlossene Schritte gibt es als Meldung.

signal step_done(title: String)

const INTERVAL := 0.25

var world: Node
## Aktueller Schritt (AppViews.next_step) und Ziel (GoalGuide.plan)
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
	step = AppViews.next_step(snap)
	var n := int(step.get("step", 0))
	if _last_step > 0 and n > _last_step:
		step_done.emit(_last_title)
	_last_step = n
	_last_title = String(step.get("title", ""))
	goal = GoalGuide.plan(step, facts(snap))
	point = _resolve(goal.get("target", GoalGuide.NONE))
	deliveries.clear()
	for a: Dictionary in AppViews.arrived(snap):
		var p := _site_point(a.site)
		if p != Vector3.INF:
			deliveries.append({"pos": p, "pickup": a.pickup, "count": a.count, "title": a.title, "site": a.site})


## Lage der Welt für GoalGuide.
func facts(snap: Dictionary) -> Dictionary:
	var b: Blob = world.local_blob
	var w := {"loose": {"server": 0, "gpu": 0, "server_crate": 0, "gpu_crate": 0, "cutter": 0, "tool": 0, "rack_kit": 0}}
	if b and is_instance_valid(b):
		w.has_cutter = b.inventory.has_tool(&"cutter")
		w.carrying_server = b.carried != null and _kind(b.carried.data) == &"server"
		w.holding_gpu = b.inventory.find_hardware(&"gpu") != null
		w.has_drill = b.inventory.has_tool(&"screwdriver")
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
	for p: Prop in _loose_props():
		var key := _loose_key(p)
		if key != &"":
			w.loose[key] += 1
	var tripped := bool(snap.get("main_tripped", false))
	for c: Dictionary in snap.get("circuits", []):
		tripped = tripped or bool(c.get("tripped", false))
	w.tripped = tripped
	var st: Dictionary = snap.get("stats", {})
	w.temp = float(st.get("temp", 20.0))
	w.door_open = world.garage.door.open if world.garage and world.garage.door else true
	w.hall_free = 0
	if world.hall:
		for r: Rack in world.hall.racks:
			if r.available() and r.model.devices.is_empty():
				w.hall_free += 1
	return w


func _resolve(target: StringName) -> Vector3:
	var g: Garage = world.garage
	if g == null:
		return Vector3.INF
	match target:
		GoalGuide.LAPTOP:
			return g.laptop.global_position + Vector3.UP * 0.3 if g.laptop else Vector3.INF
		GoalGuide.RACK:
			return g.rack.global_position + Vector3.UP * (Rack.HEIGHT + 0.25)
		GoalGuide.BREAKER:
			return g.breaker.global_position + Vector3.UP * 0.35
		GoalGuide.DOOR:
			return g.door.switch_position() + Vector3.UP * 0.25
		GoalGuide.HALL:
			var h: Hall = world.hall
			return h.door.switch_position() + Vector3.UP * 0.25 if h and h.door else Vector3.INF
		GoalGuide.HALL_RACK:
			return _free_hall_rack()
		GoalGuide.RACK_SPOT:
			return g.rack.global_position + Vector3.UP * (Rack.HEIGHT + 0.25)
		GoalGuide.SERVER, GoalGuide.GPU, GoalGuide.SERVER_CRATE, GoalGuide.GPU_CRATE, GoalGuide.CUTTER, \
				GoalGuide.TOOL, GoalGuide.RACK_KIT:
			var p := _nearest(target)
			return p.global_position + Vector3.UP * 0.55 if p else Vector3.INF
	return Vector3.INF


## Nächstes freies Rack in der Halle (Markierung über dem Rack)
func _free_hall_rack() -> Vector3:
	var h: Hall = world.hall
	if h == null:
		return Vector3.INF
	var b: Blob = world.local_blob
	var from: Vector3 = b.global_position if b and is_instance_valid(b) else Vector3.ZERO
	var best := Vector3.INF
	for r: Rack in h.racks:
		if not r.available() or not r.model.devices.is_empty():
			continue
		var p := r.global_position + Vector3.UP * (Rack.HEIGHT + 0.25)
		if best == Vector3.INF or from.distance_squared_to(p) < from.distance_squared_to(best):
			best = p
	return best


func _nearest(key: StringName) -> Prop:
	var b: Blob = world.local_blob
	var from: Vector3 = b.global_position if b and is_instance_valid(b) else Vector3.ZERO
	var best: Prop = null
	var best_d := INF
	for p: Prop in _loose_props():
		if _loose_key(p) != key:
			continue
		var d := from.distance_squared_to(p.global_position)
		if d < best_d:
			best_d = d
			best = p
	return best


## Lose Teile: liegen herum und werden von niemandem getragen.
func _loose_props() -> Array[Prop]:
	var out: Array[Prop] = []
	for p in world.props.values():
		if p is Prop and is_instance_valid(p) and not (p as Prop).is_carried():
			out.append(p)
	return out


static func _loose_key(p: Prop) -> StringName:
	if p.data is ToolData and (p.data as ToolData).tool_kind == &"cutter":
		return GoalGuide.CUTTER
	if p.data is ToolData:
		return GoalGuide.TOOL
	if p.data is RackKitData:
		return GoalGuide.RACK_KIT
	if p.data is HardwareData:
		var k := _kind(p.data)
		return k if k in [&"server", &"gpu"] else &""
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
		&"hall":
			var h: Hall = world.hall
			return h.global_transform * Hall.PARCEL_SPOT + Vector3.UP * 0.9 if h else Vector3.INF
		_:
			var g: Garage = world.garage
			return g.global_transform * Vector3(1.2, 1.2, 5.6) if g else Vector3.INF
