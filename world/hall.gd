class_name Hall
extends Node3D
## Gewerbehalle im Gewerbegebiet, Nordseite der Main Street: großer Raum mit vier Racks an der
## Rückwand, sechs Stromkreisen, eigenem Sicherungskasten und breitem Rolltor nach +Z.
## Bis sie gemietet ist, bleibt das Tor zu und ein „To let“-Schild steht davor.
## Ursprung = Mitte des Hallenbodens.

const SITE := &"hall"
const ORIGIN := TownPlan.HALL               ## Lage in der Welt
## Hier stellt der Kurier Pakete für die Halle ab (lokal, neben dem Tor im Hof)
const PARCEL_SPOT := Vector3(4.2, 0.35, 8.2)
const INNER := Vector3(16.0, 5.0, 12.0)     ## lichte Maße
const WALL := 0.25
const DOOR_WIDTH := 5.0
const DOOR_HEIGHT := 4.0
const RACKS := 4
const RACK_X := [-3.6, -1.2, 1.2, 3.6]
const WALL_COLOR := Color("d5dde4")
const RIB_COLOR := Color("bcc7d1")
const FLOOR_COLOR := Color("c3c6c8")

var racks: Array[Rack] = []
var door: GarageDoor
var breaker: BreakerBox
## Steckdosenleisten wie in der Garage: {"pos" (lokal), "circuit", "site", "led", "on"}
var strips: Array[Dictionary] = []
var _lights: Array[OmniLight3D] = []
var _flicker := 0.0
var _to_let: Node3D
var _rented := false


func _ready() -> void:
	name = "Halle"
	position = ORIGIN
	_build_shell()
	_build_lights()
	_build_inside()
	_build_lot()
	for i in RACKS:
		var r := Rack.new()
		r.name = "HallRack%d" % (i + 1)
		r.rack_id = 2 + i
		r.site = SITE
		r.circuit = i
		r.position = Vector3(RACK_X[i], 0.0, -INNER.z * 0.5 + Rack.DEPTH * 0.5 + 0.4)
		add_child(r)
		racks.append(r)
	_set_rented(_is_rented(), true)


## Gehört eine Weltposition zur Halle oder ihrem Hof (Asphalt für die Reifen)?
static func is_paved(pos: Vector3) -> bool:
	var hx := INNER.x * 0.5 + WALL + 1.5
	return absf(pos.x - ORIGIN.x) < hx and pos.z > ORIGIN.z - INNER.z * 0.5 - WALL and pos.z < Street.Z


func _build_shell() -> void:
	var hx := INNER.x * 0.5
	var hz := INNER.z * 0.5
	var h := INNER.y
	add_child(Shapes.at(Shapes.box(Vector3(INNER.x + WALL * 2.0, 0.02, INNER.z + WALL * 2.0), FLOOR_COLOR, 0.005), Vector3(0, 0.0, 0)))
	# Gelbe Bodenmarkierung: Gang vor den Racks
	for z: float in [-hz + 1.6, -hz + 2.9]:
		add_child(Shapes.at(Shapes.box(Vector3(10.0, 0.006, 0.1), Palette.LED_YELLOW, 0.002), Vector3(0, 0.012, z)))
	Shapes.static_box(self, Vector3(INNER.x + WALL * 2.0, h, WALL), Vector3(0, h * 0.5, -hz - WALL * 0.5), WALL_COLOR, 0.06)
	for s: float in [-1.0, 1.0]:
		Shapes.static_box(self, Vector3(WALL, h, INNER.z), Vector3(s * (hx + WALL * 0.5), h * 0.5, 0), WALL_COLOR, 0.06)
	var side := (INNER.x + WALL * 2.0 - DOOR_WIDTH) * 0.5
	for s: float in [-1.0, 1.0]:
		Shapes.static_box(self, Vector3(side, h, WALL), Vector3(s * (DOOR_WIDTH * 0.5 + side * 0.5), h * 0.5, hz + WALL * 0.5), WALL_COLOR, 0.06)
	Shapes.static_box(self, Vector3(DOOR_WIDTH, h - DOOR_HEIGHT, WALL), Vector3(0, h - (h - DOOR_HEIGHT) * 0.5, hz + WALL * 0.5), WALL_COLOR, 0.06)
	# Trapezblech-Optik: senkrechte Rippen auf Front und Seiten
	var x := -hx
	while x <= hx + 0.01:
		if absf(x) > DOOR_WIDTH * 0.5 + 0.2:
			add_child(Shapes.at(Shapes.box(Vector3(0.08, h - 0.1, 0.05), RIB_COLOR, 0.02), Vector3(x, h * 0.5, hz + WALL + 0.02)))
		add_child(Shapes.at(Shapes.box(Vector3(0.08, h - 0.1, 0.05), RIB_COLOR, 0.02), Vector3(x, h * 0.5, -hz - WALL - 0.02)))
		x += 1.0
	for s: float in [-1.0, 1.0]:
		var z := -hz
		while z <= hz + 0.01:
			add_child(Shapes.at(Shapes.box(Vector3(0.05, h - 0.1, 0.08), RIB_COLOR, 0.02), Vector3(s * (hx + WALL + 0.02), h * 0.5, z)))
			z += 1.0
	door = GarageDoor.new().setup(DOOR_WIDTH, DOOR_HEIGHT)
	door.site = SITE
	door.open = false
	door.position = Vector3(0, 0, hz)
	add_child(door)
	for s: float in [-1.0, 1.0]:
		add_child(Shapes.at(Shapes.box(Vector3(0.08, DOOR_HEIGHT + 0.2, 0.08), Palette.RACK_RAIL, 0.02), Vector3(s * (DOOR_WIDTH * 0.5 - 0.05), (DOOR_HEIGHT + 0.2) * 0.5, hz - 0.1)))
	var roof := Shapes.static_box(self, Vector3(INNER.x + 1.0, 0.3, INNER.z + 1.0), Vector3(0, h + 0.15, 0), Palette.ROOF, 0.1)
	roof.name = "Dach"
	add_child(Shapes.at(Shapes.box(Vector3(INNER.x, 0.03, INNER.z), Color("eef1f4"), 0.01), Vector3(0, h - 0.015, 0)))
	# Schild über dem Tor
	# Schildtafel mit dunkler Schrift, damit sie vor der hellen Wand lesbar bleibt
	add_child(Shapes.at(Shapes.box(Vector3(5.6, 0.62, 0.06), Palette.CREAM, 0.04), Vector3(0, DOOR_HEIGHT + 0.5, hz + WALL + 0.04)))
	var sign := Shapes.label(tr("UNIT 7 · BUSINESS PARK"), 96, Palette.INK)
	sign.outline_size = 0
	sign.position = Vector3(0, DOOR_HEIGHT + 0.5, hz + WALL + 0.08)
	add_child(sign)


