class_name TownPower
extends Node3D
## Was man vom Stromverkauf in der Welt sieht. Je größer der Anteil der Stadt, der an euch hängt, desto mehr
## Firmenfarbe: Tafel am Umspannwerk (Stufe 1), Banner an den Laternen (2), Tücher und Wimpel am Rathaus (3).
## Hängt das ganze Tal daran, wartet vor dem Rathaus eine Bühne mit dem großen Schalter; nach der Feier bleibt er
## als Denkmal. Liest nur Game.sim.power_market, das Gäste gespiegelt bekommen: Laden und spätes Beitreten
## ergeben deshalb dasselbe Bild. Wo alles steht, sagt TownPartyPlan.

enum Phase { NONE, WAITING, PARTY, STATUE }

const FILE := "town_power.glb"
const PARTY_H := 3.0                           ## Spielstunden, die nach dem Schalter gefeiert wird
const CHECK := 0.4                             ## s zwischen zwei Blicken in die Simulation
const TIDY := 45.0                             ## abgebaut wird erst, wenn niemand mehr so nah ist
const SIGHT := 170.0
const TEXT_SIGHT := 60.0
const PENNANT := 0.62                          ## Abstand der Wimpel
const FIREWORK_S := 22.0
const SWITCH_AT := Vector3(0.0, 0.6, 0.55)
const LECTERN_AT := Vector3(-1.75, 0.6, -0.35)
const MAYOR_AT := Vector3(-1.72, 0.6, 0.42)

var world: Node
var plan: TownPartyPlan
var phase := Phase.NONE
var lever: PowerSwitch
var crowd: PartyCrowd

var _t := 0.0
var _groups := {}                              ## Name → [Signatur, Node3D]
var _main := StandardMaterial3D.new()          ## Firmenfarbe und Akzent, von allen Teilen geteilt
var _accent := StandardMaterial3D.new()
var _lamp: OmniLight3D
var _board_lamp: OmniLight3D
var _boost := 0.0
var _started := false


func _init(game_world: Node, spots: DecorSpots) -> void:
	world = game_world
	name = "TownPower"
	plan = TownPartyPlan.new(spots)


func _ready() -> void:
	Game.sim_event.connect(_on_event)
	_look()
	_started = true


## Stand der Feier aus der Simulation.
static func phase_of(m: PowerMarket, now: float) -> Phase:
	if m == null or m.powered_h < 0.0:
		return Phase.NONE
	if not m.is_switched():
		return Phase.WAITING
	return Phase.PARTY if now - m.switched_h < PARTY_H else Phase.STATUE


func _process(delta: float) -> void:
	_t += delta
	if _t >= CHECK:
		_t = 0.0
		_look()
	if is_instance_valid(_board_lamp):
		_board_lamp.visible = Street.lamps_on(world.day_night.clock.hours)
	if _lamp:
		_boost = move_toward(_boost, 0.0, delta * 1.4)
		_lamp.visible = Street.lamps_on(world.day_night.clock.hours) or _boost > 0.05
		_lamp.light_energy = 2.6 + _boost * 4.0


## Aufbauen, was zum Stand der Simulation gehört; jede Gruppe nur, wenn sich für sie etwas geändert hat.
func _look() -> void:
	var sim := Game.sim
	if sim == null or sim.power_market == null:
		return
	var b := sim.brand
	var who := hash([b.company, b.primary_color(), b.secondary_color()])
	_main.albedo_color = Palette.mat(b.primary_color()).albedo_color
	_accent.albedo_color = Palette.mat(b.secondary_color()).albedo_color
	for m in [_main, _accent]:
		m.roughness = 0.85
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	var s := sim.power_market.stage
	var next := phase_of(sim.power_market, sim.time_h)
	if phase == Phase.PARTY and next == Phase.STATUE and _started and _someone_near():
		next = Phase.PARTY                     # niemandem die Bühne unter den Füßen wegziehen
	phase = next
	var has_party := phase == Phase.WAITING or phase == Phase.PARTY
	_group(&"Board", s >= 1 and plan.has_board, [who, s], _build_board)
	if plan.has_square:
		_group(&"Banners", s >= 2 or has_party, [who], _build_banners)
		_group(&"Hall", s >= 3 or has_party, [who], _build_hall)
		_group(&"Stage", has_party, [who], _build_stage)
		_group(&"Statue", phase == Phase.STATUE, [], _build_statue)
	if crowd:
		crowd.cheering = phase == Phase.PARTY


