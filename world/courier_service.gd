class_name CourierService
extends Node
## Zustellung bis an die Tür: Wird eine Bestellung fällig, fährt der Postvan im Verkehr vor, der Bote
## trägt die Ware um alles herum, was im Weg steht, und fährt wieder weg. Alles entscheidet der Host.
## Die Gäste bekommen Tür, Weg und Klingeln per RPC und lassen ihren eigenen Boten mitlaufen; den Van
## sehen sie über den Verkehr. Klappt etwas nicht, steht die Ware trotzdem da: Verloren geht nie etwas.
## Liegt als Kind „Zustellung“ unter der Welt, damit der Node-Pfad überall gleich ist.

enum Step { GATHER, CALL, DRIVE, OPEN, FETCH, BRING, DROP, BACK, CLOSE, LINGER }

const WATCHED := 150.0         ## ist niemand so nah, wird ohne Auftritt geliefert (m)
const GATHER_S := 1.5          ## so lange sammelt er Bestellungen, die gleichzeitig fällig werden
const CALL_S := 12.0           ## so lange sucht der Van einen ungesehenen Platz zum Auftauchen
const DRIVE_S := 75.0          ## länger darf die Anfahrt nicht dauern
const CHECK_S := 0.25          ## so oft schaut der Bote, ob sein Weg noch frei ist
const STUCK_S := 8.0           ## so lange wartet er, wenn es nirgends weitergeht
const TRIP_S := 60.0           ## länger braucht kein Gang; danach stellt er ab, wo er ist
const LINGER_S := 60.0         ## so lange bleibt er höchstens stehen, wenn sein Van weg ist
const CHEER_S := 1.8
const TRIPS := 5               ## öfter geht er nicht: Bei großen Bestellungen stellt er je Gang mehr ab
const CELLS := 220             ## Rasterzellen je Physikschritt beim Abtasten der Umgebung
const DOOR := Vector3(1.62, 0.0, -0.25)   ## neben der offenen Schiebetür, in Fahrzeugkoordinaten


## Eine Fahrt zu einem Standort
class Tour:
	var site := &""
	var step := Step.GATHER
	var t := 0.0
	var orders: Array = []                 ## noch nicht in Stücke zerlegt
	var loads: Array[Dictionary] = []      ## noch nicht abgestellt (Deliveries.loads); vorn = in der Hand
	var handed: Array = []                 ## Bestellungen, die schon als angekommen gelten
	var stop: ErrandRoute.Stop
	var trips: Array[ErrandRoute.Trip] = []
	var car: TrafficCar
	var path: CourierPath
	var scanned := 0
	var goal := Vector3.ZERO               ## dort will der Bote stehen
	var spot := Transform3D()              ## und dort steht dann die Ware
	var sure := false                      ## und dorthin gibt es auch einen Weg
	var check := 0.0
	var stuck := 0.0
	var walks := 0                         ## Gänge zur Tür, die schon hinter ihm liegen
	var squeeze := false                   ## Rückweg an allem vorbei, was nicht fest steht
	var rang := false
	var door_open := false
	var away := false                      ## der Fahrer ist draußen

var world: Node
var tours := {}                ## Standort → Tour (Host)
var couriers := {}             ## Standort → Courier (jeder Rechner)
var _van := -1
var _shape := CylinderShape3D.new()


func _init(w: Node) -> void:
	world = w
	name = "Zustellung"
	_shape.radius = CourierPath.BODY - 0.05
	_shape.height = 1.1
	for i in CarLooks.cars().size():
		if CarLooks.car(i).id == Courier.VAN:
			_van = i


func _ready() -> void:
	if decides() and Game.sim:
		Game.sim.orders.courier = _van >= 0 and world.traffic.enabled


func decides() -> bool:
	return not Net.is_online() or Net.is_host()


## Eine Bestellung ist fällig (order_due).
func send(order: Dictionary) -> void:
	var site := StringName(order.get("site", &""))
	if not site in [Hall.SITE, Datacenter.SITE]:
		site = Garage.SITE
	var tour: Tour = tours.get(site)
	if tour == null:
		tour = Tour.new()
		tour.site = site
		tours[site] = tour
	tour.orders.append(order)


func _physics_process(delta: float) -> void:
	if tours.is_empty() or not decides():
		return
	for site: StringName in tours.keys():
		var tour: Tour = tours[site]
		tour.t += delta
		_run(tour, delta)


