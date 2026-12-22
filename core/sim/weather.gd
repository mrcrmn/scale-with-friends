class_name Weather
extends RefCounted
## Wetter des Tals ohne Nodes. Die Abfolge steht mit Startwert und Spieluhr fest: Je Spieltag wird
## ein Tagesablauf gelost (data/weather/days/), dessen Lagen (data/weather/) weich ineinander
## übergehen. Jeder Rechner kommt so auf dasselbe Wetter; übertragen und gespeichert werden nur
## Startwert, Nässe und die Hitzewelle. Zeiten sind Spielstunden seit Mitternacht von Tag 1
## (DayClock.total_hours); eine Spielstunde dauert 50 s.

## Werte einer Lage, die beim Wechsel ineinander übergehen
const FIELDS: Array[StringName] = [&"clouds", &"veil", &"haze", &"sun", &"wind", &"rain", &"storm", &"temp", &"warm"]
## Ohne Wetterdaten (Tests, alte Aufrufer) bleibt es schön und temperaturneutral.
const NEUTRAL := {"id": &"clear", "name": "Sunny", "icon": "weather-sun", "quips": [], "fade_h": 1.0,
	"clouds": 0.42, "veil": 0.0, "haze": 0.0, "sun": 1.0, "wind": 0.18, "rain": 0.0, "storm": 0.0, "temp": 0.0, "warm": 0.0}

## Erster Tag eines neuen Spiels, danach noch so viele Tage nur freundliche Abläufe
const FIRST_DAY := &"fair"
const FRIENDLY_DAYS := 2
## Nach einem nassen Tag ist der nächste seltener wieder nass; Gewitter nie zweimal hintereinander.
const WET_AGAIN := 0.35
## Verschiebung des ganzen Tagesablaufs und jedes Wechsels (Stunden)
const SHIFT_H := 1.3
const WOBBLE_H := 0.25

## Während der Hitzewelle gilt diese Lage; so lange dauert der Wechsel hinein und hinaus.
const HEAT := &"heat"
const HEAT_FADE_H := 0.8

## Vorführung (--weather cycle): jede Lage 20 s lang, der Wechsel dauert 8 s
const CYCLE := &"cycle"
const CYCLE_H := 0.4
const CYCLE_FADE_H := 0.16

## Nässe: So schnell folgt der Wasserfilm dem Regen und füllen sich Pfützen (Anteil je Stunde) …
const SOAK := 3.0
const FILL := 0.9
## … und so viele Stunden trocknen sie bei trübem, stillem Wetter. Sonne und Wind helfen mit.
const FILM_DRY_H := 2.0
const PUDDLE_DRY_H := 7.0
const DRY_SUN := 0.9
const DRY_WIND := 0.6

## Haftung: so viel verliert nasser Asphalt bzw. loser Boden bei vollem Wasserfilm
const WET_PAVED := 0.15
const WET_LOOSE := 0.07

## Blitze: höchstens einer je Abschnitt (12 s), in dessen Mitte, damit nie zwei kurz hintereinander kommen
const STRIKE_SLOT_H := 0.24
const STRIKE_CHANCE := 0.85
## Einschläge liegen auf einem Ring um die Talmitte (m)
const STRIKE_RING := Vector2(450.0, 1500.0)

var seed: int
var states := {}
var days: Array = []
## Festgehalten (--weather): Lage, Tagesablauf oder „cycle“; leer = von selbst
var hold: StringName = &""
## Beginn und Ende der Hitzewelle (Spielstunden seit Tag 1), y <= x: keine
var heat := Vector2.ZERO
## Wasserfilm auf Straßen und Böden und Füllstand der Pfützen 0–1
var wet := 0.0
var puddles := 0.0

var _order: Array[StringName] = []
var _picks: Array[int] = []      ## Tag − 1 → Nummer des Tagesablaufs
var _spans := {}                 ## Tag → [[Beginn, Lage]] (nur die letzten paar)


func _init(config: Dictionary = {}, start_seed := 1) -> void:
	seed = start_seed
	for s: Dictionary in config.get("states", []):
		states[StringName(s.id)] = s
		_order.append(StringName(s.id))
	days = config.get("days", [])


# --- Abfragen für einen Zeitpunkt ------------------------------------------------------------

## Gemischte Werte aller FIELDS zum Zeitpunkt t, dazu „id“ der vorherrschenden Lage.
func at(t: float) -> Dictionary:
	var spans := _spans_around(t)
	var i := spans.size() - 1
	while i > 0 and float(spans[i][0]) > t:
		i -= 1
	var now := state(spans[i][1])
	var share := 1.0
	if i > 0:
		var fade: float = CYCLE_FADE_H if hold == CYCLE else float(now.fade_h)
		share = smoothstep(0.0, fade, t - float(spans[i][0]))
	var out := blend(state(spans[maxi(i - 1, 0)][1]), now, share)
	var hot := heat_share(t)
	return blend(out, state(HEAT), hot) if hot > 0.0 else out


