extends GutTest
## Festgefahren, gekentert, wieder flott: Wann erscheint der Hinweis, und wohin kommt das Boot?

const DT := 1.0 / 120.0

var t: BoatTrouble


func before_each() -> void:
	t = BoatTrouble.new()


func _run(seconds: float, pace: float, up: float, aground: bool, gas: float) -> void:
	for i in int(seconds / DT):
		t.step(DT, pace, up, aground, gas)


func test_fahrt_und_ruhiges_liegen_sind_kein_problem() -> void:
	_run(10.0, 6.0, 1.0, false, 1.0)
	assert_false(t.stuck)
	_run(10.0, 0.0, 1.0, false, 0.0)
	assert_false(t.stuck, "wer treibt, sitzt nicht fest")


func test_auf_grund_erscheint_der_hinweis_und_verschwindet_mit_der_fahrt() -> void:
	_run(1.0, 0.05, 1.0, true, 1.0)
	assert_false(t.stuck)
	_run(2.0, 0.05, 1.0, true, 1.0)
	assert_true(t.stuck)
	_run(0.2, 3.0, 1.0, false, 1.0)
	assert_false(t.stuck)


func test_gekentert() -> void:
	_run(0.4, 1.0, -0.8, false, 0.0)
	assert_false(t.over, "kurz auf der Seite zählt nicht")
	_run(0.6, 1.0, -0.8, false, 0.0)
	assert_true(t.over)
	t.reset()
	assert_false(t.over or t.stuck)


## Strand: Wasser wird nach Osten tiefer
func _beach(x: float, _z: float) -> float:
	return (x - 10.0) * 0.12


func test_neuer_platz_ist_tief_genug_und_schaut_zum_tiefen_wasser() -> void:
	var any := func(_xf: Transform3D) -> bool: return true
	var xf := BoatTrouble.spot(Transform3D(Basis(), Vector3(2, 0, 0)), 0.45, 6.8, _beach, any)
	assert_gt(_beach(xf.origin.x, 0), 0.45 + BoatTrouble.ROOM - 0.001)
	assert_lt(xf.origin.x, 40.0, "nicht weiter als nötig")
	assert_gt((-xf.basis.z).x, 0.7, "Bug zum tiefen Wasser")


func test_besetzte_plaetze_werden_uebersprungen() -> void:
	var tried := []
	var picky := func(xf: Transform3D) -> bool:
		tried.append(xf.origin)
		return tried.size() > 5
	var xf := BoatTrouble.spot(Transform3D(Basis(), Vector3(60, 0, 0)), 0.45, 4.0, _beach, picky)
	assert_eq(tried.size(), 6)
	assert_eq(xf.origin, tried[5])


## In der echten Karte: von jedem Ufer aus findet jedes Boot wieder ins Wasser.
func test_rund_um_see_und_fluss_findet_sich_immer_wasser() -> void:
	var valley := ValleyLayout.new()
	var depth := func(x: float, z: float) -> float: return ValleyLayout.WATER_LEVEL - valley.height(x, z)
	var any := func(_xf: Transform3D) -> bool: return true
	for file: String in ["dinghy", "workboat", "pedalo"]:
		var tune: BoatTuning = load("res://data/boats/%s.tres" % file)
		for p: Vector2 in [Vector2(352, 370), Vector2(400, 300), Vector2(700, 330), Vector2(720, 470), Vector2(-60, 331), Vector2(140, 330), Vector2(420, 510), Vector2(12, 330)]:
			var xf := BoatTrouble.spot(Transform3D(Basis(), Vector3(p.x, 0, p.y)), -tune.keel_y, tune.length, depth, any)
			assert_gt(depth.call(xf.origin.x, xf.origin.z), -tune.keel_y + 0.1, "%s bei %s" % [file, p])
			assert_lt(Vector2(xf.origin.x, xf.origin.z).distance_to(p), 60.0, "%s bei %s zu weit weg" % [file, p])


# --- Gewicht an Bord --------------------------------------------------------------------------------------

func test_leute_und_ladung_verschieben_den_schwerpunkt() -> void:
	var tune: BoatTuning = load("res://data/boats/workboat.tres")
	var l := BoatLoad.new()
	l.weigh(tune, [])
	assert_eq(l.mass, tune.mass)
	assert_eq(l.com, tune.com)
	l.weigh(tune, [0, 1, 2, 3])
	assert_almost_eq(l.mass, tune.mass + 4.0 * tune.person, 0.01)
	assert_almost_eq(l.com.x, 0.0, 0.02, "zu viert sitzt es ausgeglichen")
	l.weigh(tune, [2])
	assert_lt(l.com.x, 0.0, "einer links zieht nach links")
	l.weigh(tune, [], [[600.0, Vector3(0, 0.6, 3.0)]])
	assert_gt(l.com.z, tune.com.z + 0.2, "schwere Kisten hinten ziehen das Heck herunter")
	assert_almost_eq(l.fullness(tune), 600.0 / tune.max_load, 0.001)
