class_name FleetPilot
extends RefCounted
## Fährt den Bootsverkehr, ohne Nodes und nur auf dem Host: Jedes Boot folgt seiner Strecke, nimmt vor Bögen Fahrt
## weg, macht seine Pausen, weicht zur Seite aus, bremst und hupt. Wem ausgewichen wird: Spielerbooten, Schwimmern,
## Booten vor dem Bug und bei kreuzendem Kurs denen mit der kleineren Nummer.

const ROOM := 9.0                ## m, die es höchstens neben seine Strecke ausweicht, solange dort Wasser ist
const FAR_ROUND := 15.0          ## … und wenn es schon lange wartet
const GAP := 1.3                 ## m Abstand beim Vorbeifahren
const SIDE_G := 0.6              ## m/s²: so sanft fahren sie Bögen
const HONK_S := 7.0              ## s zwischen zwei Hupern
const PATIENCE := 6.0            ## s hinter einem Hindernis, dann geht es weit herum
const CRAB := 0.4                ## m/s: so schnell drehen und schieben sie sich im Stand zur Seite
const LATE := 0.35               ## 1/s: so träge folgt der Versatz

class Craft:
	var data: Dictionary
	var kind: Dictionary
	var route: FleetPlan.Route
	var s := 0.0                 ## Weg (m)
	var v := 0.0                 ## m/s
	var side := 0.0              ## Versatz nach rechts (m)
	var drift := 0.0             ## Änderung des Versatzes (m/s)
	var goal := 0.0
	var away := false            ## liegt zu Hause (Nacht, Sturm)
	var wait := 0.0              ## s Pause
	var stopped := -1            ## zuletzt genommene Pause
	var stuck := 0.0
	var horn := 0.0
	var scared := false
	var tail := -1               ## Nummer des Boots, an dem es hängt
	var at := Vector2.ZERO
	var way := Vector2.UP

	func radius() -> float:
		return maxf(float(kind.beam) * 0.5, 0.5)

	func half() -> float:
		return float(kind.length) * 0.5


## Hindernis: Mitte, Fahrt, halbe Länge und Breite, Richtung
class Thing:
	var at: Vector2
	var vel: Vector2
	var half := 0.4
	var radius := 0.4
	var way := Vector2.UP
	var rank := -1               ## −1 Spieler, sonst Nummer im Verkehr

	func _init(p: Vector2, v := Vector2.ZERO, long := 0.4, wide := 0.4, dir := Vector2.UP, number := -1) -> void:
		at = p
		vel = v
		half = long
		radius = wide
		way = dir
		rank = number

	## Ausdehnung in eine Richtung
	func reach(dir: Vector2) -> float:
		return radius + (half - radius) * absf(way.dot(dir))


var crafts: Array[Craft] = []
var honks: Array[int] = []       ## wer in diesem Schritt gehupt hat
var deep := func(_p: Vector2) -> bool: return true      ## ist dort Wasser genug zum Ausweichen?


func _init() -> void:
	for b in FleetPlan.BOATS:
		var c := Craft.new()
		c.data = b
		c.kind = FleetPlan.KINDS[b.kind]
		c.route = FleetPlan.route(b.route)
		c.s = c.route.length * float(b.start)
		if b.has("tail"):
			for i in crafts.size():
				if crafts[i].data.id == b.tail[0]:
					c.tail = i
			c.s = crafts[c.tail].s - float(b.tail[1])
		crafts.append(c)
		_locate(c)


## Ein Schritt. strangers: Boote und Schwimmer der Spieler; watched(Vector2) → sieht dort gerade jemand hin?
func step(dt: float, hours: float, waves: float, strangers: Array[Thing], watched: Callable) -> void:
	honks.clear()
	var things: Array[Thing] = strangers.duplicate()
	for i in crafts.size():
		var c := crafts[i]
		if not c.away:
			things.append(Thing.new(c.at, c.way * c.v, c.half(), c.radius(), c.way, i))
	for i in crafts.size():
		var c := crafts[i]
		if c.tail >= 0:
			_follow(c, crafts[c.tail], dt)
			continue
		var out := FleetPlan.sails(c.data, hours, waves)
		if c.away == out and not watched.call(c.at):
			c.away = not out
			c.v = 0.0
		if c.away:
			continue
		_think(i, c, things, dt)
		c.s = fposmod(c.s + c.v * dt, c.route.length)
		_locate(c)


## Geschlepptes folgt demselben Weg.
func _follow(c: Craft, front: Craft, dt: float) -> void:
	c.away = front.away
	c.s = front.s - float(c.data.tail[1])
	c.v = front.v
	c.drift = (front.side - c.side) * 0.25
	c.side += c.drift * dt
	_locate(c)


func _locate(c: Craft) -> void:
	c.way = c.route.way(c.s, minf(c.half(), 5.0))
	c.at = c.route.at(c.s) + Vector2(-c.way.y, c.way.x) * c.side


