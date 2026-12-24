class_name GarageDoor
extends Node3D
## Sektionaltor von Garage und Halle: Die Sektionen fahren an Schienen unter die Decke (DoorTrack).
## Zu = wärmer drinnen (Kühlung in der Simulation), offen = Durchgang. Schalter innen neben der
## Öffnung, das geschlossene Tor selbst lässt sich auch mit E öffnen. Der Host entscheidet.
## Modell: tools/blender/build_door.py, je ein Satz Teile für Garage und Halle.

const FILE := "door.glb"
const SPEED := 0.55          ## Anteil pro Sekunde
const GLAZED := 3            ## Sektion mit Fenstern, von unten gezählt

## Standort, dessen Kühlung das Tor beeinflusst; ungemietete Standorte bleiben zu
var site := &"garage"
var width := 3.4
var height := 2.3            ## lichte Höhe der Öffnung
var open := true
var _amount := 0.0           ## 0 = offen (unter der Decke), 1 = ganz zu
var _track: DoorTrack
var _sections: Array[MeshInstance3D] = []
var _section_height := 0.47
var _collider: CollisionShape3D
var _switch_led: MeshInstance3D


func setup(w: float, h: float) -> GarageDoor:
	width = w
	height = h
	return self


func _ready() -> void:
	name = "GarageDoor"
	_track = DoorTrack.new(height)
	_build_leaf()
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


## Schienen, Schalter und Sektionen aus dem Modell; welcher Satz passt, sagt die Breite.
func _build_leaf() -> void:
	var model := ModelLib.scene(FILE)
	if model == null:
		return
	var kind := "Hall" if width > 4.0 else "Garage"
	_section_height = 0.505 if width > 4.0 else 0.47
	_take(model, kind + "Track")
	_take(model, "Switch").position = Vector3(width * 0.5 + 0.35, 1.25, -0.03)
	var plain := _take(model, kind + "Section")
	var glazed := _take(model, kind + "Glazed")
	for i in roundi(height / _section_height):
		var leaf := glazed if i == GLAZED else plain
		if i > 0 and leaf == plain:
			leaf = plain.duplicate() as MeshInstance3D
			add_child(leaf)
		_sections.append(leaf)
	var lip := _take(model, kind + "Bottom")
	remove_child(lip)
	_sections[0].add_child(lip)
	model.free()
	for leaf in _sections:
		ShadeNet.fuse(leaf)


## Holt ein Teil aus dem Modell zu diesem Knoten.
func _take(model: Node3D, part: String) -> MeshInstance3D:
	var mi := model.find_child(part, true, false) as MeshInstance3D
	mi.owner = null
	mi.get_parent().remove_child(mi)
	add_child(mi)
	return mi


## Weltposition des Wandschalters (für die Zielführung).
func switch_position() -> Vector3:
	return to_global(Vector3(width * 0.5 + 0.35, 1.25, -0.03))


## Ganz unten: Man sieht nur noch durch die Fenster hinaus (MirrorRoom).
func is_shut() -> bool:
	return _amount >= 1.0


## Fenster des geschlossenen Tors, in Koordinaten der Garage.
func panes() -> AABB:
	return transform * AABB(Vector3(-width * 0.5, _section_height * GLAZED, -0.1), Vector3(width, _section_height, 0.2))


## Ein Standort, der (noch) nicht gemietet ist, bleibt abgeschlossen.
func locked() -> bool:
	return Game.sim != null and Game.sim.sites.has_site(site) and not Game.sim.sites.is_rented(site)


func interaction_prompt(_blob: Node) -> String:
	if locked():
		return tr("Locked · rent it in the Property app") if site != Datacenter.SITE else tr("Under construction")
	if site == &"garage":
		return tr("E: Close garage door") if open else tr("E: Open garage door")
	if site == Datacenter.SITE:
		return tr("E: Close data center gate") if open else tr("E: Open data center gate")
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
		Sfx.play("door_roll", global_position + Vector3.UP * 1.5, -2.0)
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
	var lift := (1.0 - _amount) * _track.travel()
	for i in _sections.size():
		_sections[i].transform = _track.pose(lift + i * _section_height, _section_height)
	# Erst als Hindernis, wenn das Tor ein gutes Stück unten ist
	_collider.disabled = _amount < 0.6
	_switch_led.material_override = Palette.mat(Palette.LED_GREEN if open else Palette.LED_YELLOW, 2.5)
