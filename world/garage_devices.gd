class_name GarageDevices
extends Node
## Ventilatoren und Klimageräte als Gegenstände: Wer eins aufstellt (aufrecht, still,
## nicht getragen) und eine Steckdosenleiste in Reichweite hat, steckt es ein.
## Meldet das der Simulation (Kühlung, Stromkreis) und zeigt Kabel und Rotor.
## Die Simulation ändert nur der Host; Gäste berechnen den Stromkreis nur für Kabel und Klick.

const TICK := 0.5

var world: Node
var _timer := 0.0
var _cables := {}            ## uid → MeshInstance3D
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
			_cables[uid].queue_free()
			_cables.erase(uid)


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


## Dickes schwarzes Kabel vom Gerätefuß zur Leiste.
func _update_cable(uid: int, p: Prop, strip: Dictionary) -> void:
	var cable: MeshInstance3D = _cables.get(uid)
	if strip.is_empty():
		if cable:
			cable.visible = false
		return
	if cable == null:
		cable = Shapes.cylinder(0.012, 1.0, Palette.INK)
		cable.top_level = true
		add_child(cable)
		_cables[uid] = cable
	var to: Vector3 = strip.pos
	var from := p.global_position
	from.y = 0.03
	to.y = 0.03
	var len := from.distance_to(to)
	cable.visible = len > 0.05
	if not cable.visible:
		return
	var dir := (to - from) / len
	var x := dir.cross(Vector3.UP).normalized()
	var z := x.cross(dir)
	cable.global_transform = Transform3D(Basis(x, dir * len, z), (from + to) * 0.5)
