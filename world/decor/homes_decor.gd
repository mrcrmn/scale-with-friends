class_name HomesDecor
extends DecorSet
## Vorgärten und Gärten im Wohngebiet: zeichnet, was GardenPlan für jedes Haus zusammenstellt, und
## bewegt, was sich bewegt (Mähroboter, Windmesser, umkippende Zwerge, Licht am Abend). Alles nur
## Optik mit einfacher Kollision: Mähroboter und Licht folgen der Spieluhr und sind deshalb bei
## allen gleich, umkippende Figuren sieht jeder für sich.
##
## Die Stücke eines Gartens sind zu wenigen Netzen verschmolzen, mit den Farben in den Eckpunkten:
## So kostet ein Garten zwei bis fünf Zeichenaufrufe statt achtzig.

const FAR := 170.0               ## Sichtweite für alles, was über den Zaun ragt
const CLOSE := 60.0              ## Sichtweite für Kleinkram
const MOVING := 70.0             ## bis hier bewegt sich etwas
const EVENING := 20.7            ## Lichterketten und Laternen an / aus (wie die Straßenlaternen)
const MORNING := 5.8
## Diese Modelle bleiben weit sichtbar, der Rest ist Kleinkram
const TALL: Array[StringName] = [&"trampoline", &"slide", &"hoop", &"pavilion", &"greenhouse", &"treehouse", &"tyre_swing",
	&"rocket", &"sat_dish", &"solar_rack", &"log_pile", &"localhost_hut", &"porch_swing", &"clothesline", &"paddling_pool",
	&"weather_station", &"sandbox", &"pond", &"flower_box", &"flower_bed"]
