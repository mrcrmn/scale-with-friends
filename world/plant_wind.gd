class_name PlantWind
extends RefCounted
## Welche Pflanze wie weit mit dem Wind geht, ohne Nodes. Gerechnet wird im Shader (wind.gdshaderinc),
## hier steht je Pflanzenart, was er dafür braucht: Ausschlag, ruhige Höhe (Topfrand, Pfahl) und Zittern.
## MultiMeshes bekommen die Werte über das Material (material_args), verschmolzene Netze je Ecke im UV2
## (weights): x Ausschlag, y Zittern, beides in Metern. Ohne UV2 steht die Ecke still, deshalb muss sich
## nur melden, was wächst. Was hier nicht steht, bewegt sich nicht (Kakteen, Pilze, Steine, Zimmerpflanzen).

const SHADER := preload("res://world/plant_wind.gdshader")

## Art (Name des Teils oder sein Anfang, der längste Treffer gilt; mit Datei davor nur dort) → Werte:
##   bend     Ausschlag je Meter über calm (siehe lift)
##   calm     bis zu dieser Höhe steht alles still
##   flutter  Zittern des Laubs in Metern
##   only     LEAF: nur Laub bewegt sich, der Rest des Modells steht. WALL: Laub zittert an der Wand entlang
##   plus     diese Materialien gehen zusätzlich mit
##   hold     Kasten im Modell, in dem alles steht
const RULES := {
	# Bäume: Der Stamm biegt sich ab calm mit, sonst rutschte die Krone von ihm herunter
	"tree": {"bend": 0.065, "calm": 1.4, "flutter": 0.03},
	"tree_apple": {"bend": 0.06, "calm": 1.1, "flutter": 0.028},
	"tree_birch": {"bend": 0.075, "calm": 1.2, "flutter": 0.036},
	"tree_dead": {"bend": 0.017, "calm": 1.0},
	"tree_hollow": {"bend": 0.042, "calm": 2.0, "flutter": 0.03},
	"tree_pine": {"bend": 0.042, "calm": 0.8, "flutter": 0.018},
	"tree_pine_young": {"bend": 0.065, "calm": 0.3, "flutter": 0.018},
	"tree_round": {"bend": 0.065, "calm": 1.5, "flutter": 0.03},
	"tree_staked": {"bend": 0.07, "calm": 1.6, "flutter": 0.03},       # Pfähle enden bei 1,6 m
	"tree_tall": {"bend": 0.06, "calm": 1.2, "flutter": 0.034},
	"tree_young": {"bend": 0.075, "calm": 0.9, "flutter": 0.03},
	# Büsche, Hecken, Schilf
	"bush": {"bend": 0.06, "calm": 0.05, "flutter": 0.02},
	"bush_broom": {"bend": 0.09, "calm": 0.05, "flutter": 0.014},
	"bush_dry": {"bend": 0.05, "calm": 0.05, "flutter": 0.006},
	"bush_fern": {"bend": 0.14, "calm": 0.0, "flutter": 0.012},
	"hedge": {"bend": 0.045, "calm": 0.1, "flutter": 0.016},
	"hedge_cut": {"bend": 0.02, "calm": 0.1, "flutter": 0.009},
	"reed": {"bend": 0.17, "calm": 0.0},
	# Wiese
	"grass": {"bend": 0.4, "calm": 0.0},
	"grass_tall": {"bend": 0.32, "calm": 0.0},
	"flower": {"bend": 0.34, "calm": 0.0},
	# Kübel und Bewuchs an der Straße
	"planter": {"bend": 0.13, "calm": 0.53, "flutter": 0.012},
	"planter_dry": {"bend": 0.05, "calm": 0.58},
	"planter_round": {"bend": 0.13, "calm": 0.5, "flutter": 0.012},
	"planter_wood": {"bend": 0.1, "calm": 0.56, "flutter": 0.012},
	"fence_ivy": {"only": &"leaf", "flutter": 0.01},
	"guardrail_grown": {"only": &"leaf", "bend": 0.1, "calm": 0.1, "flutter": 0.006},
	"path_crack": {"only": &"leaf", "bend": 0.4, "calm": 0.02},
	"lamp_basket": {"only": &"leaf", "flutter": 0.012},
	# Gärten
	"flower_bed": {"bend": 0.2, "calm": 0.11},
	"flower_bed_tall": {"bend": 0.17, "calm": 0.12},
	"flower_bed_wild": {"bend": 0.2, "calm": 0.13, "hold": AABB(Vector3(0.36, 0.0, -0.2), Vector3(0.38, 0.8, 0.5))},   # Insektenhotel
	"flower_box": {"bend": 0.3, "calm": 0.0},
	"flower_box_hang": {"only": &"wall", "flutter": 0.012, "plus": ["tint", "tint_light", "home_sun"]},
	"sunflowers": {"bend": 0.09, "calm": 0.06, "flutter": 0.004},
	"tomatoes": {"only": &"leaf", "bend": 0.04, "calm": 0.08, "flutter": 0.007, "plus": ["home_red", "home_orange"]},
	"veg_bed": {"bend": 0.18, "calm": 0.3},
	"veg_bed_beans": {"only": &"leaf", "bend": 0.03, "calm": 0.3, "flutter": 0.01},
	"veg_bed_new": {},
	"pond": {"bend": 0.16, "calm": 0.14},
	"wheelbarrow": {"only": &"leaf", "bend": 0.3, "calm": 0.6, "plus": ["home_sun", "home_pink", "white"]},
	"treehouse": {"only": &"leaf", "bend": 0.01, "calm": 2.4, "flutter": 0.03},
	"tyre_swing": {"only": &"leaf", "bend": 0.012, "calm": 2.2, "flutter": 0.03},
	# Häuser: Efeu und Formschnitt
	"ivy": {"only": &"wall", "flutter": 0.016},
	"topiary": {"bend": 0.05, "calm": 0.38, "flutter": 0.008},
	# Mauern und Höfe
	"climber": {"only": &"wall", "flutter": 0.016},
	"rose_trellis": {"only": &"wall", "flutter": 0.014, "plus": ["tint", "blush", "home_sun", "home_pink", "home_rose"]},
	"wine": {"only": &"wall", "flutter": 0.018, "plus": ["land_grape"]},
	"tuft": {"bend": 0.24, "calm": 0.0},
	"walls.glb/planter": {"bend": 0.24, "calm": 0.26},
	"chassis_bed": {"bend": 0.2, "calm": 0.46},
	# Stadt und Land
	"pflanzring": {"bend": 0.06, "calm": 0.56, "flutter": 0.018, "plus": ["wood"]},
	"lastenrad": {"only": &"leaf", "bend": 0.22, "calm": 0.57},
	"vine_row": {"only": &"leaf", "bend": 0.045, "calm": 0.7, "flutter": 0.016},
	"founder_bus": {"only": &"leaf", "bend": 0.02, "calm": 0.1, "flutter": 0.02},
	"cemetery_arch": {"only": &"leaf", "bend": 0.16, "calm": 0.06},
	"grave_app": {"only": &"leaf", "bend": 0.4, "calm": 0.08},
	"grave_laptop": {"only": &"leaf", "bend": 0.4, "calm": 0.02},
	"grave_obelisk": {"only": &"leaf", "bend": 0.4, "calm": 0.0},
	"grave_round": {"only": &"leaf", "bend": 0.4, "calm": 0.1, "plus": ["land_red", "land_yellow"]},
	"first_commit": {"only": &"leaf", "bend": 0.3, "calm": 0.0},
	"crypto_shed": {"only": &"leaf", "bend": 0.3, "calm": 0.0},
	"fiber_box": {"only": &"leaf", "bend": 0.35, "calm": 0.0},
	"km_stone": {"only": &"leaf", "bend": 0.4, "calm": 0.0},
	"pitch_board": {"only": &"leaf", "bend": 0.35, "calm": 0.0},
}

