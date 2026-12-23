class_name DatacenterLife
extends Node3D
## Was sich am Rechenzentrum bewegt, leuchtet und brummt. Baustelle: Kran, Bagger, Bohren und
## Schweißfunken zur Arbeitszeit, nachts eine Lampe am Baubüro. Betrieb: Lüfter der Freikühler und
## Dampf je nach Last, Trafobrummen, Licht in der Halle.

const LAMPS: Array[Vector3] = [Vector3(-8.7, 5.1, -7.0), Vector3(8.7, 5.1, -7.0), Vector3(-8.7, 5.1, 5.0), Vector3(8.7, 5.1, 5.0)]
const LAMP := 1.9
const LAMP_RANGE := 15.0
## Nur was auf diesen Ebenen liegt, wirft Schatten der Hallenlampen. Die vier Schattenwürfel werden neu
## gezeichnet, sobald sich in Reichweite etwas bewegt, also fast immer. Deshalb steht für das Gebäude ein
## einziges unsichtbares Netz da: 24 Aufrufe statt gut 3500.
const HOUSE_LAYER := 1 << 17      ## Schattennetz der Halle und Tor (1 << 19 gehört dem Nebel von Sky3D)
const ACTOR_LAYER := 1 << 18      ## Blobs und Van: nur für die Lampe, unter der man gerade steht
const LAMP_SWITCH := 2.5          ## m, die eine andere Lampe näher sein muss, bevor sie übernimmt
const CASTERS: Array[String] = ["Steel0", "Steel1", "Steel2", "Steel3", "Mains", "Control", "Fittings"]
const WORK_FROM := 7.0            ## Arbeitszeit auf der Baustelle
const WORK_TO := 18.5
const REACH := 130.0              ## m: weiter weg dreht sich nichts
const FAN_IDLE := 2.2             ## rad/s ohne und mit voller Last
const FAN_FULL := 13.0
const STEAM: Array[Color] = [Color("e8ebee"), Color("dfe4e8"), Color("f3f4f2")]
const FLASH := Color("bcd8ff")
const JIB_SPEED := 0.16
## Lampen, die nachts brennen: Bauteil, Ort des Lichts, Reichweite, Helligkeit
const PORCH := [["Openings", Vector3(-4.35, 2.7, 15.1), 6.5, 2.2], ["Openings", Vector3(4.35, 2.7, 15.1), 6.5, 2.2],
	["Fence", Vector3(-6.5, 3.1, 33.4), 7.5, 1.8], ["Fence", Vector3(6.5, 3.1, 33.4), 7.5, 1.8], ["Fence", Vector3(9.7, 0.75, 34.6), 4.0, 1.6]]

var center: Node3D                ## Datacenter
var _inside: Node3D
var _fans: Array = []             ## [[Knoten von Kühler 1], [… 2]]
var _fan_speed := [0.0, 0.0]
var _lights: Array[OmniLight3D] = []
var _tubes: StandardMaterial3D    ## Lichtbänder an der Decke
var _flicker := 0.0
var _night: OmniLight3D           ## Lampe am Baubüro
var _beacon: MeshInstance3D       ## rotes Licht an der Kranspitze
var _weld: OmniLight3D
var _hums: Array[AudioStreamPlayer3D] = []
var _t := 0.0
var _next_noise := 0.0
var _next_steam := [0.0, 0.0]
var _weld_t := 0.0
var _near := -1                   ## Lampe, unter der man steht; −1 = niemand in der Halle
var _next_marks := 0.0
var _porch: Array = []            ## [[Bauteil, Licht], …] am Portal, an der Einfahrt und am Firmenstein


func _init(building: Node3D, inside: Node3D) -> void:
	name = "Betrieb"
	center = building
	_inside = inside


