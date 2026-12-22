class_name StartupLogic
extends RefCounted
## Gemeinsam einen Reaktor hochfahren. Einer sitzt am Pult und hält Leistung und Druck im grünen Bereich,
## die anderen drehen die vier Ventile nach Ansage. In fünf Stufen geht es von kalt auf volle Leistung,
## am Schluss werden drei Schalter im richtigen Augenblick zugeworfen. Fehler füllen den Balken „Risiko“;
## ist er voll, schaltet sich der Reaktor ab.
##
## Ohne Nodes und ohne Netz: Der Host ruft step() und reicht die Eingaben der Spieler herein, alle anderen
## zeigen den Stand aus to_state(). Bis zu vier Leute, mit weniger gibt es weniger Ansagen und mehr Zeit.
## Allein bleibt das Pult stehen, während man selbst zum Ventil läuft.

enum Phase { OFF, RUN, SYNC, DONE, SCRAM, ABORTED }

const DESK := 0                       ## Platz am Pult; 1–4 sind die Ventile
const SEATS := 5
const VALVES := 4
const STAGES := 5
const STAGE_NAMES: Array[String] = ["Fill the loop", "Wake the rods", "Make steam", "Spin the turbine", "Full power"]
const VALVE_NAMES: Array[String] = ["Steam", "Feed water", "Hype relief", "Cooling"]
## So schlägt der Druck aus, wenn eine Ansage verfällt: ohne Speisewasser und Kühlung fällt er
const MISSED_SURGE: Array[float] = [0.28, -0.26, 0.28, -0.26]
const MAX_CREW := 4
const MAX_PER_VALVE := 2

## Stellungen der Ventile
const CLOSED := 0.0
const HALF := 0.5
const OPEN := 1.0
const POSITIONS: Array[float] = [CLOSED, HALF, OPEN]
const TOLERANCE := 0.09
const SETTLE_S := 0.5                 ## so lange muss das Rad in der Stellung stehen

## Ziel der Leistung je Stufe (0–1)
const BANDS: Array[Vector2] = [Vector2(0.10, 0.28), Vector2(0.28, 0.45), Vector2(0.48, 0.63), Vector2(0.68, 0.81), Vector2(0.87, 0.98)]
const PRESSURE_OK := Vector2(0.41, 0.66)
const PRESSURE_RED := Vector2(0.24, 0.83)

## Ansagen je Stufe nach Zahl der Leute, wie viele zugleich, Zeit dafür, Haltezeit im grünen Bereich
const ORDERS := [[1, 1, 1, 2, 2], [1, 2, 2, 3, 3], [2, 3, 3, 4, 5], [2, 4, 5, 6, 7]]
const AT_ONCE: Array[int] = [1, 1, 2, 3]
const ORDER_S: Array[float] = [40.0, 26.0, 22.0, 18.0]
const HOLD_S: Array[float] = [10.0, 11.0, 12.0, 13.0]
const GAP_S: Array[float] = [1.5, 3.0, 2.5, 2.0]
const CALL_S := 5.0                   ## so lange weiß nur das Pult von einer Ansage, dann kommt sie aus dem Lautsprecher

const ROD_SPEED := 0.17
const VENT_SPEED := 0.30
const POWER_RATE := 0.75
const PRESSURE_RATE := 0.55
const WHEEL_SPEED := 0.34
const WHEEL_GRIP := 6.0
const TUG := 0.17                     ## ein Ruck am klemmenden Rad

## Risiko: Ausschlag je Sekunde bzw. einmalig
const RISK_AMBER := 0.045
const RISK_RED := 0.14
const RISK_CALM := 0.010
const RISK_MISSED := 0.24
const RISK_DONE := -0.04
const RISK_SYNC := 0.12
const WARN_AT := 0.5
const ALARM_AT := 0.8

