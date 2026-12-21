class_name GarageDevices
extends Node
## Ventilatoren und Klimageräte als Gegenstände: Wer eins aufstellt (aufrecht, still,
## nicht getragen) und eine Steckdosenleiste in Reichweite hat, steckt es ein.
## Meldet das der Simulation (Kühlung, Stromkreis) und zeigt Kabel und Rotor.
## Die Simulation ändert nur der Host; Gäste berechnen den Stromkreis nur für Kabel und Klick.

const TICK := 0.5

var world: Node
var _timer := 0.0
var _cables := {}            ## uid → {"cord", "plug": MeshInstance3D, "from", "to": Vector3}
var _plugged := {}           ## uid → Stromkreis (für den Klick beim Einstecken)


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
				sim.add_device(uid, (p.data as DeviceData).device_kind, -1, site)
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


func _process(delta: float) -> void:
	var sim: GameSim = Game.sim
	if sim == null:
		return
	for uid: int in sim.devices:
		var p: Prop = world.props.get(uid)
		if p == null or not is_instance_valid(p) or p.visual == null:
			continue
		var on := bool(sim.devices[uid].powered)
		var blades := p.visual.get_node_or_null("Head/Blades") as Node3D
		if blades and on:
			blades.rotate_z(delta * 16.0)
		var led := p.visual.get_node_or_null("Led") as MeshInstance3D
		if led:
			led.visible = on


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
	for other: int in _cables:
		if other != uid and socket.distance_to(_cables[other].to) < 0.03:
			return false
	return true
