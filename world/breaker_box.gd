class_name BreakerBox
extends Node3D
## Sicherungskasten an der Wand: Hauptsicherung und ein Hebel je Stromkreis des Standorts.
## Leuchten zeigen den Zustand aus der Simulation, E schaltet geflogene Sicherungen
## wieder ein. Vorderseite zeigt nach −Z (im Raum drehen).

const PITCH := 0.09          ## Abstand der Hebel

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
	add_child(Shapes.box(size, Color("dfe3e8"), 0.03))
	add_child(Shapes.at(Shapes.box(Vector3(size.x - 0.06, 0.16, 0.02), Palette.SERVER_FRONT, 0.01), Vector3(0, -0.02, -size.z * 0.5 - 0.005)))
	# Index 0 = Hauptsicherung, danach die Stromkreise
	var names := ["MAIN"]
	for i in circuits:
		names.append(str(i + 1))
	for i in names.size():
		# Vorderseite zeigt nach −Z: von vorne gesehen liegt +x links, also MAIN ganz links bei +x
		var x := circuits * PITCH * 0.5 - i * PITCH
		var lever := Node3D.new()
		lever.position = Vector3(x, -0.02, -size.z * 0.5 - 0.02)
		lever.add_child(Shapes.at(Shapes.box(Vector3(0.03, 0.06, 0.025), Palette.SHOP if i == 0 else Palette.WHITE, 0.008), Vector3(0, 0.025, 0)))
		add_child(lever)
		_levers.append(lever)
		var led := Shapes.sphere(0.012, Palette.LED_GREEN, 2.5)
		led.position = Vector3(x, 0.1, -size.z * 0.5 - 0.008)
		add_child(led)
		_leds.append(led)
		_state.append(true)
		# „MAIN“ ist breiter als der Hebelabstand, daher kleiner
		var l := Shapes.label(names[i], 12 if i == 0 else 22, Palette.INK)
		l.outline_size = 0
		l.position = Vector3(x, 0.15, -size.z * 0.5 - 0.006)
		l.rotation.y = PI
		l.double_sided = false
		add_child(l)
	# Warnaufkleber
	add_child(Shapes.at(Shapes.box(Vector3(0.08, 0.07, 0.004), Palette.LED_YELLOW, 0.004), Vector3(0, -0.18, -size.z * 0.5 - 0.003)))
	var body := StaticBody3D.new()
	var c := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = size + Vector3(0.04, 0.04, 0.06)
	c.shape = s
	body.add_child(c)
	add_child(body)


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
		_levers[i].rotation.x = 0.0 if st[i] else PI * 0.8
