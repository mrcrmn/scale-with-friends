class_name GarageDevices
extends Node
## Ventilatoren und Klimageräte als Gegenstände: Wer eins aufstellt (aufrecht, still,
## nicht getragen) und eine Steckdosenleiste in Reichweite hat, steckt es ein.
## Meldet das der Simulation (Kühlung, Stromkreis) und zeigt Kabel, Rotoren und Leuchte.
## Im Modell fangen Rotoren mit „Blades“ an und drehen um ihre z-Achse, mit „spin“ (rad/s) falls
## angegeben; Knoten, die mit „Led“ anfangen, sind nur bei Strom zu sehen.
## Die Simulation ändert nur der Host; Gäste berechnen den Stromkreis nur für Kabel und Klick.

const TICK := 0.5
const SPIN := 16.0              ## rad/s, wenn das Modell nichts anderes sagt
const SOCKET_NEAR := 0.03       ## m; näher beieinander ist es dieselbe Dose
const SPIN_UP := 1.6            ## so schnell läuft ein Rotor an und aus (je s)

var world: Node
var _timer := 0.0
var _cables := {}            ## uid → {"cord", "plug": MeshInstance3D, "from", "to": Vector3}
var _plugged := {}           ## uid → Stromkreis (für den Klick beim Einstecken)
var _moving := {}            ## uid → {"visual", "blades": Array, "leds": Array, "speed": 0–1}


func _init(w: Node) -> void:
	world = w
	name = "GarageDevices"


func _physics_process(delta: float) -> void:
	_timer -= delta
	if _timer > 0.0:
		return
	_timer = TICK
	var sim: GameSim = Game.sim
	if sim == null or world.garage == null:
		return
	# Leisten aller Standorte; die der Halle erst, wenn sie gemietet ist
	var strips: Array = world.garage.strips_global()
	if world.hall and sim.sites.is_rented(Hall.SITE):
		strips.append_array(world.hall.strips_global())
	if world.datacenter and sim.sites.is_rented(Datacenter.SITE):
		strips.append_array(world.datacenter.strips_global())
	var seen := {}
	for uid: int in world.props:
		var p: Prop = world.props[uid]
		if not is_instance_valid(p) or not (p.data is DeviceData):
			continue
		seen[uid] = true
		var strip := {}
		if PowerStrips.is_set_up(p.global_basis.y, p.linear_velocity.length(), p.is_carried()):
			strip = PowerStrips.nearest(p.global_position, strips)
		var circuit := int(strip.get("circuit", -1))
		var site: StringName = strip.get("site", &"garage")
		# Schlüssel aus Standort und Kreis, damit Kreis 0 der Halle nicht wie Kreis 0 der Garage zählt
		var key := "%s:%d" % [site, circuit] if circuit >= 0 else ""
		if not _plugged.has(uid) and sim.devices.has(uid):
			var dev: Dictionary = sim.devices[uid]
			_plugged[uid] = "%s:%d" % [dev.get("site", &"garage"), int(dev.circuit)] if int(dev.circuit) >= 0 else ""   # geladen oder beigetreten: kein Klick
		if str(_plugged.get(uid, "")) != key:
			_plugged[uid] = key
			if circuit >= 0:
				Sfx.play("click", p.global_position, -8.0, 1.3)
		if not Game.mirror:
			if not sim.devices.has(uid):
				sim.add_device(uid, p.data.id, -1, site)
			var dev: Dictionary = sim.devices[uid]
			if int(dev.circuit) != circuit or (circuit >= 0 and StringName(dev.get("site", &"")) != site):
				sim.plug(uid, circuit, site if circuit >= 0 else &"")
		_update_cable(uid, p, strip)
	for uid: int in _plugged.keys():
		if not seen.has(uid):
			_plugged.erase(uid)
	if not Game.mirror:
		for uid: int in sim.devices.keys():
			if not seen.has(uid):
				sim.remove_device(uid)
	for uid: int in _cables.keys():
		if not seen.has(uid):
			_drop_cable(uid)
	for uid: int in _moving.keys():
		if not seen.has(uid):
			_moving.erase(uid)