func _build_lights() -> void:
	for x: float in [-5.0, 0.0, 5.0]:
		var p := Vector3(x, INNER.y - 0.35, -0.5)
		# Hallenstrahler: flache Scheibe am Seil
		add_child(Shapes.at(Shapes.cylinder(0.015, 0.3, Palette.INK), p + Vector3(0, 0.2, 0)))
		var lamp := Shapes.cylinder(0.35, 0.12, Color("fff4d6"))
		lamp.material_override = Palette.mat(Color("fff4d6"), 3.0)
		lamp.position = p
		add_child(lamp)
		var light := OmniLight3D.new()
		light.position = p + Vector3.DOWN * 0.3
		light.light_color = Color("ffeccc")
		light.light_energy = 2.2
		light.omni_range = 11.0
		light.omni_attenuation = 0.8
		light.shadow_enabled = true
		add_child(light)
		_lights.append(light)


func _build_inside() -> void:
	var hx := INNER.x * 0.5
	var hz := INNER.z * 0.5
	# Kabeltrasse über den Racks
	add_child(Shapes.at(Shapes.box(Vector3(9.0, 0.06, 0.4), Palette.RACK_RAIL, 0.02), Vector3(0, 2.45, -hz + 0.6)))
	for x: float in [-4.4, 0.0, 4.4]:
		add_child(Shapes.at(Shapes.cylinder(0.015, INNER.y - 2.45, Palette.RACK_RAIL), Vector3(x, 2.45 + (INNER.y - 2.45) * 0.5, -hz + 0.6)))
	# Je Rack eine Leiste rechts daneben, dazu zwei freie Kreise an den Seitenwänden
	for i in RACKS:
		strips.append(Garage.build_strip(self, Vector3(RACK_X[i] + 0.75, 0.03, -hz + 0.45), i, 0.0, SITE))
	strips.append(Garage.build_strip(self, Vector3(-hx + 0.3, 0.03, 1.5), 4, PI * 0.5, SITE))
	strips.append(Garage.build_strip(self, Vector3(hx - 0.3, 0.03, 1.5), 5, -PI * 0.5, SITE))
	# Sicherungskasten rechts neben dem Tor (innen)
	breaker = BreakerBox.new()
	breaker.site = SITE
	var g: PowerGrid = Game.sim.sites.grid_of(SITE) if Game.sim and Game.sim.sites.has_site(SITE) else null
	breaker.circuits = g.circuits.size() if g else 6
	breaker.position = Vector3(hx - 0.06, 1.5, hz - 1.6)
	breaker.rotation.y = PI * 0.5
	add_child(breaker)
	# Paletten und ein Feuerlöscher: die Halle war vorher ein Lager
	for i in 3:
		var at := Vector3(-hx + 1.2, 0.07 + i * 0.14, hz - 2.4)
		Shapes.static_box(self, Vector3(1.2, 0.12, 0.8), at, Palette.WOOD, 0.02, Vector3(0, i * 0.08, 0))
	Shapes.static_box(self, Vector3(0.6, 0.5, 0.5), Vector3(-hx + 1.1, 0.67, hz - 2.4), Palette.CARDBOARD, 0.04)
	add_child(Shapes.at(Shapes.cylinder(0.09, 0.45, Palette.LED_RED), Vector3(-hx + 0.2, 0.8, -1.0)))
	add_child(Shapes.at(Shapes.box(Vector3(0.02, 0.3, 0.3), Palette.WHITE, 0.01), Vector3(-hx + 0.02, 1.3, -1.0)))
	# Klebezettel des Vormieters an der Wand
	var note := Shapes.label(tr("Previous tenant:\n\"Grid is fine,\njust don't run\nthe kettle\""), 26, Palette.INK)
	note.outline_size = 0
	note.pixel_size = 0.0014
	note.double_sided = false
	note.position = Vector3(hx - 0.04, 1.75, hz - 1.6)
	note.rotation.y = -PI * 0.5
	add_child(note)
	add_child(Shapes.at(Shapes.box(Vector3(0.006, 0.18, 0.3), Color("fff07a"), 0.003), Vector3(hx - 0.03, 1.75, hz - 1.6)))


