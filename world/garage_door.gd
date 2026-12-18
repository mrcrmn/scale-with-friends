class_name GarageDoor
extends Node3D
## Rolltor der Garage: Lamellenpanel rollt unter die Decke. Zu = wärmer drinnen
## (Kühlung in der Simulation), offen = Durchgang. Schalter innen neben der Öffnung,
## das geschlossene Tor selbst lässt sich auch mit E öffnen. Der Host entscheidet.

const SPEED := 0.55          ## Anteil pro Sekunde

## Standort, dessen Kühlung das Tor beeinflusst; ungemietete Standorte bleiben zu
var site := &"garage"
var width := 3.4
var height := 2.3            ## lichte Höhe der Öffnung
var open := true
var _amount := 0.0           ## 0 = offen (aufgerollt), 1 = ganz zu
var _panel: Node3D
var _collider: CollisionShape3D
var _switch_led: MeshInstance3D


func setup(w: float, h: float) -> GarageDoor:
	width = w
	height = h
	return self


func _ready() -> void:
	name = "GarageDoor"
	# Rolle unter der Decke
	add_child(Shapes.at(Shapes.box(Vector3(width - 0.1, 0.34, 0.34), Palette.WHITE, 0.15), Vector3(0, height + 0.3, -0.25)))
	# Panel hängt an der Rolle und wird in der Höhe skaliert
	_panel = Node3D.new()
	_panel.position = Vector3(0, height, -0.1)
	add_child(_panel)
	var slats := Node3D.new()
	slats.position = Vector3(0, -height * 0.5, 0)
	_panel.add_child(slats)
	slats.add_child(Shapes.box(Vector3(width - 0.1, height, 0.05), Color("e8edf2"), 0.015))
	for i in 9:
		slats.add_child(Shapes.at(Shapes.box(Vector3(width - 0.14, 0.02, 0.06), Color("cfd8e2"), 0.006), Vector3(0, -height * 0.5 + (i + 0.5) * height / 9.0, 0)))
	slats.add_child(Shapes.at(Shapes.box(Vector3(0.4, 0.05, 0.08), Palette.RACK_RAIL, 0.02), Vector3(0, -height * 0.5 + 0.12, 0.03)))
	var body := StaticBody3D.new()
	body.name = "DoorBody"
	_collider = CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(width - 0.1, height, 0.12)
	_collider.shape = shape
	_collider.position = Vector3(0, height * 0.5, -0.1)
	body.add_child(_collider)
	add_child(body)
	# Wandschalter innen rechts neben der Öffnung
	var sw := Vector3(width * 0.5 + 0.35, 1.25, -0.03)
	add_child(Shapes.at(Shapes.box(Vector3(0.12, 0.2, 0.04), Palette.WHITE, 0.02), sw))
	add_child(Shapes.at(Shapes.box(Vector3(0.05, 0.05, 0.03), Palette.SHOP, 0.012), sw + Vector3(0, 0.04, -0.02)))
	_switch_led = Shapes.sphere(0.01, Palette.LED_GREEN, 2.5)
	_switch_led.position = sw + Vector3(0, -0.06, -0.022)
	add_child(_switch_led)
	var sw_body := StaticBody3D.new()
	var sc := CollisionShape3D.new()
	var ss := BoxShape3D.new()
	ss.size = Vector3(0.2, 0.28, 0.1)
	sc.shape = ss
	sc.position = sw
	sw_body.add_child(sc)
	add_child(sw_body)
	_amount = 0.0 if open else 1.0
	_apply()


## Weltposition des Wandschalters (für die Zielführung).
func switch_position() -> Vector3:
	return to_global(Vector3(width * 0.5 + 0.35, 1.25, -0.03))


## Ein Standort, der (noch) nicht gemietet ist, bleibt abgeschlossen.
func locked() -> bool:
	return Game.sim != null and Game.sim.sites.has_site(site) and not Game.sim.sites.is_rented(site)


func interaction_prompt(_blob: Node) -> String:
	if locked():
		return tr("Locked · rent it in the Property app")
	if site == &"garage":
		return tr("E: Close garage door") if open else tr("E: Open garage door")
	return tr("E: Close hall door") if open else tr("E: Open hall door")


func interact(_blob: Node) -> void:
	if locked():
		return
	var w := get_tree().get_first_node_in_group("world")
	if w and w.get("sync"):
		w.sync.request_door(not open, site)


## Vom Host bestätigt (auf allen Rechnern).
func set_open(v: bool, instant := false) -> void:
	if v != open and not instant:
		Sfx.play("whoosh", global_position + Vector3.UP * 1.5, -6.0, 0.6)
	open = v
	if Game.sim:
		Game.sim.set_door(open, site)
	if instant:
		_amount = 0.0 if open else 1.0
		_apply()


func _process(delta: float) -> void:
	var target := 0.0 if open else 1.0
	if is_equal_approx(_amount, target):
		return
	_amount = move_toward(_amount, target, delta * SPEED)
	_apply()


func _apply() -> void:
	_panel.scale = Vector3(1, maxf(_amount, 0.02), 1)
	_panel.visible = _amount > 0.03
	# Erst als Hindernis, wenn das Tor ein gutes Stück unten ist
	_collider.disabled = _amount < 0.6
	_switch_led.material_override = Palette.mat(Palette.LED_GREEN if open else Palette.LED_YELLOW, 2.5)
