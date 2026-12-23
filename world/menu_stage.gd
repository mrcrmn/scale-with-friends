class_name MenuStage
extends Node3D
## Bühne hinter dem Hauptmenü: die echte Nachbarschaft der Garage aus denselben Bausteinen wie im Spiel, nur
## ohne Simulation, Netz und das, was man von der Einfahrt aus nicht sieht. Der Paketbote bringt ein Paket
## nach dem anderen, der eigene Blob (Farbe und Hut aus dem Profil) trägt sie hinein.
## Aufgebaut wird in kleinen Schritten, je Bild einer, damit das Menü dabei bedienbar bleibt.

signal built

enum Beat { LOAD, BRING, CHEER, FETCH, INSIDE }

const HOURS := 17.9                ## Uhrzeit, steht still: warmes Licht, die Fassade noch nicht im Schatten
const EYE := Vector3(-5.6, 1.6, 15.2)
const AIM := Vector3(-0.9, 1.7, 5.2)      ## Garage und Postvan rechts der Mitte, links ist Platz fürs Menü
const FOV := 49.0
const SWAY := Vector2(0.035, 0.018)     ## so weit folgt der Blick dem Mauszeiger (rad)
const VAN_AT := Transform3D(Basis(Vector3.UP, PI), Vector3(4.0, 0.0, 9.0))
const HOME := Vector3(-0.7, 0.0, 6.9)       ## hier wartet der eigene Blob
const STORE := Vector3(-0.6, 0.0, -1.0)     ## und hier lädt er ab, vom Menü aus kaum zu sehen
const GATE := Vector3(-0.5, 0.0, 4.6)       ## Weg durchs Tor
const PARCEL := Vector3(0.9, 0.0, 7.6)
const GOODS: Array[StringName] = [&"paket", &"karton_gpu_hodler", &"kiste_server", &"karton_fan", &"karton_gpu_golden_calf"]
const LOAD_S := 1.6
const CHEER_S := 2.0

var blob_color := Color.WHITE
var blob_hat := &""
var ready_to_show := false
var _steps: Array[Callable] = []
var _valley: ValleyLayout
var _terrain: Terrain3D
var _town: TownPlan
var _ground: GroundPlan
var _street: StreetPlan
var _nature: NaturePlan
var _look: GroundLook
var _spots: DecorSpots
var _garage: Garage
var _day: DayNight
var _cam := Camera3D.new()
var _aim := Vector2.ZERO
var _courier: Courier
var _me: Courier
var _parcel: Node3D
var _beat := Beat.LOAD
var _t := 0.0
var _round := 0


func _init() -> void:
	name = "MenuStage"
	_steps = [_build_sky, _build_terrain, _build_garage, _build_house, _plan_town, _plan_ground, _build_street, _build_roads,
		_build_homes, _build_landmarks, _build_nature, _build_gardens, _build_people]


func _ready() -> void:
	_cam.fov = FOV
	_cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_cam)
	_cam.look_at_from_position(EYE, AIM)
	_cam.make_current()


# --- Aufbau -----------------------------------------------------------------------------------

func _build_sky() -> void:
	WorldBake.open()
	_day = DayNight.new()
	add_child(_day)
	_day.set_time(HOURS)
	_day.set_process(false)


func _build_terrain() -> void:
	_valley = ValleyLayout.new()
	_terrain = ValleyTerrain.make()
	_terrain.clipmap_target = _cam
	add_child(_terrain)


func _build_garage() -> void:
	_garage = Garage.new()
	add_child(_garage)
	_garage.door.set_open(true, true)
	_garage.add_child(GarageDecor.new())


func _build_house() -> void:
	add_child(House42.new())


func _plan_town() -> void:
	_town = TownPlan.new(_valley)


func _plan_ground() -> void:
	_ground = GroundPlan.new(_town)
	_nature = NaturePlan.new(_valley, _town)


func _build_street() -> void:
	var signs := SignPlan.new(_town, Places.new(_valley, _town).signed(), _ground.ways)
	_street = StreetPlan.new(_town, _ground, StreetPlan.SEED, signs)
	add_child(Street.new(_street))


func _build_roads() -> void:
	_look = GroundLook.new()
	var probe := GroundProbe.new(_valley, _terrain)
	add_child(RoadBuilder.new(_ground, _look, probe))
	add_child(GroundDetail.new(_ground, _look, probe))


