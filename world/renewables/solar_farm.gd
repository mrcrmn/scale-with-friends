class_name SolarFarm
extends Node3D
## Das Solarfeld „Sunk Cost Solar“: anfangs die Reste eines Startups, dem das Geld ausging, dann Baustelle,
## dann Betrieb. Liest seinen Zustand aus der Quelle „solar“ in Game.sim (beim Gast der Spiegel des Hosts)
## und zeichnet Tische, Gestelle, Staub, Tor, Zaun und Wechselrichter.

const FILE := "renewables.glb"
const LOOK_EVERY := 0.25         ## so oft wird der Zustand gelesen
const WIPE_S := 0.45             ## so lange läuft die blanke Kante über einen Tisch
const TRUST_S := 3.0             ## so lange gilt ein eigener Wisch, bis der Host ihn bestätigt haben muss
const GATE_OPEN := 1.75          ## rad
const LED_ON := Color("5dff9b")
const LED_IDLE := Color("ffb84d")

var plan: RenewablesPlan
var rows: Array[SolarRow] = []

var _panels: MultiMesh           ## Tische in Baufolge
var _frames: MultiMesh           ## leere Gestelle der laufenden Reihe
var _wrecks: MultiMesh
var _wreck_rows: Array[int] = []
var _inverters: Array[MultiMesh] = []     ## Gehäuse und Leuchte
var _led: StandardMaterial3D
var _wings: Array[Node3D] = []
var _abandoned: Array[Node3D] = []        ## nur, solange das Feld niemandem gehört
var _owned: Array[Node3D] = []            ## nur danach
var _supplies: Array[Node3D] = []
var _cabinets: Array[CollisionShape3D] = []     ## Kollision der Wechselrichter je Reihe
var _logo: LogoPlate
var _lamps: Array[OmniLight3D] = []       ## beleuchten nachts die Tafel, solange das Feld jemandem gehört
var _bulb: StandardMaterial3D
var _open := 0.0
var _wipes := {}                 ## Tisch (fortlaufend) → [Staub davor, Sekunden seither]
var _shown := PackedFloat32Array()
var _built := -1
var _is_ruin := false
var _t := INF


func _init(p: RenewablesPlan) -> void:
	plan = p
	name = "Solarfeld"


## Quelle in der Simulation, null = das Feld gehört noch niemandem
static func source() -> SolarSource:
	return Renewables.solar(Game.sim.sources) if Game.sim != null else null


func _ready() -> void:
	for r in RenewablesPlan.ROW_ORDER.size():
		var body := SolarRow.new(self, plan, r)
		rows.append(body)
		add_child(body)
	_build_tables()
	_build_yard()
	_shown.resize(rows.size() * RenewablesPlan.tables())
	_shown.fill(-1.0)
	refresh(true)


# --- Aufbau --------------------------------------------------------------------------------------

## Netz eines Modells mit den Farben des Spiels; swap legt eigene Materialien auf einzelne Flächen.
static func mesh_of(file: String, model: StringName, swap := {}) -> Mesh:
	var src := ModelShelf.take(file, model)
	if src == null:
		push_error("Modell fehlt: %s in %s" % [model, file])
		return BoxMesh.new()
	var base := src.mesh
	var out := base.duplicate() as Mesh
	for i in base.get_surface_count():
		var raw := base.surface_get_material(i)
		var key := raw.resource_name.trim_prefix("swf_") if raw else ""
		out.surface_set_material(i, swap.get(key, ModelLib.material(key)))
	src.free()
	return out


func _many(mesh: Mesh, places: Array[Transform3D], custom := false) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = custom
	mm.mesh = mesh
	mm.instance_count = places.size()
	for i in places.size():
		mm.set_instance_transform(i, places[i])
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	add_child(node)
	return mm


static func glass_material() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://world/renewables/panel.gdshader")
	m.set_shader_parameter("cell", Palette.natural(Color("2d3f78")))
	m.set_shader_parameter("rim", Palette.natural(Color("c3cad8")))
	m.set_shader_parameter("sand", Palette.natural(Color("dcb98a")))
	return m


