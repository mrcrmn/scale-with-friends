class_name Street
extends Node3D
## Alles, was entlang der Straßen steht (StreetPlan): Laternen, Bäume, Vorgärten, Straßenmöbel,
## Leitpfosten und Leitplanken, dazu die Hecke neben der Garage. Gleiche Teile einer Kachel
## liegen in einer MultiMesh, Kollision sind einfache Formen in einem Körper je Kachel.
## Laternen gehen in der Dämmerung an. Fahrbahn und Gehweg baut RoadBuilder.
## Ohne Autoloads beim Namen (Game, Args): TownPlan und damit die Skripte in tools/ laden diese Datei.

const Z := 19.5            ## Mitte der Fahrbahn (= Main Street im RoadNetwork)
const WIDTH := 7.0

const TILE := 160.0
## Sichtweite je Teil in Metern bis zur Mitte der Kachel
const RANGE := {&"lamp": 460.0, &"tree_round": 700.0, &"tree_round_b": 700.0, &"tree_round_c": 700.0,
	&"fence": 260.0, &"fence_post": 200.0, &"hedge": 300.0, &"guardrail": 420.0, &"delineator": 260.0}
const RANGE_SMALL := 190.0
const FADE := 25.0
## Flache oder sehr kleine Teile werfen keinen Schatten
const NO_SHADOW := [&"path_slab", &"manhole", &"fence_post", &"guardrail_end", &"guardrail_start", &"delineator"]
const TREE_WIND := [0.012, 1.6]
const TREES := [&"tree_round", &"tree_round_b", &"tree_round_c"]

const LAMP_ON := 20.7      ## Laternen brennen von der Dämmerung …
const LAMP_OFF := 5.8      ## … bis nach Sonnenaufgang
const LAMP_GLOW := 2.6
const LAMP_COLOR := Color("ffdf9e")

var plan: StreetPlan
var _lamp_mat: ShaderMaterial
var _lights: Array[OmniLight3D] = []
var _lit := false
var _game: Node


func _ready() -> void:
	name = "Strasse"
	set_process(false)
	# Der Ortsplan entsteht in World erst nach diesem Knoten
	_build.call_deferred()


func _build() -> void:
	var town := get_parent().get(&"town") as TownPlan
	if town == null:
		return
	plan = StreetPlan.new(town)
	_lamp_mat = Instances.material().duplicate()
	var tiles := Instances.tiles(plan.items, TILE)
	for key: Vector2i in tiles:
		for piece: StringName in tiles[key]:
			_tile(piece, tiles[key][piece], Instances.center(key, TILE))
	_build_solids()
	if DisplayServer.get_name() != "headless":
		_game = get_node_or_null(^"/root/Game")
		_build_lights()
		set_process(true)


func _tile(piece: StringName, list: Array, center: Vector3) -> void:
	var mat: Material = null
	if piece == &"lamp":
		mat = _lamp_mat
	elif piece in TREES:
		mat = Instances.material.callv(TREE_WIND)
	var mmi := Instances.batch(piece, list, center, mat)
	if mmi == null:
		return
	Instances.limit(mmi, RANGE.get(piece, RANGE_SMALL), FADE)
	if piece in NO_SHADOW:
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)


func _build_solids() -> void:
	var bodies := {}         # Kachel → StaticBody3D
	for s in plan.solids:
		var xf: Transform3D = s.xf
		var key := Vector2i(floori(xf.origin.x / TILE), floori(xf.origin.z / TILE))
		if not bodies.has(key):
			var body := StaticBody3D.new()
			body.position = Instances.center(key, TILE)
			body.collision_layer = 1
			body.collision_mask = 0
			bodies[key] = body
		var shape: Shape3D
		if s.has("size"):
			shape = BoxShape3D.new()
			shape.size = s.size
		else:
			shape = CylinderShape3D.new()
			shape.radius = s.radius
			shape.height = s.height
		var col := CollisionShape3D.new()
		col.shape = shape
		col.transform = xf.translated(-bodies[key].position)
		bodies[key].add_child(col)
	for key: Vector2i in bodies:
		add_child(bodies[key])


# --- Laternenlicht ------------------------------------------------------------------------

func _build_lights() -> void:
	for p in plan.lamps:
		var l := OmniLight3D.new()
		l.position = p + Vector3(0, -0.25, 0)
		l.light_color = LAMP_COLOR
		l.light_energy = 3.5
		l.omni_range = 11.0
		l.omni_attenuation = 1.1
		l.light_specular = 0.2
		l.distance_fade_enabled = true
		l.distance_fade_begin = 90.0
		l.distance_fade_length = 40.0
		l.visible = false
		add_child(l)
		_lights.append(l)


static func lamps_on(hours: float) -> bool:
	return hours >= LAMP_ON or hours < LAMP_OFF


func _process(_delta: float) -> void:
	var hours: float = _game.sim.clock.hours if _game and _game.sim else 12.0
	if lamps_on(hours) == _lit:
		return
	_lit = not _lit
	_lamp_mat.set_shader_parameter("glow", LAMP_GLOW if _lit else 0.0)
	for l in _lights:
		l.visible = _lit