const SYNC_HITS := 3
const SYNC_WINDOW := 0.055            ## Anteil einer Umdrehung links und rechts von oben
const SYNC_SPEED: Array[float] = [0.34, 0.42, 0.50]
const SYNC_LAG := 0.16                ## so weit darf die gemeldete Zeigerstellung vom Host abweichen
const ABANDON_S := 20.0

## Warum ein Rad klemmt
const JAMS: Array[String] = ["Rust from 1987", "A goose sat on it", "Somebody painted it shut", "There's a sandwich in the gears"]
const SURGES: Array[String] = ["Pressure surge!", "Hiccup in the steam line!", "The pump sneezed!"]

var phase := Phase.OFF
var stage := 0
var power := 0.0
var rods := 0.0
var pressure := 0.45
var vent := 0.0
var risk := 0.0
var hold := 0.0                       ## Sekunden im grünen Bereich in dieser Stufe
var elapsed := 0.0
var valves: Array[float] = [0.0, 0.0, 0.0, 0.0]
var jams: Array[float] = [0.0, 0.0, 0.0, 0.0]
## Offene Ansagen: {"id", "valve", "want", "left", "total", "called", "still"}
var orders: Array[Dictionary] = []
var needle := 0.0                     ## Zeiger beim Synchronisieren, 0–1, oben = 0
var hits := 0
var missed := 0
var worst := 0.0                      ## höchstes Risiko bisher
var surge := 0.0
var reason := ""                      ## Grund der Notabschaltung (englisch, für tr())
## Nachsicht nach verpatzten Versuchen, 0–1: dämpft, wie schnell das Risiko steigt
var mercy := 0.0

## Zählt die Versuche: Ein verspäteter Stand darf einen beendeten Versuch nicht wieder aufwecken
var run := 0

## Wer mitmacht und wo er steht: Peer-id → Platz (-1 = unterwegs)
var crew: Dictionary[int, int] = {}

var _turn: Dictionary[int, Vector2] = {}
var _spin: Array[float] = [0.0, 0.0, 0.0, 0.0]
var _issued := 0
var _gap := 0.0
var _surge_in := 0.0
var _empty_s := 0.0
var _clock := 0.0
var _next_id := 1
var _warned := 0
var _events: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()


func _init(seed := 0) -> void:
	if seed == 0:
		_rng.randomize()
	else:
		_rng.seed = seed


# --- Mannschaft ------------------------------------------------------------------------

func join(peer: int) -> void:
	if not crew.has(peer):
		crew[peer] = -1


func leave(peer: int) -> void:
	crew.erase(peer)
	_turn.erase(peer)


## Platz einnehmen. Am Pult ist einer, an jedem Ventil dürfen zwei ziehen.
func take(peer: int, seat: int) -> bool:
	if seat < 0 or seat >= SEATS or not is_live():
		return false
	if crew.get(peer, -1) == seat:
		return true
	if at(seat).size() >= (1 if seat == DESK else MAX_PER_VALVE):
		return false
	crew[peer] = seat
	_turn.erase(peer)
	return true


## Platz verlassen, aber weiter dabei
func let_go(peer: int) -> void:
	if crew.has(peer):
		crew[peer] = -1
	_turn.erase(peer)


func at(seat: int) -> Array[int]:
	var out: Array[int] = []
	for peer: int in crew:
		if crew[peer] == seat:
			out.append(peer)
	return out


func seat_of(peer: int) -> int:
	return crew.get(peer, -1)


func operator() -> int:
	var who := at(DESK)
	return who[0] if not who.is_empty() else 0


## Zahl der Leute, nach der sich Tempo und Ansagen richten (1–4)
func size() -> int:
	return clampi(crew.size(), 1, MAX_CREW)


# --- Eingaben --------------------------------------------------------------------------

## Achsen des Platzes, −1 bis 1: am Pult x Ablassventil und y Regelstäbe, am Ventil x das Rad.
func steer(peer: int, axis: Vector2) -> void:
	if not axis.is_finite():
		return
	if crew.get(peer, -1) >= 0:
		_turn[peer] = axis.clamp(-Vector2.ONE, Vector2.ONE)


