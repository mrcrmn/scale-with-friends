class_name TechDecor
extends DecorSet
## Strom der Gewerbehalle: USV und Batterien links neben den Racks, Hauptverteilung und Netzumschalter
## rechts, dahinter eine Kabelleiter, draußen an der Ostwand das Notstromaggregat (laut
## data/sites/hall.tres hat die Halle Notstrom). Reine Optik: Die Batterien werden mit der Belegung
## mehr, bei Netzausfall läuft das Aggregat an. Koordinaten wie in der Halle.
## Modelle: assets/models/servers.glb (tools/blender/build_servers.py).

const BACK := -Hall.INNER.z * 0.5                       ## Rückwand innen
const SIDE := Hall.INNER.x * 0.5                        ## Ostwand innen
const LADDER_X := -7.2                                  ## Anfang der Kabelleiter, ein Stück je Meter
const LADDER_COUNT := 13
const LADDER_Y := 2.45
const LADDER_Z := BACK + 0.2
const DROP_Y := 2.0                                     ## Oberkante der Schränke
const UPS_AT := Vector3(-5.2, 0, BACK + 0.37)
const BATTERIES_AT: Array[Vector3] = [Vector3(-6.05, 0, BACK + 0.37), Vector3(-6.87, 0, BACK + 0.37)]
const BOARD_AT := Vector3(5.8, 0, BACK + 0.19)
const SWITCH_AT := Vector3(6.95, 1.05, BACK)
const CABINET := Vector3(0.8, 2.0, 0.7)
const BOARD := Vector3(1.0, 2.0, 0.36)
const SHELVES := 5                                      ## Batteriereihen je Schrank
const SHELF_LOW := 0.13
const SHELF_STEP := 0.35
const PAD := Vector3(3.1, 0.14, 1.6)
const GENERATOR := Vector3(2.6, 1.5, 1.1)
const GENERATOR_AT := Vector2(SIDE + Hall.WALL + 1.155, -3.2)   ## x und z; Rückseite zur Wand
const FEED_AT := Vector3(0.47, 0, -0.535)               ## Kabelabgang am Aggregat
const FEED := Vector2(0.62, 0.88)                       ## Abstand und Höhe der Dose an der Wand
const PIPE_BEND := 0.08
const PAINT := Color("4f7f58")
const SEEN_RANGE := 40.0                                ## so weit sieht man durchs offene Tor hinein
const RUN_TIME := 45.0                                  ## so lange läuft das Aggregat nach einem Netzausfall (s)

var spots: DecorSpots
var running := 0.0
var _inside: DecorSet
var _generator: MeshInstance3D
var _flap: Node3D
var _glow: MeshInstance3D
var _lever: Node3D
var _lamps: Array[MeshInstance3D] = []                  ## Netz, Aggregat
var _batteries: Array[MultiMesh] = []
var _engine: AudioStreamPlayer3D
var _shades := {}                                       ## DecorSet → Array[Transform3D] (Schattenkisten)
var _check := 0.0
var _t := 0.0
var _door_t := 0.0                                      ## Tor offen oder eben erst zu (s)


func _init(free_spots: DecorSpots) -> void:
	name = "Hallenstrom"
	spots = free_spots


func _ready() -> void:
	file = "servers.glb"
	sight = 70.0
	shadows = false   # den Schatten werfen einfache Kisten (_shade), sonst zählt jede Farbe mehrfach
	_inside = DecorSet.new()
	_inside.name = "Innen"
	_inside.file = file
	_inside.sight = 45.0
	_inside.shadows = false
	add_child(_inside)
	_build_cabinets()
	_build_ladder()
	_build_yard()
	_inside.commit()
	commit()
	_build_shades()
	_find_batteries()
	Game.sim_event.connect(_on_sim_event)


## Batteriereihen in den beiden Schränken: leer bis zum Mieten, dann mit den GPUs in der Halle mehr.
static func battery_rows(rented: bool, gpus: int) -> int:
	return clampi(2 + ceili(gpus / 6.0), 2, SHELVES * BATTERIES_AT.size()) if rented else 0


## Lage einer Batteriereihe: erst der Schrank neben der USV, von unten nach oben.
static func battery_at(i: int) -> Vector3:
	return BATTERIES_AT[i / SHELVES] + Vector3(0, SHELF_LOW + (i % SHELVES) * SHELF_STEP, 0)