func _process(delta: float) -> void:
	var sim: GameSim = Game.sim
	if sim == null:
		return
	for uid: int in sim.devices:
		var p: Prop = world.props.get(uid)
		if p == null or not is_instance_valid(p) or p.visual == null:
			continue
		var on := bool(sim.devices[uid].powered)
		var parts := _parts(uid, p.visual)
		parts.speed = move_toward(float(parts.speed), 1.0 if on else 0.0, delta * SPIN_UP)
		if parts.speed > 0.0:
			for blades: Node3D in parts.blades:
				blades.rotate_object_local(Vector3.BACK, delta * float(parts.speed) * ItemVisual.spin(blades, SPIN))
		for led: Node3D in parts.leds:
			led.visible = on


## Bewegliche Teile eines Geräts, einmal je Modell gesucht.
func _parts(uid: int, visual: Node3D) -> Dictionary:
	if not _moving.has(uid) or _moving[uid].visual != visual:
		_moving[uid] = {"visual": visual, "blades": visual.find_children("Blades*", "Node3D", true, false),
			"leds": visual.find_children("Led*", "Node3D", true, false), "speed": 0.0}
	return _moving[uid]


## Kabel vom Gerät zur Leiste mit Stecker am Ende. Das Netz entsteht nur neu, wenn sich etwas bewegt hat.
func _update_cable(uid: int, p: Prop, strip: Dictionary) -> void:
	if strip.is_empty():
		_drop_cable(uid)
		return
	var from: Vector3 = p.visual.global_transform * ItemVisual.cord(p.visual)
	var plug_xf := _socket(uid, strip.pos, from)
	if _cables.has(uid):
		var old: Dictionary = _cables[uid]
		if from.distance_to(old.from) < 0.005 and plug_xf.origin.distance_to(old.to) < 0.005:
			return
		_drop_cable(uid)
	var cord := MeshInstance3D.new()
	cord.mesh = CableShape.mesh(CableShape.path(from, p.visual.global_basis.z, plug_xf * PowerStripVisual.PLUG_CORD,
		plug_xf.basis.z, float(strip.pos.y) + PowerStripVisual.FLOOR_Y))
	cord.material_override = Palette.mat(Palette.INK)
	var plug := ModelShelf.take(PowerStripVisual.MODELS, &"Plug")
	plug.transform = plug_xf
	add_child(cord)
	add_child(plug)
	_cables[uid] = {"cord": cord, "plug": plug, "from": from, "to": plug_xf.origin}


func _drop_cable(uid: int) -> void:
	if _cables.has(uid):
		_cables[uid].cord.queue_free()
		_cables[uid].plug.queue_free()
		_cables.erase(uid)


## Steckplatz für dieses Gerät: jedes bekommt an seiner Leiste einen eigenen, solange welche frei sind.
func _socket(uid: int, strip_pos: Vector3, device: Vector3) -> Transform3D:
	var strip := PowerStripVisual.at(get_tree(), strip_pos)
	if strip == null:
		return Transform3D(Basis(), strip_pos + Vector3.UP * PowerStripVisual.SOCKET_Y)
	var want := strip.plug_at(uid, device)
	for i in PowerStripVisual.SOCKETS.size():
		var spot := strip.plug_at(uid + i, device)
		if _is_free(uid, spot.origin):
			return spot
	return want


func _is_free(uid: int, socket: Vector3) -> bool:
	var cords: RackCords = world.get("cords") if world else null
	return not takes(socket, uid) and not (cords and cords.takes(socket))


## Steckt an dieser Stelle der Welt schon ein Gerät (außer `but`)?
func takes(socket: Vector3, but := 0) -> bool:
	for other: int in _cables:
		if other != but and socket.distance_to(_cables[other].to) < SOCKET_NEAR:
			return true
	return false