const LEAVES: Array[String] = ["leaf", "blossom", "home_leaf", "home_leaf_dark", "home_salad", "land_leaf", "land_leaf_dark", "city_leaf",
	"gar_leaf_dry"]
## Bewegt sich nie, auch wenn es höher als der Topfrand reicht (außer es steht in „plus“)
const HARD: Array[String] = ["wood", "steel", "concrete", "home_stone", "home_stone_dark", "home_soil", "home_terra", "city_stone", "city_soil"]
## Biegt sich mit, zittert aber nicht
const TRUNK: Array[String] = ["bark", "birch", "ink", "wood"]
const SOFT := 0.5                 ## ab etwa dieser Höhe über calm wächst der Ausschlag gleichmäßig (wie im Shader)
const ROOTED := 0.3               ## so weit über calm zittert das Laub voll (m)

static var _found := {}           ## "Datei/Name" → Regel
static var _turned := {}          ## [Netz, Drehung] → gedrehte Fassung für Kletterpflanzen
static var _material: ShaderMaterial


## Regel für ein Teil; leer = steht still.
static func rule(model: StringName, file := "") -> Dictionary:
	var id := "%s/%s" % [file, model]
	if not _found.has(id):
		var best := ""
		for key: String in RULES:
			if key.length() > best.length() and (id.begins_with(key) if "/" in key else String(model).begins_with(key)):
				best = key
		_found[id] = RULES.get(best, {})
	return _found[id]


static func moves(model: StringName, file := "") -> bool:
	var r := rule(model, file)
	return float(r.get("bend", 0.0)) > 0.0 or float(r.get("flutter", 0.0)) > 0.0


## Werte für Instances.material(): ein ganzes Teil als MultiMesh.
static func material_args(piece: StringName) -> Array:
	var r := rule(piece)
	return [r.get("bend", 0.0), r.get("calm", 0.0), r.get("flutter", 0.0)]