## Grundflächen aller Schränke (x, z) für die Prüfung auf freie Wege.
static func footprints() -> Array[Rect2]:
	var out: Array[Rect2] = [_foot(BOARD_AT, BOARD), _foot(UPS_AT, CABINET)]
	for at in BATTERIES_AT:
		out.append(_foot(at, CABINET))
	return out


static func _foot(at: Vector3, size: Vector3) -> Rect2:
	return Rect2(at.x - size.x * 0.5, at.z - size.z * 0.5, size.x, size.z)


func _build_cabinets() -> void:
	_inside.put(&"UpsCabinet", Transform3D(Basis(), UPS_AT), CABINET)
	_shade(_inside, Transform3D(Basis(), UPS_AT), CABINET)
	for at in BATTERIES_AT:
		_inside.put(&"BatteryRack", Transform3D(Basis(), at), CABINET)
		_shade(_inside, Transform3D(Basis(), at + Vector3(0, 0, -0.22)), Vector3(CABINET.x, CABINET.y, 0.25))   # vorn offen
	for i in SHELVES * BATTERIES_AT.size():
		_inside.put(&"BatteryRow", Transform3D(Basis(), battery_at(i)))
	_inside.put(&"MainBoard", Transform3D(Basis(), BOARD_AT), BOARD)
	_shade(_inside, Transform3D(Basis(), BOARD_AT), BOARD)
	_shade(_inside, Transform3D(Basis(), SWITCH_AT + Vector3(0, 0, 0.09)), Vector3(0.46, 0.66, 0.17))
	_shade(_inside, Transform3D(Basis(), Vector3(LADDER_X + LADDER_COUNT * 0.5, LADDER_Y, LADDER_Z)), Vector3(LADDER_COUNT, 0.05, 0.3))
	var transfer := _inside.single(&"TransferSwitch", Transform3D(Basis(), SWITCH_AT))
	_lever = transfer.get_node("Lever")
	for lamp: String in ["LampGrid", "LampGenset"]:
		_lamps.append(transfer.get_node(lamp) as MeshInstance3D)


func _build_ladder() -> void:
	for i in LADDER_COUNT:
		_inside.put(&"CableLadder", Transform3D(Basis(), Vector3(LADDER_X + i, LADDER_Y, LADDER_Z)))
		if i % 2 == 0:
			_inside.put(&"LadderBracket", Transform3D(Basis(), Vector3(LADDER_X + i + 0.5, LADDER_Y, LADDER_Z)))
	for x: float in [LADDER_X + 1.0, LADDER_X + 2.0, LADDER_X + LADDER_COUNT]:
		_inside.put(&"CableDrop", Transform3D(Basis(), Vector3(x, DROP_Y, LADDER_Z)))


