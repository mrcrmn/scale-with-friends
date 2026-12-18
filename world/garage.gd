class_name Garage
extends Node3D
## Start-Garage als Graybox: Betonboden, Wände, offenes Rolltor nach +Z,
## ein 42-HE-Rack an der Rückwand, Werkbank, Whiteboard und viel Garagenkram.
## Daneben das Wohnhaus und die Einfahrt. Ursprung = Mitte des Garagenbodens.

const INNER := Vector3(7.0, 2.8, 8.0)    ## lichte Maße
const WALL := 0.2
const DOOR_WIDTH := 3.4
const WALL_COLOR := Color("efe4d6")
const FLOOR_COLOR := Color("cfc8bd")
const SITE := &"garage"

var rack: Rack
var laptop: Laptop
var door: GarageDoor
var breaker: BreakerBox
var mirror: WardrobeMirror
## Steckdosenleisten: {"pos" (lokal), "circuit", "led"}
var strips: Array[Dictionary] = []
var _lights: Array[OmniLight3D] = []
var _flicker := 0.0


func _ready() -> void:
	name = "Garage"
	_build_shell()
	_build_lights()
	_build_furniture()
	_build_house()
	add_child(Neighbors.new())
	rack = Rack.new()
	rack.name = "Rack1"
	rack.site = SITE
	rack.position = Vector3(2.0, 0.0, -INNER.z * 0.5 + Rack.DEPTH * 0.5 + 0.12)
	add_child(rack)


func _build_shell() -> void:
	var hx := INNER.x * 0.5
	var hz := INNER.z * 0.5
	var h := INNER.y
	# Boden nur als Optik (keine Stufe zum Stolpern), mit Ölfleck und Abflussrinne
	add_child(Shapes.at(Shapes.box(Vector3(INNER.x + WALL * 2.0, 0.02, INNER.z + WALL * 2.0), FLOOR_COLOR, 0.005), Vector3(0, 0.0, 0)))
	add_child(Shapes.at(Shapes.cylinder(0.55, 0.004, FLOOR_COLOR.darkened(0.12)), Vector3(-0.8, 0.012, 1.4)))
	add_child(Shapes.at(Shapes.box(Vector3(DOOR_WIDTH, 0.006, 0.12), Palette.RACK_RAIL, 0.002), Vector3(0, 0.012, hz - 0.2)))
	# Wände
	Shapes.static_box(self, Vector3(INNER.x + WALL * 2.0, h, WALL), Vector3(0, h * 0.5, -hz - WALL * 0.5), WALL_COLOR, 0.05)
	Shapes.static_box(self, Vector3(WALL, h, INNER.z), Vector3(-hx - WALL * 0.5, h * 0.5, 0), WALL_COLOR, 0.05)
	Shapes.static_box(self, Vector3(WALL, h, INNER.z), Vector3(hx + WALL * 0.5, h * 0.5, 0), WALL_COLOR, 0.05)
	var side := (INNER.x + WALL * 2.0 - DOOR_WIDTH) * 0.5
	for s: float in [-1.0, 1.0]:
		Shapes.static_box(self, Vector3(side, h, WALL), Vector3(s * (DOOR_WIDTH * 0.5 + side * 0.5), h * 0.5, hz + WALL * 0.5), WALL_COLOR, 0.05)
	Shapes.static_box(self, Vector3(DOOR_WIDTH, 0.5, WALL), Vector3(0, h - 0.25, hz + WALL * 0.5), WALL_COLOR, 0.05)
	# Rolltor (Panel, Rolle, Schalter) und seine Führungsschienen
	door = GarageDoor.new().setup(DOOR_WIDTH, h - 0.5)
	door.site = SITE
	door.position = Vector3(0, 0, hz)
	add_child(door)
	for s: float in [-1.0, 1.0]:
		add_child(Shapes.at(Shapes.box(Vector3(0.06, h - 0.3, 0.06), Palette.RACK_RAIL, 0.02), Vector3(s * (DOOR_WIDTH * 0.5 - 0.04), (h - 0.3) * 0.5, hz - 0.08)))
	# Flachdach, minimal schief wie im Art-Style gewünscht
	var roof := Shapes.static_box(self, Vector3(INNER.x + 0.8, 0.22, INNER.z + 0.9), Vector3(0, h + 0.11, 0.1), Palette.ROOF, 0.08, Vector3(0.015, 0, -0.01))
	roof.name = "Dach"
	# Firmenschild auf dem Dach über dem Tor
	var sign := BrandSign.new()
	sign.name = "BrandSign"
	sign.position = Vector3(0, h + 0.22, hz + 0.12)
	add_child(sign)
	# Helle Innendecke, damit es drinnen nicht nach Dachpappe aussieht
	add_child(Shapes.at(Shapes.box(Vector3(INNER.x, 0.03, INNER.z), Color("f6efe6"), 0.01), Vector3(0, h - 0.015, 0)))
	# Sockelleiste innen als weicher Übergang
	add_child(Shapes.at(Shapes.box(Vector3(INNER.x, 0.08, 0.04), Palette.CREAM, 0.02), Vector3(0, 0.04, -hz + 0.02)))


