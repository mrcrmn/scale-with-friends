class_name PizzaRun
extends RefCounted
## Eine Tour mit Pizzen (ohne Nodes): wohin, wie heiß noch und wie sehr der Belag verrutscht ist. Beides kostet
## nur Trinkgeld, der Grundlohn bleibt. Alle Kartons einer Tour sind ein Stapel, also ein Gegenstand. Zeiten in Spielstunden seit Spielbeginn (1 h = 50 s echt).

enum State { COUNTER, OUT, DONE }   ## steht noch an der Theke, ist unterwegs, ist abgegeben

const OVEN := 85.0               ## °C frisch aus dem Ofen
const ROOM := 20.0
const COOL_H := 4.2              ## Zeitkonstante der Abkühlung
const HOT := 58.0                ## ab hier volles Trinkgeld für die Wärme
const COLD := 38.0               ## darunter keins mehr
const HEAT_SHARE := 0.6          ## Anteil des Trinkgelds für die Wärme, der Rest gilt dem Belag

const CALM := 0.55               ## g: So viel hält der Belag aus (zügig fahren geht)
const SLIDE := 0.55              ## Belag je Sekunde und g darüber
const DROP := Vector2(4.8, 9.0)  ## m/s: ab hier schadet ein Sturz (aus den Händen auf den Boden sind es gut 4), ab hier ist alles hin
const CALZONE := 0.85            ## auf dem Kopf gelandet

const NEXT := 9                  ## unter so vielen Häusern in der Nähe wird die nächste Adresse ausgesucht

## Je Pizza: {"lot", "number", "name", "what", "state", "uid", "baked", "mess", "flipped", "pay", "tip"}
var orders: Array[Dictionary] = []
var gig: StringName
var started := 0.0
var by := ""


func _init(gig_id: StringName = &"", at_h := 0.0, name := "") -> void:
	gig = gig_id
	started = at_h
	by = name


func add(home: Dictionary, what: String) -> void:
	orders.append({"lot": String(home.lot), "number": int(home.number), "name": String(home.name), "what": what,
		"state": State.COUNTER, "uid": 0, "baked": 0.0, "mess": 0.0, "flipped": false, "pay": 0.0, "tip": 0.0})


## Bis zu count Adressen für eine Tour, in der Reihenfolge der Fahrt: eine zufällige, die anderen in deren Nähe.
## homes: [{"lot", "number", "name", "pos": Vector2}], from: die Trattoria.
static func pick(homes: Array, count: int, from: Vector2, rng: RandomNumberGenerator) -> Array:
	var left := homes.duplicate()
	var out := []
	if left.is_empty():
		return out
	var first: Dictionary = left.pop_at(rng.randi() % left.size())
	out.append(first)
	while out.size() < count and not left.is_empty():
		left.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			return (a.pos as Vector2).distance_squared_to(first.pos) < (b.pos as Vector2).distance_squared_to(first.pos))
		out.append(left.pop_at(rng.randi() % mini(NEXT, left.size())))
	var at := from
	var way := []
	while not out.is_empty():
		var best := 0
		for i in out.size():
			if at.distance_squared_to(out[i].pos) < at.distance_squared_to(out[best].pos):
				best = i
		at = out[best].pos
		way.append(out.pop_at(best))
	return way


# --- Stand ----------------------------------------------------------------------------------------

func count(state: State) -> int:
	return orders.filter(func(o: Dictionary) -> bool: return int(o.state) == state).size()


func over() -> bool:
	return count(State.DONE) == orders.size()


## Nummer der ersten Bestellung in diesem Zustand, -1 = keine
func first(state: State) -> int:
	for i in orders.size():
		if int(orders[i].state) == state:
			return i
	return -1


## Bestellungen, die unterwegs sind und in diesem Kartonstapel liegen, die nächste Adresse zuerst
func in_stack(uid: int) -> Array[int]:
	var out: Array[int] = []
	for i in orders.size():
		if int(orders[i].state) == State.OUT and int(orders[i].uid) == uid:
			out.append(i)
	return out


## Nummer des Stapels, der gerade unterwegs ist (0 = keiner). Es gibt je Tour höchstens einen.
func stack_uid() -> int:
	var i := first(State.OUT)
	return int(orders[i].uid) if i >= 0 else 0


