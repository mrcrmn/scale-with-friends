class_name SignalPlan
extends RefCounted
## Ampelschaltung ohne Nodes: Aus dem JunctionPlan entsteht je Ampelkreuzung ein festes Programm,
## und welche Lampe leuchtet, folgt allein aus der gemeinsamen Zeit t (Echtzeitsekunden der Spieluhr,
## siehe time_of). Alle Rechner sehen deshalb dieselbe Phase, ohne eine Nachricht je Ampel.
##
## Ablauf: Hauptstraße geradeaus und rechts → Linksabbieger mit eigener Spur (geschützt) → Nebenstraße.
## Dazwischen Gelb und eine Räumzeit, in der alle Rot haben. Fußgänger gehen neben dem Verkehr, der
## in dieselbe Richtung fährt; Abbieger warten auf sie. Nachts blinken kleinere Kreuzungen gelb.
## Ohne Strom (set_power, ruft ValleyLights auf) sind alle Lampen aus. Kommt er wieder, haben erst alle Rot,
## dann geht es im gemeinsamen Takt weiter, als wäre nichts gewesen.

enum State { RED, RED_YELLOW, GREEN, YELLOW, BLINK, OFF }
enum What { DRIVE, LEFT, WALK }
enum Part { MAST, POLE, WALK_POLE, CABINET }

const CYCLE := 48.0                ## alle Ampeln laufen gleich lang, das ergibt die grüne Welle
const YELLOW := 3.0
const RED_YELLOW := 1.0
const CLEAR := 2.0                 ## Räumzeit: alle Rot
const LEFT_GREEN := 7.0
const SIDE_GREEN := 11.0
const WALK_SPEED := 1.5            ## m/s, so schnell räumen Fußgänger
const NIGHT_FROM := 23.0
const NIGHT_TO := 5.5
const START_YELLOW := 3.0          ## morgens: erst alle Gelb, dann alle Rot
const START := 6.0
const RESTART := 4.0               ## nach einem Stromausfall: so lange erst alle Rot
const POLE_AT := 0.45              ## so weit neben der Fahrbahn stehen die niedrigen Masten
const MAST_AT := 0.8

class Group:
	var arm := 0
	var what := What.DRIVE
	var on := Vector2.ZERO         ## Grün von–bis im Umlauf

class Program:
	var node: JunctionPlan.Crossing
	var groups: Array[Group] = []
	var offset := 0.0
	var sleeps := false            ## blinkt nachts

var programs := {}                 ## Kreuzung (Index) → Program
## Was an den Kreuzungen steht: [{"ji", "arm", "part" (MAST, POLE, WALK_POLE, CABINET), "pos", "dir"
## (Fahrtrichtung, für die es gilt; beim Kasten seine Rückseite)}]
var stands: Array[Dictionary] = []
var seconds_per_hour := 50.0
var now := -1.0                    ## gemeinsame Zeit, geglättet (siehe follow)
var _dark := {}                    ## Kreuzungen ohne Strom
var _back := {}                    ## Kreuzung → Zeit, ab der sie nach einem Ausfall wieder im Takt läuft


func _init(plan: JunctionPlan, minutes_per_day := 20.0) -> void:
	seconds_per_hour = minutes_per_day * 60.0 / DayClock.HOURS
	for n in plan.nodes:
		if n.kind == JunctionPlan.Kind.SIGNAL:
			programs[n.id] = _program(plan, n)
			_place(plan, n)


## Gemeinsame Zeit in Echtzeitsekunden seit Mitternacht von Tag 1.
static func time_of(clock: DayClock) -> float:
	return clock.total_hours() / maxf(clock.rate(), 0.000001)


## Uhr eines Rechners nachführen: läuft gleichmäßig weiter und gleicht Abweichungen zur Spieluhr
## unmerklich aus, statt bei jedem Abgleich mit dem Host zu springen.
func follow(dt: float, target: float) -> void:
	var gap := target - now - dt
	if now < 0.0 or absf(gap) > 3.0:
		now = target
	else:
		now += dt + clampf(gap * 0.5, -0.5 * dt, 0.5 * dt)


func _program(plan: JunctionPlan, n: JunctionPlan.Crossing) -> Program:
	var p := Program.new()
	p.node = n
	p.sleeps = not n.big
	var gap := YELLOW + CLEAR
	var lefts := false
	for a in n.arms:
		lefts = lefts or (a.host and a.has_pocket())
	var side_from := CYCLE - gap - SIDE_GREEN
	var left_from := side_from - gap - LEFT_GREEN
	var main_to := (left_from if lefts else side_from) - gap
	var tee := n.arms.size() == 3
	for i in n.arms.size():
		var a := n.arms[i]
		if a.host:
			# An der Einmündung fährt neben dem geschützten Linksabbieger auch seine Geradeausspur
			var long: bool = lefts and tee and a.has_pocket()
			_add(p, i, What.DRIVE, Vector2(0.0, side_from - gap if long else main_to))
			if a.has_pocket():
				_add(p, i, What.LEFT, Vector2(left_from, side_from - gap))
		else:
			_add(p, i, What.DRIVE, Vector2(side_from, side_from + SIDE_GREEN))
			if a.has_pocket():
				_add(p, i, What.LEFT, Vector2(side_from, side_from + SIDE_GREEN))
		if a.cross != Vector2.ZERO:
			var free := Vector2(side_from, side_from + SIDE_GREEN) if a.host else Vector2(0.0, main_to)
			var clear := 2.0 * a.half / WALK_SPEED
			_add(p, i, What.WALK, Vector2(free.x + 0.5, maxf(free.x + 4.0, free.y + gap - 1.0 - clear)))
	# Grüne Welle entlang der Hauptstraße
	p.offset = fposmod(plan._host_s(n) / (JunctionPlan.V_TOWN / 3.6 * 0.9), CYCLE)
	return p


