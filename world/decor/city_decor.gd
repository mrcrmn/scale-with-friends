class_name CityDecor
extends DecorSet
## Plätze und Straßenraum der Stadt: zeichnet den CityPlan (dort stehen alle Regeln), beschriftet
## die Schilder und bewegt, was sich bewegen soll: Brunnen, Fahnen, Schaukel, Wippe, Ampellicht,
## Tauben und ein paar Blobs. Was steht, backt CityBake je Gruppe zu einem Netz.
## Nur Optik, bei allen Spielern gleich, nichts wird übertragen.

const SHADERS := "res://world/decor/shaders/"
const TEXT_SIGHT := 38.0         ## Beschriftungen verschwinden früher als ihr Schild
const PEOPLE_NEAR := 36.0        ## so nah entstehen die Blobs
const PEOPLE_FAR := 44.0
const LAMP_SIGHT := 45.0
const LAMP_ON := 20.7            ## wie die Straßenlaternen: von der Dämmerung bis nach Sonnenaufgang
const LAMP_OFF := 5.8
const CHECK_S := 0.4
const SIGHT_SMALL := 95.0        ## Gruppen aus Kleinteilen (Parkuhren, Plakate, Verteiler)
const PIXEL := 0.004             ## Label3D: Meter je Punkt Schriftgröße

## Einzeln aufgestellt statt gebündelt: eigenes Material oder eigene Bewegung
const LIVE: Array[StringName] = [&"brunnen_wasser", &"brunnen_regen", &"grube", &"fahne", &"schaukel_sitz", &"wippe_balken"]

const STOPS: Array[String] = ["Overfit Avenue", "Token Square", "Kernel Street", "Gradient Hill"]