func _run(tour: Tour, delta: float) -> void:
	if tour.car and not world.traffic.sim.cars.has(tour.car):
		_give_up(tour)                     # Van weg (Verkehr aus, abgeräumt)
		return
	match tour.step:
		Step.GATHER:
			if tour.t >= GATHER_S:
				_plan(tour)
		Step.CALL:
			_scan(tour)
			if not world.traffic.spawner.viewers.is_empty():
				tour.car = world.traffic.spawner.send(_van, tour.trips, tour.stop)
			if tour.car:
				_next(tour, Step.DRIVE)
			elif tour.t > CALL_S:
				_give_up(tour)
		Step.DRIVE:
			_scan(tour)
			if tour.car.errand == TrafficCar.Errand.STOPPED and tour.scanned >= tour.path.count():
				_door(tour, true, false)
				_next(tour, Step.OPEN)
			elif tour.car.errand == TrafficCar.Errand.LEAVING or tour.t > DRIVE_S:
				_give_up(tour)
		Step.OPEN:
			if tour.t > 0.9:
				_door(tour, true, true)
				_unload(tour)
				_next(tour, Step.FETCH)
		Step.FETCH:
			_unload(tour)                  # inzwischen fällig geworden: hat er auch dabei
			if tour.loads.is_empty():
				_board(tour)
			elif tour.t > 0.5:
				_bring(tour)
		Step.BRING:
			_walk_on(tour, delta)
		Step.DROP:
			if tour.t > (CHEER_S if tour.loads.is_empty() else 0.9):
				_next(tour, Step.BACK)
				_obstacles(tour)
				_aim_home(tour)
				_go(tour, &"")
		Step.BACK:
			_walk_on(tour, delta)
		Step.CLOSE:
			if tour.t > 1.4:
				world.traffic.sim.dismiss(tour.car)
				_finish(tour)
			elif tour.t > 0.5 and tour.door_open:
				_door(tour, false, false)
		Step.LINGER:
			if tour.t > LINGER_S or _unseen(couriers[tour.site].global_position):
				_leave(tour)
				_finish(tour)


func _next(tour: Tour, step: Step) -> void:
	tour.step = step
	tour.t = 0.0
	tour.check = 0.0
	tour.stuck = 0.0


# --- Anfahrt --------------------------------------------------------------------------

func _plan(tour: Tour) -> void:
	var door: Vector3 = world.parcel_place(tour.site).origin
	if not _watched(door) or not world.traffic.enabled:
		_give_up(tour)
		return
	var g: LaneGraph = world.traffic.graph
	tour.stop = ErrandRoute.stop_near(g, street(tour.site, door, world.valley), door, CarLooks.car(_van))
	if tour.stop.lane < 0:
		_give_up(tour)
		return
	tour.trips = ErrandRoute.trips(g, tour.stop, CarLooks.car(_van))
	tour.path = CourierPath.new(PackedVector3Array([door, g.lanes[tour.stop.lane].at(tour.stop.s)]))
	CourierSpot.warm_up()
	for s: Vector3 in world.decor_spots.low_in(tour.path.area()):
		tour.path.soften(Vector2(s.x, s.y), s.z)
	_next(tour, Step.CALL)


## Punkt der Straße vor dem Haus: Garage und Halle liegen an der Main Street, das Rechenzentrum oben im Industriegebiet.
static func street(site: StringName, door: Vector3, valley: ValleyLayout) -> Vector3:
	if site == Datacenter.SITE:
		var at: Vector2 = RoadRoutes.STOPS[&"datacenter"]
		return Vector3(at.x, valley.height(at.x, at.y), at.y)
	return Vector3(door.x, 0.0, Street.Z)


func _watched(at: Vector3) -> bool:
	for b: Blob in world.blobs.values():
		if not b.has_meta("dummy") and b.global_position.distance_to(at) < WATCHED:
			return true
	return false


## Feste Umgebung nach und nach abtasten, damit es nicht ruckelt. Bis der Van da ist, ist das fertig.
func _scan(tour: Tour) -> void:
	var space: PhysicsDirectSpaceState3D = world.get_world_3d().direct_space_state
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = _shape
	q.collision_mask = 1
	for _n in CELLS:
		if tour.scanned >= tour.path.count():
			return
		var p := tour.path.center(tour.scanned)
		var base: float = world.valley.height(p.x, p.y)
		var y := _ground(Vector3(p.x, base, p.y))
		q.transform = Transform3D(Basis(), Vector3(p.x, y + 0.3 + _shape.height * 0.5, p.y))
		tour.path.wall(tour.scanned, y > base + 0.6 or not space.intersect_shape(q, 1).is_empty())
		tour.scanned += 1


