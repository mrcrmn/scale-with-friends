class_name OutdoorMotion
extends RefCounted
## Bahnen und Verhalten für alles, was sich draußen bewegt, ohne Nodes und testbar. Die Bahnen hängen
## nur von der Spielzeit ab: Host und Gast sehen Enten, Drachen und Ballon ungefähr gleich.

const BALLOON_AXES := Vector2(215.0, 150.0)
const BALLOON_PERIOD := 760.0            ## Sekunden je Runde


## Punkt auf einer eiförmigen Runde um center; nie weiter weg als radius.
static func loop(t: float, center: Vector2, radius: float, speed: float, phase := 0.0) -> Vector2:
	var a := t * speed / (radius * 0.75) + phase
	return center + Vector2.from_angle(a) * radius * (0.76 + 0.24 * sin(a * 2.0 + 1.0))


static func balloon(t: float, center: Vector2, height: float) -> Transform3D:
	var a := t * TAU / BALLOON_PERIOD
	var at := center + Vector2(cos(a) * BALLOON_AXES.x, sin(a) * BALLOON_AXES.y)
	return Transform3D(Basis(Vector3.UP, t * 0.028), Vector3(at.x, height + sin(t * 0.05) * 5.0, at.y))


## Brennt der Brenner gerade? Ein Stoß von 2,5 s alle 13 s.
static func burner(t: float) -> bool:
	return fposmod(t, 13.0) < 2.5


## Versatz des Drachens zu seinem Pflock (wind = Richtung, in die er steht).
static func kite(t: float, wind: Vector2, phase: float) -> Vector3:
	var side := wind.orthogonal() * (sin(t * 0.43 + phase) * 4.2 + sin(t * 0.17 + phase * 2.0) * 2.6)
	var out := wind * (15.0 + sin(t * 0.31 + phase) * 1.5) + side
	return Vector3(out.x, 17.0 + sin(t * 0.61 + phase * 3.0) * 1.8 + cos(t * 0.23) * 1.2, out.y)


## Wie dunkel es für Feuer und Lichter ist: 0 am Tag, 1 von spätem Abend bis zum Morgen.
static func dark(hours: float) -> float:
	return maxf(smoothstep(18.0, 20.0, hours), 1.0 - smoothstep(5.5, 7.0, hours))


## Ein Rudel: grast, hebt die Köpfe, wenn jemand kommt, und läuft bei Annäherung zu einem freien
## Platz in der Gegenrichtung. Zurück geht es erst, wenn eine Weile niemand in der Nähe war.
class Herd:
	enum { GRAZE, ALERT, RUN }

	const SEE := 30.0
	const FLEE := 15.0
	const CALM := 45.0
	const HOME_AFTER := 40.0
	const RUN_SPEED := 8.0
	const WALK_SPEED := 1.3

	var home: Vector2
	var away: Array[Vector2] = []
	var at: Vector2
	var heading := Vector2(0, -1)
	var state := GRAZE
	var moving := 0.0                    ## Tempo in m/s
	var _route: Array[Vector2] = []
	var _calm := 0.0


	func _init(start: Vector2, targets: Array[Vector2]) -> void:
		home = start
		at = start
		away = targets


	## threat: nächster Blob oder Van (INF = niemand da). haste: Fahrzeuge schrecken früher auf.
	func step(delta: float, threat: Vector2, haste := 1.0) -> void:
		var d := at.distance_to(threat) if threat.is_finite() else INF
		_calm = 0.0 if d < CALM else _calm + delta
		if state != RUN:
			if d < FLEE * haste:
				_flee(threat)
			elif d < SEE * haste:
				state = ALERT
				_route.clear()
				heading = (threat - at).normalized()
			else:
				state = GRAZE
				if _calm > HOME_AFTER and _route.is_empty() and at.distance_to(home) > 1.0:
					_route.append(home)
		_walk(delta)


	func _flee(threat: Vector2) -> void:
		state = RUN
		_route.clear()
		# Die Wege sind nur zwischen dem Stammplatz und den Zielen frei: von außen geht es über ihn
		var from := at
		if at.distance_to(home) > 6.0:
			_route.append(home)
			from = home
		var best := home
		var top := -INF
		for q in away:
			var v := q.distance_to(threat) + 14.0 * (q - from).normalized().dot((from - threat).normalized())
			if v > top and q.distance_to(at) > 6.0:
				top = v
				best = q
		if best != home:
			_route.append(best)


	func _walk(delta: float) -> void:
		if _route.is_empty():
			moving = 0.0
			if state == RUN:
				state = GRAZE
			return
		moving = RUN_SPEED if state == RUN else WALK_SPEED
		var way := _route[0] - at
		if way.length() <= moving * delta:
			at = _route.pop_front()
			return
		heading = way.normalized()
		at += heading * moving * delta
