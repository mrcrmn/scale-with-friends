extends GutTest
## Wohin der Bote die Ware stellt: der nächste freie Platz, an den er auch herankommt, nie in etwas hinein und
## nie in Tür oder Gasse vor dem Tor. Nur wenn es keinen gibt, bleibt das Ergebnis leer.

const HOME := Transform3D(Basis(), Garage.PARCEL_SPOT)
const START := Vector3(1.5, 0, 16)       ## dort steigt er aus
const CRATE := Vector3(0.62, 0.3, 0.86)  ## Serverkiste
const HOLD := 1.0

var path: CourierPath
var taken: Array[Rect2] = []
var clear := CourierSpot.keep_clear(Garage.SITE)


func before_each() -> void:
	path = CourierPath.new(PackedVector3Array([HOME.origin, START]))
	taken = []


## Etwas steht hier (Welt): im Raster und in der Liste, wie es der Bote sieht.
func _put(at: Vector3, box := CRATE) -> void:
	path.block_box(Transform3D(Basis(), at), box, CourierPath.BODY - 0.1)
	taken.append(Deliveries.footprint(HOME.affine_inverse() * Transform3D(Basis(), at), box))


func _player(at: Vector3) -> void:
	path.block_disc(at, Blob.RADIUS * 0.8)
	taken.append(Deliveries.footprint(HOME.affine_inverse() * Transform3D(Basis(), at), Vector3.ONE * Blob.RADIUS * 2.0))


func _reach(from := START) -> Dictionary:
	return CourierSpot.reach(path, from, HOME, Vector2(CRATE.x, CRATE.z), HOLD, taken, clear)


## Alles, was für jeden gefundenen Platz gelten muss.
func _check(hit: Dictionary, from := START) -> void:
	assert_false(hit.is_empty(), "findet einen Platz")
	if hit.is_empty():
		return
	var area := Rect2(hit.spot - Vector2(CRATE.x, CRATE.z) * 0.5, Vector2(CRATE.x, CRATE.z))
	for r in taken + clear:
		assert_false(r.intersects(area), "%s steht in %s" % [area, r])
	assert_true(CourierPath.reaches(path.find(from, hit.goal), hit.goal), "er kommt hin")
	var mid := HOME * Vector3(hit.spot.x, 0, hit.spot.y)
	assert_almost_eq(Vector2(hit.goal.x - mid.x, hit.goal.z - mid.z).length(), HOLD, 0.01, "auf Armlänge")


func test_leerer_hof_nimmt_den_abstellpunkt() -> void:
	var hit := _reach()
	_check(hit)
	assert_lt((hit.spot as Vector2).length(), 0.25)


func test_platz_zugestellt() -> void:
	# Der Reihe nach zwölf Kisten: jede findet Platz, ohne dass eine in der anderen steht
	for i in 12:
		var hit := _reach()
		_check(hit)
		_put(HOME * Vector3(hit.spot.x, 0, hit.spot.y))


func test_spieler_steht_im_weg() -> void:
	for at: Vector3 in [HOME.origin, HOME.origin + Vector3(0, 0, 1), HOME.origin + Vector3(0.3, 0, 0.5)]:
		before_each()
		_player(at)
		var hit := _reach()
		_check(hit)
		assert_lt((hit.spot as Vector2).length(), 2.5, "gleich daneben")


func test_freier_platz_hinter_ware_zaehlt_nicht() -> void:
	# Der Abstellpunkt ist frei, aber ringsum eingebaut: Er nimmt einen davor, statt zu warten
	for x in range(-3, 4):
		_put(HOME.origin + Vector3(x * 0.8, 0, 1.6))
	for z in 3:
		_put(HOME.origin + Vector3(-2.4, 0, z * 0.9 - 0.6))
		_put(HOME.origin + Vector3(2.4, 0, z * 0.9 - 0.6))
	for i in path.count():
		if path.center(i).y < 5.0:
			path.wall(i)
	assert_false(CourierPath.reaches(path.find(START, HOME.origin), HOME.origin), "zugebaut")
	_check(_reach())


func test_alles_zugestellt() -> void:
	for x in range(-7, 8):
		for z in range(-7, 8):
			_put(HOME.origin + Vector3(x * 0.75, 0, z * 0.95))
	assert_eq(_reach(), {})
	assert_eq(CourierSpot.nearest(path, HOME, Vector2(CRATE.x, CRATE.z), taken, clear), Vector2.INF)


func test_eingesperrt() -> void:
	for i in path.count():
		if absf(path.center(i).y - 13.0) < 0.4:
			path.wall(i)
	assert_eq(_reach(), {}, "überall Platz, aber kein Weg dorthin")


func test_nie_in_eine_mauer() -> void:
	for i in path.count():
		if path.center(i).x > 0.9:
			path.wall(i)
	var hit := _reach(Vector3(-1, 0, 16))
	_check(hit, Vector3(-1, 0, 16))
	assert_lt(HOME.origin.x + hit.spot.x, 0.9)


func test_tuer_und_gasse_bleiben_frei() -> void:
	for site: StringName in [Garage.SITE, Hall.SITE, TurnkeyFloor.DATACENTER]:
		var free := CourierSpot.keep_clear(site)
		var home := Rect2(Vector2(CRATE.x, CRATE.z) * -0.5, Vector2(CRATE.x, CRATE.z))
		assert_false(free.any(func(r: Rect2) -> bool: return r.intersects(home)), "%s: Abstellpunkt" % site)
	# Garage: der Van kommt an der Ware vorbei hinein
	assert_gt(CourierSpot.GATE, VanBody.WIDTH)
	assert_true(clear.any(func(r: Rect2) -> bool: return r.has_point(Vector2(-Garage.PARCEL_SPOT.x, 3.0))), "Mitte der Einfahrt")
	# Auch wenn neben dem Tor alles voll ist, bleibt sie frei
	for x in range(0, 8):
		for z in range(-1, 8):
			_put(HOME.origin + Vector3(x * 0.75, 0, z * 0.95))
	_check(_reach())


func test_erreichbar_heisst_dasselbe_wie_der_weg() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in 45:
		_put(Vector3(rng.randf_range(-5, 7), 0, rng.randf_range(0, 20)), Vector3(rng.randf_range(0.4, 2.5), 1, rng.randf_range(0.4, 2.5)))
	var near := path.reachable(START)
	var yes := 0
	for i in 200:
		var to := Vector3(rng.randf_range(-5, 7), 0, rng.randf_range(0, 20))
		if path.is_in(near, to):
			yes += 1
			assert_true(CourierPath.reaches(path.find(START, to), to), str(to))
		elif path.is_free(to):
			var way := path.find(START, to)
			assert_true(way.is_empty() or way[-1].distance_to(to) > 0.01, "%s: kein Weg genau dorthin" % to)
	assert_between(yes, 20, 180, "beides kommt vor")
