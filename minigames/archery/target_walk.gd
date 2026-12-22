class_name TargetWalk
extends RefCounted
## Die Ziele am Bogenplatz haben Beine und laufen weg, sobald sich die Kennzahl auf ihrem Schild ändert.
## Wo ein Ziel steht, folgt nur aus der Partie (salt) und der Uhr des Spiels: Jeder Rechner sieht
## dasselbe, ohne dass dafür etwas über das Netz geht. Jedes Ziel bewegt sich nur in seiner Ebene.
## Koordinaten des Schießstands: Schütze bei 0, geschossen wird nach −Z, rechts ist +X.

const BUOY := 3
const RINGS := 5
const DISTANCE: Array[int] = [12, 20, 30, 60]                ## m, zugleich der Faktor der Wertung
const RADIUS: Array[float] = [0.5, 0.6, 0.72, 0.95]
const LANE: Array[float] = [1.9, 2.9, 5.6, 3.6]              ## so weit läuft es von der Mitte weg
const PERIOD: Array[float] = [4.4, 5.2, 6.2, 0.0]            ## s bis zur nächsten Kennzahl
const DASH: Array[float] = [1.3, 1.5, 2.0, 0.0]              ## s davon rennt es
const WIGGLE := 0.7            ## s vorher wird es unruhig
const HOMES: Array[Vector3] = [Vector3(-3.0, 1.1, -12.0), Vector3(3.7, 1.32, -20.0), Vector3(-2.0, 2.35, -30.0), Vector3(-24.0, 0.75, -55.0)]
const KPIS: Array[String] = ["MRR", "DAU", "CHURN", "NPS", "ARR", "CAC", "TOKENS", "VIBES", "RUNWAY", "GMV", "SYNERGY", "HYPE", "EBITDA", "LTV"]


static func count() -> int:
	return DISTANCE.size()


## Richtung vom Ziel zum Schützen; die Scheibe steht senkrecht dazu.
static func normal(i: int) -> Vector3:
	if i != BUOY:
		return Vector3.BACK
	var h := HOMES[i]
	return Vector3(-h.x, 0.0, -h.z).normalized()


## Laufrichtung des Ziels, liegt in der Ebene der Scheibe (vom Schützen aus nach rechts).
static func side(i: int) -> Vector3:
	return Vector3.UP.cross(normal(i))


## Drehung der Scheibe um die Hochachse (Vorderseite = +Z des Modells).
static func yaw(i: int) -> float:
	var n := normal(i)
	return atan2(n.x, n.z)


## Mitte der Scheibe zu dieser Zeit.
static func center(i: int, salt: int, clock: float) -> Vector3:
	return HOMES[i] + side(i) * offset(i, salt, clock) + Vector3.UP * bob(i, clock)


## Weg von der Mitte der Bahn in Metern.
static func offset(i: int, salt: int, clock: float) -> float:
	if i == BUOY:
		var a := _chance(salt, i, 0) * TAU
		return LANE[i] * (0.7 * sin(clock * 0.23 + a) + 0.3 * sin(clock * 0.11 + a * 2.0))
	var p := phase(i, clock)
	return lerpf(_stop(i, salt, int(p.x)), _stop(i, salt, int(p.x) + 1), smoothstep(0.0, 1.0, p.y)) * LANE[i]


## Die Boje dümpelt, die Ziele an Land wippen nicht.
static func bob(i: int, clock: float) -> float:
	return 0.14 * sin(clock * 1.35) if i == BUOY else 0.0


## x = Nummer der Kennzahl, y = 0 steht, bis 1 = am neuen Platz.
static func phase(i: int, clock: float) -> Vector2:
	var k := floorf(clock / PERIOD[i])
	var u := clock - k * PERIOD[i]
	return Vector2(k, clampf((u - PERIOD[i] + DASH[i]) / DASH[i], 0.0, 1.0))


## Rennt es gerade?
static func running(i: int, clock: float) -> bool:
	return i != BUOY and phase(i, clock).y > 0.0


## 0..1: Zappeln, bevor es losrennt.
static func nerves(i: int, clock: float) -> float:
	if i == BUOY:
		return 0.0
	var u := fposmod(clock, PERIOD[i])
	var go := PERIOD[i] - DASH[i]
	return clampf((u - go + WIGGLE) / WIGGLE, 0.0, 1.0) if u < go else 0.0


## Kennzahl auf dem Schild. Sie wechselt in dem Moment, in dem das Ziel losrennt.
static func kpi(i: int, salt: int, clock: float) -> String:
	if i == BUOY:
		return "NORTH STAR"
	var p := phase(i, clock)
	var k := int(p.x) + (1 if p.y > 0.0 else 0)
	return KPIS[posmod(int(_chance(salt, i, 991) * KPIS.size()) + k * 5 + i * 3, KPIS.size())]


## Haltepunkte wechseln die Seite, damit es bei jeder neuen Kennzahl wirklich losläuft.
static func _stop(i: int, salt: int, k: int) -> float:
	var far := lerpf(0.2, 1.0, _chance(salt, i, k))
	return far if posmod(k + i, 2) == 0 else -far


## Zufall 0..1 aus drei Zahlen, auf jedem Rechner gleich.
static func _chance(a: int, b: int, c: int) -> float:
	var h := (a * 73856093) ^ ((b + 11) * 19349663) ^ ((c + 101) * 83492791)
	h = (h ^ (h >> 13)) & 0x7fffffff
	h = (h * 1274126177) & 0x7fffffff
	h = (h ^ (h >> 16)) & 0x7fffffff
	return float(h % 10007) / 10006.0


## Ring des Treffers: 5 in der Mitte bis 1 am Rand, 0 = daneben.
static func ring(i: int, away: float) -> int:
	return maxi(RINGS - int(away / (RADIUS[i] / RINGS)), 0) if away < RADIUS[i] else 0


static func points(i: int, hit_ring: int) -> int:
	return hit_ring * DISTANCE[i]


## Erster Treffer dieses Pfeils auf ein Ziel: {} oder {"t", "i", "at" (in der Scheibe, x rechts, y hoch), "ring"}.
## tempo: So schnell läuft die Uhr des Spiels während des Flugs weiter.
static func trace(shot: Dictionary, salt: int, tempo: float) -> Dictionary:
	var best := {}
	for i in count():
		var n := normal(i)
		var t := ArrowFlight.crossing(shot, HOMES[i], n)
		if t == ArrowFlight.NEVER or not best.is_empty() and t >= float(best.t):
			continue
		var rel := ArrowFlight.at(shot, t) - center(i, salt, float(shot.clock) + t * tempo)
		var on := Vector2(rel.dot(side(i)), rel.y)
		var r := ring(i, on.length())
		if r > 0:
			best = {"t": t, "i": i, "at": on, "ring": r}
	return best