func _build_tables() -> void:
	var spots: Array[Transform3D] = []
	for r in rows.size():
		for i in RenewablesPlan.tables():
			spots.append(Transform3D(Basis.IDENTITY, plan.table(r, i)))
	_panels = _many(mesh_of("town.glb", &"SolarPanel", {"solar": glass_material()}), spots, true)
	var none: Array[Transform3D] = []
	none.resize(RenewablesPlan.tables())
	none.fill(Transform3D.IDENTITY)
	_frames = _many(mesh_of(FILE, &"rn_frame"), none)
	# Zuletzt gebaute Reihen zuerst: So verschwinden die Reste reihenweise, indem weniger gezeichnet werden
	var wrecks := plan.wrecks()
	wrecks.reverse()
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	spots = []
	for w in wrecks:
		_wreck_rows.append(w.x)
		var lean := Basis.from_euler(Vector3(rng.randf_range(-0.08, 0.08), rng.randf_range(-0.12, 0.12), rng.randf_range(-0.1, 0.1)))
		spots.append(Transform3D(lean, plan.table(w.x, w.y) + Vector3.DOWN * rng.randf_range(0.0, 0.35)))
	_wrecks = _many(mesh_of(FILE, &"rn_frame_rusty"), spots)
	spots = []
	for r in rows.size():
		spots.append(Transform3D(RenewablesPlan.to_road(), plan.inverter(r)))
	_led = Palette.mat(LED_ON, 2.0).duplicate()
	var body := ModelShelf.take(FILE, &"rn_inverter")
	var led := body.find_child("LedInv", true, false) as MeshInstance3D
	var led_mesh := led.mesh.duplicate() as Mesh
	led_mesh.surface_set_material(0, _led)
	var led_at := led.position
	body.free()
	_inverters = [_many(mesh_of(FILE, &"rn_inverter"), spots)]
	var led_spots: Array[Transform3D] = []
	for s in spots:
		led_spots.append(s * Transform3D(Basis.IDENTITY, led_at))
	_inverters.append(_many(led_mesh, led_spots))


func model(id: StringName, at: Transform3D, parent: Node3D = self) -> MeshInstance3D:
	var mi := ModelShelf.take(FILE, id)
	mi.transform = at
	parent.add_child(mi)
	return mi


func _build_yard() -> void:
	var road := RenewablesPlan.to_road()
	var gate := Node3D.new()
	gate.name = "Tor"
	gate.transform = Transform3D(road, plan.gate())
	add_child(gate)
	model(&"rn_gate", Transform3D.IDENTITY, gate)
	var solids := SolidBuilder.new()
	for s: float in [-1.0, 1.0]:
		solids.bumper(Vector3(s * RenewablesPlan.GATE_HALF, 2.5, 0), Vector3(0.3, 5.0, 0.3))
		var hinge := Node3D.new()
		hinge.position = Vector3(s * (RenewablesPlan.GATE_HALF - 0.12), 0, 0)
		gate.add_child(hinge)
		var leaf := AnimatableBody3D.new()
		leaf.collision_layer = SolidBuilder.LAYER
		leaf.collision_mask = 0
		leaf.sync_to_physics = false
		leaf.rotation.y = PI if s > 0.0 else 0.0
		hinge.add_child(leaf)
		model(&"rn_gate_wing", Transform3D.IDENTITY, leaf)
		var c := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(3.2, 1.7, 0.1)
		c.shape = box
		c.position = Vector3(1.6, 0.9, 0)
		leaf.add_child(c)
		_wings.append(hinge)
	gate.add_child(solids.build("Pfosten"))
	_abandoned.append(model(&"rn_chain", Transform3D.IDENTITY, gate))
	var sale := model(&"rn_forsale", Transform3D(Basis(Vector3.RIGHT, -0.04), Vector3(-1.7, 1.12, 0.09)), gate)
	_text(sale, "FOR SALE", Vector3(0, 0.12, 0.03), 72, Color("c2402f"), -0.05)
	_text(sale, "slightly sandy", Vector3(0.01, -0.17, 0.03), 40, Palette.INK, -0.05)
	_abandoned.append(sale)
	var old := Node3D.new()
	gate.add_child(old)
	_text(old, "SUNK COST SOLAR", Vector3(0, 4.36, 0.05), 150, Color("8f5b36"))
	_text(old, "powered by optimism", Vector3(0.9, 3.96, 0.05), 48, Color("a5754f"))
	_abandoned.append(old)
	var mine := Node3D.new()
	gate.add_child(mine)
	_logo = LogoPlate.new(0.95, 4.2)
	_logo.position = Vector3(-2.4, 4.34, 0.07)
	mine.add_child(_logo)
	_text(mine, "formerly Sunk Cost Solar", Vector3(1.2, 3.86, 0.05), 40, Color("7d6149"))
	_owned.append(mine)
	_build_lamps(gate)
	_fence()
	_build_goods()


func _build_lamps(gate: Node3D) -> void:
	_bulb = PorchLights.glass().duplicate()
	var mesh := mesh_of(FILE, &"rn_gate_lamp", {"light": _bulb})
	for x: float in [-1.75, 1.75]:
		var arm := MeshInstance3D.new()
		arm.mesh = mesh
		arm.position = Vector3(x, 5.04, 0)
		gate.add_child(arm)
		var l := OmniLight3D.new()
		l.position = Vector3(x, 5.05, 1.0)
		l.light_color = PorchLights.COLOR
		l.omni_range = 6.0
		l.omni_attenuation = 1.2
		l.light_specular = 0.2
		l.distance_fade_enabled = true
		l.distance_fade_begin = 70.0
		l.distance_fade_length = 30.0
		gate.add_child(l)
		_lamps.append(l)