func _ready() -> void:
	_build_fans()
	for p in LAMPS:
		var l := OmniLight3D.new()
		l.position = p
		l.light_color = Color("fff0d6")
		l.light_energy = LAMP
		l.omni_range = LAMP_RANGE
		l.omni_attenuation = 0.8
		l.shadow_enabled = true
		l.shadow_caster_mask = HOUSE_LAYER
		_inside.add_child(l)
		_lights.append(l)
	mark_layer(center.door, HOUSE_LAYER)
	_inside.add_child(_build_casters())
	_tubes = ModelLib.material("lamp").duplicate()
	ModelLib.paint(center.parts["Lamps"], {"lamp": _tubes})
	_night = OmniLight3D.new()
	_night.position = Vector3(27.0, 5.0, 21.0)
	_night.light_color = PorchLights.COLOR
	_night.omni_range = 17.0
	_night.visible = false
	add_child(_night)
	for row: Array in PORCH:
		var l := OmniLight3D.new()
		l.position = row[1]
		l.light_color = PorchLights.COLOR
		l.omni_range = row[2]
		l.omni_attenuation = 1.2
		l.light_specular = 0.2
		l.distance_fade_enabled = true
		l.distance_fade_begin = 90.0
		l.distance_fade_length = 30.0
		l.visible = false
		add_child(l)
		_porch.append([row[0], l, row[3]])
	for part: String in ["Openings", "Fence"]:
		ModelLib.paint(center.parts[part], {"light": PorchLights.glass()})
	_weld = OmniLight3D.new()
	_weld.light_color = FLASH
	_weld.omni_range = 9.0
	_weld.visible = false
	add_child(_weld)
	_beacon = Shapes.sphere(0.16, Palette.LED_RED, 3.0)
	_beacon.position = Vector3(0, 24.2, 0) + DatacenterPlan.CRANE
	add_child(_beacon)
	for h: Array in [[Vector3(-32.0, 1.6, -1.2), 0.5], [Vector3(-35.7, 3.0, 15.5), 0.85]]:
		var a := AudioStreamPlayer3D.new()
		a.stream = Sfx.loop("hum")
		a.position = h[0]
		a.pitch_scale = h[1]
		a.unit_size = 5.0
		a.max_distance = 55.0
		a.bus = Sfx.BUS_WORLD
		add_child(a)
		_hums.append(a)


## Alles Feste, das im Licht der Hallenlampen Schatten wirft, als ein Netz, das man selbst nicht sieht.
func _build_casters() -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for part in CASTERS:
		var mi: MeshInstance3D = center.parts[part]
		for i in mi.mesh.get_surface_count():
			var mat := mi.get_active_material(i) as BaseMaterial3D
			if mat == null or mat.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED:
				st.append_from(MeshSource.of(mi.mesh), i, mi.transform)
	for b in DatacenterPlan.shell():
		var box := BoxMesh.new()
		box.size = b.size
		st.append_from(box, 0, Transform3D(Basis(), b.get_center()))
	var all := MeshInstance3D.new()
	all.name = "Schattennetz"
	all.mesh = st.commit()
	all.material_override = StandardMaterial3D.new()
	all.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	all.layers = HOUSE_LAYER
	return all


## Zwölf Lüfter in den Kragen der beiden Freikühler; ihre Orte stehen im Modell.
func _build_fans() -> void:
	var fan: MeshInstance3D = center.take("Fan")
	var rows: MeshInstance3D = center.parts["Chillers"]
	var at: Array = (rows.get_meta("extras", {}) as Dictionary).get("fans", [])
	_fans = [[], []]
	for i in at.size() / 3:
		var f := fan.duplicate() as MeshInstance3D
		f.position = Vector3(at[i * 3], at[i * 3 + 1], at[i * 3 + 2])
		f.rotation.y = i * 1.3
		rows.add_child(f)
		_fans[0 if absf(f.position.x - DatacenterPlan.CHILLERS[0].x) < 2.6 else 1].append(f)
	fan.free()


func stage_changed() -> void:
	var running: bool = center.is_open_for_business()
	for l in _lights:
		l.visible = running
	_beacon.visible = center.stands("SiteCrane")
	if running:
		_night.visible = false        # das Baubüro ist weg, seine Lampe auch
	for a in _hums:
		if a.stream and a.playing != running:
			a.playing = running


func flicker(seconds: float) -> void:
	_flicker = seconds


## Auslastung des Netzanschlusses 0–1; davon hängen Lüfter, Dampf und Brummen ab.
func load_factor() -> float:
	var g: PowerGrid = center.grid()
	return clampf(g.total_kw / maxf(g.site_kw, 1.0), 0.0, 1.0) if g and center.is_open_for_business() else 0.0


func _hours() -> float:
	return Game.sim.clock.hours if Game.sim else 12.0


