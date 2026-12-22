class_name TurnkeyFloor
extends RefCounted
## Stellplätze für schlüsselfertige KI-Racks in der Halle und für ganze Rack-Reihen im Rechenzentrum.
## Die Spedition setzt jedes Rack in seiner Transportkiste auf den ersten freien Platz des Standorts;
## dort wird es ausgepackt, angeschlossen, gewartet und irgendwann in Zahlung gegeben. Angeschlossen
## zählt es im Rechenpool als ein Server mit Einschüben („trays“), die einzeln ausfallen. Liegt ganz in der Simulation: Spielstand und Gäste bekommen den
## Zustand mit ihr, world/turnkey_row.gd zeigt ihn nur an.

const HALL := &"hall"
const DATACENTER := &"datacenter"
const KIND := &"turnkey"
## Die Plätze sind über alle Standorte durchnummeriert, damit Befehle, Spielstände und Kennungen im
## Rechenpool mit einer Zahl auskommen: Standort → [erster Platz, Zahl der Plätze]
const BAYS := {HALL: [0, 8], DATACENTER: [8, 24]}
const SPOTS := 32

## Zustand eines Platzes
const CRATE := &"crate"    ## noch verpackt
const OPEN := &"open"      ## ausgepackt, ohne Strom
const ON := &"on"

const UNPACK := &"unpack"
const POWER := &"power"
const SERVICE := &"service"
const TRADE_IN := &"trade_in"
const ACTIONS: Array[StringName] = [UNPACK, POWER, SERVICE, TRADE_IN]

## Anteil des Kaufpreises, den es zurückgibt: ungeöffnet und gebraucht
const REFUND_SEALED := 0.9
const REFUND_USED := 0.4
## Ein getauschter Einschub kostet so viel vom Kaufpreis
const TRAY_SHARE := 0.01

## Kennungen im Rechenpool, weit weg von denen der Gegenstände (World._next_uid)
const UID_BASE := 1_000_000
const UID_STEP := 1_000

## Je Platz {} oder {"item", "name", "paid", "state"}
var spots: Array = []
## Plätze, auf denen gerade der Van steht (setzt nur die Welt des Hosts, nicht im Spielstand)
var blocked := {}


func _init() -> void:
	for i in SPOTS:
		spots.append({})


static func uid_of(spot: int) -> int:
	return UID_BASE + spot * UID_STEP


## Gehört dieser Server im Pool zu einem Stellplatz? RackSimBridge lässt ihn dann in Ruhe.
static func owns(uid: int) -> bool:
	return uid >= UID_BASE


static func spot_of(uid: int) -> int:
	return (uid - UID_BASE) / UID_STEP if owns(uid) else -1


## Plätze eines Standorts
static func spots_at(site: StringName) -> Array:
	var bay: Array = BAYS.get(site, [0, 0])
	return range(int(bay[0]), int(bay[0]) + int(bay[1]))


static func site_of(spot: int) -> StringName:
	for site: StringName in BAYS:
		if spots_at(site).has(spot):
			return site
	return &""


## Nummer des Platzes an seinem Standort, zugleich der Abgang an dessen Stromschiene; −1 = kein Platz
static func feed_of(spot: int) -> int:
	var site := site_of(spot)
	return -1 if site == &"" else spot - int(BAYS[site][0])


func at(spot: int) -> Dictionary:
	return spots[spot] if spot >= 0 and spot < spots.size() else {}


func state(spot: int) -> StringName:
	return StringName(at(spot).get("state", &""))


func used(site := HALL) -> int:
	return spots_at(site).filter(func(i: int) -> bool: return not (spots[i] as Dictionary).is_empty()).size()


## Freie Plätze eines Standorts abzüglich der Racks, die schon dorthin unterwegs sind.
func free_spots(on_the_way := 0, site := HALL) -> int:
	return maxi(spots_at(site).size() - used(site) - on_the_way, 0)


## Setzt ein Rack ab. Gibt den Platz zurück, −1 = alles voll oder zugeparkt.
func place(item: StringName, title: String, paid: float, site := HALL) -> int:
	for i: int in spots_at(site):
		if (spots[i] as Dictionary).is_empty() and not blocked.has(i):
			spots[i] = {"item": item, "name": title, "paid": paid, "state": CRATE}
			return i
	return -1


func unpack(spot: int) -> bool:
	if state(spot) != CRATE:
		return false
	spots[spot].state = OPEN
	return true


## Strom drauf: Ab jetzt rechnet das Rack. circuit ist der eigene Abgang an der Stromschiene.
func power_up(spot: int, spec: Dictionary, pool: ComputePool, circuit: int) -> bool:
	if state(spot) != OPEN or spec.is_empty():
		return false
	var uid := uid_of(spot)
	var trays := maxi(int(spec.get("trays", 1)), 1)
	var idle := float(spec.get("idle_kw", 0.0))
	pool.add_server(uid, idle, circuit, site_of(spot))
	var server: Dictionary = pool.servers[uid]
	server.slots = trays
	server.wear = 1.0
	server.heat_share = float(spec.get("heat_share", 1.0))
	server.name = String(spots[spot].name)
	var tray := {"ce": float(spec.get("ce", 0.0)) / trays, "idle_kw": 0.0,
		"max_kw": maxf(float(spec.get("max_kw", 0.0)) - idle, 0.0) / trays, "failure_rate": float(spec.get("failure_rate", 0.0))}
	for i in trays:
		pool.add_gpu(uid + 1 + i, uid, tray, 100.0)
	spots[spot].state = ON
	return true


func trays(spot: int, pool: ComputePool) -> Array:
	return pool.gpus.values().filter(func(g: Dictionary) -> bool: return int(g.server) == uid_of(spot))


func dead_trays(spot: int, pool: ComputePool) -> int:
	return trays(spot, pool).filter(func(g: Dictionary) -> bool: return g.failed).size()


## Was das Rack gerade leistet, ohne tote Einschübe; 0 ohne Strom.
func compute(spot: int, pool: ComputePool) -> float:
	var sum := 0.0
	for g: Dictionary in trays(spot, pool):
		sum += pool.gpu_ce(g, 1.0)
	return sum


func service_cost(spot: int, pool: ComputePool) -> float:
	return roundf(float(at(spot).get("paid", 0.0)) * TRAY_SHARE) * dead_trays(spot, pool)


func service(spot: int, pool: ComputePool) -> int:
	var n := 0
	for g: Dictionary in trays(spot, pool):
		if g.failed:
			g.failed = false
			n += 1
	return n


func trade_in_value(spot: int) -> float:
	var s := at(spot)
	return 0.0 if s.is_empty() else roundf(float(s.paid) * (REFUND_SEALED if s.state == CRATE else REFUND_USED))


func clear(spot: int, pool: ComputePool) -> void:
	if at(spot).is_empty():
		return
	pool.remove_server(uid_of(spot))
	spots[spot] = {}


func to_dict() -> Dictionary:
	return {"spots": spots.duplicate(true)}


func load_dict(d: Dictionary) -> void:
	var saved: Array = d.get("spots", [])
	for i in SPOTS:
		var s: Variant = saved[i] if i < saved.size() else {}
		spots[i] = {}
		if s is Dictionary and s.has("item"):
			spots[i] = {"item": StringName(s.item), "name": String(s.get("name", "")), "paid": float(s.get("paid", 0.0)),
				"state": StringName(s.get("state", CRATE))}
