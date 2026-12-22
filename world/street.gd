class_name Street
extends Node3D
## Alles, was entlang der Straßen steht (StreetPlan): Laternen, Bäume, Vorgärten, Straßenmöbel,
## Leitpfosten und Leitplanken, dazu die Hecke neben der Garage. Jedes Teil gibt es in mehreren
## Ausführungen; damit das keine Zeichenaufrufe kostet, sind die Teile einer Kachel zu einem Netz je
## Schicht verschmolzen (LAYERS). Nur Bäume liegen in MultiMeshes. Hecken und Kübel gehen auch im Netz mit dem Wind.
## Kollision sind einfache Formen in einem Körper je Kachel.
## Laternen gehen in der Dämmerung an. Fahrbahn und Gehweg baut RoadBuilder.
## Ohne Autoloads beim Namen (Game, Args): TownPlan und damit die Skripte in tools/ laden diese Datei.

const Z := 19.5            ## Mitte der Fahrbahn (= Main Street im RoadNetwork)
const WIDTH := 7.0

const TILE := 160.0
## Schichten je Kachel: welche Teile, Sichtweite in Metern bis zur Mitte der Kachel, Schatten
const LAYERS := {
	&"lamps": {"kinds": [&"lamp"], "range": 460.0, "shadow": true},
	&"long": {"kinds": [&"fence", &"fence_post", &"hedge", &"guardrail", &"guardrail_start", &"guardrail_end"], "range": 320.0, "shadow": true},
	&"flat": {"kinds": [&"path_slab", &"manhole", &"delineator"], "range": 240.0, "shadow": false},
	&"small": {"kinds": [], "range": 190.0, "shadow": true},      # alles andere
}
const TREE_RANGE := 700.0
const FADE := 25.0

const LAMP_ON := 20.7      ## Laternen brennen von der Dämmerung …
const LAMP_OFF := 5.8      ## … bis nach Sonnenaufgang
const LAMP_GLOW := 2.6
const LAMP_COLOR := Color("ffdf9e")

var plan: StreetPlan
var _lamp_mat: ShaderMaterial
var _lights: Array[OmniLight3D] = []
var _lit := false
var _game: Node


func _init(street_plan: StreetPlan) -> void:
	plan = street_plan
	name = "Strasse"


func _ready() -> void:
	set_process(false)
	_lamp_mat = Instances.material().duplicate()
	var tiles := Instances.tiles(plan.items, TILE)
	for key: Vector2i in tiles:
		var center := Instances.center(key, TILE)
		var layers := {}
		for piece: StringName in tiles[key]:
			var list: Array = tiles[key][piece]
			if list[0].kind in [&"tree_round", NaturePlan.BIRCH]:
				var mmi := Instances.batch(piece, list, center, Instances.material.callv(PlantWind.material_args(piece)))
				Instances.limit(mmi, TREE_RANGE, FADE)
				add_child(mmi)
				continue
			var layer := layer_of(list[0].kind)
			if not layers.has(layer):
				layers[layer] = []
			layers[layer].append_array(list)
		for layer: StringName in layers:
			var mi := Instances.merged(layers[layer], center, _lamp_mat if layer == &"lamps" else Instances.material())
			Instances.limit(mi, LAYERS[layer].range, FADE)
			if not LAYERS[layer].shadow:
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(mi)
	_build_solids()
	if DisplayServer.get_name() != "headless":
		_game = get_node_or_null(^"/root/Game")
		_build_lights()
		set_process(true)


static func layer_of(kind: StringName) -> StringName:
	for layer: StringName in LAYERS:
		if kind in LAYERS[layer].kinds:
			return layer
	return &"small"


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
