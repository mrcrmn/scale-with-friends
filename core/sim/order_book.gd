class_name OrderBook
extends RefCounted
## Bestellungen vom Laptop, die der Paketbote bringt, und Käufe im Laden (die sind sofort erledigt).
## Lieferungen können sich verspäten, beschädigt oder falsch ankommen.
## Angebote: {"id", "name", "price", "kind", "hours", "stock"}

const DELAY_CHANCE := 0.15
const DELAY_MIN_H := 2.0
const DELAY_MAX_H := 6.0
const DAMAGE_CHANCE := 0.05
const WRONG_CHANCE := 0.05
## Zuschlag auf die Lieferzeit, wenn nichts mehr auf Lager ist
const BACKORDER_H := 12.0
## So viele Spielstunden vor der Lieferzeit fährt der Paketbote los (0,7 h sind 35 s), und so lange
## danach gilt die Ware spätestens als geliefert, falls er nie ankommt
const LEAD_H := 0.7
const GRACE_H := 3.0
const ARRIVING_H := 0.15   ## ab hier heißt es im Laptop „Arriving now“ (ohne Bote ist das nur ein kurzer Moment)

## Lieferart: im Laden gekauft. Ältere Spielstände haben damit noch bezahlte Ware, die beim Händler wartet
const IN_STORE := &"abholung"

const UNTERWEGS := &"unterwegs"
const ANGEKOMMEN := &"angekommen"   ## an der Haustür bzw. abholbereit
const ERHALTEN := &"erhalten"
const RETOURE := &"retoure"

var orders: Array = []
## Die ersten Bestellungen kommen immer heil und pünktlich (Einstieg)
var safe_left := 6   ## die Einkäufe des Tutorials (Werkzeug, Rack, Server, GPU) gehen nie schief
## true: Pakete bringt ein Bote in der Welt. Dann meldet step() order_due, wenn er losfahren soll, und
## die Bestellung gilt erst mit hand_over() als angekommen. Schaltet die Welt ein, nie gespeichert.
var courier := false
var _next_id := 1
var _due := {}   ## Bestell-ids, für die der Bote schon losgeschickt ist (nach dem Laden fährt er neu los)


## Legt eine Bestellung an (bezahlt wird vorher von der Simulation).
## hours_factor verlängert die Lieferzeit (GPU-Knappheit), to ist das Ziel (ShipTo, leer: das des Angebots).
func place(offer: Dictionary, qty: int, now: float, rng: RandomNumberGenerator, hours_factor := 1.0, to := &"") -> Dictionary:
	var hours := float(offer.get("hours", 4.0)) * maxf(hours_factor, 0.1)
	var stock := int(offer.get("stock", -1))
	if stock >= 0:
		if stock < qty:
			hours += BACKORDER_H
		offer.stock = maxi(0, stock - qty)
	var o := {
		"id": _next_id, "item_id": StringName(offer.get("id", &"")), "name": String(offer.get("name", "")),
		"shop": String(offer.get("shop", "")), "site": to if to != &"" else StringName(offer.get("site", &"")),
		"qty": qty, "total": float(offer.get("price", 0.0)) * qty, "kind": StringName(offer.get("kind", &"paket")),
		"placed_h": now, "eta_h": now + hours, "status": UNTERWEGS,
		"delay_h": 0.0, "delay_told": false, "damaged": false, "wrong": false,
	}
	_next_id += 1
	if rng == null:
		pass   # ohne Zufall geht nichts schief
	elif safe_left > 0:
		safe_left -= 1
	else:
		if rng.randf() < DELAY_CHANCE:
			o.delay_h = rng.randf_range(DELAY_MIN_H, DELAY_MAX_H)
		var r := rng.randf()
		if r < DAMAGE_CHANCE:
			o.damaged = true
		elif r < DAMAGE_CHANCE + WRONG_CHANCE:
			o.wrong = true
	orders.append(o)
	return o