## Offene Bestellung für dieses Haus, -1 = keine
func for_lot(lot: String) -> int:
	for i in orders.size():
		if int(orders[i].state) != State.DONE and String(orders[i].lot) == lot:
			return i
	return -1


## Adresse, die als Nächstes dran ist (-1: alles abgegeben)
func next() -> int:
	for i in orders.size():
		if int(orders[i].state) != State.DONE:
			return i
	return -1


# --- Theke und Haustür ----------------------------------------------------------------------------

## Alles, was an der Theke wartet, geht als Stapel uid hinaus, frisch aus dem Ofen. Gibt die Anzahl zurück.
func hand_out(uid: int, now: float) -> int:
	var n := 0
	for o in orders:
		if int(o.state) == State.COUNTER:
			o.merge({"state": State.OUT, "uid": uid, "baked": now, "mess": 0.0, "flipped": false}, true)
			n += 1
	return n


## Stapel verloren: Raidolfo backt alles darin neu.
func lost(uid: int) -> void:
	for i in in_stack(uid):
		orders[i].merge({"state": State.COUNTER, "uid": 0}, true)


## Abgegeben. Gibt Lohn und Trinkgeld zurück: {"pay", "tip", "mood"}
func deliver(i: int, data: GigData, now: float) -> Dictionary:
	var o := orders[i]
	var out := {"pay": float(data.pay), "tip": tip(i, data, now), "mood": mood(i, now)}
	o.merge({"state": State.DONE, "pay": out.pay, "tip": out.tip}, true)
	return out


# --- Wärme und Belag ------------------------------------------------------------------------------

func temp(i: int, now: float) -> float:
	var o := orders[i]
	if int(o.state) == State.COUNTER:
		return OVEN
	return ROOM + (OVEN - ROOM) * exp(-maxf(now - float(o.baked), 0.0) / COOL_H)


## 1 = heiß genug für volles Trinkgeld, 0 = kalt
func heat(i: int, now: float) -> float:
	return smoothstep(COLD, HOT, temp(i, now))


func neat(i: int) -> float:
	return 1.0 - clampf(float(orders[i].mess), 0.0, 1.0)


func tip(i: int, data: GigData, now: float) -> float:
	return roundf(data.tip * (HEAT_SHARE * heat(i, now) + (1.0 - HEAT_SHARE) * neat(i)))


## Was der Kunde dazu sagt (Schlüssel in GigData.lines)
func mood(i: int, now: float) -> StringName:
	if bool(orders[i].flipped):
		return &"calzone"
	var warm := heat(i, now)
	if neat(i) < 0.45:
		return &"messy"
	if warm < 0.4:
		return &"cold"
	return &"perfect" if warm > 0.9 and neat(i) > 0.85 else &"good"


## So viel verrutscht in dt Sekunden bei dieser Beschleunigung im Laderaum (in g, ohne die Schwerkraft).
static func slide(g: float, dt: float) -> float:
	return maxf(g - CALM, 0.0) * SLIDE * dt


## So viel kostet ein Sturz mit diesem Tempo (m/s).
static func fall(speed: float) -> float:
	return clampf(inverse_lerp(DROP.x, DROP.y, speed), 0.0, 1.0)


func spoil(uid: int, amount: float) -> void:
	for i in in_stack(uid):
		orders[i].mess = clampf(float(orders[i].mess) + maxf(amount, 0.0), 0.0, 1.0)


## Der Stapel lag auf dem Kopf. true: eben erst passiert
func flip(uid: int) -> bool:
	var fresh := false
	for i in in_stack(uid):
		fresh = fresh or not bool(orders[i].flipped)
		orders[i].flipped = true
		orders[i].mess = maxf(float(orders[i].mess), CALZONE)
	return fresh


# --- Spielstand -----------------------------------------------------------------------------------

func to_dict() -> Dictionary:
	return {"gig": gig, "started": started, "by": by, "orders": orders.duplicate(true)}


static func from_dict(d: Dictionary) -> PizzaRun:
	var run := PizzaRun.new(StringName(d.get("gig", &"")), float(d.get("started", 0.0)), String(d.get("by", "")))
	for o: Dictionary in d.get("orders", []):
		run.orders.append(o.duplicate())
	return run