## Ansage durchgeben (vom Pult): valve 0–3
func call_out(peer: int, valve: int) -> bool:
	if peer != operator() or peer == 0:
		return false
	for o in orders:
		if o.valve == valve and not o.called:
			_call(o, false)
			return true
	return false


## Ruck am klemmenden Rad
func tug(peer: int) -> bool:
	var v := seat_of(peer) - 1
	if v < 0 or jams[v] <= 0.0 or phase != Phase.RUN:
		return false
	jams[v] = maxf(jams[v] - TUG, 0.0)
	_tell(&"tug", {"valve": v, "peer": peer})
	if jams[v] <= 0.0:
		_tell(&"unjam", {"valve": v, "peer": peer})
	return true


## Schalter umlegen: Das Pult meldet, wo der Zeiger auf seinem Bildschirm stand.
func throw_switch(peer: int, shown: float) -> bool:
	if phase != Phase.SYNC or peer != operator() or peer == 0 or not is_finite(shown):
		return false
	var seen := fposmod(shown, 1.0)
	if _apart(seen, needle) > SYNC_LAG:
		seen = needle
	if _apart(seen, 0.0) > SYNC_WINDOW:
		_tell(&"sync_miss", {"peer": peer})
		_add_risk(RISK_SYNC, "The switch was thrown out of step")
		return false
	hits += 1
	needle = 0.5
	_tell(&"sync_hit", {"hits": hits, "peer": peer})
	if hits >= SYNC_HITS:
		phase = Phase.DONE
		_tell(&"online", {"seconds": elapsed, "stars": stars(), "crew": size()})
	return true


## Der rote Knopf am Pult
func red_button(peer: int) -> bool:
	if not is_live() or peer != operator() or peer == 0:
		return false
	reason = "Somebody pressed the red button"
	_scram()
	return true


static func _apart(a: float, b: float) -> float:
	var d := absf(fposmod(a - b, 1.0))
	return minf(d, 1.0 - d)


# --- Ablauf ----------------------------------------------------------------------------

func start() -> void:
	run += 1
	phase = Phase.RUN
	stage = 0
	power = 0.0
	rods = 0.0
	pressure = 0.45
	vent = 0.0
	risk = 0.0
	worst = 0.0
	hold = 0.0
	elapsed = 0.0
	hits = 0
	missed = 0
	surge = 0.0
	reason = ""
	needle = 0.5
	valves = [0.0, 0.0, 0.0, 0.0]
	jams = [0.0, 0.0, 0.0, 0.0]
	orders.clear()
	_spin = [0.0, 0.0, 0.0, 0.0]
	_turn.clear()
	_empty_s = 0.0
	_clock = 0.0
	_warned = 0
	_enter_stage()


## Läuft gerade ein Startversuch?
func is_live() -> bool:
	return phase == Phase.RUN or phase == Phase.SYNC


## Drei Sterne ohne Patzer, zwei mit etwas Glück, einer für „läuft“
func stars() -> int:
	if missed == 0 and worst < 0.55:
		return 3
	return 2 if missed <= 2 and worst < 0.85 else 1


func orders_in_stage() -> int:
	return ORDERS[size() - 1][stage]


func hold_need() -> float:
	return HOLD_S[size() - 1]


func band() -> Vector2:
	return BANDS[clampi(stage, 0, STAGES - 1)]


func power_ok() -> bool:
	return power >= band().x and power <= band().y


func pressure_ok() -> bool:
	return pressure >= PRESSURE_OK.x and pressure <= PRESSURE_OK.y


## Gesamtfortschritt 0–1 für Anzeigen und das Bauwerk
func progress() -> float:
	match phase:
		Phase.RUN:
			return (stage + clampf(hold / hold_need(), 0.0, 1.0)) / (STAGES + 1.0)
		Phase.SYNC:
			return (STAGES + float(hits) / SYNC_HITS) / (STAGES + 1.0)
		Phase.DONE:
			return 1.0
	return 0.0


