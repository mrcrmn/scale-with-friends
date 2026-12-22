class_name RackTop
extends Node3D
## Netzwerktechnik oben auf dem Rack, wächst mit der Belegung: erst ein Heimrouter, dann ein Aufsatz mit
## Switch, Patchfeld und zweitem Switch. Reine Optik ohne Kollision; alle 42 HE bleiben frei.
## Was zu sehen ist, folgt nur aus Standort und Belegung, also auf Host und Gast gleich.
## Modelle: assets/models/servers.glb (tools/blender/build_servers.py), Maße dort wie hier.

const FILE := "servers.glb"
const FRONT := 0.46                      ## Vorderkante des Aufsatzes (Rack-Koordinaten)
const LOW := 0.022                       ## Unterkante des ersten Einschubs über dem Rackdach
const UNITS := 3
const ROUTER_AT := Vector3(0.06, 0.0, 0.34)
const SIGHT := 26.0                      ## ab hier unsichtbar (m)
const SIGHT_SMALL := 12.0                ## Kabel und Leuchten
const SMALL: Array[StringName] = [&"PatchCords", &"SwitchLedsA", &"SwitchLedsB", &"RouterLeds"]
const CHECK := 0.25                      ## so oft wird nach Strom gefragt (s)

var rack: Rack
var stage := -1
## Leuchten: {"node", "phase", "rate"}
var _leds: Array[Dictionary] = []
var _t := 0.0
var _check := 0.0
var _on := false


func _init(owner_rack: Rack) -> void:
	name = "Aufsatz"
	rack = owner_rack
	position.y = Rack.HEIGHT


func _ready() -> void:
	rack.model.changed.connect(refresh)
	refresh()


## Ausbaustufe: 0 nichts, 1 Heimrouter, 2 Aufsatz mit Switch, 3 dazu Patchfeld, 4 zweiter Switch.
static func stage_of(servers: int, gpus: int, big_site: bool) -> int:
	if servers <= 0:
		return 0
	if servers >= 6 or gpus >= 16:
		return 4
	if servers >= 3 or gpus >= 8:
		return 3
	return 2 if big_site or servers >= 2 or gpus >= 4 else 1


## Belegung der drei Einschübe von unten nach oben.
static func panels(for_stage: int) -> Array[StringName]:
	match for_stage:
		2: return [&"BlankPanelNote", &"RackSwitch", &"BlankPanel"]
		3: return [&"BlankPanelNote", &"RackSwitch", &"PatchPanel"]
		4: return [&"RackSwitch", &"RackSwitch", &"PatchPanel"]
	return []


## Mitte eines Einschubs an der Vorderkante, in Koordinaten dieses Knotens.
static func slot_at(i: int) -> Vector3:
	return Vector3(0, LOW + (i + 0.5) * RackModel.UNIT_HEIGHT, FRONT)


func refresh() -> void:
	var gpus := 0
	for uid: int in rack.model.devices:
		gpus += (rack.model.devices[uid].gpus as Array).size()
	var now := stage_of(rack.model.devices.size(), gpus, rack.site == Hall.SITE)
	if now == stage:
		return
	stage = now
	for c in get_children():
		remove_child(c)   # sofort weg, damit die neuen Teile ihre Namen behalten
		c.queue_free()
	_leds.clear()
	if stage == 1:
		_add(&"HomeRouter", ROUTER_AT)
	elif stage > 1:
		_add(&"RackCrown", Vector3(0, 0, FRONT))
		_add(&"CrownLoomHall" if rack.site == Hall.SITE else &"CrownLoom", Vector3(0, 0, FRONT))
		var parts := panels(stage)
		for i in parts.size():
			_add(parts[i], slot_at(i))
		if &"PatchPanel" in parts:
			_add(&"PatchCords", slot_at(UNITS - 1))
	_check = 0.0


func _add(model: StringName, at: Vector3) -> void:
	var v := ModelShelf.take(FILE, model)
	v.position = at
	add_child(v)
	for mi in ModelLib.meshes(v):
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF   # Blinken würde sonst jedes Mal Schatten neu zeichnen
		mi.visibility_range_end = SIGHT_SMALL if StringName(mi.name) in SMALL else SIGHT
	for led: MeshInstance3D in v.find_children("*Leds*", "MeshInstance3D", true, false):
		# Feste Phasen: Host und Gast sehen dasselbe Blinken
		_leds.append({"node": led, "phase": fmod(_leds.size() * 0.37 + rack.rack_id * 0.21, 1.0), "rate": 1.7 + 0.6 * _leds.size()})
		led.visible = false


## Blinken nur mit Strom, mit der Auslastung schneller.
func _process(delta: float) -> void:
	if _leds.is_empty() or Game.sim == null:
		return
	_t += delta
	_check -= delta
	if _check <= 0.0:
		_check = CHECK
		_on = false
		for uid: int in rack.model.devices:
			_on = _on or bool((Game.sim.pool.servers.get(uid, {}) as Dictionary).get("powered", false))
	var util := Game.sim.pool.utilization
	for l: Dictionary in _leds:
		(l.node as MeshInstance3D).visible = _on and fmod(_t * float(l.rate) * (1.0 + util * 3.0) + float(l.phase), 1.0) < 0.72
