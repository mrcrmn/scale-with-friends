class_name ForecastView
extends RefCounted
## Texte und Zahlen der Wettervorhersage im Telefon. Rechnet alles aus Weather, also stimmt sie
## immer; nur die Temperatur schwankt von Tag zu Tag noch um ein paar Grad.

const DAYS := 3
const STEPS := 6
const STEP_H := 3.0
## Wetter am Tag (6–22 Uhr) bestimmt das Zeichen; Auffälliges zählt mehr als Sonnenschein.
const DAYTIME := Vector2(6.0, 22.0)
const NOTABLE := {&"storm": 8.0, &"rain": 3.0, &"heat": 3.0, &"windy": 2.0, &"drizzle": 1.6, &"fog": 1.6, &"cloudy": 1.2}
## Kurztext je Lage für „… from 16:00“
const NEXT := {&"storm": "Thunderstorm from %s", &"rain": "Rain from %s", &"drizzle": "Drizzle from %s",
	&"fog": "Fog from %s", &"windy": "Windy from %s", &"overcast": "Clouding over from %s",
	&"heat": "Heat from %s", &"clear": "Sunny from %s", &"cloudy": "Some clouds from %s"}


## Kurzfassung für die Startseite: jetzt und was als Nächstes kommt.
static func now(sim: GameSim) -> Dictionary:
	if sim == null:
		return {"icon": "weather-sun", "name": "", "temp_text": "", "next_text": ""}
	var t := sim.clock.total_hours()
	var spans := sim.weather.outlook(t, t + 24.0)
	var s := sim.weather.state(spans[0].id)
	var next := Fmt.t("No change in sight")
	if spans.size() > 1:
		next = Fmt.t(NEXT.get(spans[1].id, "Change from %s")) % Fmt.clock(_quarter(fposmod(float(spans[1].from), 24.0)))
	return {"icon": s.icon, "name": Fmt.t(s.name), "temp_text": Fmt.temp(sim.outside_temp()), "next_text": next}


static func build(sim: GameSim) -> Dictionary:
	var t := sim.clock.total_hours()
	var today := Weather.day_of(t)
	var out := {"now": now(sim), "steps": [], "days": [], "ground_text": _ground(sim.weather)}
	var first := ceilf(t / STEP_H) * STEP_H
	for i in STEPS:
		var at := first + i * STEP_H
		var s := sim.weather.state(sim.weather.at(at).id)
		out.steps.append({"time_text": Fmt.clock(fposmod(at, 24.0)), "icon": s.icon, "temp_text": _degrees(sim.outside_temp(at))})
	for i in DAYS:
		var day := today + i
		var id := headline(sim.weather, day, t)
		var s := sim.weather.state(id)
		var quips: Array = s.get("quips", [])
		var range_c := _range(sim, day)
		out.days.append({
			"title": Fmt.t("Today") if i == 0 else (Fmt.t("Tomorrow") if i == 1 else Fmt.t("Day %d") % day),
			"icon": s.icon, "name": Fmt.t(s.name),
			"range_text": "%s / %s" % [_degrees(range_c.y), _degrees(range_c.x)],
			"quip": Fmt.t(quips[day % quips.size()]) if not quips.is_empty() else "",
		})
	return out


## Die Lage, die einen Tag am besten beschreibt; heute zählt nur, was noch kommt.
static func headline(weather: Weather, day: int, from := 0.0) -> StringName:
	var start := (day - 1) * 24.0
	var a := clampf(from, start + DAYTIME.x, start + DAYTIME.y - 1.0)
	var best: StringName = &"clear"
	var top := 0.0
	var score := {}
	for s in weather.outlook(a, start + DAYTIME.y):
		score[s.id] = float(score.get(s.id, 0.0)) + (float(s.to) - float(s.from)) * float(NOTABLE.get(s.id, 1.0))
		if score[s.id] > top:
			top = score[s.id]
			best = s.id
	return best


static func _range(sim: GameSim, day: int) -> Vector2:
	var out := Vector2(INF, -INF)
	for h in 24:
		var c := sim.outside_temp((day - 1) * 24.0 + h)
		out = Vector2(minf(out.x, c), maxf(out.y, c))
	return out


static func _ground(w: Weather) -> String:
	if w.wet > 0.5:
		return Fmt.t("Roads are wet. Brake like you mean it.")
	if w.wet > 0.05 or w.puddles > 0.3:
		return Fmt.t("Roads are drying. Puddles still have opinions.")
	return Fmt.t("Roads are dry.")


static func _quarter(hour: float) -> float:
	return roundf(hour * 4.0) / 4.0


static func _degrees(c: float) -> String:
	return "%d°" % roundi(c)
