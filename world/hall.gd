class_name Hall
extends Node3D
## Gewerbehalle im Gewerbegebiet, Nordseite der Main Street: großer Raum mit vier Racks an der
## Rückwand, sechs Stromkreisen, eigenem Sicherungskasten und breitem Rolltor nach +Z.
## Bis sie gemietet ist, bleibt das Tor zu und ein „To let“-Schild steht davor.
## Ursprung = Mitte des Hallenbodens. Das Aussehen kommt aus tools/blender/build_hall.py;
## Kollisionen, Lichter und übersetzbare Texte stehen hier.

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
const LAMP := 1.5
const WALL_COLOR := Color("d5dde4")
const FLOOR_COLOR := Color("c3c6c8")
const FILE := "hall.glb"
## Fahrbares Whiteboard hinter den ersten Schreibtischen (Mitte der Malfläche), aufgestellt von BoardSync;
## zu sehen ist es erst nach dem Einzug (HallDecor)
const BOARD := Transform3D(Basis(), Vector3(-5.05, 0.012 + Whiteboard.ROLL_Y, 2.55))

var racks: Array[Rack] = []
var turnkey := TurnkeyRow.new()     ## Stellplätze für fertige Racks entlang der Gasse
var door: GarageDoor
var breaker: BreakerBox
var laptop: Laptop                  ## auf dem Schreibtisch, erscheint mit ihm (HallDecor)
## Steckdosenleisten wie in der Garage: {"pos" (lokal), "circuit", "site", "led", "on"}
var strips: Array[Dictionary] = []
var _lights: Array[OmniLight3D] = []
var _flicker := 0.0
var _to_let: Node3D
var _model: Node3D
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
	add_child(turnkey)
	laptop = Laptop.new()
	laptop.site = SITE
	laptop.transform = HallPlan.LAPTOP
	add_child(laptop)
	laptop.set_shown(false)
	_set_rented(_is_rented(), true)