## Bodenhöhe an dieser Stelle (Gelände, Hof, Rampe)
func _ground(at: Vector3) -> float:
	var q := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 2.3, at + Vector3.DOWN * 3.0, 1)
	var hit: Dictionary = world.get_world_3d().direct_space_state.intersect_ray(q)
	return hit.position.y if hit else at.y


# --- Zu Fuß ---------------------------------------------------------------------------

func _car_pose(tour: Tour) -> Transform3D:
	return Transform3D(Basis.looking_at(tour.car.fwd), tour.car.pos)


func _van_door(tour: Tour) -> Vector3:
	return _car_pose(tour) * DOOR


func _unload(tour: Tour) -> void:
	if tour.orders.is_empty():
		return
	var more := Deliveries.loads(tour.orders)
	for o: Dictionary in tour.orders:
		if not more.any(func(l: Dictionary) -> bool: return l.orders.has(o.id)):
			Game.sim.order_delivered(o.id)     # Ware, die es nicht mehr gibt
	tour.loads.append_array(more)
	tour.orders = []


func _bring(tour: Tour) -> void:
	_next(tour, Step.BRING)
	tour.sure = false
	_obstacles(tour)
	_aim(tour)
	_go(tour, tour.loads[0].id)


## Freien Platz vor der Tür suchen, an den der Bote jetzt herankommt, und eine Stelle, von der aus er die Ware
## dort hinstellt. Ist nichts zu erreichen (tour.sure), geht er so nah heran wie möglich und wartet.
func _aim(tour: Tour) -> void:
	var size := ItemDB.get_item(tour.loads[0].id).size
	var place: Transform3D = world.parcel_place(tour.site)
	var from: Vector3 = couriers[tour.site].global_position if couriers.has(tour.site) else _van_door(tour)
	# Bleibt das alte Ziel gut, ändert sich nur der Weg dorthin
	if tour.sure and world.is_place_free(tour.spot, size) and tour.path.is_in(tour.path.reachable(from), tour.goal):
		return
	var reach := -Courier.hold_at(size).z
	var turned := _turned()
	var hit := CourierSpot.reach(tour.path, from, place, _area(turned, size), reach, _taken(tour, place), CourierSpot.keep_clear(tour.site))
	tour.sure = not hit.is_empty()
	if tour.sure:
		tour.goal = hit.goal
		tour.spot = _stand(place, hit.spot, turned, size)
		return
	tour.spot = world.free_place(place, size)
	var at := tour.spot.origin
	tour.goal = at + Vector3.BACK * reach
	for turn: float in [0.0, 0.7, -0.7, 1.4, -1.4]:
		var p := at + Vector3.BACK.rotated(Vector3.UP, turn) * reach
		if tour.path.is_free(p):
			tour.goal = p
			return


## Leicht verdreht abgestellt
static func _turned() -> Basis:
	return Basis(Vector3.UP, randf_range(-0.4, 0.4))


static func _area(turned: Basis, size: Vector3) -> Vector2:
	return Deliveries.footprint(Transform3D(turned, Vector3.ZERO), size).size


## Lage der Ware auf dem Boden an dieser Stelle, at relativ zu place.
func _stand(place: Transform3D, at: Vector2, turned: Basis, size: Vector3) -> Transform3D:
	var p := place * Vector3(at.x, 0.0, at.y)
	p.y = maxf(p.y, _ground(p)) + size.y * 0.5 + 0.03
	return Transform3D(place.basis * turned, p)


## Alles, was dort steht oder fährt, als Flächen relativ zu place.
func _taken(tour: Tour, place: Transform3D) -> Array[Rect2]:
	var out: Array[Rect2] = world.taken_near(place, CourierSpot.FAR + 2.0)
	var inv := place.affine_inverse()
	for c: TrafficCar in world.traffic.sim.cars:
		if c.pos.distance_to(place.origin) < CourierSpot.FAR + 8.0:
			var xf := Transform3D(Basis.looking_at(c.fwd), c.pos)
			xf.origin += xf.basis.z * (c.data.span.x + c.data.span.y) * 0.5
			out.append(Deliveries.footprint(inv * xf, Vector3(c.data.width, 2.0, c.length())))
	return out