func _group(id: StringName, wanted: bool, sig: Array, build: Callable) -> void:
	var have: Array = _groups.get(id, [0, null])
	var want := hash(sig) + 1 if wanted else 0
	if have[0] == want:
		return
	if have[1]:
		(have[1] as Node3D).queue_free()
	var root: Node3D = null
	if wanted:
		root = Node3D.new()
		root.name = String(id)
		add_child(root)
		build.call(root, have[0] == 0 and _started)
	_groups[id] = [want, root]


func _someone_near() -> bool:
	return (world.blobs as Dictionary).values().any(func(p: Node3D) -> bool:
		return is_instance_valid(p) and p.global_position.distance_to(plan.stage.origin) < TIDY)


# --- Teile ------------------------------------------------------------------------------

func _take(root: Node3D, model: StringName, xf: Transform3D, sight := SIGHT) -> MeshInstance3D:
	var mi := ModelShelf.take(FILE, model)
	_dress(mi, {"tint": _main, "tint_light": _accent})
	mi.transform = xf
	mi.visibility_range_end = sight
	mi.visibility_range_end_margin = 8.0
	mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	root.add_child(mi)
	return mi


static func _dress(mi: MeshInstance3D, swap: Dictionary) -> void:
	for i in mi.mesh.get_surface_count():
		var src := mi.mesh.surface_get_material(i)
		var key := src.resource_name.trim_prefix("swf_") if src else ""
		if swap.has(key):
			mi.set_surface_override_material(i, swap[key])


## Schrift auf einer Fläche, die wie die Modelle nach -Z zeigt.
func _write(parent: Node3D, text: String, at: Vector3, height: float, color: Color, room := 0.0, sight := TEXT_SIGHT) -> Label3D:
	var l := Shapes.label(text, 96, color)
	l.outline_size = 0
	l.double_sided = false
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	l.pixel_size = height / 96.0
	if room > 0.0:                             # lange Namen schrumpfen auf den Platz (Faustregel für die Zeichenbreite)
		var longest := 1
		for row in text.split("\n"):
			longest = maxi(longest, row.length())
		l.pixel_size = minf(l.pixel_size, room / (longest * 96 * 0.56))
	l.position = at
	l.rotation.y = PI
	l.visibility_range_end = sight
	parent.add_child(l)
	return l


func _logo(parent: Node3D, at: Vector3, size: float) -> void:
	var n := BrandSign.logo(Game.sim.brand, size)
	n.position = at
	n.rotation.y = PI
	n.scale.z = 0.5
	parent.add_child(n)


# --- Umspannwerk ------------------------------------------------------------------------

func _build_board(root: Node3D, _fresh: bool) -> void:
	var b := Game.sim.brand
	var mi := _take(root, &"tp_board", plan.board)
	var line: String = [tr("With a little help from"), tr("One toaster in four runs on"), tr("Half of this valley runs on"),
		tr("This valley runs on")][clampi(Game.sim.power_market.stage - 1, 0, 3)]
	_write(mi, line, Vector3(0.0, 2.52, -0.104), 0.20, Palette.INK, 3.0)
	_logo(mi, Vector3(1.10, 1.96, -0.10), 0.72)
	_write(mi, b.company, Vector3(-0.36, 1.96, -0.104), 0.40, Palette.INK, 2.1)
	_board_lamp = OmniLight3D.new()            # die beiden Schwanenhälse leuchten die Tafel nachts an
	_board_lamp.light_color = Color("ffe2b0")
	_board_lamp.light_energy = 1.5
	_board_lamp.omni_range = 4.5
	_board_lamp.position = plan.board * Vector3(0.0, 3.0, -1.0)
	_board_lamp.distance_fade_enabled = true
	_board_lamp.distance_fade_begin = 70.0
	_board_lamp.visible = false
	root.add_child(_board_lamp)
	_solid(root, plan.board, Vector3(3.6, 1.9, 0.18), Vector3(0.0, 2.05, 0.0))
	for s: float in [-1.0, 1.0]:
		_solid(root, plan.board, Vector3(0.42, 1.2, 0.42), Vector3(s * 1.45, 0.6, 0.0))
	_solid(root, plan.board, Vector3(2.2, 0.55, 0.42), Vector3(0.0, 0.27, -0.18))