func _build_lights() -> void:
	for p: Vector3 in [Vector3(-1.2, INNER.y - 0.12, 0.6), Vector3(1.6, INNER.y - 0.12, -2.4)]:
		# Leuchtstoffröhre als weiche Kapsel
		var tube := Shapes.capsule(0.05, 1.2, Color("fff4d6"))
		tube.material_override = Palette.mat(Color("fff4d6"), 3.0)
		tube.rotation.z = PI * 0.5
		tube.position = p
		add_child(tube)
		var light := OmniLight3D.new()
		light.position = p + Vector3.DOWN * 0.2
		light.light_color = Color("ffe9c7")
		light.light_energy = 1.6
		light.omni_range = 7.5
		light.omni_attenuation = 0.8
		light.shadow_enabled = true
		add_child(light)
		_lights.append(light)


func _build_furniture() -> void:
	var hx := INNER.x * 0.5
	var hz := INNER.z * 0.5
	# Werkbank links mit Lochwand
	var bench_pos := Vector3(-hx + 0.42, 0.0, -1.2)
	Shapes.static_box(self, Vector3(0.8, 0.07, 2.4), bench_pos + Vector3(0, 0.9, 0), Palette.WOOD, 0.03)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			add_child(Shapes.at(Shapes.box(Vector3(0.07, 0.88, 0.07), Palette.WOOD.darkened(0.15), 0.02), bench_pos + Vector3(sx * 0.32, 0.44, sz * 1.1)))
	Shapes.static_box(self, Vector3(0.6, 0.05, 2.2), bench_pos + Vector3(0, 0.25, 0), Palette.WOOD.darkened(0.1), 0.02)
	# Laptop mit GaragOS, Bildschirm zum Raum hin
	laptop = Laptop.new()
	laptop.position = bench_pos + Vector3(0.02, 0.935, -0.35)
	laptop.rotation.y = PI * 0.5 - 0.12
	add_child(laptop)
	add_child(Shapes.at(Shapes.box(Vector3(0.03, 0.9, 2.3), Color("c9d6e8"), 0.01), Vector3(-hx + 0.02, 1.5, -1.2)))
	for i in 5:
		add_child(Shapes.at(Shapes.cylinder(0.012, 0.12, Palette.RACK_RAIL), Vector3(-hx + 0.08, 1.35 + (i % 2) * 0.3, -2.0 + i * 0.4), Vector3(0, 0, PI * 0.5)))
	# Whiteboard rechts mit Aufgabenliste
	var wb_pos := Vector3(hx - 0.03, 1.55, 0.4)
	add_child(Shapes.at(Shapes.box(Vector3(0.04, 1.0, 1.6), Palette.WHITE, 0.02), wb_pos))
	add_child(Shapes.at(Shapes.box(Vector3(0.05, 1.06, 1.66), Palette.RACK_RAIL, 0.02), wb_pos + Vector3(0.01, 0, 0)))
	var todo := Shapes.label(tr("TODO\n[ ] Get a server\n[ ] Rack it\n[ ] Add GPUs\n[ ] Build AGI"), 36, Color("4a6fd6"))
	todo.outline_size = 0
	todo.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	todo.position = wb_pos + Vector3(-0.04, 0, 0)
	todo.rotation.y = -PI * 0.5
	add_child(todo)
	# Regal an der Rückwand links mit Kartons
	var shelf := Vector3(-1.6, 0.0, -hz + 0.25)
	for y: float in [0.35, 0.95, 1.55]:
		Shapes.static_box(self, Vector3(1.6, 0.04, 0.42), shelf + Vector3(0, y, 0), Palette.RACK_RAIL, 0.01)
	for sx: float in [-1.0, 1.0]:
		add_child(Shapes.at(Shapes.box(Vector3(0.04, 1.7, 0.42), Palette.RACK_RAIL.darkened(0.1), 0.01), shelf + Vector3(sx * 0.8, 0.85, 0)))
	var junk := [Vector3(-0.5, 0.5, 0), Vector3(0.1, 0.48, 0.02), Vector3(0.55, 1.1, 0), Vector3(-0.3, 1.12, 0), Vector3(0.3, 1.7, 0)]
	for i in junk.size():
		var c: Color = [Palette.CARDBOARD, Palette.SHOP, Palette.PCB, Palette.CREAM, Palette.TOOLS["akkuschrauber"]][i]
		add_child(Shapes.at(Shapes.box(Vector3(0.36, 0.26, 0.3), c, 0.04), shelf + junk[i], Vector3(0, randf_range(-0.2, 0.2), 0)))
	# Pizzakartons-Stapel in der Ecke (Garagenromantik)
	for i in 6:
		var pz := Shapes.box(Vector3(0.42, 0.05, 0.42), Palette.CARDBOARD.lightened(0.1 if i % 2 else 0.0), 0.012)
		add_child(Shapes.at(pz, Vector3(-hx + 0.4, 0.03 + i * 0.052, hz - 0.5), Vector3(0, i * 0.17, 0)))
	Shapes.static_box(self, Vector3(0.42, 0.32, 0.42), Vector3(-hx + 0.4, 0.16, hz - 0.5), Palette.CARDBOARD, 0.01).visible = false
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
	_build_satire(bench_pos)


