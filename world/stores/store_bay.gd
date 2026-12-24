class_name StoreBay
extends Area3D
## Ein Regalfach: zeigt echte Kartons, so viele wie der Vorrat hergibt, dazu ein Ausstellungsstück, Preis und
## Bestand. E nimmt ein Stück heraus, mit dem unbezahlten Stück in der Hand stellt E es zurück (X, wenn es in
## der Hotbar steckt). Was erlaubt ist, entscheidet der Host (StoreSync).

const SKIN := 0.05
const SOON := Vector2(0.46, 0.3)        ## Karton „Soon“ aus store_kit.glb: Breite, Höhe

var store: Store
var item: StringName
var plan: Dictionary
var _pile := Node3D.new()
var _sig := []
var _exhibit: Node3D


func _init(s: Store, bay: Dictionary) -> void:
	store = s
	plan = bay
	item = bay.item
	name = "Fach_%s" % item
	transform = bay.at
	collision_layer = 1
	collision_mask = 0
	monitoring = false
	var deep := float(bay.z1) + SKIN
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(float(bay.w) + 0.06, bay.top, deep)
	col.shape = shape
	col.position = Vector3(0, float(bay.top) * 0.5, deep * 0.5)
	add_child(col)
	add_child(_pile)


## Angebot aus der Simulation; leer = gibt es noch nicht.
func offer() -> Dictionary:
	return Game.sim.store_offer(item) if Game.sim else {}


## Ware dieses Fachs, die der Blob unbezahlt in den Händen oder in der Hotbar hat; null = keine.
func mine(blob: Blob) -> ItemInstance:
	if blob.carried and is_instance_valid(blob.carried) and _is_from_here(blob.carried.item):
		return blob.carried.item
	for it in blob.inventory.all_items():
		if _is_from_here(it):
			return it
	return null


func _is_from_here(it: ItemInstance) -> bool:
	return it != null and it.unpaid() == store.id and StoreSync.ware_of(it) == item


func interaction_prompt(blob: Node) -> String:
	var own := mine(blob)
	if blob.carried:
		return tr("E: Put back") if own and own == blob.carried.item else tr("Hands full")
	if blob.plug:
		return tr("Hands full")
	var back := " · " + tr("X: Put back") if own else ""
	var o := offer()
	if o.is_empty():
		return tr("Coming soon")
	if not StoreShelf.has_left(o):
		return tr("Sold out, back tomorrow") + back
	return tr("E: Take %s, %s") % [tr(String(o.name)), Fmt.money(StoreShelf.price(o))] + back


func interact(blob: Node) -> void:
	var b := blob as Blob
	if b.carried:
		var own := mine(b)
		if own and own == b.carried.item:
			store.sync().put_back(own.uid)
		return
	if b.plug or offer().is_empty():
		return
	var data := ItemDB.get_item(Deliveries.crate_for(item))
	if data and data.is_small() and not b.inventory.can_add(data):
		Sfx.play("ui_deny", null, -4.0)
		store.world.hud.toast(tr("Hotbar full"), Palette.ZONE)
		return
	store.sync().take(store.id, item)


## X: Stück aus der Hotbar zurücklegen.
func inspect(blob: Node) -> void:
	var own := mine(blob)
	if own:
		store.sync().put_back(own.uid)


## Fach neu bestücken, wenn sich Vorrat oder Angebot geändert haben. Ein Angebot, das es einmal gab, bleibt.
func refresh() -> void:
	var o := offer()
	var left := int(o.get("stock", -1)) if not o.is_empty() else 0
	var sig := [o.is_empty(), left]
	if sig == _sig:
		return
	_sig = sig
	for c in _pile.get_children():
		_pile.remove_child(c)
		c.queue_free()
	var data := ItemDB.get_item(Deliveries.crate_for(item))
	if data == null:
		return
	if o.is_empty():
		_pile.add_child(_soon())
		return
	var size := data.size
	var turned := size.z > float(plan.z1) - float(plan.z0) + 0.02 and size.x <= float(plan.z1) - float(plan.z0) + 0.02
	if turned:
		size = Vector3(size.z, size.y, size.x)
	var spots := StorePlan.pile(size, plan, left, not data.is_small())
	for i in spots.size():
		var v := ItemVisual.build(data)
		for mi in ModelLib.meshes(v):
			BakedMesh.bake(mi)
		v.position = spots[i]
		# Vorderseite zur Kundschaft, jedes Stück ein wenig schief
		v.rotation.y = (PI * 0.5 if turned else PI) + sin(i * 2.7 + plan.at.origin.x) * 0.035
		_pile.add_child(v)
	if _exhibit == null and plan.show.x >= 0.0:
		_exhibit = exhibit(item, float(plan.w) * 0.36)
		if _exhibit:
			_exhibit.position = Vector3(0, plan.show.x, plan.show.y)
			add_child(_exhibit)


## Karton mit Fragezeichen, solange es die Ware noch nicht gibt
func _soon() -> Node3D:
	var box := ModelShelf.take(Store.KIT, &"Soon")
	BakedMesh.bake(box)
	box.scale = Vector3.ONE * minf(1.0, minf(float(plan.w) * 0.7 / SOON.x, float(plan.room) * 0.95 / SOON.y))
	box.position = Vector3(0, plan.y, lerpf(plan.z0, plan.z1, 0.62))
	box.rotation.y = sin(plan.at.origin.x * 3.1 + plan.at.origin.z) * 0.14
	return box


## Ausgepacktes Stück zum Ansehen, auf diese Breite und höchstens diese Höhe gebracht; Flaches steht
## hochkant, damit man es sieht.
static func exhibit(id: StringName, wide: float, high := 0.95) -> Node3D:
	var data := ItemDB.get_item(id)
	if data == null:
		return null
	var root := Node3D.new()
	var v := ItemVisual.build(data)
	for mi in ModelLib.meshes(v):
		BakedMesh.bake(mi)
	var scale := minf(minf(wide / data.size.x, 2.2), high / data.size.y)
	var flat := data.size.y < data.size.z * 0.6
	v.transform = Transform3D(Basis(Vector3.RIGHT, 1.25 if flat else 0.0) * Basis(Vector3.UP, PI), Vector3.ZERO).scaled(Vector3.ONE * scale)
	v.position.y = scale * (data.size.z * 0.48 if flat else data.size.y * 0.5)
	root.add_child(v)
	return root