func step(dt: float) -> void:
	if not is_live() or dt <= 0.0:
		return
	elapsed += dt
	_clock += dt
	_step_empty(dt)
	if not is_live():
		return
	_step_desk(dt)
	_step_valves(dt)
	if phase == Phase.SYNC:
		needle = fposmod(needle + SYNC_SPEED[mini(hits, SYNC_HITS - 1)] * dt, 1.0) if operator() != 0 else needle
		_step_risk(dt)
		return
	_step_orders(dt)
	_step_surge(dt)
	_step_risk(dt)
	if phase == Phase.RUN:
		_step_stage(dt)


## Ist niemand mehr an seinem Platz, hört der Versuch nach einer Weile von selbst auf (ohne Notabschaltung).
func _step_empty(dt: float) -> void:
	var busy := false
	for peer: int in crew:
		busy = busy or crew[peer] >= 0
	_empty_s = 0.0 if busy else _empty_s + dt
	if crew.is_empty() or _empty_s >= ABANDON_S:
		phase = Phase.ABORTED
		_tell(&"abort", {})


## Leistung folgt den Regelstäben träge, der Druck folgt der Leistung und dem Ablassventil.
func _step_desk(dt: float) -> void:
	var op := operator()
	var drift := 0.0
	if op != 0:
		var axis: Vector2 = _turn.get(op, Vector2.ZERO)
		rods = clampf(rods + axis.y * ROD_SPEED * dt, 0.0, 1.05)
		vent = clampf(vent + axis.x * VENT_SPEED * dt, 0.0, 1.0)
		drift = wobble() * (sin(_clock * 0.61) + 0.6 * sin(_clock * 1.37 + 1.0))
	power = lerpf(power, clampf(rods + drift, 0.0, 1.1), 1.0 - exp(-POWER_RATE * dt))
	surge = lerpf(surge, 0.0, 1.0 - exp(-0.22 * dt))
	var want := 0.33 + power * 0.85 - vent * 0.85 + surge + drift * 0.8
	pressure = lerpf(pressure, clampf(want, 0.0, 1.1), 1.0 - exp(-PRESSURE_RATE * dt))


## Unruhe der Anzeigen: wächst mit den Stufen und mit der Zahl der Leute
func wobble() -> float:
	return (0.022 + 0.011 * stage) * (0.7 + 0.15 * size())


func _step_valves(dt: float) -> void:
	for v in VALVES:
		var pull := 0.0
		for peer in at(v + 1):
			pull += (_turn.get(peer, Vector2.ZERO) as Vector2).x
		pull = clampf(pull, -1.6, 1.6)
		if jams[v] > 0.0:
			_spin[v] = 0.0
			continue
		_spin[v] = lerpf(_spin[v], pull * WHEEL_SPEED, 1.0 - exp(-WHEEL_GRIP * dt))
		if absf(_spin[v]) > 0.001:
			valves[v] = clampf(valves[v] + _spin[v] * dt, 0.0, 1.0)


func _step_orders(dt: float) -> void:
	_gap -= dt
	if _issued < orders_in_stage() and _gap <= 0.0 and orders.size() < AT_ONCE[size() - 1]:
		_issue()
	for i in range(orders.size() - 1, -1, -1):
		var o := orders[i]
		o.left -= dt
		if not o.called and (o.total - o.left >= CALL_S or crew.size() <= 1):
			_call(o, true)
		var there := absf(valves[o.valve] - float(o.want)) <= TOLERANCE and absf(_spin[o.valve]) < 0.06
		o.still = float(o.still) + dt if there else 0.0
		if o.still >= SETTLE_S:
			orders.remove_at(i)
			_gap = GAP_S[size() - 1]
			_add_risk(RISK_DONE, "")
			_tell(&"order_done", {"valve": o.valve, "want": o.want, "peers": at(o.valve + 1)})
		elif o.left <= 0.0:
			orders.remove_at(i)
			_gap = GAP_S[size() - 1]
			missed += 1
			jams[o.valve] = 0.0
			surge += MISSED_SURGE[o.valve]
			_tell(&"order_missed", {"valve": o.valve})
			_add_risk(RISK_MISSED, "Valve %d was never turned" % (int(o.valve) + 1))