func _add_strip(pos: Vector3, circuit: int, yaw: float) -> void:
	strips.append(Garage.build_strip(self, pos, circuit, yaw, SITE))


## Steckdosenleiste als Optik; gibt den Eintrag für strips zurück (auch für die Halle).
static func build_strip(parent: Node3D, pos: Vector3, circuit: int, yaw: float, site: StringName) -> Dictionary:
	var root := Node3D.new()
	root.position = pos
	root.rotation.y = yaw
	parent.add_child(root)
	root.add_child(Shapes.box(Vector3(0.4, 0.05, 0.1), Palette.WHITE, 0.02))
	for i in 4:
		root.add_child(Shapes.at(Shapes.cylinder(0.016, 0.004, Palette.RACK_RAIL), Vector3(-0.1 + i * 0.065, 0.026, 0)))
	var led := Shapes.sphere(0.011, Palette.LED_GREEN, 3.0)
	led.position = Vector3(-0.17, 0.03, 0)
	root.add_child(led)
	var num := Shapes.label(str(circuit + 1), 40, Palette.INK)
	num.position = Vector3(0.22, 0.12, 0)
	num.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	root.add_child(num)
	# Kabel zur nächsten Wand
	root.add_child(Shapes.at(Shapes.cylinder(0.012, 0.5, Palette.INK), Vector3(0.2, 0.0, -0.25), Vector3(PI * 0.5, 0, 0)))
	return {"pos": pos, "circuit": circuit, "site": site, "led": led, "on": true}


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


## Satire nur als Deko: Zeitung auf der Werkbank, Klebezettel an der Lochwand.
func _build_satire(bench_pos: Vector3) -> void:
	var paper := Node3D.new()
	paper.position = bench_pos + Vector3(0.05, 0.94, -0.12)
	paper.rotation.y = PI * 0.5 + 0.2
	add_child(paper)
	paper.add_child(Shapes.box(Vector3(0.34, 0.006, 0.26), Color("f1eee6"), 0.002))
	var head := Shapes.label(tr("THE DAILY GIGAWATT"), 26, Palette.INK)
	head.pixel_size = 0.0012
	head.outline_size = 0
	head.rotation.x = -PI * 0.5
	head.position = Vector3(0, 0.005, -0.1)
	paper.add_child(head)
	var lines := Shapes.label(tr("Town reservoir \"mysteriously\" empty\nStartup: \"just a phase\""), 18, Palette.INK)
	lines.pixel_size = 0.0011
	lines.outline_size = 0
	lines.rotation.x = -PI * 0.5
	lines.position = Vector3(0, 0.005, -0.04)
	paper.add_child(lines)
	paper.add_child(Shapes.at(Shapes.box(Vector3(0.12, 0.002, 0.08), Color("b9c3cc"), 0.001), Vector3(-0.09, 0.004, 0.06)))
	for i in 3:
		paper.add_child(Shapes.at(Shapes.box(Vector3(0.13, 0.002, 0.008), Color("9aa3ad"), 0.001), Vector3(0.08, 0.004, 0.03 + i * 0.022)))
	var notes := [
		[tr("Ask VC\nabout\nvibes"), Color("fff07a")],
		[tr("Water\nbill?!"), Color("ffb3c7")],
		[tr("Neighbors\nsay it\nhums"), Color("b8f0c8")],
	]
	var hx := INNER.x * 0.5
	for i in notes.size():
		var pos := Vector3(-hx + 0.045, 1.88 + (i % 2) * 0.03, -2.1 + i * 0.8)
		add_child(Shapes.at(Shapes.box(Vector3(0.006, 0.14, 0.14), notes[i][1], 0.003), pos, Vector3(0, 0, (i - 1) * 0.08)))
		var l := Shapes.label(notes[i][0], 22, Palette.INK)
		l.pixel_size = 0.0012
		l.outline_size = 0
		l.double_sided = false
		l.position = pos + Vector3(0.005, 0, 0)
		l.rotation = Vector3(0, PI * 0.5, (i - 1) * 0.08)
		add_child(l)