## Freier Platz gleich bei at, ohne weiteren Weg: nie in etwas hinein, nie in Tür oder Gasse vor dem Tor.
func _stand_near(tour: Tour, at: Vector3, size: Vector3) -> Transform3D:
	var home: Transform3D = world.parcel_place(tour.site)
	var place := Transform3D(home.basis, Vector3(at.x, home.origin.y, at.z))
	var shift := home.affine_inverse() * place.origin
	var clear: Array[Rect2] = []
	for r in CourierSpot.keep_clear(tour.site):
		clear.append(Rect2(r.position - Vector2(shift.x, shift.z), r.size))
	var taken := _taken(tour, place)
	if couriers.has(tour.site):            # nicht auf die eigenen Füße
		taken.append(Deliveries.footprint(place.affine_inverse() * Transform3D(Basis(), couriers[tour.site].global_position), Vector3.ONE * CourierBody.RADIUS * 2.0))
	var turned := _turned()
	var spot := CourierSpot.nearest(tour.path, place, _area(turned, size), taken, clear)
	return _stand(place, spot, turned, size) if spot != Vector2.INF else world.free_place(home, size)


## Zurück zum Postvan: an die erste Tür, zu der er gerade kommt. Sonst wartet er auf die Schiebetür.
func _aim_home(tour: Tour) -> void:
	var pose := _car_pose(tour)
	var from: Vector3 = couriers[tour.site].global_position
	for door in CourierExit.doors(DOOR, tour.car.data.width, tour.car.data.span):
		tour.goal = pose * door
		if CourierPath.reaches(tour.path.find(from, tour.goal), tour.goal):
			return
	tour.goal = pose * DOOR


## Alles Bewegliche neu ins Raster: Van, Blobs, Gegenstände, der Postvan und wartende Autos.
func _obstacles(tour: Tour) -> void:
	var p := tour.path
	p.clear_movers()
	var van: Van = world.van
	p.block_box(van.global_transform, Vector3(VanBody.WIDTH, 2.0, VanBody.LENGTH))
	for c: TrafficCar in world.traffic.sim.cars:
		var xf := Transform3D(Basis.looking_at(c.fwd), c.pos)
		xf.origin += xf.basis.z * (c.data.span.x + c.data.span.y) * 0.5
		p.block_box(xf, Vector3(c.data.width, 2.0, c.length()), CourierPath.BODY - 0.1)
	if tour.squeeze:
		return
	for b: Blob in world.blobs.values():
		if b.vehicle == null:
			p.block_disc(b.global_position, Blob.RADIUS * 0.8)
	for q: Prop in world.all_props():
		if q.is_inside_tree() and q.holds.is_empty():
			p.block_box(q.global_transform, q.data.size, CourierPath.BODY - 0.1)


## Losgehen bzw. neuen Weg nehmen. false = es geht gerade nirgends weiter.
func _go(tour: Tour, load_id: StringName) -> bool:
	var from: Vector3 = couriers[tour.site].global_position if couriers.has(tour.site) else _van_door(tour)
	_obstacles(tour)
	var way := tour.path.find(from, tour.goal)
	if way.is_empty():
		way = PackedVector3Array([from])
	if Net.is_online():
		_walk.rpc(tour.site, way, load_id)
	_walk(tour.site, way, load_id)
	return way.size() > 1


func _walk_on(tour: Tour, delta: float) -> void:
	var c: Courier = couriers[tour.site]
	tour.check -= delta
	if c.is_walking():
		tour.stuck = 0.0
		if tour.t > TRIP_S and tour.step == Step.BRING:
			_arrive(tour)
		elif tour.check <= 0.0:
			tour.check = CHECK_S
			if tour.t > TRIP_S:
				_slip_away(tour)
				if tour.step != Step.BACK:
					return
			_obstacles(tour)
			if not tour.path.is_clear(c.global_position, c.path) or _is_lost(tour):
				if tour.step == Step.BRING:
					_aim(tour)
				else:
					_aim_home(tour)
				_go(tour, c.load_id)
		return
	var there := PackedVector3Array([c.global_position])
	if CourierPath.reaches(there, tour.goal):
		_arrive(tour)
		return
	# So nah es ging: Vielleicht macht noch jemand Platz
	tour.stuck += delta
	if tour.stuck > STUCK_S and tour.step == Step.BRING:
		_arrive(tour)
	elif tour.check <= 0.0:
		tour.check = 1.0
		if tour.stuck > STUCK_S:
			_slip_away(tour)
			if tour.step != Step.BACK:
				return
		_obstacles(tour)
		if tour.step == Step.BRING:
			_aim(tour)
		else:
			_aim_home(tour)
		var way := tour.path.find(c.global_position, tour.goal)
		if CourierPath.reaches(way, tour.goal):
			_go(tour, c.load_id)