## So weit geht eine Ecke high Meter über der ruhigen Höhe mit: unten steif, nach oben immer mehr.
static func lift(high: float) -> float:
	var h := maxf(high, 0.0)
	return h * h / (h + SOFT)


## Geht eine Fläche mit diesem Material mit? (Die Höhe entscheidet außerdem, siehe weights.)
static func takes(r: Dictionary, material_name: String) -> bool:
	if material_name in r.get("plus", []):
		return true
	return material_name in LEAVES if r.has("only") else material_name not in HARD


## UV2 für die Ecken einer Fläche; leer, wenn sich nichts bewegt. to_model führt von der Fläche ins Modell,
## denn die ruhige Höhe zählt ab dessen Fuß.
static func weights(model: StringName, file: String, material_name: String, points: PackedVector3Array, to_model := Transform3D()) -> PackedVector2Array:
	var out := PackedVector2Array()
	var r := rule(model, file)
	if r.is_empty() or not takes(r, material_name):
		return out
	out.resize(points.size())
	if r.get("only", &"") == &"wall":
		out.fill(Vector2(climb(0.0), r.flutter))
		return out
	var bend: float = r.get("bend", 0.0)
	var calm: float = r.get("calm", -INF)
	var flutter: float = 0.0 if material_name in TRUNK else r.get("flutter", 0.0)
	var hold: AABB = r.get("hold", AABB())
	for i in points.size():
		var p := to_model * points[i]
		var high := p.y - calm
		if high <= 0.0 or (hold.has_volume() and hold.has_point(p)):
			continue
		out[i] = Vector2(bend * lift(high) if bend > 0.0 else 0.0, flutter * smoothstep(0.0, ROOTED, high))
	return out


## UV2.x einer Kletterpflanze: Richtung der Wand als Winkel, um −1 versetzt, damit sie nie ein Ausschlag ist.
static func climb(yaw: float) -> float:
	return -1.0 - fposmod(yaw, PI)


## Kletterpflanzen kennen ihre Wand: Wer das Netz eines Modells gedreht einbaut, nimmt diese Fassung davon.
## Alle anderen Modelle kommen unverändert zurück.
static func along_wall(mesh: ArrayMesh, basis: Basis, model: StringName, file := "") -> ArrayMesh:
	if rule(model, file).get("only", &"") != &"wall":
		return mesh
	var yaw := snappedf(atan2(basis.x.z, basis.x.x), PI / 12.0)
	var key := [mesh, wrapi(roundi(yaw / (PI / 12.0)), 0, 12)]
	if key[1] == 0:
		return mesh
	if _turned.has(key):
		return _turned[key]
	var out := mesh
	for i in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(i)
		if arrays[Mesh.ARRAY_TEX_UV2] == null:
			continue
		var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV2]
		var hit := false
		for k in uv.size():
			if uv[k].x < 0.0:
				uv[k].x = climb(-1.0 - uv[k].x + yaw)
				hit = true
		if hit:
			if out == mesh:
				out = ArrayMesh.new()
				for before in i:
					_copy(mesh, before, out)
			arrays[Mesh.ARRAY_TEX_UV2] = uv
			out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
			out.surface_set_material(out.get_surface_count() - 1, mesh.surface_get_material(i))
		elif out != mesh:
			_copy(mesh, i, out)
	_turned[key] = out
	return out


static func _copy(from: ArrayMesh, surface: int, to: ArrayMesh) -> void:
	to.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, from.surface_get_arrays(surface))
	to.surface_set_material(to.get_surface_count() - 1, from.surface_get_material(surface))


## Zwischenspeicher leeren, wenn alles gebaut ist.
static func forget() -> void:
	_turned.clear()


## Material für Netze mit UV2. Sieht aus wie Kit.material("tint"); feste Teile dürfen mit hinein.
static func material() -> ShaderMaterial:
	if _material == null:
		_material = ShaderMaterial.new()
		_material.shader = SHADER
	return _material


## Pflanzen, die in einem Gebäudemodell stecken: Flächen mit diesem Material (Name aus Blender) wehen
## über der Höhe calm.
static func plant(root: Node, material_name: String, calm: float, bend := 0.06, flutter := 0.016) -> void:
	for mi in ModelLib.meshes(root):
		for i in mi.mesh.get_surface_count():
			var src := mi.mesh.surface_get_material(i)
			if src == null or src.resource_name.trim_prefix("swf_") != material_name:
				continue
			var m := ShaderMaterial.new()
			m.shader = SHADER
			m.set_shader_parameter("albedo", ModelLib.material(material_name).albedo_color)
			m.set_shader_parameter("sway", bend)
			m.set_shader_parameter("calm", calm)
			m.set_shader_parameter("flutter", flutter)
			mi.set_surface_override_material(i, m)
