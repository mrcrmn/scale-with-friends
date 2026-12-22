class_name WindPark
extends Node3D
## Die fünf Windräder auf dem Kamm. Türme stellt Landmarks auf, hier hängen Rotoren, Bremsschränke, Schilder
## und Warnlichter daran. Unverpachtet stehen sie still; gepachtet und entriegelt drehen sie mit dem Wind.

const HUB := Vector3(0, 34.2, 2.2)       ## Nabe über dem Turmfuß
const SLOW := 0.3                ## rad/s beim ersten Lüftchen …
const FAST := 2.1                ## … und bei vollem Wind
const SPIN_UP := 0.16            ## rad/s²: So ein Rad ist schwer
const SPIN_DOWN := 0.4
const SWISH_REACH := 75.0        ## m: so weit hört man die Flügel
const LOOK_EVERY := 0.25

var park: RenewablesWorld
var plan: RenewablesPlan
var clock: DayClock
var _hubs: Array[Node3D] = []
var _speed: PackedFloat32Array
var _goal: PackedFloat32Array
var _signs: Array[Node3D] = []           ## „zu verpachten“ am Turm
var _logos: Array[LogoPlate] = []
var _beacons: Array[MeshInstance3D] = []
var _glow: QuadMesh
var _wheel: Node3D                       ## Windrädchen auf der Tafel an der Straße
var _ridge_logo: LogoPlate
var _breeze := 0.0                       ## Windstärke für das Rädchen
var _time := 0.0
var _t := INF


func _init(p: RenewablesWorld, layout: RenewablesPlan, time: DayClock) -> void:
	park = p
	plan = layout
	clock = time
	name = "Windpark"


static func source() -> WindSource:
	return Renewables.wind(Game.sim.sources) if Game.sim != null else null


func _ready() -> void:
	var layout: ValleyLayout = park.world.valley
	for i in plan.turbines.size():
		var tower := Node3D.new()
		tower.name = "Rad%d" % (i + 1)
		tower.transform = plan.tower(i)
		add_child(tower)
		var rotor := ModelShelf.take("town.glb", &"TurbineRotor")
		rotor.position = HUB
		rotor.rotation.z = i * 1.3
		tower.add_child(rotor)
		_hubs.append(rotor)
		var sale := ModelShelf.take(SolarFarm.FILE, &"rn_forsale")
		sale.position = Vector3(0, 3.7, 1.5)
		tower.add_child(sale)
		_text(sale, "FOR LEASE", Vector3(0, 0.12, 0.03), 72, Color("c2402f"), -0.05)
		_text(sale, "wind not included", Vector3(0.01, -0.17, 0.03), 40, Palette.INK, -0.05)
		_signs.append(sale)
		var logo := LogoPlate.new(1.7)
		logo.position = Vector3(0, 4.6, 1.46)
		logo.rotation.x = -0.03
		tower.add_child(logo)
		_logos.append(logo)
		var beacon := Shapes.sphere(0.28, Color("ff4433"), 4.0)
		beacon.position = Vector3(0, 35.65, -2.2)
		beacon.add_child(_halo())
		tower.add_child(beacon)
		_beacons.append(beacon)
		add_child(BrakeBox.new(park, i, plan.brake(i, layout)))
	_speed.resize(_hubs.size())
	_goal.resize(_hubs.size())
	_build_sign(layout)
	refresh()
	for i in _speed.size():      # beim Laden und für spät Beigetretene drehen sie schon
		_speed[i] = _goal[i]


