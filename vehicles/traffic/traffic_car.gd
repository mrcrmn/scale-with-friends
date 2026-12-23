class_name TrafficCar
extends RefCounted
## Ein Auto im Straßenverkehr als reine Daten: wo es auf dem Spurnetz steht, wie schnell es fährt
## und wohin es will. Der Host rechnet es mit TrafficSim, Gäste lassen es dazwischen weiterrollen.

const AHEAD := 3               ## so viele Spuren voraus steht der Weg fest
const BEHIND := 5
const HAZARD_TIME := 4.0

## Auftrag eines Autos mit Ziel (Paketbote): fährt hin, hält am Straßenrand, fährt weg
enum Errand { NONE, COMING, STOPPED, LEAVING }

var id := 0
var type := 0                  ## Index in CarLooks.cars()
var look_seed := 0
var data: CarData

var lane := 0
var s := 0.0                   ## Vorderachse auf der Spur (m)
var v := 0.0
var route := PackedInt32Array()    ## Spuren nach dieser
var back := PackedInt32Array()     ## Spuren davor, die jüngste zuerst
var off := 0.0                 ## seitlicher Versatz der Vorderachse (rechts +)
var off_rear := 0.0            ## die Hinterachse läuft nach
var clock := 0.0               ## Zeit, für die lane, s und v gelten

var braking := false
var hazard := 0.0              ## Warnblinker (Restzeit)
var honks := 0                 ## zählt jedes Hupen, geht mit zwei Bit übers Netz
var passing := false           ## fährt gerade um ein Hindernis herum
var blink_side := 0            ## Blinker: -1 links, 1 rechts

# nur Host
var off_goal := 0.0
var waited := 0.0              ## steht so lange vor einem Hindernis
var still := 0.0               ## steht so lange überhaupt
var claims := PackedInt32Array()   ## Kreuzungswege, die für dieses Auto frei gehalten werden
var halted := false            ## stand schon an der Stopplinie
var halted_at := 0.0           ## seit wann (Uhr der Rechnung): an einer Kreuzung ohne Strom die Reihenfolge
var zebra_wait := 0.0          ## hält so lange für Fußgänger
var honk_in := 0.0
var work_in := INF             ## Zeit bis zum nächsten Arbeitshalt (Müllwagen)
var work_at := -1.0            ## dort hält er auf dieser Spur (−1 = gerade kein Halt)
var errand := Errand.NONE
var stop_lane := -1            ## dort hält der Paketbote …
var stop_s := 0.0              ## … und an dieser Stelle
var pos := Vector3.ZERO        ## Vorderachse in der Welt
var fwd := Vector3.FORWARD

# nur Gast
var drift := 0.0               ## Rest der Abweichung zum Host, wird sanft abgebaut


func _init(car_type: int, seed_value: int) -> void:
	type = car_type
	look_seed = seed_value
	data = CarLooks.car(car_type)


func length() -> float:
	return data.length()


## Hält gerade am Straßenrand, weil dort jemand ein Paket bringt?
func is_parked() -> bool:
	return errand == Errand.STOPPED


## Punkt auf dem Weg, d Meter vor der Vorderachse (negativ: dahinter).
func path(g: LaneGraph, d: float) -> Vector3:
	var here := g.lanes[lane]
	if s + d >= 0.0 and s + d <= here.length:
		return here.at(s + d)              # der übliche Fall, ohne Umweg
	var at := locate(g, d)
	return g.lanes[at[0]].at(at[1]) + (g.lanes[at[0]].heading(at[1]) * at[2] if at[2] != 0.0 else Vector3.ZERO)


## [Spur, s, Rest]: Rest ist, was über den bekannten Weg hinausgeht (gerade verlängern).
func locate(g: LaneGraph, d: float) -> Array:
	var l := lane
	var x := s + d
	var i := 0
	while x < 0.0:
		if i >= back.size():
			return [l, 0.0, x]
		l = back[i]
		x += g.lanes[l].length
		i += 1
	i = 0
	while x > g.lanes[l].length:
		if d < 0.0 or i >= route.size():
			return [l, g.lanes[l].length, x - g.lanes[l].length]
		x -= g.lanes[l].length
		l = route[i]
		i += 1
	return [l, x, 0.0]


## Weiterrollen; am Ende der Spur beginnt die nächste.
func roll(g: LaneGraph, distance: float) -> void:
	s += distance
	off_rear += (off - off_rear) * clampf(distance / data.wheelbase(), 0.0, 1.0)
	while s >= g.lanes[lane].length and not route.is_empty():
		s -= g.lanes[lane].length
		_enter(g, route[0])
	if s < 0.0:
		if back.is_empty():
			s = 0.0
		else:
			route.insert(0, lane)
			lane = back[0]
			back.remove_at(0)
			s += g.lanes[lane].length
	s = minf(s, g.lanes[lane].length)
	_set_blinker(g)