## Mischung zweier Lagen (oder Mischungen), t = 1 ist ganz b.
static func blend(a: Dictionary, b: Dictionary, t: float) -> Dictionary:
	var out := {"id": b.id if t >= 0.5 else a.id}
	for f in FIELDS:
		out[f] = lerpf(float(a.get(f, 0.0)), float(b.get(f, 0.0)), t)
	return out


func state(id: StringName) -> Dictionary:
	return states.get(id, NEUTRAL)


## Hitzewelle 0–1. Eine festgehaltene Lage geht vor.
func heat_share(t: float) -> float:
	if heat.y <= heat.x or hold != &"":
		return 0.0
	return smoothstep(0.0, HEAT_FADE_H, t - heat.x) * (1.0 - smoothstep(0.0, HEAT_FADE_H, t - heat.y))


## Sonne auf einem Solarfeld 0–1: Sonnenstand mal Bewölkung, nachts 0.
func sun_share(t: float) -> float:
	return daylight(t) * float(at(t).sun)


## Wind an einem Windrad 0–1, mit ruhigen Böen.
func wind_share(t: float) -> float:
	var gust := sin(t * 2.1 + seed % 97) * 0.6 + sin(t * 5.3) * 0.4
	return clampf(float(at(t).wind) * (1.0 + 0.15 * gust), 0.0, 1.0)


## Sonnenstand 0–1 über den Tag.
static func daylight(t: float) -> float:
	var h := fposmod(t, 24.0)
	return maxf(0.0, sin(PI * (h - DayClock.DAWN) / (DayClock.DUSK - DayClock.DAWN)))


## Haftung bei diesem Wasserfilm: Faktor auf den Grip des Untergrunds (loose = loser Boden 0–1).
static func grip(film: float, loose := 0.0) -> float:
	return 1.0 - film * lerpf(WET_PAVED, WET_LOOSE, loose)


## Abschnitte zwischen zwei Zeitpunkten: [{id, from, to}], gleiche Lagen zusammengefasst.
func outlook(from: float, to: float) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for day in range(day_of(from), day_of(to) + 1):
		var list := _day_spans(day)
		for i in list.size():
			var a := maxf(from, float(list[i][0]))
			var b := minf(to, float(list[i + 1][0]) if i + 1 < list.size() else day * 24.0)
			if b <= a:
				continue
			for part: Dictionary in _with_heat(StringName(list[i][1]), a, b):
				if not out.is_empty() and out[-1].id == part.id:
					out[-1].to = part.to
				else:
					out.append(part)
	return out


## Blitze im Zeitraum (from, to]: [{t, power 0–1, at (m um die Talmitte), seed}]
func strikes(from: float, to: float) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for slot in range(floori(from / STRIKE_SLOT_H), floori(to / STRIKE_SLOT_H) + 1):
		var r := _rng(slot, 7919)
		var t := (slot + r.randf_range(0.25, 0.75)) * STRIKE_SLOT_H
		if t <= from or t > to or r.randf() >= float(at(t).storm) * STRIKE_CHANCE:
			continue
		var spot := Vector2.from_angle(r.randf() * TAU) * r.randf_range(STRIKE_RING.x, STRIKE_RING.y)
		out.append({"t": t, "power": r.randf_range(0.55, 1.0), "at": spot, "seed": r.randi()})
	return out


# --- Zeit vergehen lassen --------------------------------------------------------------------

## Nässe nachführen (dt in Spielstunden, t = Zeitpunkt danach).
func step(dt: float, t: float) -> void:
	var now := at(t)
	var rain := float(now.rain)
	var film := smoothstep(0.0, 0.5, rain)
	var pools := smoothstep(0.1, 0.9, rain)
	var dry := 1.0 + DRY_SUN * float(now.sun) * daylight(t) + DRY_WIND * float(now.wind)
	wet = minf(film, wet + SOAK * dt) if film > wet else maxf(film, wet - dry * dt / FILM_DRY_H)
	puddles = minf(pools, puddles + FILL * dt) if pools > puddles else maxf(pools, puddles - dry * dt / PUDDLE_DRY_H)


## Hitzewelle aus den Ereignissen übernehmen (window in deren Zeitrechnung, shift = Abstand zur
## Spieluhr). Endet sie vorzeitig, klingt auch das Wetter ab.
func follow_heat(window: Vector2, shift: float, now: float) -> void:
	if window.y > window.x:
		heat = window + Vector2(shift, shift)
	elif heat.y > now:
		heat.y = now


## Lage, Tagesablauf oder „cycle“ festhalten; bei Regen ist gleich alles nass.
func set_hold(id: StringName, t: float) -> void:
	hold = id
	_spans.clear()
	wet = 0.0
	puddles = 0.0
	if hold != &"" and hold != CYCLE:
		step(24.0, t)