## Arbeitet gerade jemand auf der Baustelle?
func working() -> bool:
	var h := _hours()
	return center.started() and center.progress < 1.0 and h >= WORK_FROM and h < WORK_TO


func _process(delta: float) -> void:
	if not center.started():
		return
	_t += delta
	var cam := get_viewport().get_camera_3d()
	var far := cam == null or to_local(cam.global_position).length() > REACH
	var dark := PorchLights.glow(_hours(), PorchLights.ON, PorchLights.OFF)
	for row: Array in _porch:
		var l: OmniLight3D = row[1]
		l.visible = dark > 0.0 and center.stands(row[0])
		l.light_energy = row[2] * dark
	if center.is_open_for_business():
		_light_hall(delta)
		_cast(delta)
		ModelLib.material("dc_glow").emission_energy_multiplier = lerpf(0.35, 1.7, dark)
		if not far:
			_cool(delta)
		return
	ModelLib.material("dc_glow").emission_energy_multiplier = 0.0
	_night.visible = dark > 0.0
	_night.light_energy = 2.6 * dark
	_beacon.visible = center.stands("SiteCrane") and fposmod(_t, 1.6) < 0.8
	if not far:
		_build(delta)


# --- Betrieb ----------------------------------------------------------------------------------------

func _light_hall(delta: float) -> void:
	var g: PowerGrid = center.grid()
	# Fällt das Netz ganz aus, bleibt die Notbeleuchtung aus der Batterie
	var level := 0.22 if g and g.main_tripped else 1.0
	if _flicker > 0.0:
		_flicker -= delta
		if _flicker > 0.0:
			level = randf_range(0.0, 1.4) if randf() < 0.5 else 0.1
	for l in _lights:
		l.light_energy = LAMP * level
	_tubes.emission_energy_multiplier = 3.0 * level


## Welche Lampe die Schatten der Blobs zeichnet: die nächste, mit etwas Trägheit in der Mitte der Gasse.
func _cast(delta: float) -> void:
	var world: Node3D = center.get("_world")
	var blob: Node3D = world.get("local_blob") if world else null
	var near := near_lamp(to_local(blob.global_position), _near) if is_instance_valid(blob) else -1
	if near != _near:
		_near = near
		for i in _lights.size():
			_lights[i].shadow_caster_mask = HOUSE_LAYER | (ACTOR_LAYER if i == near else 0)
	_next_marks -= delta
	if near < 0 or _next_marks > 0.0:
		return
	_next_marks = 2.0                 # neue Mitspieler und Hüte bekommen die Ebene hier auch noch
	for b: Node3D in (world.get("blobs") as Dictionary).values():
		mark_layer(b, ACTOR_LAYER)
	if is_instance_valid(world.get("van")):
		mark_layer(world.get("van"), ACTOR_LAYER)


static func near_lamp(at: Vector3, last: int) -> int:
	var half := DatacenterPlan.INNER * 0.5
	if absf(at.x) > half.x + 1.0 or absf(at.z) > half.z + 1.0 or at.y < -1.0 or at.y > DatacenterPlan.INNER.y:
		return -1
	var best := 0
	for i in LAMPS.size():
		if LAMPS[i].distance_to(at) < LAMPS[best].distance_to(at):
			best = i
	return last if last >= 0 and LAMPS[last].distance_to(at) < LAMPS[best].distance_to(at) + LAMP_SWITCH else best


static func mark_layer(root: Node, layer: int) -> void:
	if root is GeometryInstance3D:
		(root as GeometryInstance3D).layers |= layer
	for n in root.find_children("*", "GeometryInstance3D", true, false):
		(n as GeometryInstance3D).layers |= layer


func _cool(delta: float) -> void:
	var g: PowerGrid = center.grid()
	var load := load_factor()
	for i in 2:
		var on := g != null and g.is_powered(i)
		_fan_speed[i] = move_toward(_fan_speed[i], lerpf(FAN_IDLE, FAN_FULL, load) if on else 0.0, delta * 2.5)
		for f: Node3D in _fans[i]:
			f.rotate_y(_fan_speed[i] * delta)
		_next_steam[i] -= delta
		if on and _next_steam[i] <= 0.0 and not _fans[i].is_empty():
			_next_steam[i] = lerpf(0.9, 0.3, sqrt(load))
			_steam((_fans[i].pick_random() as Node3D).global_position, sqrt(load))
	if not _hums.is_empty():
		_hums[0].volume_db = lerpf(-14.0, -3.0, load)
		_hums[1].volume_db = lerpf(-16.0, -4.0, (_fan_speed[0] + _fan_speed[1]) / (2.0 * FAN_FULL))