## Steht inzwischen jemand oder etwas auf dem Platz, zu dem er gerade geht?
func _is_lost(tour: Tour) -> bool:
	return tour.step == Step.BRING and tour.sure and not world.is_place_free(tour.spot, ItemDB.get_item(tour.loads[0].id).size)


## Er kommt nicht zum Postvan zurück. Sieht gerade niemand hin, ist er eben schon eingestiegen. Schaut
## ihm jemand die ganze Zeit zu, drängelt er sich an Spielern und Kisten vorbei.
func _slip_away(tour: Tour) -> void:
	if _unseen(couriers[tour.site].global_position) or tour.t > TRIP_S * 2.0:
		_arrive(tour)
	elif tour.t > TRIP_S and not tour.squeeze:
		tour.squeeze = true
		_obstacles(tour)
		_aim_home(tour)
		_go(tour, &"")


## Schaut gerade kein Spieler auf diese Stelle?
func _unseen(at: Vector3) -> bool:
	var space: PhysicsDirectSpaceState3D = world.get_world_3d().direct_space_state
	var eyes: Array[TrafficSpawner.Viewer] = []
	for b: Blob in world.blobs.values():
		if not b.has_meta("dummy"):
			eyes.append(TrafficSpawner.Viewer.new(b.global_position, Basis(Vector3.UP, b.look_yaw) * Vector3.FORWARD))
	return CourierExit.hidden(at, eyes, func(from: Vector3, to: Vector3) -> bool:
		return not space.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, 1)).is_empty())


func _arrive(tour: Tour) -> void:
	if tour.step == Step.BACK:
		tour.squeeze = false
		_next(tour, Step.FETCH)            # nächster Gang, oder einsteigen, wenn nichts mehr da ist
		return
	var c: Courier = couriers[tour.site]
	var data := ItemDB.get_item(tour.loads[0].id)
	if not CourierPath.reaches(PackedVector3Array([c.global_position]), tour.goal):
		# Nicht bis zur Tür gekommen: hier abstellen, auf der Seite zum Haus hin
		var to: Vector3 = world.parcel_place(tour.site).origin - c.global_position
		to.y = 0.0
		var at := c.global_position + to.limit_length(-Courier.hold_at(data.size).z)
		tour.spot = _stand_near(tour, at, data.size)
	elif not world.is_place_free(tour.spot, data.size):
		tour.spot = _stand_near(tour, tour.spot.origin, data.size)
	for i in batch(tour.loads.size(), tour.walks):
		var piece: Dictionary = tour.loads.pop_front()
		var size := ItemDB.get_item(piece.id).size
		_put(tour, piece, tour.spot if i == 0 else _stand_near(tour, tour.spot.origin, size))
	tour.walks += 1
	var bell := not tour.rang
	tour.rang = true
	if Net.is_online():
		_ring.rpc(tour.site, tour.spot.origin, bell)
	_ring(tour.site, tour.spot.origin, bell)
	_next(tour, Step.DROP)


## So viele Stücke kommen mit diesem Gang an die Tür. Eine lange Tour würde sonst von der Frist im
## Bestellbuch eingeholt, und der Rest stünde plötzlich ohne den Boten da.
static func batch(pieces: int, walks: int) -> int:
	return ceili(pieces / float(maxi(1, TRIPS - walks)))


## Ware hinstellen. Ist die Bestellung schon auf anderem Weg angekommen, nicht noch einmal.
func _put(tour: Tour, piece: Dictionary, xf: Transform3D) -> void:
	for id: int in piece.orders:
		if not tour.handed.has(id) and Game.sim.order_delivered(id).ok:
			tour.handed.append(id)
	var rest := Deliveries.rest_of(piece, tour.handed)
	if not rest.is_empty():
		world.place_load(rest, xf)
	Game.send_state()


func _leave(tour: Tour) -> void:
	if Net.is_online():
		_gone.rpc(tour.site)
	_gone(tour.site)


## Zurück am Van: einsteigen.
func _board(tour: Tour) -> void:
	_leave(tour)
	_door(tour, true, false)
	_next(tour, Step.CLOSE)