## Wieder von selbst weiterlaufen: Festgehalten wird nur per Startargument, nie aus einem Spielstand.
func release(t: float) -> void:
	if hold != &"":
		set_hold(&"", t)


func knows(id: StringName) -> bool:
	return id == CYCLE or states.has(id) or _plan_index(id) >= 0


func to_dict() -> Dictionary:
	return {"seed": seed, "hold": hold, "heat": [heat.x, heat.y], "wet": wet, "puddles": puddles}


## Ohne Daten (alter Spielstand) bleibt der Startwert aus _init.
func load_dict(d: Dictionary) -> void:
	var new_seed := int(d.get("seed", seed))
	var new_hold := StringName(d.get("hold", &""))
	if new_seed != seed or new_hold != hold:
		seed = new_seed
		hold = new_hold
		_picks.clear()
		_spans.clear()
	var h: Array = d.get("heat", [0.0, 0.0])
	heat = Vector2(h[0], h[1])
	wet = float(d.get("wet", 0.0))
	puddles = float(d.get("puddles", 0.0))


# --- Abfolge ---------------------------------------------------------------------------------

static func day_of(t: float) -> int:
	return maxi(1, floori(t / 24.0) + 1)


## Tagesablauf dieses Tages.
func plan_id(day: int) -> StringName:
	return StringName(days[_pick(day)].id) if not days.is_empty() else &""


## Der Tag von t und davor der letzte Abschnitt vom Vortag, damit auch der Wechsel um Mitternacht
## weich ist.
func _spans_around(t: float) -> Array:
	if hold == CYCLE and not _order.is_empty():
		var n := floori(t / CYCLE_H)
		return [[(n - 1) * CYCLE_H, _order[posmod(n - 1, _order.size())]], [n * CYCLE_H, _order[posmod(n, _order.size())]]]
	if states.has(hold):
		return [[0.0, hold]]
	if days.is_empty():
		return [[0.0, &"clear"]]
	var day := day_of(t)
	var today := _day_spans(day)
	return ([_day_spans(day - 1)[-1]] if day > 1 else []) + today


func _day_spans(day: int) -> Array:
	if states.has(hold) or days.is_empty() or hold == CYCLE:
		return [[(day - 1) * 24.0, hold if states.has(hold) else &"clear"]]
	if _spans.has(day):
		return _spans[day]
	var plan: Dictionary = days[maxi(_plan_index(hold), 0) if hold != &"" else _pick(day)]
	var r := _rng(day, 101)
	var shift := r.randf_range(-SHIFT_H, SHIFT_H)
	var out: Array = []
	for i in (plan.states as PackedStringArray).size():
		var h: float = plan.hours[i]
		if i > 0:
			h += shift + r.randf_range(-WOBBLE_H, WOBBLE_H)
		out.append([(day - 1) * 24.0 + clampf(h, 0.0, 23.9), StringName(plan.states[i])])
	if _spans.size() > 8:
		_spans.clear()
	_spans[day] = out
	return out


func _pick(day: int) -> int:
	while _picks.size() < day:
		_picks.append(_draw(_picks.size() + 1))
	return _picks[maxi(day, 1) - 1]


func _draw(day: int) -> int:
	if day == 1 and _plan_index(FIRST_DAY) >= 0:
		return _plan_index(FIRST_DAY)
	var last: int = _picks[-1] if not _picks.is_empty() else -1
	var weights := PackedFloat32Array()
	for i in days.size():
		var w := float(days[i].weight)
		if day <= 1 + FRIENDLY_DAYS and not bool(days[i].friendly):
			w = 0.0
		elif last >= 0 and _peak(i, &"rain") > 0.0 and _peak(last, &"rain") > 0.0:
			w *= 0.0 if _peak(i, &"storm") > 0.0 and _peak(last, &"storm") > 0.0 else WET_AGAIN
		weights.append(w)
	return maxi(_rng(day, 13).rand_weighted(weights), 0)


## Höchster Wert, den ein Tagesablauf erreicht.
func _peak(plan: int, field: StringName) -> float:
	var top := 0.0
	for id: String in days[plan].states:
		top = maxf(top, float(state(StringName(id)).get(field, 0.0)))
	return top


func _plan_index(id: StringName) -> int:
	for i in days.size():
		if StringName(days[i].id) == id:
			return i
	return -1


## Schneidet die Hitzewelle aus einem Abschnitt heraus.
func _with_heat(id: StringName, a: float, b: float) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var h := Vector2(clampf(heat.x, a, b), clampf(heat.y, a, b)) if hold == &"" else Vector2(b, b)
	if h.y <= h.x:
		return [{"id": id, "from": a, "to": b}]
	if h.x > a:
		out.append({"id": id, "from": a, "to": h.x})
	out.append({"id": HEAT, "from": h.x, "to": h.y})
	if b > h.y:
		out.append({"id": id, "from": h.y, "to": b})
	return out


func _rng(key: int, salt: int) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = hash([seed, key, salt])
	return r