func _think(i: int, c: Craft, things: Array[Thing], dt: float) -> void:
	var pace := float(c.data.pace)
	var want := minf(pace, sqrt(SIDE_G / maxf(absf(c.route.bend(c.s + c.v * 1.5)), 0.002)))
	want = minf(want, _stop(c, dt))
	c.horn = maxf(0.0, c.horn - dt)
	c.scared = false
	var right := Vector2(-c.way.y, c.way.x)
	var look := c.half() + 4.0 + pace * 4.5
	var goal := 0.0
	var pressed := false
	var last := i
	for k in crafts.size():
		if crafts[k].tail == i:
			last = k                             # der eigene Anhang ist kein Hindernis
	for t in things:
		if t.rank == i or t.rank == last:
			continue
		var rel := t.at - c.at
		if rel.length_squared() > (look + t.half) * (look + t.half) * 1.5:
			continue
		var ahead := rel.dot(c.way)
		var lateral := rel.dot(right)
		var wide := c.radius() + t.reach(right) + GAP
		var gap := ahead - c.half() - t.reach(c.way)
		if ahead > -c.half() * 0.5 and gap < look:
			var off := lateral + c.side              # Lage neben der Strecke
			var closing := c.v - t.vel.dot(c.way)
			if absf(off - goal) < wide and closing > -0.3:
				goal = _way_round(c, off, wide, maxf(gap, 0.0), goal)
			if absf(lateral) < wide - 0.3 and gap < 3.0 + maxf(closing, 0.0) * 3.0:
				want = minf(want, maxf(0.0, gap - 1.0) * 0.4 + maxf(0.0, t.vel.dot(c.way)) * 0.8)
				pressed = true
				if t.rank < 0 and gap < 2.0 + closing * 2.2 and closing > 0.5:
					c.scared = true
		# Kreuzender Kurs: Wer die größere Nummer hat, lässt durch; Spielern gibt jeder nach
		if t.rank < i and t.vel.length() > 0.3:
			for sec: float in [1.0, 2.0, 3.0, 4.5, 6.0]:
				var gone := (t.at + t.vel * sec) - (c.at + c.way * pace * sec)
				if absf(gone.dot(right)) < wide and absf(gone.dot(c.way)) < c.half() + t.reach(c.way) + 1.0:
					if absf(lateral) > wide * 0.8 or ahead > 0.0:
						want = minf(want, pace * (0.12 if sec <= 3.0 else 0.45))
						pressed = pressed or sec <= 3.0
						if t.rank < 0 and sec <= 2.0:
							c.scared = true
					break
	if c.scared and c.horn <= 0.0:
		c.horn = HONK_S
		honks.append(i)
	c.stuck = c.stuck + dt if pressed and c.v < 0.4 else maxf(0.0, c.stuck - dt * 0.5)
	var heavy := clampf(1.4 - float(c.kind.mass) / 9000.0, 0.35, 1.1)
	c.v = move_toward(c.v, want, dt * heavy * (1.9 if want < c.v else 0.8))
	c.goal = goal
	var pull := (c.goal - c.side) * LATE
	c.drift = clampf(move_toward(c.drift, pull, dt * 0.8), -0.42 * c.v - CRAB * float(pressed), 0.42 * c.v + CRAB * float(pressed))
	c.side += c.drift * dt


## Auf welcher Seite geht es vorbei? Zur freieren; wer genau davor liegt, wird rechts umfahren. Ohne Platz: warten.
func _way_round(c: Craft, off: float, wide: float, gap: float, now: float) -> float:
	var room := FAR_ROUND if c.stuck > PATIENCE else ROOM
	var sides := [off - wide, off + wide] if off > 0.15 else [off + wide, off - wide]
	if absf(c.side - sides[1]) + 1.0 < absf(c.side - sides[0]):
		sides.reverse()                          # schon halb vorbei: dabei bleiben
	for side: float in sides:
		if absf(side) > room:
			continue
		var s := c.s + c.half() + gap
		var way := c.route.way(s)
		if deep.call(c.route.at(s) + Vector2(-way.y, way.x) * (side + signf(side) * c.radius())):
			return side
	return now


## Pausen an festen Stellen (Angler). Rückgabe: erlaubtes Tempo.
func _stop(c: Craft, dt: float) -> float:
	var stops: Array = c.data.get("stops", [])
	if stops.is_empty():
		return INF
	if c.wait > 0.0:
		c.wait -= dt
		return 0.0
	for k in stops.size():
		var d := fposmod(float(stops[k][0]) * c.route.length - c.s, c.route.length)
		if d < 0.6 + c.v * 0.6 and c.stopped != k:
			c.stopped = k
			c.wait = float(stops[k][1])
			return 0.0
	return INF


# --- Netz ---------------------------------------------------------------------------------------

## Vier Zahlen je Boot: Weg, Tempo, Versatz, zu Hause (1), auf der Hut (2)
func pack() -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for c in crafts:
		out.append_array([c.s, c.v, c.side, (1.0 if c.away else 0.0) + (2.0 if c.scared else 0.0)])
	return out


## Gast: Stand des Hosts übernehmen. Kleine Abweichungen gleicht glide() aus, damit nichts springt.
func unpack(d: PackedFloat32Array) -> void:
	if d.size() != crafts.size() * 4:
		return
	for i in crafts.size():
		var c := crafts[i]
		var goal := d[i * 4]
		var off := fposmod(goal - c.s + c.route.length * 0.5, c.route.length) - c.route.length * 0.5
		c.set_meta(&"off", off if absf(off) < 12.0 else 0.0)
		if absf(off) >= 12.0:
			c.s = goal
		c.v = d[i * 4 + 1]
		c.goal = d[i * 4 + 2]
		var flags := int(d[i * 4 + 3])
		c.away = flags & 1 == 1
		c.scared = flags & 2 == 2


## Gast: zwischen zwei Paketen weiterfahren.
func glide(dt: float) -> void:
	for c in crafts:
		var off: float = c.get_meta(&"off", 0.0)
		var take := off * (1.0 - exp(-2.0 * dt))
		c.set_meta(&"off", off - take)
		c.s = fposmod(c.s + c.v * dt + take, c.route.length)
		c.drift = (c.goal - c.side) * 2.0
		c.side += c.drift * dt
		_locate(c)