func _build_sign(layout: ValleyLayout) -> void:
	var at := plan.sign_at
	var board := ModelShelf.take(SolarFarm.FILE, &"rn_sign")
	board.transform = Transform3D(Basis(Vector3.UP, float(plan.turbines[2].yaw)), Vector3(at.x, layout.height(at.x, at.y) - 0.05, at.y))
	add_child(board)
	_text(board, "HOT AIR RIDGE", Vector3(0, 2.05, 0.17), 126, Color("fbf3e4"))
	_text(board, "wind farm · est. during a pitch", Vector3(0, 1.45, 0.17), 52, Color("fbf3e4"))
	_wheel = board.find_child("Pinwheel", true, false)
	_ridge_logo = LogoPlate.new(0.62)
	_ridge_logo.position = Vector3(1.55, 1.42, 0.2)
	board.add_child(_ridge_logo)
	var solids := SolidBuilder.new()
	solids.bumper(Vector3(0, 1.4, 0.05), Vector3(4.0, 2.8, 0.3))
	board.add_child(solids.build("Anstoss"))


func _text(parent: Node3D, text: String, at: Vector3, size: int, color: Color, roll := 0.0) -> void:
	var l := Shapes.label(tr(text), size, color)
	l.double_sided = false
	l.outline_size = 0
	l.position = at
	l.rotation.z = roll
	parent.add_child(l)


## Roter Schein um ein Warnlicht: Das Lämpchen allein sähe man von der Straße aus nicht.
func _halo() -> MeshInstance3D:
	if _glow == null:
		var fall := Gradient.new()
		fall.colors = PackedColorArray([Color(1.0, 0.3, 0.22, 0.9), Color(1.0, 0.16, 0.12, 0.22), Color(1.0, 0.1, 0.08, 0.0)])
		fall.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
		var disc := GradientTexture2D.new()
		disc.gradient = fall
		disc.fill = GradientTexture2D.FILL_RADIAL
		disc.fill_from = Vector2(0.5, 0.5)
		disc.fill_to = Vector2(1.0, 0.5)
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		m.disable_fog = true
		m.albedo_texture = disc
		_glow = QuadMesh.new()
		_glow.size = Vector2(4.2, 4.2)
		_glow.material = m
	var mi := MeshInstance3D.new()
	mi.mesh = _glow
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## Drehzahl eines Rads: 0, wenn es nicht darf; etwas Unterschied, damit sie nicht im Gleichschritt laufen
static func speed_of(w: WindSource, i: int) -> float:
	if w == null or not w.turns(i):
		return 0.0
	return lerpf(SLOW, FAST, sqrt(clampf(w.share, 0.0, 1.0))) * (1.0 + 0.05 * (i * 2 % 5 - 2))


func refresh() -> void:
	var w := source()
	var any := false
	for i in _hubs.size():
		var mine := w != null and w.leased[i]
		any = any or mine
		_goal[i] = speed_of(w, i)
		_signs[i].visible = not mine
		_logos[i].visible = mine
	_ridge_logo.visible = any
	_breeze = Game.sim.weather.at(Game.sim.clock.total_hours()).wind if Game.sim != null else 0.3


func _process(delta: float) -> void:
	_time += delta
	_t += delta
	if _t >= LOOK_EVERY:
		_t = 0.0
		refresh()
	var night := clock != null and clock.is_night()
	var cam := get_viewport().get_camera_3d()
	for i in _hubs.size():
		_speed[i] = move_toward(_speed[i], _goal[i], delta * (SPIN_UP if _goal[i] > _speed[i] else SPIN_DOWN))
		_beacons[i].visible = night and _logos[i].visible and fmod(_time + i * 0.1, 1.6) < 0.8
		if _speed[i] <= 0.0:
			continue
		var before := _hubs[i].rotation.z
		var after := before - delta * _speed[i]
		_hubs[i].rotation.z = after
		# Ein Flügel geht vor dem Turm durch: das tiefe Wuschen, das man unten hört
		if cam and floori((after - PI / 3.0) / (TAU / 3.0)) != floori((before - PI / 3.0) / (TAU / 3.0)):
			var at := _hubs[i].global_position + Vector3.DOWN * 14.0
			if cam.global_position.distance_to(at) < SWISH_REACH:
				Sfx.play("whoosh", at, -8.0 + 10.0 * _speed[i] / FAST, 0.42 + 0.14 * _speed[i])
	if _wheel:
		_wheel.rotation.z -= delta * (1.5 + 14.0 * _breeze)