const TIPPING := {&"gnome": [0.10, 1.45], &"flamingo": [0.06, 1.38]}
const ALPHA: Array[String] = ["home_glass", "home_net", "glass"]
const GLOW: Array[String] = ["home_bulb", "light", "led"]
## Darüber geht man hinweg oder darunter hindurch
const UNDERFOOT: Array[StringName] = [&"chalk", &"step_stones", &"wind_chime"]
## Kollisionskästen je Modell: [Mitte, Maße] in dessen Koordinaten
const SOLIDS := {
	&"bird_house": [[Vector3(0, 0.9, 0), Vector3(0.12, 1.8, 0.12)]],
	&"clothesline": [[Vector3(-1.72, 0.9, 0), Vector3(0.12, 1.8, 0.12)], [Vector3(1.72, 0.9, 0), Vector3(0.12, 1.8, 0.12)]],
	&"cooler": [[Vector3(0, 0.22, 0), Vector3(0.62, 0.44, 0.38)]],
	&"deck_chair": [[Vector3(0, 0.25, 0.05), Vector3(0.6, 0.5, 0.85)]],
	&"doghouse": [[Vector3(0, 0.45, 0), Vector3(0.86, 0.9, 0.88)]],
	&"greenhouse": [[Vector3(0, 1.0, 0), Vector3(2.0, 2.0, 2.72)]],
	&"grill": [[Vector3(0, 0.45, 0), Vector3(0.62, 0.9, 0.6)]],
	&"hoop": [[Vector3(0, 0.12, 0.32), Vector3(0.8, 0.24, 0.6)], [Vector3(0, 1.4, 0.32), Vector3(0.14, 2.8, 0.14)]],
	&"localhost_hut": [[Vector3(0, 0.7, 0), Vector3(0.95, 1.4, 0.75)]],
	&"log_pile": [[Vector3(0, 0.6, 0.29), Vector3(1.75, 1.2, 0.6)], [Vector3(0.32, 0.18, -0.52), Vector3(0.36, 0.36, 0.36)]],
	&"moped": [[Vector3(0, 0.5, 0.12), Vector3(0.4, 1.0, 1.4)]],
	&"mower_dock": [[Vector3(0, 0.24, 0.38), Vector3(0.7, 0.48, 0.14)]],
	&"no_hum_sign": [[Vector3(0, 0.7, 0), Vector3(0.5, 1.4, 0.12)]],
	&"paddling_pool": [[Vector3(0, 0.2, 0), Vector3(1.7, 0.4, 1.7)]],
	&"pavilion": [[Vector3(-1.45, 1.0, -1.45), Vector3(0.1, 2.0, 0.1)], [Vector3(1.45, 1.0, -1.45), Vector3(0.1, 2.0, 0.1)],
		[Vector3(-1.45, 1.0, 1.45), Vector3(0.1, 2.0, 0.1)], [Vector3(1.45, 1.0, 1.45), Vector3(0.1, 2.0, 0.1)]],
	&"picnic_table": [[Vector3(0, 0.37, 0), Vector3(1.8, 0.74, 0.62)], [Vector3(0, 0.22, -0.62), Vector3(1.8, 0.44, 0.26)], [Vector3(0, 0.22, 0.62), Vector3(1.8, 0.44, 0.26)]],
	&"porch_swing": [[Vector3(0, 0.45, 0.05), Vector3(2.0, 0.9, 0.8)]],
	&"rocket": [[Vector3(0, 1.4, 0), Vector3(0.9, 2.8, 0.9)]],
	&"sandbox": [[Vector3(0, 0.09, 0), Vector3(1.7, 0.18, 1.5)]],
	&"sat_dish": [[Vector3(0, 0.95, 0.1), Vector3(0.4, 1.9, 0.4)]],
	&"slide": [[Vector3(0, 0.6, 0.55), Vector3(0.75, 1.2, 1.6)]],
	&"solar_rack": [[Vector3(0, 0.6, 0), Vector3(2.1, 1.2, 1.2)]],
	&"stone_lantern": [[Vector3(0, 0.45, 0), Vector3(0.4, 0.9, 0.4)]],
	&"string_lights": [[Vector3(-2.24, 1.1, 0), Vector3(0.24, 2.2, 0.24)], [Vector3(2.24, 1.1, 0), Vector3(0.24, 2.2, 0.24)]],
	&"trampoline": [[Vector3(0, 0.37, 0), Vector3(2.7, 0.74, 2.7)]],
	&"treehouse": [[Vector3(0, 1.4, 0.08), Vector3(0.6, 2.8, 0.6)]],
	&"trestle_bench": [[Vector3(0, 0.44, 0), Vector3(1.7, 0.88, 0.7)]],
	&"tyre_swing": [[Vector3(-0.55, 1.4, 0), Vector3(0.5, 2.8, 0.5)]],
	&"veg_bed": [[Vector3(0, 0.17, 0), Vector3(2.0, 0.34, 0.95)]],
	&"weather_station": [[Vector3(0, 1.0, 0), Vector3(0.3, 2.0, 0.3)]],
	&"wheelbarrow": [[Vector3(0, 0.33, 0), Vector3(0.6, 0.66, 1.3)]],
}
## Vorgarten der Spieler (Nr. 42), von Hand: neben Einfahrt, Lieferplatz, Kurierweg und Protestgruppe
## [Modell, x, z, Drehung in Grad (0 = Vorderseite zur Straße), Farbe]
const FORTY_TWO := [
	[&"paddling_pool", 11.6, 9.3, 0.0, Color("3f8fd0")],
	[&"stake_sign", 9.6, 10.4, 12.0, Color.WHITE],
	[&"deck_chair", 13.6, 8.7, 28.0, Color("d95b4e")],
	[&"cooler", 14.4, 9.6, -20.0, Color("3f9a82")],
	[&"flamingo", 9.7, 8.2, 40.0, Color.WHITE],
	[&"flamingo", 13.2, 10.9, -65.0, Color.WHITE],
	[&"gnome_coder", 8.5, 11.3, 15.0, Color("d95b4e")],
	[&"gnome", -13.3, 8.6, 30.0, Color("3f9a82")],
]

static var _baked := {}          ## "Modell|Farbe" → {"solid", "alpha", "glow"} (MeshSource)
static var _alpha: StandardMaterial3D
static var _lit: StandardMaterial3D

var spots: DecorSpots
var plan: GardenPlan
var _mowers: Array[Dictionary] = []      ## {"node", "path", …}
var _cups: Array[Node3D] = []
var _toys: Array[Dictionary] = []        ## {"node", "toy"}
var _glowing: Array[MeshInstance3D] = []
var _lamps: Array[OmniLight3D] = []
var _seen := {}                          ## Körper → letzte Position, für das Umkippen
var _tick := 0.0
var _evening := false