## Beschriftung je Modell: [Text, Größe, Farbe, Ort, Drehung um Y (oder Euler), leuchtet]
## Vorderseite der Modelle ist -Z, also Drehung PI. {stop} setzt den Namen der Haltestelle ein.
const INK := Color("3b3a4a")
const PAPER := Color("f1f0ea")
const AMBER := Color("ffb84a")
const TEXTS := {
	&"haltestelle": [
		["{stop}", 14, PAPER, Vector3(-0.90, 1.722, 0.648), PI, false],
		["42  Harbor   NaN min\n 7  Campus   cancelled", 13, AMBER, Vector3(0.90, 2.29, -0.674), PI, true],
		["VERDIA\nTITAN'T", 50, INK, Vector3(-1.8875, 1.77, 0.10), -PI * 0.5, false],
		["Now in stock\n(in theory)", 26, INK, Vector3(-1.8875, 0.46, 0.10), -PI * 0.5, false],
		["VERDIA\nTITAN'T", 50, INK, Vector3(-1.7125, 1.77, 0.10), PI * 0.5, false],
		["Now in stock\n(in theory)", 26, INK, Vector3(-1.7125, 0.46, 0.10), PI * 0.5, false],
	],
	&"haltestellenschild": [
		["{stop}", 15, INK, Vector3(0.0140, 2.10, -0.315), PI * 0.5, false],
		["{stop}", 15, INK, Vector3(-0.0140, 2.10, -0.315), -PI * 0.5, false],
		["42 · 7", 24, PAPER, Vector3(0.0140, 1.90, -0.19), PI * 0.5, false],
		["42 · 7", 24, PAPER, Vector3(-0.0140, 1.90, -0.19), -PI * 0.5, false],
	],
	&"parkuhr": [["NO COINS.\nTOKENS\nONLY.", 6, INK, Vector3(0, 1.27, 0.0815), 0.0, false]],
	&"verteiler": [["FIBER READY*", 13, INK, Vector3(-0.31, 0.60, -0.2125), PI, false], ["*since 2019", 9, INK, Vector3(-0.31, 0.53, -0.2125), PI, false]],
	&"ladesaeule": [["QUEUE: 37\nETA: Q4", 13, Color("7ff0b8"), Vector3(0, 1.22, -0.1650), PI, true]],
	&"wahlplakat_a": [["MAKE UPTIME\nGREAT AGAIN", 25, PAPER, Vector3(0, 0.625, -0.0145), PI, false]],
	&"wahlplakat_b": [["I READ THE\nWHOLE PAPER", 25, PAPER, Vector3(0, 0.625, -0.0145), PI, false]],
	&"wahlplakat_c": [["AS AN AI, I CANNOT\nLOSE ELECTIONS", 20, PAPER, Vector3(0, 0.625, -0.0145), PI, false]],
	&"bauschild": [
		["FIBER COMING SOON", 44, PAPER, Vector3(0, 2.18, -0.0245), PI, false],
		["since 2019", 74, INK, Vector3(0, 1.80, -0.0235), PI, false],
		["Your street is almost online.", 21, INK, Vector3(0.30, 1.47, -0.0235), PI, false],
		["Phase 1 of 1: dig hole", 21, INK, Vector3(0.30, 1.33, -0.0235), PI, false],
		["Budget: yes   Progress: 99 %", 22, PAPER, Vector3(0, 1.0, -0.0245), PI, false],
	],
	&"denkmal": [
		["THE FOUNDER", 28, PAPER, Vector3(0, 1.09, -0.7315), PI, false],
		["Moved fast.\nBroke this plaza.\nShipped on a Friday.", 18, PAPER, Vector3(0, 0.85, -0.7315), PI, false],
	],
	&"brunnen": [
		["THE CLOUD", 17, PAPER, Vector3(0, 0.335, -2.870), PI, false],
		["just someone else's fountain", 11, PAPER, Vector3(0, 0.265, -2.876), PI, false],
	],
	&"rutsche": [["MAX. 10\nCONCURRENT USERS", 20, INK, Vector3(0, 2.50, 0.078), PI, false]],
	&"koffer": [["WILL PLAY\nFOR COMPUTE", 10, PAPER, Vector3(-0.28, 0.298, 0.272), Vector3(-0.38, PI, 0), false]],
	&"aushang": [
		["NO HUMMING\nAFTER 10 PM\n\ncitizens'\ninitiative", 11, INK, Vector3(0.60, 1.65, -0.0590), PI, false],
		["LOST CAT\nanswers to\n/dev/null", 10, INK, Vector3(0.20, 1.68, -0.0590), PI, false],
		["Town hall now\nruns on prompts.\nPlease be polite.", 9, INK, Vector3(0.58, 1.13, -0.0590), PI, false],
		["Yoga for\non-call\nengineers\n(3 am)", 9, INK, Vector3(0.18, 1.21, -0.0590), PI, false],
		["PETITION\nMore trees,\nfewer\ndecision trees", 10, INK, Vector3(-0.24, 1.60, -0.0590), PI, false],
		["Fiber\nupdate:\n\nno.", 13, INK, Vector3(-0.62, 1.68, -0.0590), PI, false],
		["Piano, free.\nVery heavy.", 10, INK, Vector3(-0.24, 1.08, -0.0590), PI, false],
		["Chess partner\nwanted.\n\nHuman, please.", 9, INK, Vector3(-0.62, 1.21, -0.0590), PI, false],
	],
}
## Lichter in der Nacht: [Ort im Modell, Farbe, Reichweite, Stärke]
const LAMPS := {
	&"haltestelle": [[Vector3(0, 2.25, -0.2), Color("ffe9c4"), 6.0, 1.5]],
	&"buecherzelle": [[Vector3(0, 1.7, -0.1), Color("ffdf9e"), 4.5, 1.1]],
	&"brunnen": [[Vector3(0, 2.3, -0.6), Color("bfe0ff"), 8.5, 1.6]],
	&"denkmal": [[Vector3(0, 1.9, -2.2), Color("ffe2b0"), 5.5, 1.2]],
	&"litfass": [[Vector3(0, 2.5, -1.1), Color("ffe9c4"), 4.5, 0.9]],
}

var spots: DecorSpots
var plan: CityPlan
var people: Array[CityPerson] = []
var _swings: Array[Node3D] = []
var _seesaws: Array[Node3D] = []
var _swing_rest: Array[Basis] = []       ## Lage in Ruhe
var _beam_rest: Array[Basis] = []
var _lamps: Array[OmniLight3D] = []
var _dark := false
var _check := 0.0
var _t := 0.0


func _init(free_spots: DecorSpots) -> void:
	spots = free_spots


func _ready() -> void:
	file = "city_decor.glb"
	name = "Stadt"
	_claim_street()
	plan = CityPlan.new(spots)
	var stops := 0
	var bakes := {}                      ## Gruppe → CityBake
	for it in plan.items:
		if it.model == &"haltestelle":
			stops += 1
		if it.model in LIVE:
			_live(it)
		else:
			_bake(bakes, it)
		_write(it.model, it.xf, tr(STOPS[(stops - 1) % STOPS.size()]) if stops > 0 else "")
		_light(it.model, it.xf)
	for b in plan.blocks:
		block(b.xf, b.size)
	for gi: int in bakes:
		_draw_group(plan.groups[gi], bakes[gi])
	for f in plan.flocks:
		var birds := Flock.new(f.pos, f.radius, f.count, CityPlan.SEED + people.size() + int(f.count), spots.layout.height)
		add_child(PigeonFlock.new(birds, CityPlan.PIGEON))
	for p in plan.people:
		var spot := TalkSpot.new(StringName("city_" + p.role), "city/%d" % people.size(), 0, TalkSpot.SIZE * CityPerson.SIZE)
		spot.transform = p.xf
		add_child(spot)
		people.append(CityPerson.new(p.role, p.xf, people.size(), spot))


