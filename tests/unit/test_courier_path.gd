extends GutTest
## Fußweg des Paketboten: um den Van herum, vor einer zugestellten Tür, neu geplant, wenn etwas dazwischenkommt.

const FROM := Vector3(-8, 0, 6)
const TO := Vector3(0, 0, 0)
const VAN := Vector3(1.96, 2.0, 4.8)

var path: CourierPath


func before_each() -> void:
	path = CourierPath.new(PackedVector3Array([FROM, TO]))


## Kleinster Abstand eines Weges zu einem Kasten in der Ebene
func _gap(way: PackedVector3Array, xf: Transform3D, box: Vector3) -> float:
	var best := INF
	for i in way.size() - 1:
		for k in 41:
			var p := xf.affine_inverse() * way[i].lerp(way[i + 1], k / 40.0)
			best = minf(best, Vector2(maxf(absf(p.x) - box.x * 0.5, 0.0), maxf(absf(p.z) - box.z * 0.5, 0.0)).length())
	return best


## Mauer aus Rasterzellen, soweit f(Mitte) zutrifft
func _wall(f: Callable) -> void:
	for i in path.count():
		if f.call(path.center(i)):
			path.wall(i)


func test_freie_bahn_ist_eine_gerade() -> void:
	var way := path.find(FROM, TO)
	assert_eq(way.size(), 2)
	assert_eq(way[0], FROM)
	assert_eq(way[-1], TO)


func test_geht_um_den_geparkten_van_herum() -> void:
	for turn: float in [0.0, 0.5, PI * 0.5, 2.2]:
		var van := Transform3D(Basis(Vector3.UP, turn), Vector3(-4, 0.12, 3))
		path.clear_movers()
		path.block_box(van, VAN)
		var way := path.find(FROM, TO)
		assert_true(CourierPath.reaches(way, TO), "kommt an (%.1f)" % turn)
		assert_gt(way.size(), 2, "nicht geradeaus (%.1f)" % turn)
		assert_gt(_gap(way, van, VAN), 0.25, "Abstand zum Blech (%.1f)" % turn)


func test_neuer_weg_wenn_der_van_dazwischen_faehrt() -> void:
	var way := path.find(FROM, TO)
	assert_true(path.is_clear(FROM, way.slice(1)))
	var van := Transform3D(Basis(), Vector3(-3, 0, 2.2))
	path.clear_movers()
	path.block_box(van, VAN)
	assert_false(path.is_clear(FROM, way.slice(1)), "der alte Weg führt jetzt durch den Van")
	var other := path.find(FROM, TO)
	assert_true(CourierPath.reaches(other, TO))
	assert_true(path.is_clear(FROM, other.slice(1)))
	assert_gt(_gap(other, van, VAN), 0.25)


func test_zugestellte_tuer_endet_kurz_davor() -> void:
	# Mauer rings um das Ziel ohne Lücke
	_wall(func(p: Vector2) -> bool: return absf(p.length() - 3.0) < 0.6)
	var way := path.find(FROM, TO)
	assert_false(way.is_empty(), "er geht trotzdem los")
	assert_false(CourierPath.reaches(way, TO))
	assert_lt(way[-1].distance_to(TO), 4.5, "so nah es geht")
	assert_true(path.is_clear(FROM, way.slice(1)), "und nicht durch die Mauer")


func test_luecke_im_zaun_wird_gefunden() -> void:
	_wall(func(p: Vector2) -> bool: return absf(p.y - 3.0) < 0.3 and absf(p.x - 3.0) > 0.8)
	var way := path.find(FROM, TO)
	assert_true(CourierPath.reaches(way, TO))
	assert_true(way.has(way[1]) and path.is_clear(FROM, way.slice(1)))
	assert_true(Array(way).any(func(p: Vector3) -> bool: return p.x > 1.5), "der Umweg führt durch die Lücke")


func test_kommt_aus_einem_hindernis_wieder_heraus() -> void:
	path.block_disc(FROM, 0.6)
	assert_false(path.is_free(FROM))
	assert_true(CourierPath.reaches(path.find(FROM, TO), TO))
	# Rundum eingemauert: gar kein Weg
	_wall(func(p: Vector2) -> bool: return p.distance_to(Vector2(FROM.x, FROM.z)) < 5.0)
	assert_true(path.find(FROM, TO).is_empty())


func test_bewegliches_verschwindet_mauern_bleiben() -> void:
	path.wall(0)
	path.block_disc(TO, 1.0)
	assert_false(path.is_free(TO))
	path.clear_movers()
	assert_true(path.is_free(TO))
	var c := path.center(0)
	assert_false(path.is_free(Vector3(c.x, 0, c.y)))


func test_ausserhalb_des_rasters_geht_nichts() -> void:
	assert_false(path.is_free(Vector3(500, 0, 0)))
	assert_false(CourierPath.reaches(PackedVector3Array(), TO))


## Kleinster Abstand eines Weges zu einem Punkt
func _away(way: PackedVector3Array, at: Vector2) -> float:
	var best := INF
	for i in way.size() - 1:
		best = minf(best, Geometry2D.get_closest_point_to_segment(at, Vector2(way[i].x, way[i].z), Vector2(way[i + 1].x, way[i + 1].z)).distance_to(at))
	return best


func test_geht_um_buesche_und_zwerge_herum() -> void:
	var gnomes := [Vector2(-6, 4.5), Vector2(-4, 3), Vector2(-2, 1.4)]
	for at: Vector2 in gnomes:
		path.soften(at, 0.3)
	var way := path.find(FROM, TO)
	assert_true(CourierPath.reaches(way, TO))
	for at: Vector2 in gnomes:
		assert_gt(_away(way, at), 0.45, "Abstand zu %s" % at)
	assert_true(path.is_free(Vector3(-4, 0, 3)), "zugestellt ist dort nichts")


func test_eine_hecke_ohne_luecke_haelt_ihn_nicht_auf() -> void:
	for i in 80:
		path.soften(Vector2(-4, -12 + i * 0.4), 0.4)
	var way := path.find(FROM, TO)
	assert_true(CourierPath.reaches(way, TO), "dann eben mittendurch")
	assert_true(path.is_clear(FROM, way.slice(1)))


func test_deko_zaehlt_weniger_als_ein_gegenstand() -> void:
	# Links steht eine Kiste, rechts wächst ein Busch: Durch den Busch geht es, durch die Kiste nicht
	_wall(func(p: Vector2) -> bool: return absf(p.x + 4.0) < 0.3 and absf(p.y - 3.0) > 1.0)
	path.soften(Vector2(-4, 3), 0.8)
	assert_true(CourierPath.reaches(path.find(FROM, TO), TO))
	path.block_box(Transform3D(Basis(), Vector3(-4, 0, 3)), Vector3(1, 1, 2))
	assert_false(CourierPath.reaches(path.find(FROM, TO), TO))