func _init(free_spots: DecorSpots) -> void:
	spots = free_spots


func _ready() -> void:
	file = GardenPlan.FILE
	sight = CLOSE
	if not ResourceLoader.exists(ModelLib.DIR + file):
		return
	plan = GardenPlan.new(spots)
	plan.publish()
	var step := step_height()
	for g in plan.gardens:
		_draw_garden(g.pieces, step)
		if not g.mower.is_empty():
			_add_mower(g.mower)
		for at: Vector3 in g.lights:
			_add_lamp(at)
	var own := forty_two(spots)
	for p in own:
		if p.model not in GardenPlan.OPEN_BELOW:
			var foot: Rect2 = GardenPlan.SIZE[p.model]
			var xf: Transform3D = p.xf
			var c := xf * Vector3(foot.get_center().x, 0, foot.get_center().y)
			spots.cover(Vector2(c.x, c.z), foot.size * 0.5, Vector2(xf.basis.x.x, xf.basis.x.z).normalized())
	_draw_garden(own, step)
	_label_sign()


## Die Stücke für Nr. 42 auf dem Gelände.
static func forty_two(on: DecorSpots) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var variants := Variants.new(GardenPlan.SEED)
	for e: Array in FORTY_TWO:
		out.append({"model": e[0], "xf": on.ground(Vector2(e[1], e[2]), PI + deg_to_rad(e[3])), "color": e[4]})
		variants.disguise(out[-1], "color", &"wohngebiet")
	return out


## Die Gärten stehen: Was nur verschmolzen wurde, braucht niemand mehr.
static func forget() -> void:
	for key: String in _baked.keys():
		if not _baked[key].values().any(func(m: MeshSource) -> bool: return m.is_drawn()):
			_baked.erase(key)


## Oberkante der Stufe vor den Haustüren im Bausatz, damit die Fußmatte aufliegt.
static func step_height() -> float:
	var door := Kit.mesh(&"wall_door")
	var top := 0.0
	if door:
		for i in door.get_surface_count():
			for v: Vector3 in MeshSource.read(door, i)[Mesh.ARRAY_VERTEX]:
				if v.z > 0.5 and v.y < 0.4:
					top = maxf(top, v.y)
	return top


# --- Zeichnen ---------------------------------------------------------------------------------

func _draw_garden(pieces: Array[Dictionary], step: float) -> void:
	if pieces.is_empty():
		return
	var center := Vector3.ZERO
	for p in pieces:
		center += p.xf.origin / pieces.size()
	var tools := {}
	var windy := {}                          ## Netze mit Pflanzen darin
	for p in pieces:
		var model: StringName = p.model
		var xf: Transform3D = p.xf
		if String(model).begins_with("doormat"):
			xf.origin.y += step
		for box: Array in SOLIDS.get(model, []):
			block(xf * Transform3D(Basis(), box[0]), box[1])
		if not SOLIDS.has(model) and GardenPlan.SIZE.has(model) and model not in UNDERFOOT:
			spots.mark_low(xf, GardenPlan.SIZE[model])
		if TIPPING.has(model):
			_add_toy(p)
			continue
		if model == &"paddling_pool":
			add_child(PoolWater.new(xf))
		if model == &"weather_station":
			var cups := _moving(&"weather_cups", Color.WHITE)
			cups.position = xf * Vector3(0.34, 2.45, 0.0)
			_cups.append(cups)
		var meshes := baked(p.get("look", model), p.color, p.get("look_file", GardenPlan.FILE))
		var mark := BreakMark.piece(p.get("look_file", GardenPlan.FILE), p.get("look", model), xf)
		xf.origin -= center
		for kind: String in meshes:
			var layer: String = ("far" if model in TALL else "near") if kind == "solid" else kind
			if not tools.has(layer):
				tools[layer] = SurfaceTool.new()
				(tools[layer] as SurfaceTool).begin(Mesh.PRIMITIVE_TRIANGLES)
			var look: StringName = p.get("look", model)
			var look_file: String = p.get("look_file", GardenPlan.FILE)
			BreakMark.append(tools[layer], PlantWind.along_wall(meshes[kind], xf.basis, look, look_file), 0, xf, mark)
			if kind == "solid" and PlantWind.moves(look, look_file):
				windy[layer] = true
	for layer: String in tools:
		var mi := MeshInstance3D.new()
		mi.mesh = (tools[layer] as SurfaceTool).commit()
		mi.position = center
		_finish(mi, layer)
		if windy.has(layer):
			mi.material_override = PlantWind.material()
		BreakMark.seal(tools[layer], mi.mesh, Transform3D(Basis(), center), mi.material_override)
		add_child(mi)