func _finish(tour: Tour) -> void:
	tours.erase(tour.site)
	for o: Dictionary in tour.orders:
		send(o)                            # kam dazu, als die Tür schon zu war


## Ohne Boten: alles, was noch aussteht, steht sofort vor der Tür. Ist er schon draußen, löst er sich
## nicht vor aller Augen auf, sondern bleibt, bis niemand hinschaut.
func _give_up(tour: Tour) -> void:
	_unload(tour)
	var place: Transform3D = world.parcel_place(tour.site)
	for piece in tour.loads:
		_put(tour, piece, world.free_place(place, ItemDB.get_item(piece.id).size))
	if not tour.loads.is_empty():
		world.sync.fx_all(&"sound", place.origin + Vector3.UP * 1.5, ["bell", 0.0, 1.0])
	tour.loads.clear()
	if tour.car and world.traffic.sim.cars.has(tour.car):
		_door(tour, false, false)
		world.traffic.sim.dismiss(tour.car)
	tour.car = null
	if couriers.has(tour.site):
		_next(tour, Step.LINGER)
		tour.goal = couriers[tour.site].global_position
		_go(tour, &"")
	else:
		_finish(tour)


## Zeitsprung beim Schlafen: Alles, was gerade zugestellt wird, steht sofort da.
func finish_all() -> void:
	for tour: Tour in tours.values():
		_give_up(tour)


# --- Netz -----------------------------------------------------------------------------

func _door(tour: Tour, open: bool, away: bool) -> void:
	tour.door_open = open
	tour.away = away
	if Net.is_online():
		_serve.rpc(tour.car.id, open, away)
	_serve(tour.car.id, open, away)


@rpc("authority", "call_remote", "reliable")
func _serve(car_id: int, open: bool, away: bool) -> void:
	world.traffic.serve(car_id, open, away)


@rpc("authority", "call_remote", "reliable")
func _walk(site: StringName, way: PackedVector3Array, load_id: StringName) -> void:
	if way.is_empty():
		return
	var c: Courier = couriers.get(site)
	if c == null:
		c = Courier.new()
		c.name = "Bote_%s" % site
		c.position = Vector3(way[0].x, world.valley.height(way[0].x, way[0].z), way[0].z)
		couriers[site] = c
		add_child(c)
	c.walk(way, load_id)


@rpc("authority", "call_remote", "reliable")
func _ring(site: StringName, at: Vector3, bell: bool) -> void:
	var c: Courier = couriers.get(site)
	if c:
		c.path = PackedVector3Array()
		c.face_to(at)
		c.ring(CHEER_S, bell)


@rpc("authority", "call_remote", "reliable")
func _gone(site: StringName) -> void:
	var c: Courier = couriers.get(site)
	couriers.erase(site)
	if c:
		c.queue_free()


## Stand für jemanden, der mitten in einer Zustellung beitritt.
func snapshot() -> Array:
	var out := []
	for tour: Tour in tours.values():
		var e := {"site": tour.site}
		if tour.car:
			e.car = [tour.car.id, tour.door_open, tour.away]
		var c: Courier = couriers.get(tour.site)
		if c:
			var way := PackedVector3Array([c.global_position])
			way.append_array(c.path)
			e.way = way
			e.load = c.load_id
		out.append(e)
	return out


func apply_snapshot(list: Variant) -> void:
	if not (list is Array):
		return
	for e: Dictionary in list:
		if e.has("car"):
			_serve(int(e.car[0]), bool(e.car[1]), bool(e.car[2]))
		if e.has("way"):
			_walk(e.site, e.way, e.load)


# --- Spielstand -----------------------------------------------------------------------

## Stücke, die der Bote noch bringt, deren Bestellung aber schon als angekommen gilt. Alles andere
## steht im Bestellbuch weiter auf „unterwegs“ und kommt nach dem Laden mit einer neuen Fahrt.
func to_save() -> Array:
	var out := []
	for tour: Tour in tours.values():
		for piece in tour.loads:
			var rest := Deliveries.rest_of(piece, tour.handed)
			if not rest.is_empty():
				out.append({"site": tour.site, "load": rest})
	return out


func apply_save(list: Variant) -> void:
	if not (list is Array):
		return
	for e: Dictionary in list:
		var data := ItemDB.get_item(e.load.id)
		if data:
			world.place_load(e.load, world.free_place(world.parcel_place(e.site), data.size))
