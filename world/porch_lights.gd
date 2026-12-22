class_name PorchLights
extends Node3D
## Außenlampen an Türen, Toren und Schildern: Nachts wirft jede ein kleines warmes Licht an die
## Wand und auf den Boden davor. Die Nachbarhäuser schalten nach ihren Bewohnern (WindowTable,
## Zeile 7, wie das Lampenglas in house_lamp.gdshader), Garage, Halle und Händler nach der Uhr.

const ON := 20.2                       ## Uhrzeit, ab der die eigenen Lampen brennen
const OFF := 6.0
const RAMP := 0.05                     ## Stunden bis zur vollen Helligkeit
const COLOR := Color("ffc27a")
const ENERGY := 2.4
const RANGE := 5.5
const OFF_WALL := 0.5                  ## m vor der Wand, sonst brennt ein greller Fleck in den Putz
const STEP := 0.2                      ## s zwischen zwei Blicken auf die Uhr
const GLASS := Color("fff0cf")
const GLASS_GLOW := 2.2

## Lampen der festen Gebäude: Ort des Glases und Richtung von der Wand weg (beides im Modell)
const GARAGE := [[Vector3(-2.12, 1.94, 4.43), Vector3.BACK], [Vector3(2.12, 1.94, 4.43), Vector3.BACK],
	[Vector3(-9.15, 1.88, 4.6), Vector3.BACK]]
const HALL := [[Vector3(-3.25, 3.08, 6.62), Vector3.BACK], [Vector3(3.25, 3.08, 6.62), Vector3.BACK],
	[Vector3(6.45, 1.88, 6.5), Vector3.BACK]]
const SHOP := [[Vector3(-4.3, 3.04, 3.7), Vector3.FORWARD], [Vector3(4.3, 3.04, 3.7), Vector3.FORWARD],
	[Vector3(-0.3, 2.21, 13.24), Vector3.BACK]]
const BAR := [[Vector3(0.86, 2.78, -0.30), Vector3.FORWARD], [Vector3(3.64, 2.78, -0.30), Vector3.FORWARD],
	[Vector3(-4.75, 2.78, -0.30), Vector3.FORWARD], [Vector3(2.3, 4.50, -0.45), Vector3.FORWARD],
	[Vector3(5.4, 2.60, -2.0), Vector3.FORWARD]]

static var _glass: StandardMaterial3D
static var _bulbs := {}                ## Bausatzteil → Orte seiner Lampengläser

var _lamps: Array[Dictionary] = []     ## {"light", "on", "off", "level"}
var _wait := 0.0
var _glass_level := -1.0
var _game: Node                       ## Autoload „Game“ nicht beim Namen: tools/ lädt diese Datei mit


func _init() -> void:
	name = "Aussenlampen"


func _ready() -> void:
	_game = get_node_or_null(^"/root/Game")


## Lampen eines festen Gebäudes; das Glas in den genannten Bauteilen leuchtet dann nur nachts.
func add_building(at: Node3D, table: Array, parts: Array[String]) -> void:
	for row: Array in table:
		add(at.global_transform * (row[0] as Vector3), at.global_basis * (row[1] as Vector3), 0.3, ON, OFF)
	for part in parts:
		for n in at.find_children(part, "MeshInstance3D", true, false):
			var m := n as MeshInstance3D
			for i in m.mesh.get_surface_count() if m.mesh else 0:
				if m.get_active_material(i) == ModelLib.material("light"):
					m.set_surface_override_material(i, glass())


## Eine Lampe: Ort des Glases, Richtung von der Wand weg, Abstand des Glases zur Wand, an und aus.
func add(bulb: Vector3, out: Vector3, gap: float, on: float, off: float) -> void:
	if on == off:
		return
	var l := OmniLight3D.new()
	l.position = bulb + out.normalized() * maxf(OFF_WALL - gap, 0.0) + Vector3(0, -0.1, 0)
	l.light_color = COLOR
	l.light_energy = 0.0
	l.omni_range = RANGE
	l.omni_attenuation = 1.3
	l.light_specular = 0.2
	l.distance_fade_enabled = true
	l.distance_fade_begin = 45.0
	l.distance_fade_length = 20.0
	l.visible = false
	add_child(l)
	_lamps.append({"light": l, "on": on, "off": off, "level": 0.0})


func count() -> int:
	return _lamps.size()


func _process(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = STEP
	update(_game.sim.clock.hours if _game and _game.sim else 12.0)


## Alle Lampen auf die Uhrzeit stellen.
func update(hours: float) -> void:
	for lamp in _lamps:
		var level := glow(hours, lamp.on, lamp.off)
		if level == lamp.level:
			continue
		lamp.level = level
		var l: OmniLight3D = lamp.light
		l.visible = level > 0.0
		l.light_energy = ENERGY * level
	var own := glow(hours, ON, OFF)
	if own != _glass_level:
		_glass_level = own
		glass().emission_energy_multiplier = GLASS_GLOW * own


## Helligkeit 0–1 um diese Uhrzeit; Gegenstück zu between() in world/life/life.gdshaderinc.
static func glow(hours: float, on: float, off: float) -> float:
	if off - on >= 24.0:
		return 1.0
	if on == off:
		return 0.0
	var span := fposmod(off - on, 24.0)
	var t := fposmod(hours - on, 24.0)
	return smoothstep(0.0, RAMP, t) if t < span else 1.0 - smoothstep(span, span + RAMP, t)


static func glass() -> StandardMaterial3D:
	if _glass == null:
		_glass = StandardMaterial3D.new()
		_glass.albedo_color = Palette.natural(GLASS)
		_glass.roughness = 0.35
		_glass.emission_enabled = true
		_glass.emission = GLASS
		_glass.emission_energy_multiplier = 0.0
	return _glass


## Orte der Lampengläser eines Bausatzteils (im Bauteil), aus seinem Netz abgelesen.
static func bulbs(piece: StringName) -> PackedVector3Array:
	if not _bulbs.has(piece):
		var mesh := Kit.mesh(piece)
		var points := PackedVector3Array()
		for i in mesh.get_surface_count() if mesh else 0:
			if mesh.surface_get_material(i) == Kit.material("kit_lamp"):
				points.append_array(mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX])
		_bulbs[piece] = cluster(points)
	return _bulbs[piece]


## Punkte zu Häufchen zusammenfassen und deren Mitten liefern.
static func cluster(points: PackedVector3Array, reach := 0.4) -> PackedVector3Array:
	var boxes: Array[AABB] = []
	for p in points:
		var found := -1
		for i in boxes.size():
			if boxes[i].get_center().distance_to(p) < reach:
				found = i
				break
		if found < 0:
			boxes.append(AABB(p, Vector3.ZERO))
		else:
			boxes[found] = boxes[found].expand(p)
	var out := PackedVector3Array()
	for b in boxes:
		out.append(b.get_center())
	return out
