extends GutTest
## Stromnetz des Tals: Tagesgang, Engpass, dunkles Viertel, Erholung, eigene Erzeugung.

const EVENING := 19.5
const NIGHT := 3.0
const DT := 0.05


func _grid() -> ValleyGrid:
	return ValleyGrid.new(SimConfig.valley(load(SimConfig.VALLEY)), 1)


## Hält Uhrzeit und Verbrauch fest und sammelt die Ereignisse
func _run(v: ValleyGrid, hours: float, hour: float, own_kw: float) -> Array:
	var out: Array = []
	for i in roundi(hours / DT):
		out.append_array(v.step(DT, hour, own_kw))
	return out


func _types(events: Array) -> Array:
	return events.map(func(e: Dictionary) -> StringName: return e.type)


func test_town_needs_most_in_the_evening() -> void:
	var v := _grid()
	assert_gt(v.town_at(EVENING), v.town_at(13.0) * 1.3)
	assert_gt(v.town_at(13.0), v.town_at(NIGHT) * 1.3)
	assert_lt(v.rest_at(EVENING), v.rest_at(NIGHT) * 0.5)
	assert_almost_eq(v.town_at(0.0), v.town_at(24.0), 1.0, "kein Sprung um Mitternacht")
	for i in 240:
		assert_lt(absf(v.town_at(i * 0.1) - v.town_at((i + 1) * 0.1)), 130.0)


## Garage (15 kW) und volle Halle (250 kW) zusammen merken nie etwas davon.
func test_garage_and_hall_never_strain_the_grid() -> void:
	for own: float in [15.0, 265.0]:
		var v := _grid()
		for i in 24:
			assert_eq(_run(v, 1.0, i, own), [])
			assert_eq(v.state, ValleyGrid.OK)
			assert_eq(v.strain(), 0.0)


func test_tight_evening_flickers_without_cutting_anyone_off() -> void:
	var v := _grid()
	var events := _run(v, 5.0, EVENING, 500.0)
	assert_eq(_types(events), [&"grid_tight"], "eine Meldung, nicht jede Runde")
	assert_eq(v.state, ValleyGrid.TIGHT)
	assert_gt(v.strain(), 0.3)
	assert_eq(v.dark, &"")
	_run(v, 0.5, 13.0, 500.0)
	assert_eq(v.state, ValleyGrid.OK, "tagsüber ist wieder Luft")


func test_overload_darkens_one_district_after_a_moment() -> void:
	var v := _grid()
	assert_eq(_types(_run(v, ValleyGrid.GRACE_H * 0.5, EVENING, 900.0)), [&"grid_tight"])
	assert_eq(v.dark, &"", "kurz darüber ist noch erlaubt")
	var events := _run(v, ValleyGrid.GRACE_H, EVENING, 900.0)
	assert_eq(_types(events), [&"grid_overload"])
	assert_eq(v.dark, &"residential")
	assert_eq(events[0].name, "Main Street")
	assert_eq(v.level(&"residential"), 0.0)
	assert_eq(v.level(&"harbor"), 1.0)


func test_lasting_overload_moves_on_to_the_next_district() -> void:
	var v := _grid()
	var events := _run(v, ValleyGrid.GRACE_H + ValleyGrid.ROTATE_H + 0.2, EVENING, 900.0)
	assert_eq(_types(events), [&"grid_tight", &"grid_overload", &"grid_overload"])
	assert_eq(v.dark, &"old_town")
	assert_eq(events[-1].from, "Main Street")
	assert_eq(v.back, &"residential")
	assert_between(v.level(&"residential"), 0.01, 0.99, "fährt gerade hoch")


func test_district_comes_back_when_there_is_room_again() -> void:
	var v := _grid()
	_run(v, 1.0, EVENING, 900.0)
	assert_eq(_types(_run(v, 0.2, NIGHT, 900.0)), [], "die Leute vom Netz brauchen einen Moment")
	assert_eq(_types(_run(v, ValleyGrid.MIN_DARK_H, NIGHT, 900.0)), [&"grid_restored"])
	_run(v, ValleyGrid.RETURN_H + 0.1, NIGHT, 900.0)
	assert_eq(v.state, ValleyGrid.OK)
	assert_eq(v.level(&"residential"), 1.0)
	assert_eq(v.back, &"")