func _build_homes() -> void:
	add_child(Scenery.new(_town))


func _build_landmarks() -> void:
	add_child(Landmarks.new(_valley, _town, _day.clock))


func _build_nature() -> void:
	add_child(Nature.new(_nature, _ground))
	_look.dress(_terrain, GroundMask.paint(_ground, _nature, _street))


func _build_gardens() -> void:
	_spots = DecorSpots.new(_town, _nature, _street)
	_spots.paving = _look.paved
	add_child(HomesDecor.new(_spots))
	WorldBake.close()


func _build_people() -> void:
	var index := CarLooks.cars().find_custom(func(c: CarData) -> bool: return c.id == Courier.VAN)
	var van := CarModel.new(CarLooks.car(index), CarLooks.look(index, 1))
	van.transform = VAN_AT
	add_child(van)
	van.open_part(&"DoorSlide", 1.0)
	_courier = Courier.new()
	_courier.position = _door()
	add_child(_courier)
	_me = Courier.new()
	_me.uniform = false
	_me.color = blob_color
	_me.position = HOME
	add_child(_me)
	_me.restyle(blob_color, blob_hat)


# --- Farbe und Hut ------------------------------------------------------------------------------

func dress(color: Color, hat: StringName) -> void:
	blob_color = color
	blob_hat = hat
	if _me:
		_me.restyle(color, hat)


# --- Ablauf -------------------------------------------------------------------------------------

func _process(delta: float) -> void:
	if not _steps.is_empty():
		(_steps.pop_front() as Callable).call()
		if _steps.is_empty():
			RoomLight.refresh(get_tree())
			ready_to_show = true
			built.emit()
		return
	_look_around(delta)
	_t += delta
	match _beat:
		Beat.LOAD:
			if _t > LOAD_S:
				_go(Beat.BRING)
				_courier.walk([_courier.global_position, _in_front()], GOODS[_round % GOODS.size()])
		Beat.BRING:
			_me.face_to(_courier.global_position)
			if not _courier.is_walking():
				_go(Beat.CHEER)
				_set_down(_courier.load_id)
				_courier.ring(CHEER_S, false)
				_courier.face_to(_me.global_position)
				_me.cheer(CHEER_S)
		Beat.CHEER:
			if _t > CHEER_S:
				_go(Beat.FETCH)
				_courier.walk([_courier.global_position, _door()], &"")
				_me.walk([_me.global_position, PARCEL + (HOME - PARCEL).normalized() * 0.9], &"")
		Beat.FETCH:
			if not _me.is_walking():
				_go(Beat.INSIDE)
				_parcel.queue_free()
				_parcel = null
				_me.walk([_me.global_position, GATE, STORE], GOODS[_round % GOODS.size()])
		Beat.INSIDE:
			if _me.is_walking():
				return
			if _me.load_id != &"":
				_me.walk([_me.global_position, GATE, HOME], &"")
			elif not _courier.is_walking():
				_me.face_to(_courier.global_position)
				_round += 1
				_go(Beat.LOAD)


func _go(beat: Beat) -> void:
	_beat = beat
	_t = 0.0


func _door() -> Vector3:
	return VAN_AT * CourierService.DOOR


## Hier steht der Bote, wenn er abstellt
func _in_front() -> Vector3:
	return PARCEL + (_door() - PARCEL).normalized() * 0.9


func _set_down(id: StringName) -> void:
	var data := ItemDB.get_item(id)
	_parcel = ItemVisual.build(data)
	_parcel.position = PARCEL + Vector3.UP * data.size.y * 0.5
	_parcel.rotation.y = _courier.rotation.y
	add_child(_parcel)


## Der Blick folgt dem Zeiger ein kleines Stück.
func _look_around(delta: float) -> void:
	var view := get_viewport().get_visible_rect().size
	var goal := (get_viewport().get_mouse_position() / view * 2.0 - Vector2.ONE).clampf(-1.0, 1.0) if view.x > 0.0 else Vector2.ZERO
	_aim = _aim.lerp(goal, 1.0 - exp(-delta * 2.5))
	var xf := Transform3D(Basis(), EYE).looking_at(AIM, Vector3.UP)
	_cam.transform = xf * Transform3D(Basis.from_euler(Vector3(-_aim.y * SWAY.y, -_aim.x * SWAY.x, 0.0)), Vector3.ZERO)