static func _add(p: Program, arm: int, what: What, on: Vector2) -> void:
	var g := Group.new()
	g.arm = arm
	g.what = what
	g.on = on
	p.groups.append(g)


## Standorte einer Kreuzung. Der Ausleger steht jenseits der Kreuzung, rechts von der Spur, die
## geradeaus weiterführt: Dort sieht man ihn auch als Erster an der Haltelinie.
func _place(plan: JunctionPlan, n: JunctionPlan.Crossing) -> void:
	for i in n.arms.size():
		var a := n.arms[i]
		var across := plan.ahead(n, a)
		var far: Vector2
		if across:
			far = plan.place(across, across.corner - 0.15, -(across.half + MAST_AT))
		else:
			var host := 0.0
			for b in n.arms:
				host = maxf(host, b.half if b.host else 0.0)
			far = n.pos - a.dir * (host + MAST_AT) + Vector2(a.dir.y, -a.dir.x) * (a.half + MAST_AT)
		_stand(n, i, Part.MAST, far, -a.dir)
		_stand(n, i, Part.POLE, plan.place(a, a.cross.y + 0.45, a.half + POLE_AT), -a.dir)
		_stand(n, i, Part.WALK_POLE, plan.place(a, a.cross.y + 0.45, -(a.half + POLE_AT)), -a.dir)
	# Schaltkasten auf einer freien Ecke hinter dem Gehweg
	for f in n.fillets:
		var mid := f.path[f.path.size() / 2]
		var out := (f.center - mid).normalized()
		var at := mid + out * (StreetPlan.WALK + 1.5)
		var free := not plan.net.on_road(at.x, at.y, 1.6)
		for a in n.arms:
			free = free and (a.host or plan.corner_post(n.id, a.road).distance_to(at) > 1.6)
		for b in plan.blocks:
			free = free and not b.grow(0.8).has_point(at)
		if free:
			_stand(n, -1, Part.CABINET, at, out)
			return


func _stand(n: JunctionPlan.Crossing, arm: int, what: Part, at: Vector2, dir: Vector2) -> void:
	stands.append({"ji": n.id, "arm": arm, "part": what, "pos": at, "dir": dir})


## Nummer der Signalgruppe, die für diese Fahrt gilt (-1 = keine Ampel).
func group_of(ji: int, arm: int, left: bool) -> int:
	if not programs.has(ji):
		return -1
	var found := -1
	var list: Array[Group] = (programs[ji] as Program).groups
	for i in list.size():
		if list[i].arm == arm and (list[i].what == What.DRIVE or (left and list[i].what == What.LEFT)):
			found = i
			if list[i].what == What.LEFT:
				return i
	return found


func walk_of(ji: int, arm: int) -> int:
	var list: Array[Group] = (programs[ji] as Program).groups
	for i in list.size():
		if list[i].arm == arm and list[i].what == What.WALK:
			return i
	return -1


## Strom an einer Kreuzung weg oder (zur Zeit t) wieder da
func set_power(ji: int, on: bool, t := now) -> void:
	if on != _dark.has(ji):
		return
	if on:
		_dark.erase(ji)
		_back[ji] = t + RESTART
	else:
		_dark[ji] = true


func is_dark(ji: int) -> bool:
	return _dark.has(ji)


## Zustand einer Signalgruppe zur Zeit t.
func state(ji: int, group: int, t: float) -> State:
	if _dark.has(ji):
		return State.OFF
	var s := _in_step(ji, group, t)
	var from: float = _back.get(ji, -INF)
	if t > from + YELLOW or is_open(s):
		return s
	if t < from or (s == State.YELLOW and _in_step(ji, group, from) == State.YELLOW):
		return State.RED                   # Gelb ohne Grün davor zeigt sie nicht
	return s


## Zustand nach Programm, ohne Stromausfälle
func _in_step(ji: int, group: int, t: float) -> State:
	var p: Program = programs[ji]
	var g := p.groups[group]
	var walk := g.what == What.WALK
	var n := floorf((t - p.offset) / CYCLE)
	var u := t - p.offset - n * CYCLE
	if _asleep(p, n):
		return State.OFF if walk else State.BLINK
	if u < START and _asleep(p, n - 1.0):
		if walk or u >= START_YELLOW:
			return State.RED_YELLOW if not walk and u >= START - RED_YELLOW and g.on.x <= START else State.RED
		return State.YELLOW
	if u >= g.on.x and u < g.on.y:
		return State.GREEN
	if walk:
		return State.RED
	if u >= g.on.y and u < g.on.y + YELLOW:
		return State.YELLOW
	var ahead := fposmod(g.on.x - u, CYCLE)
	if ahead > 0.0 and ahead <= RED_YELLOW and not (g.on.x == 0.0 and _asleep(p, n + 1.0)):
		return State.RED_YELLOW
	return State.RED


## Schläft die Ampel im Umlauf n? Es zählt die Uhrzeit an seinem Beginn, umgeschaltet wird also nur,
## wenn gerade alle Rot haben.
func _asleep(p: Program, n: float) -> bool:
	if not p.sleeps:
		return false
	var hour := fposmod((p.offset + n * CYCLE) / seconds_per_hour, DayClock.HOURS)
	return hour >= NIGHT_FROM or hour < NIGHT_TO


## Darf jetzt gefahren werden, ohne auf eine Ampel zu achten (keine da oder sie blinkt)?
static func is_open(s: State) -> bool:
	return s == State.BLINK or s == State.OFF


## Lampe beim Blinken gerade an?
static func blink_on(t: float) -> bool:
	return fposmod(t, 1.0) < 0.55