## Im Laden gekauft: Die Ware hat man schon in der Hand, der Kauf steht nur noch in der Liste.
## Die sicheren Bestellungen des Einstiegs bleiben für den Boten übrig.
func add_bought(line: Dictionary, shop: String, now: float) -> Dictionary:
	var o := {
		"id": _next_id, "item_id": StringName(line.item), "name": String(line.name), "shop": shop, "site": &"",
		"qty": int(line.qty), "total": float(line.total), "kind": IN_STORE, "placed_h": now, "eta_h": now,
		"status": ERHALTEN, "delay_h": 0.0, "delay_told": false, "damaged": false, "wrong": false,
	}
	_next_id += 1
	orders.append(o)
	return o


## Prüft Lieferungen. Gibt Ereignisse zurück (order_delayed, order_due, order_arrived).
func step(now: float) -> Array[Dictionary]:
	var events: Array[Dictionary] = []
	for o: Dictionary in orders:
		if o.status != UNTERWEGS:
			continue
		var late: bool = float(o.delay_h) > 0.0 and not o.delay_told
		if courier and o.kind == &"paket" and not late:
			if now < float(o.eta_h) - LEAD_H:
				continue
			if not _due.has(o.id):
				_due[o.id] = true
				events.append({"type": &"order_due", "order": o})
			if now < float(o.eta_h) + GRACE_H:
				continue
		if now < float(o.eta_h):
			continue
		if float(o.delay_h) > 0.0 and not o.delay_told:
			o.delay_told = true
			o.eta_h = float(o.eta_h) + float(o.delay_h)
			events.append({"type": &"order_delayed", "order": o})
			continue
		o.status = ANGEKOMMEN
		events.append({"type": &"order_arrived", "order": o})
	return events


## Der Bote hat das Paket abgestellt. false = die Bestellung ist gar nicht mehr unterwegs.
func hand_over(id: int) -> bool:
	var o := get_order(id)
	if o.is_empty() or o.status != UNTERWEGS:
		return false
	o.status = ANGEKOMMEN
	return true


## Ist der Bote mit dieser Bestellung schon unterwegs?
func is_due(id: int) -> bool:
	return _due.has(id)


func get_order(id: int) -> Dictionary:
	for o: Dictionary in orders:
		if o.id == id:
			return o
	return {}


## Ware wurde abgeholt bzw. an der Tür aufgenommen.
func mark_received(id: int) -> bool:
	var o := get_order(id)
	if o.is_empty() or o.status != ANGEKOMMEN:
		return false
	o.status = ERHALTEN
	return true


## Falsch oder beschädigt geliefert: zurückschicken, Ersatz kommt sicher an.
func send_back(id: int, now: float, offer: Dictionary) -> Dictionary:
	var o := get_order(id)
	if o.is_empty() or not (o.wrong or o.damaged) or o.status == RETOURE:
		return {}
	o.status = RETOURE
	var keep := safe_left
	safe_left = 1
	# Der Ersatz kommt dorthin, wo die Ware war, auch wenn der Shop sie heute woanders hinschickt
	var site := StringName(o.get("site", &""))
	var r := place(offer, int(o.qty), now, null, 1.0, site if site != &"" else ShipTo.GARAGE)
	safe_left = keep
	r.total = 0.0
	return r


func open_orders() -> Array:
	return orders.filter(func(o: Dictionary) -> bool: return o.status == UNTERWEGS or o.status == ANGEKOMMEN)


## Bestellte Stücke einer Warenart, die noch nicht da sind bzw. noch keinen Platz haben.
func pending(kind: StringName, site := &"") -> int:
	var n := 0
	for o: Dictionary in open_orders():
		if o.kind == kind and (site == &"" or StringName(o.get("site", &"")) == site):
			n += int(o.qty) - int(o.get("placed", 0))
	return n


func to_dict() -> Dictionary:
	return {"orders": orders.duplicate(true), "safe_left": safe_left, "next_id": _next_id}


func load_dict(d: Dictionary) -> void:
	orders.clear()
	_due.clear()
	for o: Dictionary in d.get("orders", []):
		var c := o.duplicate()
		c.id = int(c.id)
		c.qty = int(c.qty)
		c.item_id = StringName(c.item_id)
		c.kind = StringName(c.kind)
		c.site = StringName(c.get("site", &""))
		c.status = StringName(c.status)
		orders.append(c)
	safe_left = int(d.get("safe_left", 0))
	_next_id = int(d.get("next_id", orders.size() + 1))
