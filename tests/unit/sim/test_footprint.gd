extends GutTest
## Fußabdruck: Lärm und Strom machen die Nachbarn unruhig, ein Straßenfest beruhigt.

const LOUD := {"fans": 3, "acs": 1, "it_kw": 8.0, "power_kw": 9.0, "door_open": true, "hour": 14.0}
const QUIET := {"fans": 0, "acs": 0, "it_kw": 0.3, "power_kw": 0.4, "door_open": false, "hour": 14.0}


func _run(fp: Footprint, inputs: Dictionary, hours: float) -> Array[int]:
	var stages: Array[int] = []
	var t := 0.0
	while t < hours:
		if fp.step(0.25, inputs):
			stages.append(fp.stage)
		t += 0.25
	return stages


func test_quiet_garage_stays_calm() -> void:
	var fp := Footprint.new()
	assert_eq(_run(fp, QUIET, 72.0), [] as Array[int])
	assert_eq(fp.stage, 0)
	assert_gt(fp.acceptance(), 0.85)


func test_loud_garage_escalates_step_by_step() -> void:
	var fp := Footprint.new()
	var stages := _run(fp, LOUD, 48.0)
	assert_eq(stages, [1, 2, 3] as Array[int], "Zettel, Schilder, Protest – nacheinander")
	assert_lt(fp.acceptance(), 0.3)


func test_escalation_takes_hours_not_seconds() -> void:
	var fp := Footprint.new()
	_run(fp, LOUD, 2.0)
	assert_eq(fp.stage, 0, "nach zwei Stunden noch kein Zettel")


func test_open_door_and_night_are_louder() -> void:
	var day_closed := Footprint.noise_of({"fans": 2, "it_kw": 3.0, "door_open": false, "hour": 14.0})
	var day_open := Footprint.noise_of({"fans": 2, "it_kw": 3.0, "door_open": true, "hour": 14.0})
	var night_open := Footprint.noise_of({"fans": 2, "it_kw": 3.0, "door_open": true, "hour": 23.0})
	assert_gt(day_open, day_closed)
	assert_gt(night_open, day_open)
	assert_true(Footprint.is_night(3.0))
	assert_false(Footprint.is_night(12.0))


func test_business_park_is_less_sensitive() -> void:
	var garage := Footprint.new(1.0)
	var hall := Footprint.new(0.12)
	assert_almost_eq(hall.pressure_of(LOUD), garage.pressure_of(LOUD) * 0.12, 0.0001)


func test_calms_down_slower_than_it_heats_up() -> void:
	var fp := Footprint.new()
	_run(fp, LOUD, 12.0)
	var peak := fp.score
	_run(fp, QUIET, 12.0)
	assert_gt(fp.score, peak * 0.4, "nach gleich langer Ruhe noch nicht vergessen")
	_run(fp, QUIET, 120.0)
	assert_eq(fp.stage, 0)


func test_hysteresis_keeps_stage_near_threshold() -> void:
	var fp := Footprint.new()
	fp.score = Footprint.THRESHOLDS[0] + 0.01
	fp._update_stage()
	assert_eq(fp.stage, 1)
	fp.score = Footprint.THRESHOLDS[0] - 0.02
	assert_false(fp._update_stage(), "knapp unter der Schwelle bleibt der Zettel hängen")
	fp.score = Footprint.THRESHOLDS[0] - Footprint.HYSTERESIS - 0.01
	assert_true(fp._update_stage())
	assert_eq(fp.stage, 0)


func test_street_party_buys_goodwill_with_cooldown() -> void:
	var fp := Footprint.new()
	fp.force_stage(2)
	assert_true(fp.sponsor_party(10.0))
	assert_lt(fp.stage, 2, "Fest senkt die Stufe sofort")
	assert_false(fp.sponsor_party(20.0), "höchstens ein Fest pro Tag")
	assert_true(fp.can_party(10.0 + Footprint.PARTY_COOLDOWN_H))
	fp.step(Footprint.GOODWILL_H, QUIET)
	assert_almost_eq(fp.goodwill, 0.0, 0.0001, "Wohlwollen verfliegt")


func test_save_and_load() -> void:
	var fp := Footprint.new()
	_run(fp, LOUD, 20.0)
	fp.sponsor_party(20.0)
	var copy := Footprint.new()
	copy.load_dict(fp.to_dict())
	assert_almost_eq(copy.score, fp.score, 0.0001)
	assert_almost_eq(copy.goodwill, fp.goodwill, 0.0001)
	assert_eq(copy.stage, fp.stage)
	assert_almost_eq(copy.party_ready_h, fp.party_ready_h, 0.0001)