func _build_lot() -> void:
	var hz := INNER.z * 0.5
	var front := hz + WALL
	var depth := Street.Z - Street.WIDTH * 0.5 - ORIGIN.z - front
	add_child(Shapes.at(Shapes.box(Vector3(INNER.x + WALL * 2.0 + 3.0, 0.02, depth), Palette.ROAD, 0.005), Vector3(0, 0.004, front + depth * 0.5)))
	# Parkbuchten neben der Zufahrt
	for x: float in [-7.5, -5.0, 5.0, 7.5]:
		add_child(Shapes.at(Shapes.box(Vector3(0.1, 0.006, 3.5), Palette.ROAD_LINE, 0.002), Vector3(x, 0.012, front + 2.2)))
	# „Zu vermieten“-Schild am Hof, verschwindet nach dem Mieten
	_to_let = Node3D.new()
	_to_let.position = Vector3(5.5, 0, front + depth - 1.2)
	add_child(_to_let)
	_to_let.add_child(Shapes.at(Shapes.box(Vector3(0.08, 1.6, 0.08), Palette.WOOD, 0.02), Vector3(0, 0.8, 0)))
	_to_let.add_child(Shapes.at(Shapes.box(Vector3(1.5, 0.9, 0.06), Palette.WHITE, 0.03), Vector3(0, 1.9, 0)))
	_to_let.add_child(Shapes.at(Shapes.box(Vector3(1.5, 0.22, 0.07), Palette.SHOP, 0.03), Vector3(0, 2.25, 0)))
	var head := Shapes.label(tr("TO LET"), 64, Color("c2453f"))
	head.outline_size = 0
	head.position = Vector3(0, 1.98, 0.05)
	_to_let.add_child(head)
	var sub := Shapes.label(tr("Rentwise Realty\n\"Grid-ready!\"*"), 28, Palette.INK)
	sub.outline_size = 0
	sub.position = Vector3(0, 1.68, 0.05)
	_to_let.add_child(sub)


## Strom- und Leistenzustand aus der Simulation; vor dem Mieten ist alles dunkel.
func _is_rented() -> bool:
	return Game.sim != null and Game.sim.sites.is_rented(SITE)


func _set_rented(v: bool, force := false) -> void:
	if v == _rented and not force:
		return
	_rented = v
	if _to_let:
		_to_let.visible = not v
	for l in _lights:
		l.visible = v
	if not v:
		for s: Dictionary in strips:
			s.on = false
			(s.led as MeshInstance3D).material_override = Palette.mat(Palette.RACK_RAIL)


## Leisten in Weltkoordinaten für PowerStrips.nearest.
func strips_global() -> Array:
	return Garage.strips_to_global(self, strips)


## Sicherung geflogen: Licht flackert kurz.
func flicker(seconds := 0.9) -> void:
	_flicker = seconds


func _process(delta: float) -> void:
	_set_rented(_is_rented())
	if not _rented:
		return
	if _flicker > 0.0:
		_flicker -= delta
		for l in _lights:
			l.light_energy = 2.2 if _flicker <= 0.0 else (randf_range(0.0, 2.4) if randf() < 0.5 else 0.2)
	if Game.sim:
		Garage.update_strips(strips, Game.sim.sites.grid_of(SITE))