func _finish(mi: MeshInstance3D, layer: String) -> void:
	mi.material_override = _alpha_material() if layer == "alpha" else Kit.material("tint")
	mi.visibility_range_end = FAR if layer in ["far", "alpha"] else CLOSE
	mi.visibility_range_end_margin = FADE
	mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	if layer in ["alpha", "glow"]:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if layer == "glow":
		_glowing.append(mi)


## Einzelnes Stück als eigener Knoten, für alles, was sich bewegt.
func _moving(model: StringName, color: Color, from := GardenPlan.FILE) -> Node3D:
	var root := Node3D.new()
	var meshes := baked(model, color, from)
	for kind: String in meshes:
		var mi := MeshInstance3D.new()
		mi.mesh = MeshSource.drawable(meshes[kind])
		_finish(mi, "near" if kind == "solid" else kind)
		root.add_child(mi)
	add_child(root)
	return root


## Netze eines Modells in einer Farbe, je Art zu einer Fläche verschmolzen: „solid“ (matt), „alpha“
## (Glas, Netz), „glow“ (leuchtet abends warm) und „neon“ (leuchtet abends in seiner Farbe). Es sind
## Vorlagen (MeshSource); zum Zeichnen MeshSource.drawable() nehmen.
static func baked(model: StringName, color: Color, from := GardenPlan.FILE) -> Dictionary:
	var key := "%s|%s|%s" % [from, model, color.to_html()]
	if _baked.has(key):
		return _baked[key]
	var out := {}
	var shape := ModelShelf.take(from, model)
	if shape == null:
		push_error("Modell fehlt: %s/%s" % [from, model])
		return out
	var tint := {"tint": color, "tint_dark": color.darkened(0.15), "tint_light": color.lightened(0.35)}
	var tools := {}
	for i in shape.mesh.get_surface_count():
		var src := shape.mesh.surface_get_material(i)
		var mat := src.resource_name.trim_prefix("swf_") if src else ""
		var kind := "alpha" if mat in ALPHA else "glow" if mat in GLOW else "neon" if mat.begins_with("home_neon") else "solid"
		var c: Color = Palette.natural(tint[mat]) if tint.has(mat) else ModelLib.material(mat).albedo_color
		var arrays := MeshSource.read(shape.mesh, i)
		var colors := PackedColorArray()
		colors.resize((arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size())
		colors.fill(c)
		var lean := []
		lean.resize(Mesh.ARRAY_MAX)
		for channel: int in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_INDEX]:
			lean[channel] = arrays[channel]
		lean[Mesh.ARRAY_COLOR] = colors
		var wind := PlantWind.weights(model, from, mat, arrays[Mesh.ARRAY_VERTEX]) if kind == "solid" else PackedVector2Array()
		if not wind.is_empty():
			lean[Mesh.ARRAY_TEX_UV2] = wind
		if not tools.has(kind):
			tools[kind] = SurfaceTool.new()
			(tools[kind] as SurfaceTool).begin(Mesh.PRIMITIVE_TRIANGLES)
		(tools[kind] as SurfaceTool).append_from(MeshSource.made([lean]), 0, Transform3D())
	for kind: String in tools:
		out[kind] = MeshSource.made([(tools[kind] as SurfaceTool).commit_to_arrays()])
	shape.free()
	_baked[key] = out
	return out


static func _alpha_material() -> StandardMaterial3D:
	if _alpha == null:
		_alpha = StandardMaterial3D.new()
		_alpha.vertex_color_use_as_albedo = true
		_alpha.vertex_color_is_srgb = true
		_alpha.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_alpha.roughness = 0.25
	return _alpha