## Warme Abluft über einem Lüfter: große, langsame Schwaden.
func _steam(at: Vector3, load: float) -> void:
	if Fx.stage == null or DisplayServer.get_name() == "headless":
		return
	Fx.stage.burst(FxParticles.Form.PUFF, 3 + roundi(2.0 * load), at + Vector3.UP * 0.4, {"colors": STEAM, "box": Vector3(0.8, 0.1, 0.8),
		"dir": Vector3.UP + Vector3(0.18, 0, 0.1), "speed": Vector2(1.0, 2.2 + 1.8 * load), "spread": 0.2, "gravity": -0.3, "life": Vector2(3.0, 5.5),
		"size": Vector2(0.8, 1.5 + 1.1 * load), "over": 0.5, "alpha": 0.55})


# --- Baustelle -----------------------------------------------------------------------------------------

func _build(delta: float) -> void:
	var busy := working()
	if busy and center.stands("SiteCrane"):
		var jib: Node3D = center.parts["SiteCrane"].get_child(_child_index("SiteCrane", "SiteJib"))
		jib.rotation.y = 1.5 * sin(_t * JIB_SPEED) + 0.5 * sin(_t * JIB_SPEED * 2.7)
		for c in jib.get_children():
			if c is Node3D and String(c.name).begins_with("SiteLoad"):
				(c as Node3D).rotation = Vector3(0.03 * sin(_t * 1.1), _t * 0.1, 0.04 * sin(_t * 0.9))
	if busy and center.stands("SiteDigger"):
		var top: Node3D = center.parts["SiteDigger"].get_child(_child_index("SiteDigger", "SiteDiggerTop"))
		top.rotation.y = 0.9 * sin(_t * 0.5) + 0.2 * sin(_t * 1.7)
	_weld_step(delta, busy)
	_next_noise -= delta
	if busy and _next_noise <= 0.0:
		_next_noise = randf_range(0.9, 4.2)
		Sfx.play(["clack", "clack", "drill", "screw", "thud", "rack_part", "set_heavy"].pick_random(), center.to_global(_workplace()), 3.0, randf_range(0.75, 1.1))


func _child_index(part: String, child: String) -> int:
	for c in (center.parts[part] as Node).get_children():
		if String(c.name) == child:
			return c.get_index()
	return 0


## Wo gerade jemand hantiert: rundum an der Außenwand, so hoch, wie schon gebaut ist.
func _workplace() -> Vector3:
	var x := randf_range(-17.0, 17.0)
	var top := 0.8 + 5.0 * clampf((center.progress - DatacenterPlan.STAGES[DatacenterPlan.STEEL]) / 0.4, 0.0, 1.0)
	var y := randf_range(0.6, maxf(top, 0.7))
	return Vector3(x, y, 14.6) if randf() < 0.6 else Vector3(18.6 * signf(x), y, randf_range(-12.0, 12.0))


## Ab dem Stahlbau wird geschweißt: grelles Flackern und ein Funkenregen, ein paar Sekunden lang.
func _weld_step(delta: float, busy: bool) -> void:
	_weld_t -= delta
	var steel: bool = busy and center.stands("Steel0") and not center.stands("Yard")
	if _weld_t < -5.0 and steel:
		_weld_t = randf_range(1.2, 2.8)
		_weld.position = _workplace()
	_weld.visible = steel and _weld_t > 0.0
	if not _weld.visible:
		return
	_weld.light_energy = randf_range(1.0, 7.0)
	if Fx.stage and randf() < delta * 22.0:
		Fx.stage.burst(FxParticles.Form.SPARK, 5, center.to_global(_weld.position), {"colors": [Color("fff3cf"), Color("ffc861"), FLASH], "dir": Vector3(0, 0.6, 0.6),
			"spread": 0.7, "speed": Vector2(1.5, 4.5), "gravity": 9.0, "life": Vector2(0.4, 0.9), "size": Vector2(0.03, 0.06), "ground": center.global_position.y})