## Neue Ansage für ein Ventil, das gerade keine hat, in eine Stellung, in der es nicht schon steht
func _issue() -> void:
	var free: Array[int] = []
	for v in VALVES:
		if not orders.any(func(o: Dictionary) -> bool: return o.valve == v):
			free.append(v)
	if free.is_empty():
		return
	var valve := free[_rng.randi_range(0, free.size() - 1)]
	var choices := POSITIONS.filter(func(p: float) -> bool: return absf(p - valves[valve]) > 0.3)
	var total := ORDER_S[size() - 1]
	var o := {"id": _next_id, "valve": valve, "want": choices[_rng.randi_range(0, choices.size() - 1)],
		"left": total, "total": total, "called": false, "still": 0.0}
	_next_id += 1
	_issued += 1
	orders.append(o)
	_tell(&"order", {"valve": valve, "want": o.want})
	# Klemmt erst, wenn alle das Drehen kennen; allein seltener
	if stage >= 1 and _rng.randf() < (0.25 if size() == 1 else 0.4):
		jams[valve] = 1.0
		_tell(&"jam", {"valve": valve, "why": JAMS[_rng.randi_range(0, JAMS.size() - 1)]})


func _call(o: Dictionary, auto: bool) -> void:
	o.called = true
	_tell(&"call", {"valve": o.valve, "want": o.want, "auto": auto})


## Ab der dritten Stufe schlägt der Druck auch von selbst aus.
func _step_surge(dt: float) -> void:
	if stage < 2 or operator() == 0:
		return
	_surge_in -= dt
	if _surge_in <= 0.0:
		_surge_in = _rng.randf_range(8.0, 14.0)
		surge += 0.36 if _rng.randf() < 0.7 else -0.32
		_tell(&"surge", {"why": SURGES[_rng.randi_range(0, SURGES.size() - 1)]})


## Solange das Pult leer ist, bleibt der Reaktor, wie er ist: Allein kommt man sonst nie zum Ventil.
func _step_risk(dt: float) -> void:
	if operator() == 0:
		return
	var rate := 0.0
	var why := ""
	if pressure < PRESSURE_RED.x or pressure > PRESSURE_RED.y:
		rate = RISK_RED
		why = "Too much pressure" if pressure > 0.5 else "Not enough pressure"
	elif not pressure_ok():
		rate = RISK_AMBER
		why = "Too much pressure" if pressure > 0.5 else "Not enough pressure"
	var over := power - (band().y if phase == Phase.RUN else 1.0)
	if over > 0.05:
		rate += lerpf(RISK_AMBER, RISK_RED, clampf((over - 0.05) / 0.15, 0.0, 1.0))
		why = "Too much power"
	_add_risk((rate if rate > 0.0 else -RISK_CALM) * dt, why)


func _add_risk(amount: float, why: String) -> void:
	if amount > 0.0:
		amount *= 1.0 - 0.5 * clampf(mercy, 0.0, 1.0)
	risk = clampf(risk + amount, 0.0, 1.0)
	worst = maxf(worst, risk)
	var level := 2 if risk >= ALARM_AT else (1 if risk >= WARN_AT else 0)
	if level > _warned:
		_tell(&"warn", {"level": level})
	if level > _warned or risk < WARN_AT - 0.1:
		_warned = level
	if risk >= 1.0 and is_live():
		reason = why
		_scram()


func _scram() -> void:
	phase = Phase.SCRAM
	orders.clear()
	_tell(&"scram", {"reason": reason})