## Sicherung geflogen: Licht flackert kurz.
func flicker(seconds := 0.9) -> void:
	_flicker = seconds


func _build_house() -> void:
	# Wohnhaus links neben der Garage, nicht begehbar
	var size := Vector3(9.0, 5.2, 10.0)
	var pos := Vector3(-INNER.x * 0.5 - WALL - size.x * 0.5, size.y * 0.5, -0.6)
	Shapes.static_box(self, size, pos, Palette.CREAM, 0.12)
	# Satteldach aus zwei geneigten Platten
	for s: float in [-1.0, 1.0]:
		var plate := Shapes.box(Vector3(size.x * 0.56, 0.22, size.z + 0.8), Palette.ROOF, 0.08)
		plate.position = pos + Vector3(s * size.x * 0.24, size.y * 0.5 + 1.0, 0)
		plate.rotation.z = -s * 0.42
		add_child(plate)
	# Giebel als Dreiecksprisma unter dem Dach
	var gable := MeshInstance3D.new()
	var prism := PrismMesh.new()
	prism.size = Vector3(size.x, size.x * 0.5 * tan(0.42) + 0.1, size.z)
	gable.mesh = prism
	gable.material_override = Palette.mat(Palette.CREAM)
	gable.position = pos + Vector3(0, size.y * 0.5 + prism.size.y * 0.5, 0)
	add_child(gable)
	# Fenster mit warmem Licht (leuchtet nachts schön) und eine Haustür
	for x: float in [-2.6, 2.4]:
		for y: float in [-1.0, 1.3]:
			add_child(Shapes.at(Shapes.box(Vector3(1.1, 0.9, 0.06), Color("ffe6a8"), 0.04, 0.6), pos + Vector3(x, y, size.z * 0.5 + 0.02)))
			add_child(Shapes.at(Shapes.box(Vector3(1.25, 0.08, 0.12), Palette.WHITE, 0.03), pos + Vector3(x, y - 0.5, size.z * 0.5 + 0.04)))
	add_child(Shapes.at(Shapes.box(Vector3(1.0, 2.0, 0.08), Color("8ec5e8"), 0.04), Vector3(pos.x, 1.0, pos.z + size.z * 0.5 + 0.03)))
	add_child(Shapes.at(Shapes.sphere(0.05, Palette.TAPE), Vector3(pos.x + 0.35, 1.0, pos.z + size.z * 0.5 + 0.1)))
	# Einfahrt bis zur Straße
	add_child(Shapes.at(Shapes.box(Vector3(4.6, 0.02, 11.0), Palette.CONCRETE, 0.005), Vector3(0, 0.004, INNER.z * 0.5 + WALL + 5.5)))
	# Hausnummer
	var num := Shapes.label("42", 120, Palette.INK)
	num.position = pos + Vector3(size.x * 0.5 - 0.6, 1.0, size.z * 0.5 + 0.08)
	add_child(num)


func _process(delta: float) -> void:
	if _flicker > 0.0:
		_flicker -= delta
		for l in _lights:
			l.light_energy = 1.6 if _flicker <= 0.0 else (randf_range(0.0, 1.8) if randf() < 0.5 else 0.15)
	var sim: GameSim = Game.sim
	if sim:
		Garage.update_strips(strips, sim.sites.grid_of(SITE))