func _shine(ruin: bool) -> void:
	var level := 0.0 if ruin or Game.sim == null else PorchLights.glow(Game.sim.clock.hours, PorchLights.ON, PorchLights.OFF)
	_bulb.emission_energy_multiplier = PorchLights.GLASS_GLOW * level
	for l in _lamps:
		l.visible = level > 0.0
		l.light_energy = 3.0 * level


func _text(parent: Node3D, text: String, at: Vector3, size: int, color: Color, roll := 0.0) -> void:
	var l := Shapes.label(tr(text), size, color)
	l.double_sided = false
	l.outline_size = 0
	l.position = at
	l.rotation.z = roll
	parent.add_child(l)


func _fence() -> void:
	var fields := plan.fence()
	_many(mesh_of(FILE, &"rn_fence"), fields)
	var solids := SolidBuilder.new()
	for f in fields:
		var long := f.basis.x.length() * RenewablesPlan.FENCE
		solids.bumper(f * Vector3(RenewablesPlan.FENCE * 0.5, 0.7, 0), Vector3(long, 1.4, 0.08), f.basis.orthonormalized())
	var ends := plan.fence_ends()
	model(&"rn_fence_end", Transform3D(Basis.IDENTITY, ends[0]))
	model(&"rn_fence_end", Transform3D(Basis.IDENTITY, ends[1]))
	model(&"rn_wire_reel", Transform3D(Basis(Vector3.UP, 0.5), ends[0] + Vector3(1.6, 0, 1.1)))
	add_child(solids.build("Zaun"))


func _build_goods() -> void:
	for r in rows.size():
		var body := StaticBody3D.new()
		body.collision_layer = SolidBuilder.LAYER
		body.collision_mask = 0
		var c := CollisionShape3D.new()
		var s := BoxShape3D.new()
		s.size = Vector3(0.75, 1.6, 1.15)
		c.shape = s
		c.position = plan.inverter(r) + Vector3.UP * 0.8
		c.disabled = true
		body.add_child(c)
		add_child(body)
		_cabinets.append(c)
	for e: Array in plan.supplies():
		_supplies.append(model(e[0], Transform3D(Basis(Vector3.UP, e[2]), e[1])))


# --- Zustand -------------------------------------------------------------------------------------

func _process(delta: float) -> void:
	for key: int in _wipes.keys():
		_wipes[key][1] += delta
		if _wipes[key][1] <= WIPE_S + 0.1:
			_put_dust(key, float(_wipes[key][0]), clampf(_wipes[key][1] / WIPE_S, 0.001, 1.0))
	var want := 0.0 if _is_ruin else 1.0
	if _open != want:
		_open = move_toward(_open, want, delta / 2.2)
		_swing()
	_t += delta
	if _t >= LOOK_EVERY:
		_t = 0.0
		refresh()


func _swing() -> void:
	var a := smoothstep(0.0, 1.0, _open) * GATE_OPEN
	_wings[0].rotation.y = a             # beide Flügel nach innen, auf den Hof
	_wings[1].rotation.y = -a


func refresh(first := false) -> void:
	var s := source()
	var ruin := s == null
	if ruin != _is_ruin or first:
		_is_ruin = ruin
		_built = -1
		if first:
			_open = 0.0 if ruin else 1.0
			_swing()
		for n in _abandoned:
			n.visible = ruin
		for n in _owned:
			n.visible = not ruin
		if not first and not ruin:
			Sfx.play("latch", plan.gate() + Vector3.UP, 0.0, 0.7)
	var done := s.rows if s else RenewablesData.current().old_rows
	var n := RenewablesPlan.tables()
	var part := floori(s.progress * 2.0 * n) if s and s.queue > 0 else 0      # Gestelle, danach Paneele
	var step := s.rows * 10000 + s.queue * 100 + part if s else 0
	if step != _built:
		if _built >= 0 and part > 0:             # auf der Baustelle klappert es bei jedem Stück
			Sfx.play("rack_part", plan.table(done, part % n) + Vector3.UP, -4.0, randf_range(0.7, 0.85))
		_built = step
		_show_rows(done, s.queue if s else 0, s.progress if s else 0.0)
	_show_dust(s, done)
	_shine(ruin)
	var out := s.output_kw if s else 0.0
	_led.albedo_color = LED_ON if out > 0.5 else LED_IDLE
	_led.emission = _led.albedo_color
	_led.emission_energy_multiplier = 0.0 if ruin else (2.2 if out > 0.5 else 0.9)


