class_name MusicFacts
extends RefCounted
## Sammelt für den MusicDirector, was gerade los ist: Menü, Ort des eigenen Blobs, Tempo, Uhrzeit,
## Krise und ob Musik gerade stört. Leer, solange die Welt noch entsteht. Liest nur, was jeder Rechner ohnehin hat, nichts geht übers Netz.

const CASINO := &"casino"
const BAR := &"bar"          ## klingt wie das Casino, bis es eigene Kneipenmusik gibt
const LEAVE_ROOM := 2.5      ## m vor der Wand: erst dann gilt ein Raum als verlassen
const AROUND_MACHINES := 5.0 ## m um die Spielautomaten zählen als Casino
const BROKE := 0.2           ## Anteil des Kreditrahmens, unter dem „das Geld ist fast weg“ gilt
const SLOW := 0.5            ## s zwischen zwei Blicken in die Simulation
## Absenkung in dB, solange etwas die volle Aufmerksamkeit braucht
const QUIET_MINIGAME := -10.0
const QUIET_LAPTOP := -8.0
const QUIET_PHONE := -6.0

var _world: Node
var _rooms := {}             ## Standort oder &"casino" → {"node": Node3D, "box": AABB in dessen Koordinaten, "tier"}
var _place := &""            ## Raum, in dem der eigene Blob steht; leer = draußen
var _crisis := false
var _slow := 0.0


func gather(tree: SceneTree, dt: float) -> Dictionary:
	var world := tree.get_first_node_in_group("world")
	if world != _world:
		_world = world
		_rooms.clear()
		_place = &""
		_crisis = false
		_slow = 0.0
	var main := tree.current_scene
	var menu: Variant = main.get("menu") if main else null
	if menu is Control and (menu as Control).visible:
		return {"menu": true}
	var blob: Variant = world.get("local_blob") if world else null
	if not is_instance_valid(blob):
		return {}   # Welt baut sich noch auf
	if _rooms.is_empty() and Game.sim:
		_rooms = rooms_of(world, Game.sim.sites)
	_place = place_of((blob as Node3D).global_position, _rooms, _place)
	if Game.sim and Game.sim.sites.has_site(_place) and not Game.sim.sites.is_rented(_place):
		_place = &""   # Bauplatz oder Baustelle: noch kein Raum
	_slow -= dt
	if _slow <= 0.0:
		_slow = SLOW
		_crisis = Game.sim != null and in_crisis(Game.sim)
	var van: Van = blob.vehicle
	var clock: Variant = world.day_night.clock if world.day_night else null
	return {
		"intro": world.has_node("Intro"), "casino": _place in [CASINO, BAR], "tier": int(_rooms.get(_place, {}).get("tier", 0)),
		"night": clock != null and clock.is_night(),
		"seated": van != null, "km_h": van.km_h() if van else 0.0, "crisis": _crisis, "quiet": _quiet(world),
	}


## Räume mit eigener Stimmung: jeder Standort mit einem Gebäude (neue kommen über world.building_of()
## von selbst dazu) und das Casino. Das verrät sich durch seine Automaten; ohne Casino fehlt es einfach.
static func rooms_of(world: Node, sites: SiteRoster) -> Dictionary:
	var out := {}
	var known: Array[Node3D] = []
	for id: StringName in sites.order:
		var building: Node3D = world.building_of(id)
		if building and not building in known:   # Unbekanntes meldet die Garage
			known.append(building)
			out[id] = {"node": building, "box": _room_box(building.INNER), "tier": int(sites.sites[id].tier)}
	var casino := world.find_child("CasinoPlay", true, false) as CasinoPlay
	if casino and not casino.machines.is_empty():
		var box := AABB(casino.machines[0].position, Vector3.ZERO)
		for m in casino.machines:
			box = box.expand(m.position)
		out[CASINO] = {"node": casino, "box": box.grow(AROUND_MACHINES), "tier": 0}
	var bar := world.get("bar") as Bar
	if bar:
		out[BAR] = {"node": bar, "box": AABB(Vector3(-Bar.HALF, -1.0, 0.0), Vector3(Bar.HALF * 2.0, Bar.INNER_H + 1.0, Bar.DEPTH)), "tier": 0}
	return out


static func _room_box(inner: Vector3) -> AABB:
	return AABB(Vector3(-inner.x * 0.5, -1.0, -inner.z * 0.5), inner + Vector3.UP)


## In welchem Raum pos liegt, leer = draußen. Den bisherigen verlässt man erst ein Stück hinter der Wand.
static func place_of(pos: Vector3, rooms: Dictionary, current: StringName) -> StringName:
	if rooms.has(current) and _inside(pos, rooms[current], LEAVE_ROOM):
		return current
	for place: StringName in rooms:
		if _inside(pos, rooms[place], 0.0):
			return place
	return &""


static func _inside(pos: Vector3, room: Dictionary, margin: float) -> bool:
	if not is_instance_valid(room.node):
		return false
	return (room.box as AABB).grow(margin).has_point((room.node as Node3D).global_transform.affine_inverse() * pos)


## Sicherung geflogen, Racks überhitzt oder das Geld samt Kredit fast weg.
static func in_crisis(sim: GameSim) -> bool:
	if sim.ledger.available() < sim.ledger.credit_limit * BROKE:
		return true
	for site: Dictionary in sim.sites.rented():
		var grid: PowerGrid = site.grid
		if grid.main_tripped or grid.circuits.any(func(c: Dictionary) -> bool: return c.tripped):
			return true
		if (site.cooling as Cooling).critical:
			return true
	return false


func _quiet(world: Node) -> float:
	if world.hud and is_instance_valid(world.hud.minigame):
		return QUIET_MINIGAME
	if world.garage and world.garage.laptop and world.garage.laptop.is_open():
		return QUIET_LAPTOP
	if world.phone and world.phone.is_open:
		return QUIET_PHONE
	return 0.0