func _step_stage(dt: float) -> void:
	if operator() != 0 and power_ok() and pressure_ok():
		hold = minf(hold + dt, hold_need())
	elif operator() != 0:
		hold = maxf(hold - dt * 0.5, 0.0)
	if hold < hold_need() or _issued < orders_in_stage() or not orders.is_empty():
		return
	stage += 1
	if stage >= STAGES:
		stage = STAGES - 1
		hold = hold_need()
		phase = Phase.SYNC
		needle = 0.5
		_tell(&"sync", {})
	else:
		_enter_stage()


func _enter_stage() -> void:
	hold = 0.0
	_issued = 0
	_gap = 2.0 if stage == 0 else 1.0
	_surge_in = _rng.randf_range(5.0, 10.0)
	_tell(&"stage", {"stage": stage})


func _tell(type: StringName, extra: Dictionary) -> void:
	extra["type"] = type
	_events.append(extra)


func has_events() -> bool:
	return not _events.is_empty()


## Was seit dem letzten Aufruf passiert ist
func take_events() -> Array[Dictionary]:
	var out := _events
	_events = []
	return out


# --- Stand für Mitspieler --------------------------------------------------------------

const HEAD := 24      ## feste Werte vor Mannschaft und Ansagen
const PER_CREW := 2
const PER_ORDER := 6


## Alles, was ein anderer Rechner zum Zeigen braucht, als Zahlenreihe
func to_state() -> PackedFloat32Array:
	var s := PackedFloat32Array([phase, stage, power, rods, pressure, vent, risk, hold, elapsed, needle, hits, missed, worst])
	for v in VALVES:
		s.append(valves[v])
	for v in VALVES:
		s.append(jams[v])
	s.append(crew.size())
	s.append(orders.size())
	s.append(run)
	for peer: int in crew:
		# Peer-ids haben 31 Bit, eine float32 nur 24: in zwei Hälften schicken
		s.append(peer >> 16)
		s.append(((peer & 0xffff) << 4) | (crew[peer] + 1))
	for o in orders:
		s.append_array(PackedFloat32Array([o.id, o.valve, o.want, o.left, o.total, 1.0 if o.called else 0.0]))
	return s


## Stand vom Host übernehmen; false, wenn die Zahlen nicht zusammenpassen.
func apply_state(s: PackedFloat32Array) -> bool:
	if s.size() < HEAD:
		return false
	var people := int(s[21])
	var open := int(s[22])
	if people < 0 or open < 0 or s.size() != HEAD + people * PER_CREW + open * PER_ORDER:
		return false
	var new_run := int(s[23])
	var live := int(s[0]) == Phase.RUN or int(s[0]) == Phase.SYNC
	if new_run < run or new_run == run and live and phase > Phase.SYNC:
		return false
	run = new_run
	phase = clampi(int(s[0]), Phase.OFF, Phase.ABORTED) as Phase
	stage = clampi(int(s[1]), 0, STAGES - 1)
	power = s[2]
	rods = s[3]
	pressure = s[4]
	vent = s[5]
	risk = s[6]
	hold = s[7]
	elapsed = s[8]
	needle = s[9]
	hits = int(s[10])
	missed = int(s[11])
	worst = s[12]
	for v in VALVES:
		valves[v] = s[13 + v]
		jams[v] = s[17 + v]
	crew.clear()
	var i := HEAD
	for n in people:
		var low := int(s[i + 1])
		crew[(int(s[i]) << 16) | (low >> 4)] = (low & 15) - 1
		i += PER_CREW
	orders.clear()
	for n in open:
		orders.append({"id": int(s[i]), "valve": clampi(int(s[i + 1]), 0, VALVES - 1), "want": s[i + 2], "left": s[i + 3],
			"total": maxf(s[i + 4], 0.1), "called": s[i + 5] > 0.5, "still": 0.0})
		i += PER_ORDER
	return true


## Ansage in Worten, z. B. „OPEN“ (englisch, für tr())
static func position_text(want: float) -> String:
	return "CLOSED" if want < 0.25 else ("HALF" if want < 0.75 else "OPEN")
