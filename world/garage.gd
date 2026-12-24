class_name Garage
extends Node3D
## Start-Garage: Betonboden, getäfelte Wände, Sektionaltor nach +Z, ein 42-HE-Rack an der Rückwand,
## Werkbank, Whiteboard und viel Garagenkram. Daneben das Wohnhaus Nr. 42 und die Einfahrt.
## Ursprung = Mitte des Garagenbodens. Das Aussehen kommt aus tools/blender/build_garage.py und
## build_interior.py; Kollisionen, Lichter und übersetzbare Texte stehen hier.

const LAMP := 1.25                       ## Helligkeit je Leuchtstoffröhre
const INNER := Vector3(7.0, 2.8, 8.0)    ## lichte Maße
const WALL := 0.2
const DOOR_WIDTH := 3.4
const WALL_COLOR := Color("efe4d6")
const PARCEL_SPOT := Vector3(1.2, 0.0, 5.6) ## hier stellt der Kurier Pakete ab (lokal, vor dem Tor)
const FLOOR_COLOR := Color("cfc8bd")
const SHELL_FILE := "garage.glb"
const INTERIOR_FILE := "interior.glb"
## Klebezettel auf der Pinnwand: Lage der Zettel wie NOTES in build_interior.py (Abstand von der
## Mitte der Werkbank nach -Z, Höhe über dem Boden, Neigung)
const NOTES := [Vector3(0.53, 1.73, 0.06), Vector3(0.78, 1.65, -0.05), Vector3(1.02, 1.74, 0.08)]
const SITE := &"garage"
## Whiteboard an der rechten Wand (Mitte der Malfläche, Blick in den Raum), aufgehängt von BoardSync
const BOARD := Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(INNER.x * 0.5 - Whiteboard.BACK, 1.55, 0.4))
## Gebrauchsspuren (Wear): [Decal, Ort auf der Fläche, Richtung aus der Wand, Maße, Drehung, Deckkraft]
const WEAR := [
	# drinnen
	[&"oil", Vector3(0.5, 0, 1.7), Vector3.UP, Vector2(1.5, 1.4)],
	[&"tyre", Vector3(-0.72, 0, 2.7), Vector3.UP, Vector2(0.22, 2.4)],
	[&"tyre", Vector3(0.72, 0, 2.7), Vector3.UP, Vector2(0.22, 2.4)],
	[&"splat", Vector3(-2.3, 0, 0.5), Vector3.UP, Vector2(0.9, 0.9), 0.7],
	[&"crack", Vector3(1.9, 0, -0.6), Vector3.UP, Vector2(1.5, 1.5), 0.6],
	[&"scuff", Vector3(3.5, 0.62, 2.7), Vector3.LEFT, Vector2(1.1, 0.7)],
	[&"tally", Vector3(3.5, 1.5, 1.75), Vector3.LEFT, Vector2(0.44, 0.22)],
	[&"chips", Vector3(-3.5, 1.4, 1.9), Vector3.RIGHT, Vector2(0.6, 0.5)],
	[&"web", Vector3(-3.15, 2.45, -4.0), Vector3.BACK, Vector2(0.7, 0.7)],
	[&"web", Vector3(-3.5, 2.45, 3.65), Vector3.RIGHT, Vector2(0.7, 0.7)],
	# Garagenfront und Einfahrt
	[&"foot", Vector3(-2.72, 0.24, 4.2), Vector3.BACK, Vector2(1.9, 0.5)],
	[&"foot", Vector3(2.72, 0.24, 4.2), Vector3.BACK, Vector2(1.9, 0.5)],
	[&"drips", Vector3(2.75, 2.2, 4.2), Vector3.BACK, Vector2(1.5, 1.1)],
	[&"sticker_rocket", Vector3(2.2, 1.35, 4.2), Vector3.BACK, Vector2(0.2, 0.2), -0.12],
	[&"sticker_chip", Vector3(2.44, 1.22, 4.2), Vector3.BACK, Vector2(0.18, 0.18), 0.16],
	[&"oil", Vector3(-0.5, 0.02, 8.2), Vector3.UP, Vector2(1.3, 1.2), 1.2],
	[&"tyre", Vector3(-0.72, 0.02, 6.4), Vector3.UP, Vector2(0.24, 3.6)],
	[&"tyre", Vector3(0.72, 0.02, 6.4), Vector3.UP, Vector2(0.24, 3.6)],
	[&"crack", Vector3(1.1, 0.02, 9.6), Vector3.UP, Vector2(1.8, 1.8), 2.2],
	[&"moss", Vector3(-1.75, 0.02, 7.4), Vector3.UP, Vector2(0.8, 1.6), 0.2],
	# Wohnhaus daneben
	[&"foot", Vector3(-11.0, 0.3, 4.4), Vector3.BACK, Vector2(3.2, 0.6)],
	[&"foot", Vector3(-5.4, 0.3, 4.4), Vector3.BACK, Vector2(3.2, 0.6)],
	[&"moss", Vector3(-12.2, 0.35, 4.4), Vector3.BACK, Vector2(0.9, 0.9)],
	[&"drips", Vector3(-10.5, 2.96, 4.4), Vector3.BACK, Vector2(1.1, 0.7)],
	[&"drips", Vector3(-8.2, 2.96, 4.4), Vector3.BACK, Vector2(1.1, 0.6), 0.0, 0.7],
	[&"drips", Vector3(-5.9, 2.96, 4.4), Vector3.BACK, Vector2(1.1, 0.7)],
	[&"chips", Vector3(-4.35, 1.1, 4.4), Vector3.BACK, Vector2(0.6, 0.6), 0.8],
	[&"crack", Vector3(-11.7, 4.3, 4.4), Vector3.BACK, Vector2(1.3, 1.3), 1.9, 0.7],
]

