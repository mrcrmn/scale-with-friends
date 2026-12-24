class_name BreakerBox
extends Node3D
## Sicherungskasten an der Wand: Hauptsicherung und ein Hebel je Stromkreis des Standorts.
## Leuchten zeigen den Zustand aus der Simulation, E schaltet geflogene Sicherungen
## wieder ein. Vorderseite zeigt nach −Z (im Raum drehen).
## Aussehen: Scheiben aus assets/models/power.glb (tools/blender/build_power.py), je Stromkreis ein Feld.

const MODELS := "power.glb"
const PITCH := 0.09          ## Abstand der Hebel, Breite eines Felds im Modell
const LEVER_ON := 0.55       ## Hebel zeigt nach oben (rad), geflogen genauso weit nach unten

## Standort (Garage, Halle …) und Zahl seiner Stromkreise; vor add_child setzen
var site := &"garage"
var circuits := 3
var size := Vector3(0.42, 0.5, 0.1)

var _leds: Array[MeshInstance3D] = []
var _levers: Array[Node3D] = []
var _state: Array[bool] = []


func _ready() -> void:
	name = "BreakerBox"
	size.x = (circuits + 1) * PITCH + 0.06
	var front := -size.z * 0.5
	_piece(&"BreakerTrim", Vector3.ZERO)
	_piece(&"BreakerEndLeft", Vector3((circuits + 1) * PITCH * 0.5, 0, 0))
	_piece(&"BreakerEndRight", Vector3((circuits + 1) * -PITCH * 0.5, 0, 0))
	# Index 0 = Hauptsicherung, danach die Stromkreise
	var names := ["MAIN"]
	for i in circuits:
		names.append(str(i + 1))
	for i in names.size():
		# Vorderseite zeigt nach −Z: von vorne gesehen liegt +x links, also MAIN ganz links bei +x
		var x := circuits * PITCH * 0.5 - i * PITCH
		_piece(&"BreakerField", Vector3(x, 0, 0))
		var lever := _piece(&"BreakerLever", Vector3(x, -0.02, front - 0.004))
		ItemVisual.tint(lever, Palette.SHOP if i == 0 else Palette.RACK_RAIL)
		lever.rotation.x = LEVER_ON
		_levers.append(lever)
		var led := _piece(&"BreakerLed", Vector3(x, 0.1, front))
		led.material_override = Palette.mat(Palette.LED_GREEN, 2.5)
		_leds.append(led)
		_state.append(true)
		var l := Shapes.label(names[i], 48, Palette.INK)
		l.outline_size = 0
		l.pixel_size = 0.0005 if i == 0 else 0.0008   # „MAIN“ ist breiter als eine Ziffer
		l.position = Vector3(x, 0.15, front - 0.0015)
		l.rotation.y = PI
		l.double_sided = false
		add_child(l)
	var moving: Array[Node] = []
	moving.assign(_levers + _leds)
	ShadeNet.fuse(self, moving)
	var body := StaticBody3D.new()
	var c := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = size + Vector3(0.04, 0.04, 0.06)
	c.shape = s
	body.add_child(c)
	add_child(body)


func _piece(model: StringName, at: Vector3) -> MeshInstance3D:
	var mi := ModelShelf.take(MODELS, model)
	mi.position = at
	add_child(mi)
	return mi


## true = Strom da. Index 0 Haupt, danach je Stromkreis des Standorts.
static func states(sim: GameSim, at := &"garage", n := 3) -> Array[bool]:
	var out: Array[bool] = []
	out.resize(n + 1)
	out.fill(true)
	var g: PowerGrid = sim.sites.grid_of(at) if sim else null
	if g == null:
		return out
	out[0] = not g.main_tripped
	for i in mini(n, g.circuits.size()):
		out[i + 1] = not bool(g.circuits[i].tripped)
	return out


static func any_tripped(sim: GameSim, at := &"garage") -> bool:
	var g: PowerGrid = sim.sites.grid_of(at) if sim else null
	return g != null and BreakerBox.states(sim, at, g.circuits.size()).has(false)


func interaction_prompt(_blob: Node) -> String:
	if BreakerBox.any_tripped(Game.sim, site):
		return tr("E: Reset breakers")
	return tr("Breakers: all on")


func interact(_blob: Node) -> void:
	if not BreakerBox.any_tripped(Game.sim, site):
		return
	var w := get_tree().get_first_node_in_group("world")
	if w and w.get("sync"):
		w.sync.request_breaker_reset(site)


func _process(_delta: float) -> void:
	var st := BreakerBox.states(Game.sim, site, circuits)
	for i in st.size():
		if st[i] == _state[i]:
			continue
		_state[i] = st[i]
		_leds[i].material_override = Palette.mat(Palette.LED_GREEN if st[i] else Palette.LED_RED, 2.5)
		create_tween().tween_property(_levers[i], "rotation:x", LEVER_ON if st[i] else -LEVER_ON, 0.08)