static func _lit_material() -> StandardMaterial3D:
	if _lit == null:
		_lit = StandardMaterial3D.new()
		_lit.vertex_color_use_as_albedo = true
		_lit.vertex_color_is_srgb = true
		_lit.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_lit.albedo_color = Color(1.35, 1.05, 0.66)   # wärmer und heller als das Lampenglas am Tag
	return _lit


## Schild der Spieler am Planschbecken.
func _label_sign() -> void:
	for p in forty_two(spots):
		if p.model == &"stake_sign":
			var text := Shapes.label(tr("COOLING R&D\nDo not drink"), 26, Palette.INK)
			text.outline_size = 0
			text.transform = p.xf * Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0.78, -0.034))
			add_child(text)


# --- Bewegung ---------------------------------------------------------------------------------

func _add_mower(m: Dictionary) -> void:
	var node := _moving(&"mower", m.color)
	node.transform = GardenPlan.mower_at(m, _hours())
	_mowers.append(m.merged({"node": node}))


func _add_toy(p: Dictionary) -> void:
	var node := _moving(p.get("look", p.model), p.color, p.get("look_file", GardenPlan.FILE))
	node.transform = p.xf
	_toys.append({"node": node, "toy": TipToy.new(p.xf, TIPPING[p.model][0], TIPPING[p.model][1])})


func _add_lamp(at: Vector3) -> void:
	var lamp := OmniLight3D.new()
	lamp.position = at
	lamp.light_color = Color("ffc777")
	lamp.light_energy = 1.1
	lamp.omni_range = 6.0
	lamp.omni_attenuation = 1.3
	lamp.shadow_enabled = false
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 45.0
	lamp.distance_fade_length = 15.0
	lamp.visible = false
	add_child(lamp)
	_lamps.append(lamp)


func _process(delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var eye := cam.global_position
	var hours := _hours()
	for m in _mowers:
		var node: Node3D = m.node
		if node.position.distance_to(eye) < MOVING:
			node.transform = GardenPlan.mower_at(m, hours)
	for cups in _cups:
		if cups.position.distance_to(eye) < MOVING * 0.6:
			cups.rotate_y(-delta * 4.5)
	for t in _toys:
		if (t.toy as TipToy).step(delta):
			(t.node as Node3D).transform = (t.toy as TipToy).pose()
	_tick -= delta
	if _tick <= 0.0:
		_nudge(0.1 - _tick)
		_tick = 0.1
		_light(hours >= EVENING or hours < MORNING)


## Wer eine Figur streift, wirft sie um: Blobs mit dem Körper, der Van mit seiner ganzen Fläche.
func _nudge(delta: float) -> void:
	var tree := get_tree()
	var bodies := tree.get_nodes_in_group("blobs") + tree.get_nodes_in_group("vehicles")
	for body: Node3D in bodies:
		var at := body.global_position
		var move: Vector3 = at - _seen.get(body, at)
		_seen[body] = at
		var speed := Vector2(move.x, move.z).length() / maxf(delta, 0.001)
		if speed < 0.4 or speed > 60.0:
			continue
		var van := body.is_in_group("vehicles")
		for t in _toys:
			var toy: TipToy = t.toy
			if toy.state != TipToy.STANDING or at.distance_squared_to(toy.base.origin) > 12.0:
				continue
			var from := body.global_transform.affine_inverse() * toy.base.origin
			if van and (absf(from.x) > 1.1 or absf(from.z) > 2.55) or not van and Vector2(from.x, from.z).length() > 0.6:
				continue
			var away := Vector2(toy.base.origin.x - at.x, toy.base.origin.z - at.z).normalized()
			toy.hit(away * 0.5 + Vector2(move.x, move.z).normalized(), speed)


func _light(on: bool) -> void:
	if on == _evening:
		return
	_evening = on
	for mi in _glowing:
		mi.material_override = _lit_material() if on else Kit.material("tint")
	for lamp in _lamps:
		lamp.visible = on


## Uhrzeit der Welt; ohne Welt (Tests) ist Mittag.
func _hours() -> float:
	var world := get_tree().get_first_node_in_group("world")
	return (world.day_night as DayNight).clock.hours if world and world.day_night else 12.0