func _solid(root: Node3D, xf: Transform3D, size: Vector3, at: Vector3) -> void:
	var body := root.get_node_or_null(^"Solid") as StaticBody3D
	if body == null:
		body = StaticBody3D.new()
		body.name = "Solid"
		body.collision_layer = 1
		body.collision_mask = 0
		root.add_child(body)
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	col.shape = shape
	col.transform = xf * Transform3D(Basis(), at)
	body.add_child(col)


# --- Laternen und Rathaus ---------------------------------------------------------------

func _build_banners(root: Node3D, _fresh: bool) -> void:
	var b := Game.sim.brand
	_batch(root, &"tp_banner", plan.banners, {"tint": _main, "tint_light": _accent}, [])
	for xf in plan.banners:
		for back in [false, true]:
			var l := _write(root, b.initials(), Vector3.ZERO, 0.30, b.ink_on_primary(), 0.5, 40.0)
			l.transform = xf * Transform3D(Basis(Vector3.UP, 0.0 if back else PI), Vector3(0.44, -0.66, 0.045 if back else -0.045))


func _build_hall(root: Node3D, fresh: bool) -> void:
	for xf in plan.drapes:
		var mi := _take(root, &"tp_drape", xf, 260.0)
		for i in mi.mesh.get_surface_count():
			mi.set_surface_override_material(i, _cloth(mi.get_active_material(i) as StandardMaterial3D))
		_write(mi, Game.sim.brand.initials(), Vector3(0.0, -1.5, -0.26), 0.72, Game.sim.brand.ink_on_primary(), 1.15, 90.0)
		if fresh:                              # rollt sich ab, während man zusieht
			mi.scale = Vector3(1.0, 0.03, 1.0)
			create_tween().tween_property(mi, "scale:y", 1.0, 1.6).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	_build_ropes(root, plan.ropes)


func _cloth(from: StandardMaterial3D) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://world/town_power/cloth.gdshader")
	m.set_shader_parameter(&"albedo", from.albedo_color)
	m.set_shader_parameter(&"metal", from.metallic)
	m.set_shader_parameter(&"rough", from.roughness)
	return m


## Leinen und Wimpel, je in einem Zeichenaufruf.
func _build_ropes(root: Node3D, ropes: Array[Dictionary]) -> void:
	var lines: Array[Transform3D] = []
	var flags: Array[Transform3D] = []
	var tones: Array[Color] = []
	var b := Game.sim.brand
	var colors: Array[Color] = [b.primary_color(), Color("f2c14e"), Color("d9534f"), Palette.WHITE, b.secondary_color(), Color("3f9c95")]
	for r in ropes:
		var span: Vector3 = r.b - r.a
		var flat := Vector3(span.x, 0.0, span.z).normalized()
		lines.append(Transform3D(Basis(span, Vector3.UP * float(r.sag), flat.cross(Vector3.UP)), (r.a + r.b) * 0.5))
		var n := int(span.length() / PENNANT)
		for k in n:
			var t := (k + 0.5) / n
			var tangent := (TownPartyPlan.rope_at(r, t + 0.01) - TownPartyPlan.rope_at(r, t - 0.01)).normalized()
			var out := tangent.cross(Vector3.UP).normalized()
			var lean := Basis(tangent, sin(k * 2.1) * 0.22)
			flags.append(Transform3D(lean * Basis(tangent, out.cross(tangent), out), TownPartyPlan.rope_at(r, t)))
			tones.append(colors[k % colors.size()])
	_batch(root, &"tp_rope", lines, {}, [])
	_batch(root, &"tp_pennant", flags, {"tint": Kit.material("tint")}, tones)