## Bäume am Straßenrand und Büsche kennt DecorSpots nicht: hier als belegt eintragen.
func _claim_street() -> void:
	var world := get_tree().get_first_node_in_group(&"world")
	var street := world.get_node_or_null(^"Strasse") if world else null
	if street:
		for n in street.get_children():
			if n is StaticBody3D:
				spots.claim(Vector2((n as Node3D).position.x, (n as Node3D).position.z), 0.55)
	# Büsche zählen für kleine Deko nicht, auf einem Platz stören sie
	var nature := world.get_node_or_null(^"Natur") as Nature if world else null
	if nature:
		for it in nature.plan.items:
			if it.kind == &"bush":
				spots.claim(Vector2(it.pos.x, it.pos.z), 0.8 * float(it.scale))
	claim_street_plan(spots)


## Gibt es einen Plan für den Straßenrand (Klasse StreetPlan), dessen Teile ebenfalls meiden.
static func claim_street_plan(free_spots: DecorSpots) -> void:
	for c: Dictionary in ProjectSettings.get_global_class_list():
		if c["class"] != &"StreetPlan":
			continue
		var script := load(c.path) as GDScript
		if script == null or not script.can_instantiate():
			return
		var street: RefCounted = script.new(free_spots.town)
		for it: Dictionary in street.get(&"items"):
			if it.piece in [&"path_slab", &"manhole"]:
				continue
			var at: Vector3 = it.pos if it.has("pos") else (it.xf as Transform3D).origin
			free_spots.claim(Vector2(at.x, at.z), 0.9 if it.piece in [&"fence", &"bench"] else 0.45)


# --- Aufbau ---------------------------------------------------------------------------------------

## Ein stehendes Teil in das Netz seiner Gruppe legen, Koordinaten ab der Mitte der Gruppe.
func _bake(bakes: Dictionary, it: Dictionary) -> void:
	if not bakes.has(it.group):
		bakes[it.group] = CityBake.new()
		bakes[it.group].home = Transform3D(Basis(), _middle(plan.groups[it.group]))
	var xf: Transform3D = it.xf
	(bakes[it.group] as CityBake).add(file, it.model, Transform3D(xf.basis, xf.origin - _middle(plan.groups[it.group])), it.color)
	if it.solid != Vector3.ZERO:
		block(xf * Transform3D(Basis(), Vector3.UP * float(it.solid.y) * 0.5), it.solid)


func _draw_group(g: Dictionary, bake: CityBake) -> void:
	var size: Vector2 = g.size
	for mesh: ArrayMesh in [bake.matte(), bake.bright()]:
		if mesh == null:
			continue
		var mi := MeshInstance3D.new()
		mi.name = String(g.kind).capitalize()
		mi.mesh = mesh
		mi.position = _middle(g)
		mi.visibility_range_end = (sight if size.length() > 6.0 else SIGHT_SMALL) + size.length() * 0.5
		mi.visibility_range_end_margin = FADE
		mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		if mesh.surface_get_material(0) not in [Kit.material("tint"), PlantWind.material()]:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi, true)


static func _middle(g: Dictionary) -> Vector3:
	return Vector3(g.pos.x, 0.0, g.pos.y)


## Ein Teil mit eigener Bewegung oder eigenem Material.
func _alone(it: Dictionary) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = CityBake.model(file, it.model, it.color)
	mi.transform = it.xf
	mi.visibility_range_end = sight
	add_child(mi)
	return mi


func _write(model: StringName, xf: Transform3D, stop: String) -> void:
	for t: Array in TEXTS.get(model, []):
		var l := Shapes.label((tr(t[0]) as String).replace("{stop}", stop), t[1], t[2])
		# Kleine Schrift feiner rastern, sonst wird sie aus der Nähe matschig
		var fine := 3 if int(t[1]) < 30 else 2
		l.font_size = int(t[1]) * fine
		l.pixel_size = PIXEL / fine
		l.outline_size = 0
		l.double_sided = false
		l.shaded = not t[5]
		l.line_spacing = -float(t[1]) * fine * 0.12
		l.transform = xf * Transform3D(Basis.from_euler(t[4]) if t[4] is Vector3 else Basis(Vector3.UP, t[4]), t[3])
		l.visibility_range_end = clampf(float(t[1]) * 1.4, 12.0, TEXT_SIGHT)
		l.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(l)


