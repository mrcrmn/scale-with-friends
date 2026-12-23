extends GutTest
## Der Bote bringt das letzte Stück, und vor der Tür ist es voll: Er nimmt sofort einen anderen Platz und wartet
## nur, wenn es keinen gibt. Echte Welt-Funktionen (free_place, is_place_free, place_load), ohne ihren Aufbau.

const Fixture := preload("res://tests/unit/sim/sim_fixture.gd")
const CRATE := &"kiste_server"
const FAST := 3.0                ## Zeitraffer: Ein Gang dauert sonst fünf Sekunden


class LittleWorld extends "res://world/world.gd":
	func _ready() -> void:
		pass

	func _process(_delta: float) -> void:
		pass

	func _exit_tree() -> void:
		pass

	func parcel_place(_site: StringName) -> Transform3D:
		return Transform3D(Basis(), Garage.PARCEL_SPOT)


var world: LittleWorld
var service: CourierService
var tour: CourierService.Tour
var _sim_before: GameSim


func before_each() -> void:
	_sim_before = Game.sim
	Game.sim = GameSim.new(Fixture.config())
	world = LittleWorld.new()
	add_child_autofree(world)
	var floor_body := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(80, 1, 80)
	col.shape = shape
	col.position.y = -0.5
	floor_body.add_child(col)
	world.add_child(floor_body)
	world.sync = autofree(WorldSync.new(world))
	world.traffic = autofree(Traffic.new(world))
	world.traffic.sim = TrafficSim.new(null)
	world.van = Van.new()
	world.van.freeze = true
	world.add_child(world.van)
	world.van.global_position = Vector3(30, 0.1, 30)
	service = CourierService.new(world)
	world.courier = service
	world.add_child(service)


func after_each() -> void:
	Engine.time_scale = 1.0
	world._clip_target.free()              # hängt sonst erst der Aufbau der Welt ein
	Game.sim = _sim_before


## Bote steht mit so vielen Kisten an der Tür des Postvans, der an der Straße hält.
func _start(pieces := 1) -> void:
	var o := Game.sim.orders.place({"id": CRATE, "name": "Kiste", "site": Garage.SITE}, pieces, 0.0, RandomNumberGenerator.new())
	tour = CourierService.Tour.new()
	tour.site = Garage.SITE
	tour.loads = Deliveries.loads([o])
	assert_eq(tour.loads.size(), pieces)
	tour.walks = CourierService.TRIPS - pieces      # ein Stück je Gang
	tour.car = TrafficCar.new(service._van, 1)
	tour.car.pos = Vector3(3.0, 0, 14.5)
	tour.car.fwd = Vector3.RIGHT
	world.traffic.sim.cars.append(tour.car)
	tour.path = CourierPath.new(PackedVector3Array([Garage.PARCEL_SPOT, tour.car.pos]))
	for i in tour.path.count():                     # Haus
		if tour.path.center(i).y < 4.2 + CourierPath.BODY:
			tour.path.wall(i)
	tour.scanned = tour.path.count()
	tour.step = CourierService.Step.FETCH
	service.tours[tour.site] = tour
	Engine.time_scale = FAST


## Kiste, die schon dasteht und stehen bleibt
func _crate(at: Vector3, id := CRATE) -> Prop:
	var p := world.create_prop(world.make_item(id), Transform3D(Basis(), at + Vector3.UP * 0.2))
	p.freeze = true
	return p


func _player(at: Vector3) -> Blob:
	var b := Blob.new()
	b.setup(7, false, Color.WHITE, "Test")
	world.add_child(b)
	b.set_physics_process(false)
	b.global_position = at
	world.blobs[7] = b
	return b


## Bis alles abgestellt ist. Gibt die längste Zeit zurück, die er stand und wartete (s im Spiel).
func _deliver(seconds := 60.0) -> float:
	var longest := 0.0
	for i in int(seconds * Engine.physics_ticks_per_second / FAST):
		await wait_physics_frames(1)
		longest = maxf(longest, tour.stuck)
		if tour.loads.is_empty():
			break
	return longest


func _placed(before: Array) -> Array[Prop]:
	var out: Array[Prop] = []
	for p in world.all_props():
		if not before.has(p):
			out.append(p)
	return out


## Nichts verloren, nichts ineinander, nichts in Tür oder Gasse.
func _check(before: Array, pieces: int) -> void:
	var news := _placed(before)
	assert_eq(news.size(), pieces, "alle Stücke stehen da")
	assert_eq(tour.loads.size(), 0)
	assert_eq(Game.sim.orders.orders[-1].status, OrderBook.ANGEKOMMEN)
	var home := world.parcel_place(Garage.SITE).affine_inverse()
	for p in news:
		var area := Deliveries.footprint(home * p.global_transform, p.data.size)
		for q in world.all_props():
			if q != p:
				assert_false(area.intersects(Deliveries.footprint(home * q.global_transform, q.data.size)), "%s steht in %s" % [p.item.uid, q.item.uid])
		for r in CourierSpot.keep_clear(Garage.SITE):
			assert_false(r.intersects(area), "Tür und Gasse bleiben frei: %s" % p.global_position)
		assert_between(p.global_position.y, 0.0, 0.6, "auf dem Boden")


func test_drei_stuecke_auf_freiem_hof() -> void:
	_start(3)
	assert_lt(await _deliver(), 0.5)
	_check([], 3)


func test_platz_zugestellt() -> void:
	for x in range(-2, 4):
		for z in 2:
			_crate(Garage.PARCEL_SPOT + Vector3(x * 0.8, 0, z * 1.0))
	var before := world.all_props()
	_start()
	assert_lt(await _deliver(), 0.5, "wartet nicht")
	_check(before, 1)


func test_spieler_steht_im_weg() -> void:
	var b := _player(Garage.PARCEL_SPOT)
	_start()
	assert_lt(await _deliver(), 0.5, "wartet nicht")
	_check([], 1)
	assert_gt(_placed([])[0].global_position.distance_to(b.global_position), Blob.RADIUS + 0.2)


func test_spieler_stellt_sich_unterwegs_auf_den_platz() -> void:
	var b := _player(Vector3(20, 0, 20))
	_start()
	await wait_physics_frames(20)
	assert_true(tour.sure)
	b.global_position = Vector3(tour.spot.origin.x, 0.0, tour.spot.origin.z)
	assert_lt(await _deliver(), 0.5, "wartet nicht")
	_check([], 1)
	assert_gt(_placed([])[0].global_position.distance_to(b.global_position), Blob.RADIUS + 0.2)


## Alles voll bis kurz vor den Postvan
func _fill() -> void:
	for x in range(-8, 9):
		for z in range(-1, 6):
			_crate(Garage.PARCEL_SPOT + Vector3(x * 0.75, 0, z * 1.0))


func test_alles_zugestellt_wartet_und_verliert_nichts() -> void:
	_fill()
	var before := world.all_props()
	_start()
	assert_gt(await _deliver(), CourierService.STUCK_S - 0.1, "nur hier wartet er")
	_check(before, 1)


func test_macht_jemand_platz_geht_er_gleich_weiter() -> void:
	_fill()
	_start()
	for i in 600:
		await wait_physics_frames(1)
		if tour.stuck > 2.0:
			break
	assert_gt(tour.stuck, 1.9, "wartet")
	for p in world.all_props():
		if p.global_position.x > 0.4 and p.global_position.x < 4.0:
			world.destroy_prop(p.uid())
	await wait_physics_frames(2)
	var before := world.all_props()
	assert_lt(await _deliver(), 4.0)
	_check(before, 1)