## Fertige Reihen, dahinter die laufende: erst wachsen die Gestelle, dann liegen die Paneele auf.
func _show_rows(done: int, queue: int, progress: float) -> void:
	var n := RenewablesPlan.tables()
	var framed := floori(clampf(progress * 2.0, 0.0, 1.0) * n) if queue > 0 else 0
	var laid := floori(clampf(progress * 2.0 - 1.0, 0.0, 1.0) * n) if queue > 0 else 0
	_panels.visible_instance_count = done * n + laid
	_frames.visible_instance_count = framed - laid
	for i in framed - laid:
		_frames.set_instance_transform(i, Transform3D(Basis.IDENTITY, plan.table(done, laid + i)))
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	for i in RenewablesData.current().old_rows * n:
		var at := Transform3D(Basis.IDENTITY, plan.table(i / n, i % n))
		if _is_ruin:             # abgesackt und schief; beim Kauf richtet sie jemand auf
			at = Transform3D(Basis.from_euler(Vector3(rng.randf_range(-0.05, 0.09), rng.randf_range(-0.03, 0.03), rng.randf_range(-0.05, 0.05))),
				at.origin + Vector3.DOWN * rng.randf_range(0.0, 0.5) * rng.randf())
		_panels.set_instance_transform(i, at)
	var left := 0
	while left < _wreck_rows.size() and _wreck_rows[left] >= done + queue:
		left += 1
	_wrecks.visible_instance_count = left
	for mm in _inverters:
		mm.visible_instance_count = done
	for r in rows.size():
		rows[r].set_standing(r < done or (r == done and laid > 0))
	for r in _cabinets.size():
		_cabinets[r].set_deferred("disabled", r >= done)
	for g in _supplies:
		g.visible = _is_ruin or queue > 0


func _show_dust(s: SolarSource, done: int) -> void:
	for key: int in _wipes.keys():
		if _wipes[key][1] > TRUST_S:
			_wipes.erase(key)
	for i in done * RenewablesPlan.tables():
		if _wipes.has(i):
			continue
		var d := s.dust[i] if s else 0.82 + 0.18 * fposmod(i * 0.618, 1.0)
		if absf(d - _shown[i]) > 0.012:
			_shown[i] = d
			_put_dust(i, d, 0.0)
	for i in range(done * RenewablesPlan.tables(), _panels.visible_instance_count):
		if _shown[i] != 0.0:
			_shown[i] = 0.0
			_put_dust(i, 0.0, 0.0)


func _put_dust(i: int, dust: float, edge: float) -> void:
	_panels.set_instance_custom_data(i, Color(dust, edge, fposmod(i * 0.754877, 1.0), 0.0))


# --- Putzen --------------------------------------------------------------------------------------

func dust_at(row: int, table: int) -> float:
	var i := row * RenewablesPlan.tables() + table
	if _wipes.has(i):
		return 0.0
	var s := source()
	return s.dust[i] if s and row < s.rows else 0.0


## Tisch ist gewischt (eigener oder fremder Wisch): Kante läuft hinüber, danach blank
func show_wipe(row: int, table: int) -> void:
	var i := row * RenewablesPlan.tables() + table
	if _wipes.has(i):
		return
	_wipes[i] = [maxf(_shown[i], 0.0), 0.0]
	_shown[i] = 0.0


## Ganze Reihe blank: Glitzern läuft die Reihe entlang.
func show_row_done(row: int) -> void:
	var mid := plan.table(row, RenewablesPlan.tables() / 2) + Vector3.UP * 2.0
	Sfx.play("sparkle", mid, 2.0)
	if not Fx._on():
		return
	for i in RenewablesPlan.tables():
		Fx.stage.burst(FxParticles.Form.STAR, 3, plan.table(row, i) + Vector3.UP * 2.0, {"colors": [Color("bfe8ff"), Color.WHITE, UiKit.BUTTER],
			"box": Vector3(2.6, 0.3, 0.8), "dir": Vector3.UP, "spread": 0.4, "speed": Vector2(0.6, 1.8), "gravity": 1.5,
			"life": Vector2(0.6, 1.1), "size": Vector2(0.12, 0.24), "delay": i * 0.05})


func row_prompt(r: SolarRow, blob: Blob) -> String:
	var s := source()
	if s == null:
		return tr("Somebody else's abandoned solar table. It is for sale (laptop, Power)")
	if blob == null or not r.seen_from(blob.global_position + Vector3.UP * 1.2):
		return ""
	var clean := 1.0 - s.mean_dust(r.row)
	if r.row >= s.rows:
		return tr("Row %d · still being bolted together") % (r.row + 1)
	var line := tr("Row %d · %s clean") % [r.row + 1, Fmt.percent(clean)]
	if clean > 0.97:
		return line
	return tr("LMB: Wipe") + " · " + line if MopHand.holds_mop(blob) else line + " · " + tr("the wipers hang in the shed")