func test_price_follows_day_and_scarcity() -> void:
	var v := _grid()
	assert_eq(ValleyGrid.surcharge(0.5), 0.0)
	assert_almost_eq(ValleyGrid.surcharge(1.0), 0.6, 0.001)
	assert_almost_eq(ValleyGrid.surcharge(9.0), 1.2, 0.001)
	var days := range(1, 40).map(func(d: int) -> float: return v.day_factor(d))
	assert_between(float(days.min()), 0.84, 0.95)
	assert_between(float(days.max()), 1.05, 1.16)
	assert_eq(v.day_factor(7), _grid().day_factor(7), "vorhersagbar")
	_run(v, 0.1, 13.0, 600.0)
	var hours := v.forecast(3)
	assert_eq(hours.size(), 24)
	assert_gt(float(hours[19].factor), float(hours[3].factor) * 1.2)


func test_popular_companies_wait_less() -> void:
	assert_lt(ValleyGrid.wait_factor(1.0), 0.8)
	assert_almost_eq(ValleyGrid.wait_factor(0.5), 1.0, 0.001)
	assert_gt(ValleyGrid.wait_factor(0.0), 1.5)


func test_own_power_comes_first_and_surplus_helps_the_town() -> void:
	var v := _grid()
	v.set_source(&"turbine", {"name": "Turbine", "kind": &"turbine", "kw": 500.0, "cost_kwh": 0.9, "follows": true})
	v.set_source(&"solar", {"name": "Solar", "kind": &"solar", "kw": 300.0})
	v.step(DT, 13.0, 600.0)
	assert_eq(v.grid_kw, 0.0)
	assert_eq(float(v.sources[&"solar"].used_kw), 300.0, "Sonne läuft immer")
	assert_eq(float(v.sources[&"turbine"].used_kw), 300.0, "die Turbine nur, soweit nötig")
	assert_almost_eq(v.made_cost, 270.0, 0.01)
	v.step(DT, 13.0, 100.0)
	assert_eq(v.surplus_kw, 200.0)
	assert_lt(v.ratio, v.town_at(13.0) / v.capacity_kw)
	v.step(DT, 13.0, 1000.0)
	assert_eq(v.grid_kw, 200.0)
	v.remove_source(&"solar")
	v.remove_source(&"turbine")
	v.step(DT, 13.0, 1000.0)
	assert_eq(v.grid_kw, 1000.0)


func test_own_power_prevents_the_blackout() -> void:
	var v := _grid()
	v.set_source(&"turbine", {"kw": 500.0, "follows": true})
	_run(v, 3.0, EVENING, 900.0)
	assert_eq(v.dark, &"")


func test_policy_decides_who_goes_short() -> void:
	var v := _grid()
	v.step(DT, EVENING, 600.0)
	var greedy := v.limit_kw()
	assert_gt(greedy, v.rest_at(EVENING))
	assert_true(v.set_policy(ValleyGrid.SHARE))
	assert_lt(v.limit_kw(), v.rest_at(EVENING))
	assert_false(v.set_policy(&"steal"))
	assert_eq(v.policy, ValleyGrid.SHARE)


func test_forced_states_hold() -> void:
	var v := _grid()
	v.force(&"tight")
	_run(v, 3.0, 12.0, 5.0)
	assert_eq(v.state, ValleyGrid.TIGHT)
	v.force(&"overload")
	assert_eq(_types(_run(v, 0.1, 12.0, 5.0)), [&"grid_overload"], "sofort, ohne Gnadenfrist")
	v.force(&"")
	_run(v, 3.0, 12.0, 5.0)
	assert_eq(v.state, ValleyGrid.OK)


func test_survives_saving() -> void:
	var v := _grid()
	v.set_policy(ValleyGrid.SHARE)
	v.set_source(&"turbine", {"name": "Turbine", "kind": &"turbine", "kw": 100.0, "cost_kwh": 0.9, "follows": true})
	_run(v, ValleyGrid.GRACE_H + ValleyGrid.ROTATE_H + 0.2, EVENING, 1000.0)
	var copy := _grid()
	copy.load_dict(JSON.parse_string(JSON.stringify(v.to_dict())))
	assert_eq(copy.dark, &"old_town")
	assert_eq(copy.level(&"residential"), v.level(&"residential"))
	assert_eq(copy.policy, ValleyGrid.SHARE)
	assert_eq(copy.source_kw(), 100.0)
	assert_eq(JSON.stringify(copy.to_dict()), JSON.stringify(v.to_dict()))
	assert_eq(_types(copy.step(DT, EVENING, 1000.0)), [], "läuft nahtlos weiter")
