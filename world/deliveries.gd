class_name Deliveries
extends RefCounted
## Lieferungen aus der Simulation in die Welt: Welche Kiste bringt der Kurier,
## in welchem Zustand, und welche Bestellung gilt beim Auspacken als erhalten?

## Zustand eines beim Transport beschädigten Pakets
const DAMAGED_CONDITION := 0.35
## Raster der Abstellplätze um den Punkt vor der Tür (Meter) und Luft zwischen zwei Paketen
const SPOT_STEP := 0.2
const SPOT_GAP := 0.08
const COLUMNS := 10
const ROWS := 9

## Kleinteile ohne eigenen Karton (Werkzeug) kommen zusammen in diesem Paket, höchstens so viele
const PARCEL := &"paket"
const PARCEL_FITS := 8
## ItemInstance.extra des Pakets: Liste aus {"id", "condition", "order"}
const INSIDE := "inside"

## Kisten-uid → Bestell-id, bis jemand die Kiste anfasst. Stecken mehrere Bestellungen in einem
## Paket, steht hier die erste; die anderen kennt der Inhalt (orders_of).
var pending := {}


## Verpackung zum Inhalt (Karton der GPU usw.); ohne Karton kommt das Teil selbst.
static func crate_for(item_id: StringName, items: Array = []) -> StringName:
	if items.is_empty():
		items = ItemDB.all()
	for d: ItemData in items:
		if d is CrateData and (d as CrateData).contents == item_id:
			return d.id
	return item_id


## Falsche Lieferung: irgendwas anderes aus dem Lager des Händlers.
static func wrong_item(item_id: StringName) -> StringName:
	return &"fan_frostbyte" if item_id != &"fan_frostbyte" else &"gpu_verdia"


## Was der Kurier für eine Bestellung tatsächlich bringt: {"id", "condition"}
static func parcel_for(order: Dictionary) -> Dictionary:
	var item: StringName = order.get("item_id", &"")
	if order.get("wrong", false):
		item = wrong_item(item)
	return {
		"id": crate_for(item),
		"condition": DAMAGED_CONDITION if order.get("damaged", false) else 1.0,
	}


## Was für diese Bestellungen an die Tür kommt, Stück für Stück: Kisten und Kartons einzeln,
## Kleinteile zusammen in Paketen. Je Stück {"id", "condition", "orders": [Bestell-ids], "extra"}.
static func loads(orders: Array) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var small := []
	for o: Dictionary in orders:
		var parcel := parcel_for(o)
		var data := ItemDB.get_item(parcel.id)
		if data == null:
			continue
		for i in clampi(int(o.get("qty", 1)), 1, 4):
			if data.is_small():
				small.append({"id": parcel.id, "condition": parcel.condition, "order": int(o.get("id", -1))})
			else:
				out.append({"id": parcel.id, "condition": parcel.condition, "orders": [int(o.get("id", -1))], "extra": {}})
	for i in range(0, small.size(), PARCEL_FITS):
		out.append(pack(small.slice(i, i + PARCEL_FITS)))
	return out


## Ein Paket mit diesen Stücken.
static func pack(pieces: Array) -> Dictionary:
	var ids := []
	for e: Dictionary in pieces:
		if not ids.has(e.order):
			ids.append(e.order)
	return {"id": PARCEL, "condition": 1.0, "orders": ids, "extra": {INSIDE: pieces}}


## Inhalt eines Pakets, auch aus einem Spielstand oder Netzpaket: [{"id", "condition", "order"}]
static func inside(item: ItemInstance) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var list: Variant = item.extra.get(INSIDE) if item else null
	if not (list is Array):
		return out
	for e: Variant in list as Array:
		if e is Dictionary and ItemDB.get_item(StringName(str((e as Dictionary).get("id", "")))):
			out.append({"id": StringName(str(e.id)), "condition": float((e as Dictionary).get("condition", 1.0)),
				"order": int((e as Dictionary).get("order", -1))})
	return out


## Rest eines Stücks, wenn nur diese Bestellungen schon als angekommen gelten (Speichern mitten in
## der Zustellung): Alles andere bringt der Bote nach dem Laden noch einmal. {} = nichts übrig.
static func rest_of(load: Dictionary, handed: Array) -> Dictionary:
	if load.id != PARCEL:
		return load if handed.has(load.orders[0]) else {}
	var pieces: Array = (load.extra[INSIDE] as Array).filter(func(e: Dictionary) -> bool: return handed.has(e.order))
	return pack(pieces) if not pieces.is_empty() else {}


func remember(crate_uid: int, order_id: int) -> void:
	pending[crate_uid] = order_id


## Kiste angefasst oder geöffnet: gibt die Bestell-id zurück (einmalig), sonst -1.
func claim(crate_uid: int) -> int:
	if not pending.has(crate_uid):
		return -1
	var id: int = pending[crate_uid]
	pending.erase(crate_uid)
	return id


## Wie claim(), aber alle Bestellungen, die in diesem Gegenstand stecken.
func claim_all(item: ItemInstance) -> Array[int]:
	var out: Array[int] = []
	var first := claim(item.uid)
	if first < 0:
		return out
	out.append(first)
	for e in inside(item):
		if e.order >= 0 and not out.has(e.order):
			out.append(e.order)
	return out


## Freier Platz für ein Paket: Versatz (x, z) zum Abstellpunkt. Nie auf etwas, das dort schon liegt:
## Eine schwere Kiste drückt kleine Teile sonst durch die hauchdünne Geländefläche.
## size = Grundfläche, taken = belegte Flächen relativ zum Abstellpunkt. INF = alles voll.
static func free_spot(size: Vector2, taken: Array[Rect2]) -> Vector2:
	var best := Vector2.INF
	for iz in ROWS:
		for ix in range(-COLUMNS, COLUMNS + 1):
			var at := Vector2(ix, iz) * SPOT_STEP
			if at.length_squared() >= best.length_squared():
				continue
			var area := Rect2(at - size * 0.5, size).grow(SPOT_GAP)
			if not taken.any(func(r: Rect2) -> bool: return r.intersects(area)):
				best = at
	return best


## Grundfläche eines gedrehten Quaders, xf relativ zum Abstellpunkt
static func footprint(xf: Transform3D, size: Vector3) -> Rect2:
	var box := xf * AABB(size * -0.5, size)
	return Rect2(box.position.x, box.position.z, box.size.x, box.size.z)