const PEEK := 2.5                ## m; weiter weg erkennt man durch die Fenster keine Schatten mehr

var rack: Rack
var laptop: Laptop
var door: GarageDoor
var breaker: BreakerBox
var mirror: WardrobeMirror
var neighbors := Neighbors.new()
## Steckdosenleisten: {"pos" (lokal), "circuit", "led"}
var strips: Array[Dictionary] = []
var _lights: Array[OmniLight3D] = []
var _flicker := 0.0


func _ready() -> void:
	name = "Garage"
	_build_shell()
	_build_lights()
	_build_furniture()
	add_child(neighbors)
	rack = Rack.new()
	rack.name = "Rack1"
	rack.site = SITE
	rack.position = Vector3(2.0, 0.0, -INNER.z * 0.5 + Rack.DEPTH * 0.5 + 0.12)
	add_child(rack)
	Wear.add_all(self, WEAR)


func _build_shell() -> void:
	var hx := INNER.x * 0.5
	var hz := INNER.z * 0.5
	var h := INNER.y
	var model := ModelLib.scene(SHELL_FILE)
	add_child(model)
	PlantWind.plant(model.find_child("House", true, false), "grass", 0.03)       # Büsche am Sockel
	# Die Leuchten hängen direkt an den Lichtern: Ihr Schatten wäre nur ein zackiger Fleck an der Decke
	(model.find_child("Lamps", true, false) as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ShadeNet.fuse(model)
	# Der Boden ist nur Optik (keine Stufe zum Stolpern), die Wände stoßen an
	Garage.solid(self, Vector3(INNER.x + WALL * 2.0, h, WALL), Vector3(0, h * 0.5, -hz - WALL * 0.5))
	for s: float in [-1.0, 1.0]:
		Garage.solid(self, Vector3(WALL, h, INNER.z), Vector3(s * (hx + WALL * 0.5), h * 0.5, 0))
	var side := (INNER.x + WALL * 2.0 - DOOR_WIDTH) * 0.5
	for s: float in [-1.0, 1.0]:
		Garage.solid(self, Vector3(side, h, WALL), Vector3(s * (DOOR_WIDTH * 0.5 + side * 0.5), h * 0.5, hz + WALL * 0.5))
	Garage.solid(self, Vector3(DOOR_WIDTH, 0.5, WALL), Vector3(0, h - 0.25, hz + WALL * 0.5))
	var roof := Garage.solid(self, Vector3(INNER.x + 0.8, 0.22, INNER.z + 0.9), Vector3(0, h + 0.11, 0.1), Vector3(0.015, 0, -0.01))
	roof.name = "Dach"
	# Wohnhaus links daneben: Innenräume und Kollision baut House42
	var house := Vector3(9.0, 5.2, 10.0)
	var house_pos := Vector3(-hx - WALL - house.x * 0.5, house.y * 0.5, -0.6)
	var num := Shapes.label("42", 72, Palette.INK)
	num.outline_size = 0
	num.double_sided = false
	num.position = Vector3(house_pos.x + house.x * 0.5 - 0.5, 2.1, house_pos.z + house.z * 0.5 + 0.046)
	add_child(num)
	door = GarageDoor.new().setup(DOOR_WIDTH, h - 0.5)
	door.site = SITE
	door.position = Vector3(0, 0, hz)
	add_child(door)
	# Firmenschild auf dem Dach über dem Tor
	var sign := BrandSign.new()
	sign.name = "BrandSign"
	sign.position = Vector3(0, h + 0.22, hz + 0.12)
	add_child(sign)


## Unsichtbares Hindernis; das Aussehen steckt im Modell (auch für Halle und Händler).
static func solid(parent: Node3D, size: Vector3, pos: Vector3, rot := Vector3.ZERO) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.position = pos
	body.rotation = rot
	body.collision_layer = 1
	body.collision_mask = 0
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	col.shape = shape
	body.add_child(col)
	parent.add_child(body)
	return body


func _build_lights() -> void:
	RoomLight.add(self, INNER + Vector3(0.1, 0.1, 0.1), Vector3(0, INNER.y * 0.5, 0))
	for p: Vector3 in [Vector3(-1.2, INNER.y - 0.12, 0.6), Vector3(1.6, INNER.y - 0.12, -2.4)]:
		var light := OmniLight3D.new()
		light.position = p + Vector3.DOWN * 0.2
		light.light_color = Color("ffe9c7")
		light.light_energy = LAMP
		light.omni_range = 7.5
		light.omni_attenuation = 0.8
		light.shadow_enabled = true
		add_child(light)
		_lights.append(light)


func _build_furniture() -> void:
	var hx := INNER.x * 0.5
	var hz := INNER.z * 0.5
	var fittings := ModelLib.scene(INTERIOR_FILE)
	add_child(fittings)
	ShadeNet.fuse(fittings)
	# Werkbank links: Platte und Ablage darunter
	var bench_pos := Vector3(-hx + 0.42, 0.0, -1.2)
	Garage.solid(self, Vector3(0.8, 0.07, 2.4), bench_pos + Vector3(0, 0.9, 0))
	Garage.solid(self, Vector3(0.6, 0.05, 2.2), bench_pos + Vector3(0, 0.25, 0))
	# Laptop mit GaragOS, Bildschirm zum Raum hin
	laptop = Laptop.new()
	laptop.position = bench_pos + Vector3(0.02, 0.935, -0.35)
	laptop.rotation.y = PI * 0.5 - 0.12
	add_child(laptop)
	# Regal an der Rückwand links und der Stapel Pizzakartons in der Ecke
	for y: float in [0.35, 0.95, 1.55]:
		Garage.solid(self, Vector3(1.6, 0.04, 0.42), Vector3(-1.6, y, -hz + 0.25))
	Garage.solid(self, Vector3(0.42, 0.32, 0.42), Vector3(-hx + 0.4, 0.16, hz - 0.5))
	# Drei Steckdosenleisten, je ein Stromkreis (Geräte in Reichweite stecken sich ein)
	_add_strip(Vector3(3.05, 0.03, -3.3), 0, 0.0)
	_add_strip(Vector3(-2.6, 0.03, 0.6), 1, PI * 0.5)
	_add_strip(Vector3(3.2, 0.03, 2.6), 2, -PI * 0.5)
	# Sicherungskasten an der rechten Wand über Leiste 3
	breaker = BreakerBox.new()
	breaker.site = SITE
	breaker.position = Vector3(hx - 0.06, 1.5, 2.6)
	breaker.rotation.y = PI * 0.5
	add_child(breaker)
	# Spiegel mit Hutablage an der rechten Wand zwischen Rack und Whiteboard
	mirror = WardrobeMirror.new()
	mirror.position = Vector3(hx - 0.05, 0.95, -1.45)
	mirror.rotation.y = PI * 0.5
	add_child(mirror)
	var inside := AABB(Vector3(-hx, 0, -hz), INNER)
	mirror.surface.room = MirrorRoom.new(global_transform * inside) \
		.hole(global_transform * AABB(Vector3(-DOOR_WIDTH * 0.5, 0, hz), Vector3(DOOR_WIDTH, door.height, WALL)), door.is_shut) \
		.hole(global_transform * door.panes()) \
		.hole(global_transform * AABB(Vector3(0, 1.18, -hz - WALL), Vector3(1.25, 0.94, WALL)))      # WIN in build_garage.py
	_build_satire()


func _add_strip(pos: Vector3, circuit: int, yaw: float) -> void:
	strips.append(Garage.build_strip(self, pos, circuit, yaw, SITE))


## Steckdosenleiste als Optik; gibt den Eintrag für strips zurück (auch für die Halle).
static func build_strip(parent: Node3D, pos: Vector3, circuit: int, yaw: float, site: StringName) -> Dictionary:
	return {"pos": pos, "circuit": circuit, "site": site, "led": PowerStripVisual.build(parent, pos, circuit, yaw), "on": true}


## Leisten in Weltkoordinaten für PowerStrips.nearest.
func strips_global() -> Array:
	return Garage.strips_to_global(self, strips)


static func strips_to_global(node: Node3D, list: Array) -> Array:
	var out := []
	for s: Dictionary in list:
		out.append({"pos": node.to_global(s.pos), "circuit": s.circuit, "site": s.site})
	return out


## Leuchten der Leisten nach dem Stromnetz ihres Standorts.
static func update_strips(list: Array, grid: PowerGrid) -> void:
	if grid == null:
		return
	for s: Dictionary in list:
		var on := grid.is_powered(int(s.circuit))
		if on != bool(s.on):
			s.on = on
			(s.led as MeshInstance3D).material_override = Palette.mat(Palette.LED_GREEN if on else Palette.LED_RED, 3.0)


## Satire nur als Deko: Schlagzeilen auf der Zeitung (Werkbank) und Klebezettel an der Pinnwand.
## Zeitung und Zettel selbst stecken im Modell.
func _build_satire() -> void:
	var paper := Node3D.new()
	paper.position = Vector3(-INNER.x * 0.5 + 0.47, 0.942, -1.18)
	paper.rotation.y = PI * 0.5 + 0.2
	add_child(paper)
	var head := _print(tr("THE DAILY GIGAWATT"), 26, 0.0012)
	head.rotation.x = -PI * 0.5
	head.position = Vector3(0, 0, -0.1)
	paper.add_child(head)
	var lines := _print(tr("Town reservoir \"mysteriously\" empty\nStartup: \"just a phase\""), 18, 0.0011)
	lines.rotation.x = -PI * 0.5
	lines.position = Vector3(0, 0, -0.048)
	paper.add_child(lines)
	var texts := [tr("Ask VC\nabout\nvibes"), tr("Water\nbill?!"), tr("Neighbors\nsay it\nhums")]
	for i in texts.size():
		var l := _print(texts[i], 26, 0.0013)
		l.position = Vector3(-INNER.x * 0.5 + 0.031, NOTES[i].y - 0.01, -1.2 - NOTES[i].x)
		l.rotation = Vector3(0, PI * 0.5, NOTES[i].z)
		add_child(l)


## Gedruckte oder geschriebene Zeile auf Papier.
static func _print(text: String, size: int, pixel: float) -> Label3D:
	var l := Shapes.label(text, size, Palette.INK)
	l.pixel_size = pixel
	l.outline_size = 0
	l.double_sided = false
	return l


## Blitz in der Nähe: Die Spannung sackt kurz ab (WeatherView). share = Anteil der Helligkeit.
func dim(share: float) -> void:
	for l in _lights:
		l.light_energy = LAMP * share


## Steht die Kamera in der Garage oder so nah davor, dass man durch die Fenster hineinsieht?
func _eye_inside() -> bool:
	var cam := get_viewport().get_camera_3d()
	return cam != null and AABB(Vector3(-INNER.x * 0.5, -1.0, -INNER.z * 0.5), INNER + Vector3.UP * 2.0).grow(PEEK).has_point(to_local(cam.global_position))


## Sicherung geflogen: Licht flackert kurz.
func flicker(seconds := 0.9) -> void:
	_flicker = seconds


func _process(delta: float) -> void:
	if _flicker > 0.0:
		_flicker -= delta
		for l in _lights:
			l.light_energy = LAMP if _flicker <= 0.0 else (randf_range(0.0, 1.8) if randf() < 0.5 else 0.15)
	ShadeNet.only_nets(_lights, door.is_shut() and not _eye_inside())
	var sim: GameSim = Game.sim
	if sim:
		Garage.update_strips(strips, sim.sites.grid_of(SITE))