## Aggregat auf einem Betonsockel, Leitung zur Dose an der Wand, Leerrohr bis zum Umschalter drinnen.
func _build_yard() -> void:
	var y := _ground(GENERATOR_AT, PAD)
	var turn := Basis(Vector3.UP, PI * 0.5)
	var pad := Transform3D(turn, Vector3(GENERATOR_AT.x, y, GENERATOR_AT.y))
	put(&"GeneratorPad", pad, PAD)
	var at := pad.translated_local(Vector3.UP * PAD.y)
	_generator = single(&"Generator", at)
	var swap := {"tint": Palette.mat(PAINT), "tint_dark": Palette.mat(PAINT.darkened(0.25))}
	ModelLib.paint(_generator, swap)
	block(at.translated_local(Vector3.UP * GENERATOR.y * 0.5), GENERATOR)
	for part in _generator.find_children("*", "MeshInstance3D", true, false) + [_generator]:
		(part as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_shade(self, pad, PAD)
	_shade(self, at, Vector3(2.55, 1.24, 1.05))
	_shade(self, at, Vector3(2.55, 1.36, 0.80))
	_shade(self, at.translated_local(Vector3(-0.9, 0, 0)), Vector3(0.12, 1.6, 0.12))
	_flap = _generator.get_node("Flap")
	_glow = _generator.get_node("BeaconGlow")
	var feed := at * Transform3D(Basis(Vector3.UP, PI), FEED_AT)
	put(&"GeneratorFeed", feed)
	var wall := SIDE + Hall.WALL
	var box := Vector3(wall, at.origin.y + FEED.y + 0.09, feed.origin.z)
	put(&"WallBox", Transform3D(turn, box))
	# Leerrohr: vom Umschalter hinauf, durch die Ecke nach draußen, an der Wand entlang zur Dose
	var top := SWITCH_AT + Vector3(0, 0.655, 0.035)
	var run_y := 2.2
	var out_x := wall + 0.085
	pipe(_inside, [top, Vector3(top.x, run_y, top.z), Vector3(wall - 0.01, run_y, top.z)])
	pipe(self, [Vector3(wall - 0.02, run_y, top.z), Vector3(out_x, run_y, top.z), Vector3(out_x, run_y, box.z), Vector3(out_x, box.y + 0.24, box.z)])
	for z: float in [BACK + 1.0, BACK + 2.0]:                       # auf den Rippen der Wand
		put(&"PipeClamp", Transform3D(_along(Vector3.BACK, Vector3.RIGHT), Vector3(out_x, run_y, z)))
	_inside.put(&"PipeClamp", Transform3D(_along(Vector3.UP, Vector3.BACK), Vector3(top.x, run_y - 0.2, top.z)))
	# Anfahrschutz und die Reserve
	for z: float in [-1.75, 0.0, 1.75]:
		var p := GENERATOR_AT + Vector2(1.0, z)
		var post := Transform3D(Basis(), Vector3(p.x, _ground(p, Vector3.ZERO), p.y))
		put(&"Bollard", post, Vector3(0.14, 1.0, 0.14))
		_shade(self, post, Vector3(0.15, 1.0, 0.15))
	for can: Vector3 in [Vector3(0.20, 0.52, 0.1), Vector3(0.24, 0.10, -0.25)]:
		var p := Vector2(wall + can.x, GENERATOR_AT.y + 1.3 + can.y)
		put(&"JerryCan", Transform3D(Basis(Vector3.UP, PI * 0.5 + can.z), Vector3(p.x, _ground(p, Vector3.ZERO), p.y)))


## Höchste Geländestelle unter einer (um 90° gedrehten) Grundfläche, in Koordinaten der Halle.
func _ground(p: Vector2, size: Vector3) -> float:
	var best := -INF
	for sx: float in [-0.5, 0.5]:
		for sz: float in [-0.5, 0.5]:
			best = maxf(best, spots.layout.height(Hall.ORIGIN.x + p.x + size.z * sx, Hall.ORIGIN.z + p.y + size.x * sz))
	return best - Hall.ORIGIN.y


## Unsichtbare Kiste, die für ein Modell den Schatten wirft; etwas kleiner, damit es sich nicht selbst beschattet.
func _shade(set: DecorSet, xf: Transform3D, size: Vector3) -> void:
	var inner := (size - Vector3.ONE * 0.04).max(Vector3.ONE * 0.02)
	if not _shades.has(set):
		_shades[set] = []
	_shades[set].append(xf * Transform3D(Basis.from_scale(inner), Vector3.UP * size.y * 0.5))


func _build_shades() -> void:
	for set: DecorSet in _shades:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = BoxMesh.new()
		mm.instance_count = _shades[set].size()
		for i in mm.instance_count:
			mm.set_instance_transform(i, _shades[set][i])
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "Schatten"
		mmi.multimesh = mm
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		set.add_child(mmi)
	_shades.clear()


## Sieht man von hier (Koordinaten der Halle) hinein? Sonst wird die Technik drinnen gar nicht gezeichnet.
static func sees_inside(cam: Vector3, door_open: bool) -> bool:
	var half := Vector2(Hall.INNER.x, Hall.INNER.z) * 0.5 + Vector2.ONE * Hall.WALL
	if absf(cam.x) < half.x and absf(cam.z) < half.y:
		return true
	return door_open and cam.z > 0.0 and cam.length() < SEEN_RANGE


## Rohr entlang der Punkte, mit einem Bogen an jeder Ecke.
static func pipe(set: DecorSet, points: Array[Vector3]) -> void:
	for i in points.size() - 1:
		var dir := (points[i + 1] - points[i]).normalized()
		var a := points[i] + (dir * PIPE_BEND if i > 0 else Vector3.ZERO)
		var b := points[i + 1] - (dir * PIPE_BEND if i < points.size() - 2 else Vector3.ZERO)
		var side := Vector3.RIGHT if absf(dir.x) < 0.5 else Vector3.UP
		if (b - a).dot(dir) > 0.001:
			set.put(&"Pipe", Transform3D(_along(dir, side.cross(dir)) * Basis.from_scale(Vector3(1, (b - a).length(), 1)), a))
		if i < points.size() - 2:
			var next := (points[i + 2] - points[i + 1]).normalized()
			set.put(&"PipeBend", Transform3D(Basis(next, dir, next.cross(dir)), points[i + 1]))


## Basis mit Y entlang dir und Z nach out.
static func _along(dir: Vector3, out: Vector3) -> Basis:
	return Basis(dir.cross(out), dir, out)


func _find_batteries() -> void:
	var meshes := _model_parts(file, &"BatteryRow").map(func(p: Dictionary) -> Mesh: return MeshSource.drawable(p.mesh))
	for mmi: MultiMeshInstance3D in _inside.find_children("*", "MultiMeshInstance3D", true, false):
		if mmi.multimesh.mesh in meshes:
			_batteries.append(mmi.multimesh)


## Gibt es Strom vom Netz? Das Ereignis kommt beim Host wie beim Gast an.
func _on_sim_event(e: Dictionary) -> void:
	if e.get("type", &"") == &"blackout" and int(e.get("saved", 0)) > 0 and _rented():
		start()


func start() -> void:
	running = RUN_TIME
	Sfx.play("clack", _inside.to_global(SWITCH_AT), 0.0, 0.7)
	if _engine == null:
		_engine = AudioStreamPlayer3D.new()
		_engine.stream = Sfx.loop("car")
		_engine.bus = Sfx.BUS_WORLD
		_engine.unit_size = 3.0
		_engine.max_distance = 45.0
		_engine.pitch_scale = 0.7
		_engine.volume_db = -8.0
		_generator.add_child(_engine)
	if _engine.stream and not _engine.playing:
		_engine.play()


func _rented() -> bool:
	return Game.sim != null and Game.sim.sites.is_rented(Hall.SITE)


func _process(delta: float) -> void:
	_t += delta
	_look_inside(delta)
	_check -= delta
	if _check <= 0.0:
		_check = 0.5
		_refresh()
	if running <= 0.0:
		return
	running -= delta
	_flap.rotation.z = 0.9 + 0.12 * sin(_t * 31.0)
	_glow.visible = fmod(_t, 0.9) < 0.5
	if running <= 0.0:
		_flap.rotation.z = 0.0
		if _engine:
			_engine.stop()
		_refresh()


## Beim Schließen bleibt drinnen alles sichtbar, bis das Tor unten ist.
func _look_inside(delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	var hall := get_parent() as Hall
	if cam == null or hall == null or hall.door == null:
		return
	_door_t = 3.0 if hall.door.open else maxf(_door_t - delta, 0.0)
	_inside.visible = sees_inside(hall.to_local(cam.global_position), _door_t > 0.0)


## Lampen, Hebel und Batterien nach dem Stand der Simulation.
func _refresh() -> void:
	var rented := _rented()
	var on := running > 0.0
	var gpus := 0
	if rented:
		for r: Rack in get_tree().get_nodes_in_group("racks"):
			if r.site == Hall.SITE:
				for uid: int in r.model.devices:
					gpus += (r.model.devices[uid].gpus as Array).size()
	for mm in _batteries:
		mm.visible_instance_count = battery_rows(rented, gpus)
	_lever.rotation.z = -0.65 if on else 0.65
	_lamps[0].material_override = Palette.mat(Palette.LED_GREEN, 2.0) if rented and not on else Palette.mat(Palette.RACK_RAIL)
	_lamps[1].material_override = Palette.mat(Palette.LED_YELLOW, 2.0) if on else Palette.mat(Palette.RACK_RAIL)
	if not on:
		_glow.visible = true
	_glow.material_override = Palette.mat(Palette.LED_YELLOW, 2.5 if on else 0.0)