func _enter(g: LaneGraph, to: int) -> void:
	back.insert(0, lane)
	if back.size() > BEHIND:
		back.resize(BEHIND)
	lane = to
	route.remove_at(0)
	if route.is_empty() and g.lanes[lane].next.size() == 1:
		route.append(g.lanes[lane].next[0])


## Blinker kurz vor und während des Abbiegens und beim Ausscheren.
func _set_blinker(g: LaneGraph) -> void:
	var here := g.lanes[lane]
	blink_side = 0
	if here.ring:
		blink_side = g.lanes[route[0]].blink if not route.is_empty() else 0
	elif here.turn:
		blink_side = here.blink
	elif passing and absf(off - off_rear) > 0.05:
		blink_side = 1 if off > off_rear else -1
	else:
		var rest := here.length - s
		for n in route:
			if rest > 34.0:
				break
			if g.lanes[n].turn:
				blink_side = g.lanes[n].blink
				break
			if g.lanes[n].offset == 0.0:
				blink_side = -1            # wechselt auf die Abbiegespur
				break
			rest += g.lanes[n].length


# --- Netz -----------------------------------------------------------------------------

const BYTES := 15
const V_STEP := 0.12
const OFF_STEP := 0.045
const NONE := 0xffff
const MAX_ID := 0x7fff         ## das oberste Bit der id trägt das vierte Bit des Typs


func write(g: LaneGraph, out: PackedByteArray, at: int) -> void:
	out.encode_u16(at, id | (type >> 3 << 15))
	out.encode_u8(at + 2, (type & 7) | (8 if braking else 0) | (16 if hazard > 0.0 else 0) | ((honks & 3) << 5) | (128 if passing else 0))
	out.encode_u16(at + 3, look_seed)
	out.encode_u16(at + 5, back[0] if not back.is_empty() else NONE)
	out.encode_u16(at + 7, lane)
	out.encode_u16(at + 9, route[0] if not route.is_empty() else NONE)
	out.encode_u16(at + 11, int(round(clampf(s / g.lanes[lane].length, 0.0, 1.0) * 65535.0)))
	out.encode_u8(at + 13, int(round(clampf(v / V_STEP, 0.0, 255.0))))
	out.encode_s8(at + 14, int(round(clampf(off / OFF_STEP, -127.0, 127.0))))


static func read(g: LaneGraph, from: PackedByteArray, at: int) -> TrafficCar:
	var bits := from.decode_u8(at + 2)
	var head := from.decode_u16(at)
	var c := TrafficCar.new((bits & 7) | (head >> 15 << 3), from.decode_u16(at + 3))
	c.id = head & MAX_ID
	c.braking = bits & 8 != 0
	c.hazard = HAZARD_TIME if bits & 16 != 0 else 0.0
	c.honks = bits >> 5 & 3
	c.passing = bits & 128 != 0
	if from.decode_u16(at + 5) != NONE:
		c.back.append(from.decode_u16(at + 5))
	c.lane = from.decode_u16(at + 7)
	if from.decode_u16(at + 9) != NONE:
		var n := from.decode_u16(at + 9)
		c.route.append(n)
		while g.lanes[c.route[-1]].next.size() == 1 and c.route.size() < AHEAD:
			c.route.append(g.lanes[c.route[-1]].next[0])
	c.s = from.decode_u16(at + 11) / 65535.0 * g.lanes[c.lane].length
	c.v = from.decode_u8(at + 13) * V_STEP
	c.off = from.decode_s8(at + 14) * OFF_STEP
	c.off_rear = c.off
	return c


## Gast: neuen Stand des Hosts übernehmen. Kleine Abweichungen baut coast() unsichtbar ab.
func correct(g: LaneGraph, to: TrafficCar) -> void:
	var gap := INF
	if to.lane == lane:
		gap = to.s - s
	elif not route.is_empty() and to.lane == route[0]:
		gap = g.lanes[lane].length - s + to.s
	elif route.size() > 1 and to.lane == route[1]:
		gap = g.lanes[lane].length - s + g.lanes[route[0]].length + to.s
	elif not back.is_empty() and to.lane == back[0]:
		gap = -(s + g.lanes[back[0]].length - to.s)
	if absf(gap) > 14.0:
		lane = to.lane
		s = to.s
		back = to.back
		gap = 0.0
		off = to.off
		off_rear = to.off
		route = to.route
	elif to.lane == lane:
		route = to.route                     # sonst passt sein Weg noch nicht zu unserer Spur
	drift = gap
	v = to.v
	off_goal = to.off
	braking = to.braking
	hazard = to.hazard
	passing = to.passing


## Gast: zwischen zwei Paketen weiterrollen.
func coast(g: LaneGraph, dt: float) -> void:
	var fix := drift * minf(dt * 4.0, 1.0)
	fix = maxf(fix, -v * dt * 0.7) if v > 0.5 else fix     # nie sichtbar zurückrollen
	drift -= fix
	off = move_toward(off, off_goal, dt * 1.8)
	roll(g, v * dt + fix)
