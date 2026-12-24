class_name BoatDemo
extends Node
## --boat <art>[:drive|dock|jump]: Boote vorführen (Host/offline). Ohne Zusatz sitzt man am Steuer am Liegeplatz,
## „drive“ fährt von selbst eine Runde über den See, „dock“ steht daneben auf dem Steg, „jump“ springt mit
## Vollgas über hohe Wellen. art: dinghy, workboat, pedalo; mit Nummer dahinter („dinghy2“) das nächste derselben Art.
## --boat look:x,y,z,zx,zy,zz stellt eine feste Kamera auf, --boat watch:<id>[,Abstand,Höhe,Grad] begleitet ein Boot des
## Bootsverkehrs (ids in FleetPlan.BOATS, z. B. „watch:tour“).

var world: Node
var what: String
var mode: String
var boat: Boat
var bot: BoatBot
var _cam: Camera3D
var _craft: CraftView
var _off := Vector3(0, 3.0, 12.0)


func _init(w: Node, option: String) -> void:
	world = w
	what = option.get_slice(":", 0)
	mode = option.get_slice(":", 1) if option.contains(":") else ""
	name = "BootVorfuehrung"


func _ready() -> void:
	if what == "look":
		_look(mode)
		return
	if what == "watch":
		_watch(mode)
		return
	boat = pick(world.boats.boats, what)
	if boat == null:
		push_warning("--boat: unbekannte Art %s" % what)
		return
	var blob: Blob = world.local_blob
	if mode == "dock":
		var berth: Dictionary = world.boats.berths[boat.index]
		var tie: Vector3 = berth.ties[1]
		blob.global_position = tie + (tie - boat.global_position).slide(Vector3.UP).normalized() * 0.9 + Vector3.UP * 0.1
		var to := boat.global_position - blob.global_position
		blob.look_yaw = atan2(-to.x, -to.z)
		blob.look_pitch = -0.25
		return
	if mode in ["drive", "jump"]:
		boat.wake_up()
		boat.place(Transform3D(Basis(Vector3.UP, 0.7), Vector3(604, ValleyLayout.WATER_LEVEL + 0.05, 556)))
		bot = BoatBot.new(BoatBot.LAKE_LAP)
		bot.at = 2
	world.boats.request_seat(boat.index, 0)
	if mode == "jump":
		Waves.hold = 0.75


static func pick(list: Array[Boat], art: String) -> Boat:
	var number := maxi(art.right(1).to_int(), 1) if art.right(1).is_valid_int() else 1
	var kind := art.rstrip("0123456789")
	for b in list:
		if String(b.tune.id) == kind:
			number -= 1
			if number == 0:
				return b
	return null


func _look(numbers: String) -> void:
	var v := numbers.split_floats(",")
	if v.size() < 6:
		return
	_cam = Camera3D.new()
	_cam.fov = v[6] if v.size() > 6 else 60.0
	_cam.far = 3000.0
	add_child(_cam)
	_cam.look_at_from_position(Vector3(v[0], v[1], v[2]), Vector3(v[3], v[4], v[5]))
	_hide_player()


func _watch(option: String) -> void:
	for v: CraftView in world.boats.traffic.views:
		if String(v.data.id) == option.get_slice(",", 0):
			_craft = v
	if _craft == null:
		push_warning("--boat watch: unbekanntes Boot %s" % option)
		return
	var v := option.get_slice(",", 0).length()
	var n := option.substr(v + 1).split_floats(",") if option.contains(",") else PackedFloat64Array()
	var far: float = n[0] if n.size() > 0 else 9.0
	var high: float = n[1] if n.size() > 1 else 3.0
	var turn := deg_to_rad(n[2] if n.size() > 2 else 60.0)
	_off = Vector3(sin(turn) * far, high, -cos(turn) * far)
	_cam = Camera3D.new()
	_cam.fov = 60.0
	_cam.far = 3000.0
	_cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_cam)
	_hide_player()


func _hide_player() -> void:
	world.local_blob.visible = false
	if world.hud:
		world.hud.visible = false


func _process(_dt: float) -> void:
	if _cam and not _cam.current:
		_cam.make_current()
	if _craft:
		var xf := _craft.get_global_transform_interpolated()
		var flat := Basis(Vector3.UP, xf.basis.get_euler().y)
		var at := Vector3(xf.origin.x, ValleyLayout.WATER_LEVEL, xf.origin.z)
		_cam.look_at_from_position(at + flat * _off, at + Vector3.UP * 0.9)


func _physics_process(_dt: float) -> void:
	if bot and boat and boat.simulating:
		boat.auto_input = bot.drive(boat.global_transform, boat.linear_velocity)