func _build_shell() -> void:
	var hx := INNER.x * 0.5
	var hz := INNER.z * 0.5
	var h := INNER.y
	_model = ModelLib.scene(FILE)
	add_child(_model)
	# Binder und Schirme hängen direkt an den Lichtern: Ihre Schatten wären nur zackige Flecken an der Decke
	for part: String in ["Steel", "Lamps"]:
		(_model.find_child(part, true, false) as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	Garage.solid(self, Vector3(INNER.x + WALL * 2.0, h, WALL), Vector3(0, h * 0.5, -hz - WALL * 0.5))
	for s: float in [-1.0, 1.0]:
		Garage.solid(self, Vector3(WALL, h, INNER.z), Vector3(s * (hx + WALL * 0.5), h * 0.5, 0))
	var side := (INNER.x + WALL * 2.0 - DOOR_WIDTH) * 0.5
	for s: float in [-1.0, 1.0]:
		Garage.solid(self, Vector3(side, h, WALL), Vector3(s * (DOOR_WIDTH * 0.5 + side * 0.5), h * 0.5, hz + WALL * 0.5))
	Garage.solid(self, Vector3(DOOR_WIDTH, h - DOOR_HEIGHT, WALL), Vector3(0, h - (h - DOOR_HEIGHT) * 0.5, hz + WALL * 0.5))
	door = GarageDoor.new().setup(DOOR_WIDTH, DOOR_HEIGHT)
	door.site = SITE
	door.open = false
	door.position = Vector3(0, 0, hz)
	add_child(door)
	var roof := Garage.solid(self, Vector3(INNER.x + 1.0, 0.3, INNER.z + 1.0), Vector3(0, h + 0.15, 0))
	roof.name = "Dach"
	# Dunkle Schrift auf der hellen Tafel über dem Tor
	var sign := Shapes.label(tr("UNIT 7 · BUSINESS PARK"), 96, Palette.INK)
	sign.outline_size = 0
	sign.double_sided = false
	sign.position = Vector3(0, DOOR_HEIGHT + 0.5, hz + WALL + 0.14)
	add_child(sign)
	# Licht der drei Schwanenhals-Strahler darüber (Gläser im Modell, build_hall.py)
	var beams := SignLamps.new(PackedVector3Array([Vector3(-1.8, 0.88, 0.45), Vector3(0, 0.88, 0.45), Vector3(1.8, 0.88, 0.45)]), 0.5)
	beams.position = Vector3(0, DOOR_HEIGHT, hz + WALL + 0.1)
	add_child(beams)


func _build_lights() -> void:
	RoomLight.add(self, INNER + Vector3(0.1, 0.1, 0.1), Vector3(0, INNER.y * 0.5, 0))
	for x: float in [-5.0, 0.0, 5.0]:
		var p := Vector3(x, INNER.y - 0.35, -0.5)
		var light := OmniLight3D.new()
		light.position = p + Vector3.DOWN * 0.3
		light.light_color = Color("ffeccc")
		light.light_energy = LAMP
		light.omni_range = 11.0
		light.omni_attenuation = 0.8
		light.shadow_enabled = true
		add_child(light)
		_lights.append(light)


func _build_inside() -> void:
	var hx := INNER.x * 0.5
	var hz := INNER.z * 0.5
	# Je Rack eine Leiste rechts daneben, dazu zwei freie Kreise an den Seitenwänden
	for i in RACKS:
		strips.append(Garage.build_strip(self, Vector3(RACK_X[i] + 0.75, 0.03, -hz + 0.45), i, 0.0, SITE))
	strips.append(Garage.build_strip(self, Vector3(-hx + 0.3, 0.03, 1.5), 4, PI * 0.5, SITE))
	strips.append(Garage.build_strip(self, Vector3(hx - 0.3, 0.03, 1.5), 5, -PI * 0.5, SITE))
	# Sicherungskasten rechts neben dem Tor (innen)
	breaker = BreakerBox.new()
	breaker.site = SITE
	var g: PowerGrid = Game.sim.sites.grid_of(SITE) if Game.sim and Game.sim.sites.has_site(SITE) else null
	breaker.circuits = g.sockets() if g else 6   # die Abgänge der Stromschiene haben keinen eigenen Hebel
	breaker.position = Vector3(hx - 0.06, 1.5, hz - 1.6)
	breaker.rotation.y = PI * 0.5
	add_child(breaker)
	# Palettenstapel mit Karton: die Halle war vorher ein Lager
	for i in 3:
		var at := Vector3(-hx + 1.2, 0.07 + i * 0.14, hz - 2.4)
		Garage.solid(self, Vector3(1.2, 0.12, 0.8), at, Vector3(0, i * 0.08, 0))
	Garage.solid(self, Vector3(0.6, 0.5, 0.5), Vector3(-hx + 1.1, 0.67, hz - 2.4))
	# Klebezettel des Vormieters neben dem Sicherungskasten
	var note := Shapes.label(tr("Previous tenant:\n\"Grid is fine,\njust don't run\nthe kettle\""), 26, Palette.INK)
	note.outline_size = 0
	note.pixel_size = 0.0013
	note.double_sided = false
	note.position = Vector3(hx - 0.013, 1.675, hz - 2.42)
	note.rotation.y = -PI * 0.5
	add_child(note)


func _build_lot() -> void:
	var hz := INNER.z * 0.5
	var front := hz + WALL
	var depth := Street.Z - Street.WIDTH * 0.5 - ORIGIN.z - front
	# „Zu vermieten“-Schild am Hof, verschwindet nach dem Mieten
	_to_let = Node3D.new()
	_to_let.position = Vector3(5.5, 0, front + depth - 1.2)
	add_child(_to_let)
	_model.find_child("ToLet", true, false).reparent(_to_let, false)
	var head := Shapes.label(tr("TO LET"), 64, Color("c2453f"))
	head.outline_size = 0
	head.double_sided = false
	head.position = Vector3(0, 1.965, 0.045)
	_to_let.add_child(head)
	var sub := Shapes.label(tr("Rentwise Realty\n\"Grid-ready!\"*"), 28, Palette.INK)
	sub.outline_size = 0
	sub.double_sided = false
	sub.position = Vector3(0, 1.665, 0.045)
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


## Blitz in der Nähe: Die Spannung sackt kurz ab (WeatherView). share = Anteil der Helligkeit.
func dim(share: float) -> void:
	for l in _lights:
		l.light_energy = LAMP * share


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
			l.light_energy = LAMP if _flicker <= 0.0 else (randf_range(0.0, 2.4) if randf() < 0.5 else 0.2)
	if Game.sim:
		Garage.update_strips(strips, Game.sim.sites.grid_of(SITE))