func _light(model: StringName, xf: Transform3D) -> void:
	for d: Array in LAMPS.get(model, []):
		var l := OmniLight3D.new()
		l.position = xf * (d[0] as Vector3)
		l.light_color = d[1]
		l.omni_range = d[2]
		l.light_energy = d[3]
		l.light_specular = 0.2
		l.distance_fade_enabled = true
		l.distance_fade_begin = LAMP_SIGHT
		l.distance_fade_length = 12.0
		l.visible = false
		add_child(l)
		_lamps.append(l)


func _live(it: Dictionary) -> void:
	match it.model:
		&"brunnen_wasser":
			var water := _alone(it)
			water.material_override = _shader("fountain_water")
			water.visibility_range_end = 90.0
		&"brunnen_regen":
			_add_mesh(rain_mesh(), it.xf, _shader("fountain_rain"), 70.0)
		&"grube":
			var hole := PlaneMesh.new()
			hole.size = Vector2(2.7, 1.5)
			_add_mesh(hole, it.xf, _shader("pit"), 90.0)
		&"fahne":
			var flag := _alone(it)
			var mat := _shader("flag")
			var i := CityPlan.FLAGS.find(it.color)
			mat.set_shader_parameter("cloth", Palette.natural(it.color))
			mat.set_shader_parameter("phase", i * 1.7)
			mat.set_shader_parameter("emblem", i)
			flag.material_override = mat
			flag.extra_cull_margin = 0.5
		&"schaukel_sitz":
			_swings.append(_alone(it))
			_swing_rest.append((it.xf as Transform3D).basis)
		&"wippe_balken":
			_seesaws.append(_alone(it))
			_beam_rest.append((it.xf as Transform3D).basis)
	# Die Bewegung rechnet je Bild, nicht im Physiktakt
	(get_child(-1) as Node).physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


func _add_mesh(mesh: Mesh, xf: Transform3D, mat: Material, seen: float) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.transform = xf
	mi.material_override = mat
	mi.visibility_range_end = seen
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


static func _shader(file_name: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(SHADERS + file_name + ".gdshader")
	return m


## Fäden vom Wolkenboden bis zum Wasser: je zwei gekreuzte Streifen, UV.y in Metern.
static func rain_mesh(count := 70, top := 2.92, bottom := 0.39) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	for k in count:
		var a := k * 2.39996
		var r := sqrt((k + 0.5) / count)
		var at := Vector3(cos(a) * r * 1.62, 0, sin(a) * r * 0.80)
		var turn := a * 1.7
		var wide := 0.012 + 0.006 * (k % 3)
		st.set_color(Color(fposmod(k * 0.618, 1.0), 0, 0))
		for side in [Vector3(cos(turn), 0, sin(turn)) * wide, Vector3(-sin(turn), 0, cos(turn)) * wide]:
			var quad := [[at - side, 0.0, top], [at + side, 1.0, top], [at + side, 1.0, bottom], [at - side, 0.0, bottom]]
			for i in [0, 1, 2, 0, 2, 3]:
				st.set_uv(Vector2(quad[i][1], quad[i][2]))
				st.add_vertex(quad[i][0] + Vector3.UP * float(quad[i][2]))
	return st.commit()


# --- Bewegung ---------------------------------------------------------------------------------------

func _process(delta: float) -> void:
	_t += delta
	_check -= delta
	if _check <= 0.0:
		_check = CHECK_S
		_look_around()
	for i in _swings.size():
		# Die besetzte Schaukel schwingt weit, die leere nur im Wind
		var wide := 0.42 if i % 2 == 0 and _swinging() else 0.07 + 0.04 * sin(_t * 0.31 + i)
		_swings[i].basis = _swing_rest[i] * Basis(Vector3.RIGHT, sin(_t * 2.35 + i * 1.9) * wide)
	for i in _seesaws.size():
		_seesaws[i].basis = _beam_rest[i] * Basis(Vector3.BACK, 0.255 + 0.012 * sin(_t * 0.9 + i))
	for p in people:
		if p.model:
			p.step(delta, _swings)


func _swinging() -> bool:
	for p in people:
		if p.role == &"kid":
			return p.model != null
	return false


static func lamps_on(hours: float) -> bool:
	return hours >= LAMP_ON or hours < LAMP_OFF


## Blobs nur in der Nähe, Lampen nur bei Dunkelheit.
func _look_around() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam:
		for p in people:
			var d := cam.global_position.distance_to(p.xf.origin)
			if p.model == null and d < PEOPLE_NEAR:
				p.enter(self)
			elif p.model != null and d > PEOPLE_FAR:
				p.leave()
	var world := get_tree().get_first_node_in_group(&"world")
	var sky: Variant = world.get(&"day_night") if world else null
	var dark: bool = sky != null and lamps_on(sky.clock.hours)
	if dark != _dark:
		_dark = dark
		for l in _lamps:
			l.visible = dark