func _batch(root: Node3D, model: StringName, at: Array[Transform3D], swap: Dictionary, tones: Array[Color]) -> void:
	if at.is_empty():
		return
	var src := ModelShelf.take(FILE, model)
	var mesh := src.mesh.duplicate() as Mesh
	_dress(src, swap)
	for i in mesh.get_surface_count():
		mesh.surface_set_material(i, src.get_active_material(i))
	src.free()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = not tones.is_empty()
	mm.mesh = mesh
	mm.instance_count = at.size()
	var middle := Vector3.ZERO
	for xf in at:
		middle += xf.origin / at.size()
	for i in at.size():
		mm.set_instance_transform(i, Transform3D(at[i].basis, at[i].origin - middle))
		if mm.use_colors:
			mm.set_instance_color(i, tones[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = String(model)
	mmi.multimesh = mm
	mmi.position = middle
	mmi.visibility_range_end = SIGHT
	mmi.visibility_range_end_margin = 8.0
	mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	root.add_child(mmi)


# --- Feier ------------------------------------------------------------------------------

func _build_stage(root: Node3D, fresh: bool) -> void:
	var s := plan.stage
	var b := Game.sim.brand
	var deck := _take(root, &"tp_stage", s)
	_write(deck, tr("LIGHTS BY %s") % b.company.to_upper(), Vector3(0.0, 2.98, 1.36), 0.30, Palette.INK, 3.3)
	var d := TownPartyPlan.STAGE
	_solid(root, s, d, Vector3(0.0, d.y * 0.5, 0.0))
	for k in 2:                                # die beiden Stufen als Rampe, damit man nicht hängen bleibt
		_solid(root, s, Vector3(1.5, d.y * (2 - k) / 3.0, 0.32), Vector3(0.0, d.y * (2 - k) / 6.0, -d.z * 0.5 - 0.16 - 0.30 * k))
	_solid(root, s * Transform3D(Basis(Vector3.RIGHT, atan2(d.y, 0.95)), Vector3(0.0, d.y * 0.5 - 0.02, -d.z * 0.5 - 0.47)),
		Vector3(1.5, 0.05, sqrt(d.y * d.y + 0.95 * 0.95)), Vector3.ZERO)
	_take(root, &"tp_lectern", s * Transform3D(Basis(Vector3.UP, -0.12), LECTERN_AT))
	_solid(root, s, Vector3(0.62, 1.0, 0.46), LECTERN_AT + Vector3.UP * 0.5)
	for side: float in [-1.0, 1.0]:
		var at := Vector3(side * 3.75, 0.0, -1.15)
		_take(root, &"tp_speaker", s * Transform3D(Basis(Vector3.UP, -side * 0.35), at))
		_solid(root, s, Vector3(0.5, 2.2, 0.5), at + Vector3.UP * 1.1)
	var cake := Vector3(2.05, 0.6, 0.85)
	_take(root, &"tp_cake", s * Transform3D(Basis(Vector3.UP, -0.22), cake), 70.0)
	_solid(root, s * Transform3D(Basis(Vector3.UP, -0.22), cake), Vector3(1.9, 0.8, 0.86), Vector3.UP * 0.4)
	_build_ropes(root, plan.arch_ropes)
	_put_lever(root, s * Transform3D(Basis(), SWITCH_AT))
	var speaker := s * Transform3D(Basis(Vector3.UP, 0.1), MAYOR_AT)
	crowd = PartyCrowd.new(plan.crowd, speaker, _main)
	crowd.cheering = phase == Phase.PARTY
	root.add_child(crowd)
	_lamp = OmniLight3D.new()
	_lamp.light_color = Color("ffd9a0")
	_lamp.omni_range = 11.0
	_lamp.omni_attenuation = 1.1
	_lamp.position = s * Vector3(0.0, 3.0, -0.9)
	_lamp.distance_fade_enabled = true
	_lamp.distance_fade_begin = 80.0
	root.add_child(_lamp)
	var mine := [_lamp, crowd]                 # beim Neubau in anderen Farben stehen die neuen schon, wenn die alten gehen
	root.tree_exiting.connect(func() -> void:
		if _lamp == mine[0]:
			_lamp = null
		if crowd == mine[1]:
			crowd = null)
	if fresh:
		Sfx.play("thud", s.origin, -2.0, 0.8)
		if Fx.stage:
			Fx.stage.burst(FxParticles.Form.PUFF, 40, s * Vector3(0, 0.2, -1.2), {"colors": [Color("e9e2d6")], "box": Vector3(3.0, 0.1, 1.2),
				"spread": 0.8, "speed": Vector2(0.6, 2.0), "life": Vector2(0.6, 1.3), "size": Vector2(0.3, 0.7)})


func _build_statue(root: Node3D, _fresh: bool) -> void:
	_put_lever(root, plan.stage)


func _put_lever(root: Node3D, xf: Transform3D) -> void:
	lever = PowerSwitch.new(world, Game.sim.power_market.is_switched())
	lever.transform = xf
	root.add_child(lever)


func _on_event(e: Dictionary) -> void:
	if e.get("type") != &"town_switch" or not plan.has_square:
		return
	_look()
	if lever and is_instance_valid(lever) and not lever.on:
		lever.throw(_celebrate)
	else:
		_celebrate()


## Kontakt: Funken am Schalter, Konfetti von der Bühne, Feuerwerk über dem Rathaus.
func _celebrate() -> void:
	var s := plan.stage
	var at := lever.contact() if lever and is_instance_valid(lever) else s.origin + Vector3.UP
	_boost = 1.0
	Sfx.play("breaker", at, 2.0, 0.8)
	Sfx.play("zap", at, 0.0)
	Sfx.play("power_up", at, 2.0, 0.85)
	if crowd:
		crowd.cheering = true
	if Fx.stage:
		Fx.stage.burst(FxParticles.Form.SPARK, 70, at, {"colors": [Color("bfe9ff"), Color("ffe9a0")], "spread": 0.95, "speed": Vector2(2.0, 6.5),
			"gravity": 9.0, "life": Vector2(0.4, 1.1), "size": Vector2(0.04, 0.10), "ground": s.origin.y + 0.6})
		Fx.stage.flash(at, Color("d8f1ff"), 6.0, 14.0, 0.35)
		Fx.stage.shake(0.35, at)
		for side: float in [-1.0, 1.0]:
			for salvo in 3:
				Fx.stage.burst(FxParticles.Form.CONFETTI, 55, s * Vector3(side * 2.9, 0.7, -1.3), {"dir": s.basis * Vector3(-side * 0.35, 1.0, -0.35),
					"colors": [_main.albedo_color, Color("ffcf5a"), Color("ff6b6b"), Color("6fd6ff"), Palette.WHITE], "spread": 0.28,
					"speed": Vector2(6.0, 12.0), "gravity": 5.2, "life": Vector2(3.0, 5.0), "size": Vector2(0.05, 0.10), "ground": s.origin.y + 0.02,
					"delay": salvo * 1.4, "over": 0.15})
	var b := Game.sim.brand
	var show := Fireworks.new(FIREWORK_S, [b.primary_color(), b.secondary_color()] as Array[Color])
	add_child(show)
	show.global_transform = plan.hall * Transform3D(Basis(), Vector3(0.0, 12.0, -14.0))      # hinter dem Rathaus, vom Platz aus gut zu sehen
